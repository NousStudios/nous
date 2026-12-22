import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';
import 'package:nous/src/features/busca/models/resultado_rota_mapa.dart';
import 'package:nous/src/features/busca/services/helpers/mapa_nominatim_photon_helper.dart';

typedef DadosCepAwesomeApi = ({
  LatLng? coordenada,
  String rua,
  String bairro,
  String cidade,
  String uf,
});

/// Helper responsável pela consulta de CEP (AwesomeAPI + fallback Nominatim)
/// e cálculo de rotas abertas via OSRM.
class MapaRotasCepHelper {
  MapaRotasCepHelper._();

  static const Distance _distance = Distance();

  /// Fator realista de tortuosidade urbana aplicado apenas como fallback offline
  /// quando a rota real pelas ruas (OSRM) estiver indisponível.
  static const double fatorTortuosidadeUrbana = 1.32;

  static double _distanciaMetros(LatLng a, LatLng b) {
    return _distance.as(LengthUnit.Meter, a, b);
  }

  /// Calcula a distância estimada por vias urbanas em metros (linha reta × 1.32).
  static double distanciaEstimadaUrbanaMetros(LatLng a, LatLng b) {
    return _distanciaMetros(a, b) * fatorTortuosidadeUrbana;
  }

  /// Consulta dados de endereço e coordenada oficial de um CEP na AwesomeAPI.
  static Future<DadosCepAwesomeApi?> consultarAwesomeApiCep(
    String cepDigitos,
  ) async {
    if (cepDigitos.length != 8) return null;
    HttpClient? client;
    try {
      client = HttpClient()..connectionTimeout = const Duration(seconds: 4);
      final uri = Uri.https('cep.awesomeapi.com.br', '/json/$cepDigitos');
      final req = await client.getUrl(uri);
      req.headers.set('User-Agent', 'NousSuperApp/1.1');
      final resp = await req.close().timeout(const Duration(seconds: 4));
      if (resp.statusCode != HttpStatus.ok) return null;
      final body = await utf8.decodeStream(resp);
      final map = jsonDecode(body);
      if (map is! Map<String, dynamic>) return null;
      final lat = double.tryParse(map['lat']?.toString() ?? '');
      final lon = double.tryParse(map['lng']?.toString() ?? '');
      final rua = (map['address'] as String? ?? '').trim();
      final bairro = (map['district'] as String? ?? '').trim();
      final cidade = (map['city'] as String? ?? '').trim();
      final uf = (map['state'] as String? ?? '').trim();
      return (
        coordenada: (lat != null && lon != null) ? LatLng(lat, lon) : null,
        rua: rua,
        bairro: bairro,
        cidade: cidade,
        uf: uf,
      );
    } catch (_) {
      return null;
    } finally {
      client?.close(force: true);
    }
  }

