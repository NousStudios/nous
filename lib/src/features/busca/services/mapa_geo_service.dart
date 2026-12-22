import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:nous/src/features/busca/models/resultado_rota_mapa.dart';
import 'package:nous/src/features/busca/services/helpers/mapa_geocache_sqlite_helper.dart';
import 'package:nous/src/features/busca/services/helpers/mapa_nominatim_photon_helper.dart';
import 'package:nous/src/features/busca/services/helpers/mapa_rotas_cep_helper.dart';

export 'package:nous/src/features/busca/services/helpers/mapa_nominatim_photon_helper.dart'
    show EnderecoGeocodificado;

/// Serviço soberano de geolocalização, geocodificação (Nominatim + cache SQLite)
/// e cálculo de rotas abertas (OSRM) para o mapa do Nous.
class MapaGeoService {
  MapaGeoService._();

  static const LatLng coordenadaPadraoBrasil = LatLng(-23.55052, -46.633308);
  static const Distance _distance = Distance();

  /// Fator urbano realista (linha reta × 1.32) usado apenas como fallback
  /// offline quando a rota real pelas ruas (OSRM) não estiver disponível.
  static const double fatorTortuosidadeUrbana =
      MapaRotasCepHelper.fatorTortuosidadeUrbana;

  static double distanciaMetros(LatLng a, LatLng b) {
    return _distance.as(LengthUnit.Meter, a, b);
  }

  /// Distância estimada em km por vias urbanas (linha reta × 1.32) para
  /// cálculos síncronos imediatos ou fallback offline.
  static double distanciaEstimadaUrbanaKm(LatLng a, LatLng b) {
    return MapaRotasCepHelper.distanciaEstimadaUrbanaMetros(a, b) / 1000.0;
  }

  static String formatarDistancia(double metros) {
    if (metros >= 1000) {
      return '${(metros / 1000).toStringAsFixed(1)} km';
    }
    return '${metros.round()} m';
  }

