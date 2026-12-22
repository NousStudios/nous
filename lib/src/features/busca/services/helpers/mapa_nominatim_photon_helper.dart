import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

class EnderecoGeocodificado {
  final String titulo;
  final String subtitulo;
  final LatLng coordenada;

  const EnderecoGeocodificado({
    required this.titulo,
    required this.subtitulo,
    required this.coordenada,
  });
}

/// Helper responsável pelas consultas HTTP de geocodificação reversa e busca
/// de endereços/POIs nas APIs abertas Nominatim e Photon (OpenStreetMap).
class MapaNominatimPhotonHelper {
  MapaNominatimPhotonHelper._();

  static const Distance _distance = Distance();

  static double _distanciaMetros(LatLng a, LatLng b) {
    return _distance.as(LengthUnit.Meter, a, b);
  }

  /// Consulta reverse geocoding no Nominatim para obter resumo "Rua, Bairro, Cidade".
  static Future<String?> consultarResumoReverso(LatLng pos) async {
    HttpClient? client;
    try {
      client = HttpClient()..connectionTimeout = const Duration(seconds: 5);
      final uri = Uri.https('nominatim.openstreetmap.org', '/reverse', {
        'format': 'jsonv2',
        'lat': pos.latitude.toString(),
        'lon': pos.longitude.toString(),
        'accept-language': 'pt-BR',
      });
      final req = await client.getUrl(uri);
      req.headers.set('User-Agent', 'NousSuperApp/1.1');
      final resp = await req.close();
      if (resp.statusCode == HttpStatus.ok) {
        final body = await utf8.decodeStream(resp);
        final json = jsonDecode(body) as Map<String, dynamic>;
        final addr = json['address'] as Map<String, dynamic>? ?? const {};
        final rua = (addr['road'] ??
                addr['pedestrian'] ??
                addr['square'] ??
                addr['suburb'] ??
                '')
            .toString()
            .trim();
        final bairro = (addr['suburb'] ??
                addr['neighbourhood'] ??
                addr['city_district'] ??
                '')
            .toString()
            .trim();
        final cidade = (addr['city'] ??
                addr['town'] ??
                addr['village'] ??
                addr['municipality'] ??
                '')
            .toString()
            .trim();
        final partes = <String>[
          if (rua.isNotEmpty) rua,
          if (bairro.isNotEmpty && bairro != rua) bairro,
          if (cidade.isNotEmpty) cidade,
        ];
        return partes.isNotEmpty
            ? partes.join(', ')
            : (json['display_name']?.toString().split(',').take(3).join(',') ??
                'Localização atual');
      }
    } catch (e) {
      debugPrint('[MapaGeoService] Erro reverse geocoding: $e');
    } finally {
      client?.close(force: true);
    }
    return null;
  }

  /// Remove acentos comuns em português para comparação tolerante de busca.
  static String _normalizarBusca(String texto) {
    return texto
        .toLowerCase()
        .replaceAll(RegExp(r'[áàâãä]'), 'a')
        .replaceAll(RegExp(r'[éèêë]'), 'e')
        .replaceAll(RegExp(r'[íìîï]'), 'i')
        .replaceAll(RegExp(r'[óòôõö]'), 'o')
        .replaceAll(RegExp(r'[úùûü]'), 'u')
        .replaceAll(RegExp(r'[ç]'), 'c');
  }