  /// Busca coordenada e endereço por CEP usando AwesomeAPI e fallback Nominatim.
  static Future<EnderecoGeocodificado?> buscarPorCep(String cep) async {
    final cepDigitos = cep.replaceAll(RegExp(r'\D'), '');
    if (cepDigitos.length == 8) {
      final awesome = await consultarAwesomeApiCep(cepDigitos);
      if (awesome?.coordenada != null) {
        final titulo = [awesome!.rua, awesome.bairro]
            .where((e) => e.isNotEmpty)
            .join(', ');
        final local = [awesome.cidade, awesome.uf]
            .where((e) => e.isNotEmpty)
            .join(' - ');
        return EnderecoGeocodificado(
          titulo: titulo.isNotEmpty ? titulo : cep,
          subtitulo: local.isNotEmpty ? '$local • $cep' : cep,
          coordenada: awesome.coordenada!,
        );
      }
    }

    HttpClient? client;
    try {
      client = HttpClient()..connectionTimeout = const Duration(seconds: 5);
      final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
        'postalcode': cep,
        'countrycodes': 'br',
        'format': 'jsonv2',
        'limit': '1',
        'accept-language': 'pt-BR',
      });
      final req = await client.getUrl(uri);
      req.headers.set('User-Agent', 'NousSuperApp/1.1');
      final resp = await req.close();
      if (resp.statusCode != HttpStatus.ok) return null;
      final body = await utf8.decodeStream(resp);
      final lista = jsonDecode(body) as List<dynamic>;
      if (lista.isEmpty) return null;
      final map = lista.first as Map<String, dynamic>;
      final lat = double.tryParse(map['lat']?.toString() ?? '');
      final lon = double.tryParse(map['lon']?.toString() ?? '');
      if (lat == null || lon == null) return null;
      return EnderecoGeocodificado(
        titulo:
            (map['display_name'] as String? ?? cep).split(',').take(2).join(', '),
        subtitulo: cep,
        coordenada: LatLng(lat, lon),
      );
    } catch (_) {
      return null;
    } finally {
      client?.close(force: true);
    }
  }

  /// Calcula rota entre origem e destino (com paradas opcionais) usando OSRM aberto.
  static Future<ResultadoRotaMapa> calcularRota({
    required LatLng origem,
    required LatLng destino,
    required String origemLabel,
    required String destinoLabel,
    List<LatLng> paradas = const [],
    bool incluirPassos = true,
    Duration timeout = const Duration(seconds: 10),
  }) async {
    final todosWaypoints = <LatLng>[origem, ...paradas, destino];
    HttpClient? client;
    try {
      client = HttpClient()..connectionTimeout = timeout;
      final coords = todosWaypoints
          .map((p) => '${p.longitude},${p.latitude}')
          .join(';');
      final uri = Uri.https(
        'router.project-osrm.org',
        '/route/v1/driving/$coords',
        {
          'overview': 'full',
          'geometries': 'geojson',
          'steps': incluirPassos ? 'true' : 'false',
        },
      );
      final req = await client.getUrl(uri).timeout(timeout);
      req.headers.set('User-Agent', 'NousSuperApp/1.1');
      final resp = await req.close().timeout(timeout);
      if (resp.statusCode == HttpStatus.ok) {
        final body = await utf8.decodeStream(resp).timeout(timeout);
        final json = jsonDecode(body) as Map<String, dynamic>;
        final routes = json['routes'] as List<dynamic>? ?? const [];
        if (routes.isNotEmpty) {
          final rota = routes.first as Map<String, dynamic>;
          final geom = rota['geometry'] as Map<String, dynamic>? ?? const {};
          final rawCoords = geom['coordinates'] as List<dynamic>? ?? const [];
          final pontos = rawCoords
              .map((c) {
                final par = c as List<dynamic>;
                return LatLng(
                  (par[1] as num).toDouble(),
                  (par[0] as num).toDouble(),
                );
              })
              .toList();

          final passos = <PassoRotaMapa>[];
          final legs = rota['legs'] as List<dynamic>? ?? const [];
          for (final legRaw in legs) {
            final rawSteps =
                (legRaw as Map<String, dynamic>)['steps'] as List<dynamic>? ??
                    const [];
            for (final st in rawSteps) {
              final step = st as Map<String, dynamic>;
              final nomeRua = (step['name'] as String? ?? '').trim();
              final dist = (step['distance'] as num?)?.toDouble() ?? 0.0;
              final manobra =
                  step['maneuver'] as Map<String, dynamic>? ?? const {};
              final tipo = (manobra['type'] as String? ?? '').trim();
              final mod = (manobra['modifier'] as String? ?? '').trim();
              final locRaw = manobra['location'] as List<dynamic>?;
              final coordManobra = (locRaw != null && locRaw.length >= 2)
                  ? LatLng(
                      (locRaw[1] as num).toDouble(),
                      (locRaw[0] as num).toDouble(),
                    )
                  : null;
              passos.add(
                PassoRotaMapa(
                  instrucao: _traduzirManobraOsrm(tipo, mod, nomeRua),
                  distanciaMetros: dist,
                  nomeRua: nomeRua,
                  coordenada: coordManobra,
                ),
              );
            }
          }

          if (pontos.length >= 2) {
            return ResultadoRotaMapa(
              pontos: pontos,
              distanciaMetros: (rota['distance'] as num?)?.toDouble() ??
                  _distanciaEstimadaSequencial(todosWaypoints),
              duracaoSegundos: (rota['duration'] as num?)?.toDouble() ?? 60.0,
              origemLabel: origemLabel,
              destinoLabel: destinoLabel,
              passos: passos,
              ehRotaRealOnline: true,
            );
          }
        }
      }
    } catch (e) {
      debugPrint('[MapaGeoService] Erro OSRM: $e');
    } finally {
      client?.close(force: true);
    }

    final dist = _distanciaEstimadaSequencial(todosWaypoints);
    return ResultadoRotaMapa(
      pontos: todosWaypoints,
      distanciaMetros: dist,
      duracaoSegundos: (dist / 8.3).clamp(60.0, 36000.0),
      origemLabel: origemLabel,
      destinoLabel: destinoLabel,
      ehRotaRealOnline: false,
    );
  }

  static double _distanciaEstimadaSequencial(List<LatLng> pontos) {
    var total = 0.0;
    for (var i = 1; i < pontos.length; i++) {
      total += distanciaEstimadaUrbanaMetros(pontos[i - 1], pontos[i]);
    }
    return total;
  }

  static String _traduzirManobraOsrm(
    String tipo,
    String modificador,
    String rua,
  ) {
    final destinoRua = rua.isNotEmpty ? ' em $rua' : '';
    if (tipo == 'arrive') return 'Você chegou ao destino';
    if (tipo == 'depart') return 'Siga${rua.isNotEmpty ? ' pela $rua' : ''}';
    if (tipo == 'roundabout' || tipo == 'rotary') {
      return 'Na rotatória, pegue a saída$destinoRua';
    }
    switch (modificador) {
      case 'left':
        return 'Vire à esquerda$destinoRua';
      case 'slight left':
        return 'Mantenha-se à esquerda$destinoRua';
      case 'sharp left':
        return 'Vire acentuadamente à esquerda$destinoRua';
      case 'right':
        return 'Vire à direita$destinoRua';
      case 'slight right':
        return 'Mantenha-se à direita$destinoRua';
      case 'sharp right':
        return 'Vire acentuadamente à direita$destinoRua';
      case 'uturn':
        return 'Faça o retorno$destinoRua';
      default:
        return 'Siga em frente$destinoRua';
    }
  }
}