  /// Obtém a posição GPS real do aparelho com tratamento seguro de permissões.
  static Future<LatLng?> obterPosicaoAtual() async {
    try {
      final servicoAtivo = await Geolocator.isLocationServiceEnabled()
          .timeout(const Duration(seconds: 3), onTimeout: () => false);
      if (!servicoAtivo) return null;

      var permissao = await Geolocator.checkPermission();
      if (permissao == LocationPermission.denied) {
        permissao = await Geolocator.requestPermission();
      }
      if (permissao == LocationPermission.denied ||
          permissao == LocationPermission.deniedForever) {
        return null;
      }

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 6),
        ),
      );
      return LatLng(pos.latitude, pos.longitude);
    } catch (e) {
      debugPrint('[MapaGeoService] GPS indisponível: $e');
      return null;
    }
  }

  /// Converte coordenada em resumo "Rua, Bairro, Cidade" (com cache local SQLite).
  static Future<String> obterEnderecoResumo(LatLng pos) async {
    final chave =
        'rev_${pos.latitude.toStringAsFixed(4)}_${pos.longitude.toStringAsFixed(4)}';
    final cached = await MapaGeocacheSqliteHelper.obterResumo(chave);
    if (cached != null) return cached;

    final resumo = await MapaNominatimPhotonHelper.consultarResumoReverso(pos);
    if (resumo != null) {
      await MapaGeocacheSqliteHelper.salvarResumo(
        chave: chave,
        coordenada: pos,
        resumo: resumo,
      );
      return resumo;
    }
    return 'Rua, Bairro, Cidade';
  }

  /// Geocodifica um endereço de loja/local com cache persistente em SQLite.
  static Future<LatLng?> geocodificarEndereco(
    String enderecoBruto, {
    LatLng? referencia,
    String? cidadeFallback,
  }) async {
    final limpo = enderecoBruto.trim();
    if (limpo.isEmpty) return null;
    final chave =
        'fwd2_${limpo.toLowerCase()}_${(cidadeFallback ?? '').toLowerCase()}';

    final cached = await MapaGeocacheSqliteHelper.obterCoordenada(chave);
    if (cached != null) return cached;

    final matchCepInicial = RegExp(r'\b(\d{5})-?(\d{3})\b').firstMatch(limpo);
    final dadosCep = matchCepInicial != null
        ? await MapaRotasCepHelper.consultarAwesomeApiCep(
            '${matchCepInicial.group(1)}${matchCepInicial.group(2)}',
          )
        : null;

    final cidadeEfetiva = (cidadeFallback?.trim().isNotEmpty ?? false)
        ? cidadeFallback!.trim()
        : (dadosCep?.cidade.isNotEmpty ?? false ? dadosCep!.cidade : null);
    final refEfetiva = dadosCep?.coordenada ?? referencia;

    var consultaPrincipal = limpo;
    if (dadosCep != null &&
        dadosCep.bairro.isNotEmpty &&
        !limpo.toLowerCase().contains(dadosCep.bairro.toLowerCase())) {
      consultaPrincipal = '$limpo, ${dadosCep.bairro}';
    }

    final resultados = await buscarEnderecos(
      consultaPrincipal,
      limite: 3,
      referencia: refEfetiva,
      cidadeReferencia: cidadeEfetiva,
    );
    LatLng? coord =
        resultados.isNotEmpty ? resultados.first.coordenada : null;
    String tituloCache =
        resultados.isNotEmpty ? resultados.first.titulo : limpo;

    // Quando temos coordenada oficial do CEP (AwesomeAPI), evita cair em outro
    // bairro/trecho distante da mesma rua quando o OSM não tem número de porta.
    if (dadosCep?.coordenada != null) {
      final coordCep = dadosCep!.coordenada!;
      if (coord == null) {
        coord = coordCep;
        tituloCache = dadosCep.rua.isNotEmpty
            ? '${dadosCep.rua}, ${dadosCep.bairro}'
            : limpo;
      } else {
        final distParaCep = distanciaMetros(coord, coordCep);
        final textoRes =
            '${resultados.first.titulo} ${resultados.first.subtitulo}'
                .toLowerCase();
        final bateBairro = dadosCep.bairro.isNotEmpty &&
            textoRes.contains(dadosCep.bairro.toLowerCase());
        if (distParaCep > 500 && !bateBairro) {
          coord = coordCep;
          tituloCache = dadosCep.rua.isNotEmpty
              ? '${dadosCep.rua}, ${dadosCep.bairro}'
              : limpo;
        }
      }
    }

    // Fallback inteligente: remove número, traço de bairro ou usa CEP/cidade
    if (coord == null) {
      final matchCep = RegExp(r'\b(\d{5})-?(\d{3})\b').firstMatch(limpo);
      final semNumero = limpo
          .replaceAll(RegExp(r'\bcep\b[:\s]*', caseSensitive: false), '')
          .replaceAll(RegExp(r',\s*\d+[a-zA-Z]?\b'), '')
          .replaceAll(RegExp(r'\s+-\s+.*$'), '')
          .trim();
      final resSemNum = await buscarEnderecos(
        semNumero.isNotEmpty ? semNumero : limpo,
        limite: 1,
        referencia: refEfetiva,
        cidadeReferencia: cidadeEfetiva,
      );
      if (resSemNum.isNotEmpty) {
        coord = resSemNum.first.coordenada;
        tituloCache = resSemNum.first.titulo;
      } else if (matchCep != null) {
        final cepFormatado = '${matchCep.group(1)}-${matchCep.group(2)}';
        final resCep = await buscarPorCep(cepFormatado);
        if (resCep != null) {
          coord = resCep.coordenada;
          tituloCache = resCep.titulo;
        }
      } else {
        // Último fallback: tenta apenas o primeiro trecho antes da vírgula na cidade atual
        final primeiraParte = limpo.split(',').first.split(' - ').first.trim();
        if (primeiraParte.length >= 3) {
          final resParte = await buscarEnderecos(
            primeiraParte,
            limite: 1,
            referencia: refEfetiva,
            cidadeReferencia: cidadeEfetiva,
          );
          if (resParte.isNotEmpty) {
            coord = resParte.first.coordenada;
            tituloCache = resParte.first.titulo;
          }
        }
      }
    }

    if (coord == null) return null;

    await MapaGeocacheSqliteHelper.salvarCoordenada(
      chave: chave,
      coordenada: coord,
      tituloResumo: tituloCache,
    );
    return coord;
  }

  static Future<EnderecoGeocodificado?> buscarPorCep(String cep) {
    return MapaRotasCepHelper.buscarPorCep(cep);
  }

  /// Extrai provável cidade a partir de um resumo "Rua, Bairro, Cidade".
  static String? extrairCidadeDeResumo(String resumo) {
    final partes = resumo
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    if (partes.isEmpty) return null;
    final ultima = partes.last;
    if (ultima.toLowerCase() == 'cidade' ||
        ultima.toLowerCase() == 'localização atual') {
      return null;
    }
    return ultima;
  }

  /// Busca endereços e pontos de referência via Nominatim (OpenStreetMap),
  /// priorizando a cidade e proximidade geográfica do usuário.
  static Future<List<EnderecoGeocodificado>> buscarEnderecos(
    String consulta, {
    int limite = 8,
    LatLng? referencia,
    String? cidadeReferencia,
  }) {
    return MapaNominatimPhotonHelper.buscarEnderecos(
      consulta,
      limite: limite,
      referencia: referencia,
      cidadeReferencia: cidadeReferencia,
    );
  }

  /// Calcula rota entre origem e destino (com paradas opcionais) usando OSRM
  /// aberto com cache SQLite persistente e fallback offline realista (fator urbano).
  static Future<ResultadoRotaMapa> calcularRota({
    required LatLng origem,
    required LatLng destino,
    required String origemLabel,
    required String destinoLabel,
    List<LatLng> paradas = const [],
    bool incluirPassos = true,
    bool usarCache = true,
    Duration timeout = const Duration(seconds: 10),
  }) async {
    final podeUsarCache = usarCache && paradas.isEmpty;
    // Rotas com passos detalhados (navegação curva-a-curva) vão ao OSRM para manter
    // instruções completas; rotas de frete/distância reaproveitam o cache SQLite.
    if (podeUsarCache && !incluirPassos) {
      final cached = await MapaGeocacheSqliteHelper.obterRota(
        origem: origem,
        destino: destino,
        origemLabel: origemLabel,
        destinoLabel: destinoLabel,
      );
      if (cached != null) return cached;
    }

    final rota = await MapaRotasCepHelper.calcularRota(
      origem: origem,
      destino: destino,
      origemLabel: origemLabel,
      destinoLabel: destinoLabel,
      paradas: paradas,
      incluirPassos: incluirPassos,
      timeout: timeout,
    );

    if (podeUsarCache && rota.ehRotaRealOnline) {
      await MapaGeocacheSqliteHelper.salvarRota(
        origem: origem,
        destino: destino,
        rota: rota,
      );
    }

    if (!rota.ehRotaRealOnline && podeUsarCache) {
      final cachedFallback = await MapaGeocacheSqliteHelper.obterRota(
        origem: origem,
        destino: destino,
        origemLabel: origemLabel,
        destinoLabel: destinoLabel,
      );
      if (cachedFallback != null) return cachedFallback;
    }

    return rota;
  }
}