  /// Busca endereços e pontos de referência via Nominatim + Photon (OpenStreetMap)
  /// em paralelo (evitando travamento quando um dos servidores estiver lento),
  /// priorizando a cidade e proximidade geográfica do usuário.
  static Future<List<EnderecoGeocodificado>> buscarEnderecos(
    String consulta, {
    int limite = 8,
    LatLng? referencia,
    String? cidadeReferencia,
  }) async {
    final termo = consulta.trim();
    if (termo.length < 2) return const [];

    final cidade = cidadeReferencia?.trim();
    final temCidadeNoTermo = cidade != null &&
        cidade.isNotEmpty &&
        _normalizarBusca(termo).contains(_normalizarBusca(cidade));
    final consultaLocal = (cidade != null && cidade.isNotEmpty && !temCidadeNoTermo)
        ? '$termo, $cidade'
        : termo;

    // 1. Dispara Nominatim (principal, preciso no Brasil) e Photon (complementar/fuzzy)
    // em paralelo com timeout curto para resposta rápida mesmo se um deles cair.
    final lotes = await Future.wait<List<EnderecoGeocodificado>>([
      _consultarNominatim(
        consultaLocal,
        limite: limite,
        referencia: referencia,
        usarViewbox: true,
      ),
      _consultarPhoton(
        consultaLocal,
        limite: limite,
        referencia: referencia,
      ),
    ]);

    final combinados = <EnderecoGeocodificado>[];
    _adicionarSemDuplicar(combinados, lotes[0]);
    _adicionarSemDuplicar(combinados, lotes[1]);

    // 2. Fallback geral sem a cidade caso a consulta local traga poucos resultados
    if (combinados.length < 3 &&
        cidade != null &&
        cidade.isNotEmpty &&
        !temCidadeNoTermo) {
      final fallback = await _consultarNominatim(
        termo,
        limite: limite,
        referencia: referencia,
        usarViewbox: true,
      );
      _adicionarSemDuplicar(combinados, fallback);
    }

    // 3. Fallback inteligente por prefixo/digitação incompleta (ex.: "engenheiro schmi"
    // → busca "engenheiro" na região e prioriza quem contém "schmi").
    final tokens = _normalizarBusca(termo)
        .split(RegExp(r'[\s,.-]+'))
        .where((t) => t.length >= 2)
        .toList();
    if (combinados.length < 2 && tokens.length >= 2) {
      final semUltima = tokens.sublist(0, tokens.length - 1).join(' ');
      final primeiraForte =
          tokens.firstWhere((t) => t.length >= 4, orElse: () => tokens.first);
      final consultasParciais = <String>{
        if (semUltima.length >= 3) semUltima,
        if (primeiraForte.length >= 4 && primeiraForte != semUltima)
          primeiraForte,
      };
      for (final qParcial in consultasParciais) {
        final parciais = await _consultarNominatim(
          qParcial,
          limite: 12,
          referencia: referencia,
          usarViewbox: true,
          bounded: referencia != null,
        );
        _adicionarSemDuplicar(combinados, parciais);
        if (combinados.isNotEmpty) break;
      }
    }

    // Pontuação por correspondência de tokens/prefixos (com fallback fuzzy de 4 letras)
    int scoreMatch(EnderecoGeocodificado item) {
      if (tokens.isEmpty) return 0;
      final texto = _normalizarBusca('${item.titulo} ${item.subtitulo}');
      var pontos = 0;
      for (final t in tokens) {
        if (texto.contains(t)) {
          pontos += 3;
        } else if (t.length >= 4 && texto.contains(t.substring(0, 4))) {
          pontos += 1;
        }
      }
      return pontos;
    }

    final filtrados = tokens.isEmpty
        ? combinados
        : combinados.where((item) => scoreMatch(item) > 0).toList();
    final listaFinal = filtrados.isNotEmpty ? filtrados : combinados;

    if (listaFinal.length > 1) {
      final cidadeNorm = _normalizarBusca(cidade ?? '');
      listaFinal.sort((a, b) {
        final sa = scoreMatch(a);
        final sb = scoreMatch(b);
        if (sa != sb) return sb.compareTo(sa);
        final aNaCidade = cidadeNorm.isNotEmpty &&
            _normalizarBusca('${a.titulo} ${a.subtitulo}').contains(cidadeNorm);
        final bNaCidade = cidadeNorm.isNotEmpty &&
            _normalizarBusca('${b.titulo} ${b.subtitulo}').contains(cidadeNorm);
        if (aNaCidade != bNaCidade) return aNaCidade ? -1 : 1;
        if (referencia != null) {
          final da = _distanciaMetros(referencia, a.coordenada);
          final db = _distanciaMetros(referencia, b.coordenada);
          return da.compareTo(db);
        }
        return 0;
      });
    }

    return listaFinal.take(limite).toList();
  }

  static void _adicionarSemDuplicar(
    List<EnderecoGeocodificado> destino,
    List<EnderecoGeocodificado> candidatos,
  ) {
    for (final item in candidatos) {
      final jaExiste = destino.any(
        (e) => _distanciaMetros(e.coordenada, item.coordenada) < 40,
      );
      if (!jaExiste) destino.add(item);
    }
  }

