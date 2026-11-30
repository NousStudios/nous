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

  /// Busca endereços e pontos de referência via Photon + Nominatim (OpenStreetMap),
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
        termo.toLowerCase().contains(cidade.toLowerCase());

    final combinados = <EnderecoGeocodificado>[];

    // 1. Busca fuzzy + POIs via Photon (OpenStreetMap/Komoot) tolerante a erros de digitação
    final photonLocais = await _consultarPhoton(
      cidade != null && cidade.isNotEmpty && !temCidadeNoTermo
          ? '$termo, $cidade'
          : termo,
      limite: limite,
      referencia: referencia,
    );
    combinados.addAll(photonLocais);

    if (combinados.length < 3 &&
        cidade != null &&
        cidade.isNotEmpty &&
        !temCidadeNoTermo) {
      final photonGeral = await _consultarPhoton(
        termo,
        limite: limite,
        referencia: referencia,
      );
      _adicionarSemDuplicar(combinados, photonGeral);
    }

    // 2. Complementa com Nominatim para precisão por número de porta e CEP
    if (cidade != null && cidade.isNotEmpty && !temCidadeNoTermo) {
      final locais = await _consultarNominatim(
        '$termo, $cidade',
        limite: limite,
        referencia: referencia,
        usarViewbox: true,
      );
      _adicionarSemDuplicar(combinados, locais);
    }

    if (combinados.length < 4) {
      final gerais = await _consultarNominatim(
        termo,
        limite: limite,
        referencia: referencia,
        usarViewbox: true,
      );
      _adicionarSemDuplicar(combinados, gerais);
    }

    if (referencia != null && combinados.length > 1) {
      final cidadeLow = cidade?.toLowerCase() ?? '';
      combinados.sort((a, b) {
        final aNaCidade = cidadeLow.isNotEmpty &&
            ('${a.titulo} ${a.subtitulo}').toLowerCase().contains(cidadeLow);
        final bNaCidade = cidadeLow.isNotEmpty &&
            ('${b.titulo} ${b.subtitulo}').toLowerCase().contains(cidadeLow);
        if (aNaCidade != bNaCidade) return aNaCidade ? -1 : 1;
        final da = _distanciaMetros(referencia, a.coordenada);
        final db = _distanciaMetros(referencia, b.coordenada);
        return da.compareTo(db);
      });
    }

    // Evita que buscas fuzzy externas devolvam endereços sem nenhuma relação
    // com o termo digitado/falado (ex.: buscar "Laricas" e vir ruas aleatórias).
    final tokens = termo
        .toLowerCase()
        .split(RegExp(r'[\s,.-]+'))
        .where((t) => t.length >= 3)
        .toList();
    final filtrados = tokens.isEmpty
        ? combinados
        : combinados.where((item) {
            final texto = '${item.titulo} ${item.subtitulo}'.toLowerCase();
            return tokens.any((t) => texto.contains(t));
          }).toList();

    return filtrados.take(limite).toList();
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
  }) async {
    HttpClient? client;
    try {
      client = HttpClient()..connectionTimeout = const Duration(seconds: 6);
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
        params['bounded'] = '0';
      }
      final uri = Uri.https('nominatim.openstreetmap.org', '/search', params);
      final req = await client.getUrl(uri);
      req.headers.set('User-Agent', 'NousSuperApp/1.1');
      final resp = await req.close();
      if (resp.statusCode != HttpStatus.ok) return const [];

      final body = await utf8.decodeStream(resp);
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
      client = HttpClient()..connectionTimeout = const Duration(seconds: 5);
      final params = <String, String>{
        'q': q,
        'limit': '$limite',
        if (referencia != null) 'lat': referencia.latitude.toString(),
        if (referencia != null) 'lon': referencia.longitude.toString(),
      };
      final uri = Uri.https('photon.komoot.io', '/api', params);
      final req = await client.getUrl(uri);
      req.headers.set('User-Agent', 'NousSuperApp/1.1');
      final resp = await req.close();
      if (resp.statusCode != HttpStatus.ok) return const [];

      final body = await utf8.decodeStream(resp);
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