  static Future<List<EnderecoGeocodificado>> _consultarNominatim(
    String q, {
    required int limite,
    required LatLng? referencia,
    required bool usarViewbox,
    bool bounded = false,
  }) async {
    HttpClient? client;
    try {
      client = HttpClient()..connectionTimeout = const Duration(seconds: 4);
      final params = <String, String>{
        'q': q,
        'format': 'jsonv2',
        'limit': '$limite',
        'countrycodes': 'br',
        'accept-language': 'pt-BR',
        'addressdetails': '1',
      };
      if (usarViewbox && referencia != null) {
        const delta = 0.45;
        final left = (referencia.longitude - delta).toStringAsFixed(5);
        final right = (referencia.longitude + delta).toStringAsFixed(5);
        final top = (referencia.latitude + delta).toStringAsFixed(5);
        final bottom = (referencia.latitude - delta).toStringAsFixed(5);
        params['viewbox'] = '$left,$top,$right,$bottom';
        params['bounded'] = bounded ? '1' : '0';
      }
      final uri = Uri.https('nominatim.openstreetmap.org', '/search', params);
      final req =
          await client.getUrl(uri).timeout(const Duration(seconds: 4));
      req.headers.set('User-Agent', 'NousSuperApp/1.1');
      final resp = await req.close().timeout(const Duration(seconds: 4));
      if (resp.statusCode != HttpStatus.ok) return const [];

      final body =
          await utf8.decodeStream(resp).timeout(const Duration(seconds: 4));
      final lista = jsonDecode(body) as List<dynamic>;
      return lista.map((item) {
        final map = item as Map<String, dynamic>;
        final display = (map['display_name'] as String? ?? '').trim();
        final nome = (map['name'] as String? ?? '').trim();
        final partes = display.split(',').map((e) => e.trim()).toList();
        final tituloBase = partes.take(2).join(', ');
        final titulo = nome.isNotEmpty && !tituloBase.startsWith(nome)
            ? '$nome — $tituloBase'
            : (tituloBase.isNotEmpty ? tituloBase : display);
        final subtitulo = partes.skip(2).take(3).join(', ');
        final lat = double.tryParse(map['lat']?.toString() ?? '') ?? 0.0;
        final lon = double.tryParse(map['lon']?.toString() ?? '') ?? 0.0;
        return EnderecoGeocodificado(
          titulo: titulo,
          subtitulo: subtitulo,
          coordenada: LatLng(lat, lon),
        );
      }).toList();
    } catch (e) {
      debugPrint('[MapaGeoService] Erro buscarEnderecos: $e');
      return const [];
    } finally {
      client?.close(force: true);
    }
  }

  /// Consulta a API aberta Photon (base OpenStreetMap) com suporte a busca aproximada (fuzzy) e POIs.
  static Future<List<EnderecoGeocodificado>> _consultarPhoton(
    String q, {
    required int limite,
    LatLng? referencia,
  }) async {
    HttpClient? client;
    try {
      client = HttpClient()..connectionTimeout = const Duration(seconds: 3);
      final params = <String, String>{
        'q': q,
        'limit': '$limite',
        if (referencia != null) 'lat': referencia.latitude.toString(),
        if (referencia != null) 'lon': referencia.longitude.toString(),
      };
      final uri = Uri.https('photon.komoot.io', '/api', params);
      final req =
          await client.getUrl(uri).timeout(const Duration(seconds: 3));
      req.headers.set('User-Agent', 'NousSuperApp/1.1');
      final resp = await req.close().timeout(const Duration(seconds: 3));
      if (resp.statusCode != HttpStatus.ok) return const [];

      final body =
          await utf8.decodeStream(resp).timeout(const Duration(seconds: 3));
      final json = jsonDecode(body) as Map<String, dynamic>;
      final features = json['features'] as List<dynamic>? ?? const [];

      final lista = <EnderecoGeocodificado>[];
      for (final f in features) {
        final feat = f as Map<String, dynamic>;
        final geom = feat['geometry'] as Map<String, dynamic>? ?? const {};
        final coords = geom['coordinates'] as List<dynamic>? ?? const [];
        if (coords.length < 2) continue;
        final lon = (coords[0] as num).toDouble();
        final lat = (coords[1] as num).toDouble();

        final props = feat['properties'] as Map<String, dynamic>? ?? const {};
        final countryCode =
            (props['countrycode'] as String? ?? '').toUpperCase();
        if (countryCode.isNotEmpty && countryCode != 'BR') continue;

        final nome = (props['name'] as String? ?? '').trim();
        final rua = (props['street'] as String? ?? '').trim();
        final numCasa = (props['housenumber'] as String? ?? '').trim();
        final bairro = (props['district'] as String? ??
                props['locality'] as String? ??
                '')
            .trim();
        final cidade = (props['city'] as String? ?? '').trim();
        final estado = (props['state'] as String? ?? '').trim();

        final ruaNum = [rua, numCasa].where((e) => e.isNotEmpty).join(', ');
        final titulo = nome.isNotEmpty
            ? (ruaNum.isNotEmpty && !nome.contains(rua)
                ? '$nome — $ruaNum'
                : nome)
            : (ruaNum.isNotEmpty ? ruaNum : cidade);
        if (titulo.isEmpty) continue;

        final subtitulo = [bairro, cidade, estado]
            .where((e) => e.isNotEmpty)
            .join(', ');

        lista.add(
          EnderecoGeocodificado(
            titulo: titulo,
            subtitulo: subtitulo,
            coordenada: LatLng(lat, lon),
          ),
        );
      }
      return lista;
    } catch (e) {
      debugPrint('[MapaGeoService] Erro Photon: $e');
      return const [];
    } finally {
      client?.close(force: true);
    }
  }
}
