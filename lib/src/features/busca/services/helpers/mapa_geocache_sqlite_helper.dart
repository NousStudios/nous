import 'dart:convert';

import 'package:latlong2/latlong.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/features/busca/models/resultado_rota_mapa.dart';

/// Helper responsável pelo schema e cache persistente SQLite (`mapa_geocache` e `mapa_rotas_cache`).
class MapaGeocacheSqliteHelper {
  MapaGeocacheSqliteHelper._();

  static bool _tabelaGarantida = false;
  static const int _validadeRotaDias = 30;

  static Future<Database> _db() async {
    final db = await BancoDadosService.db;
    if (!_tabelaGarantida) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS mapa_geocache (
          chave TEXT PRIMARY KEY,
          latitude REAL NOT NULL,
          longitude REAL NOT NULL,
          resumo TEXT NOT NULL DEFAULT '',
          atualizado_em TEXT NOT NULL
        );
      ''');
      await db.execute('''
        CREATE TABLE IF NOT EXISTS mapa_rotas_cache (
          chave TEXT PRIMARY KEY,
          distancia_metros REAL NOT NULL,
          duracao_segundos REAL NOT NULL,
          pontos_json TEXT NOT NULL,
          eh_rota_real INTEGER NOT NULL DEFAULT 1,
          atualizado_em TEXT NOT NULL
        );
      ''');
      _tabelaGarantida = true;
    }
    return db;
  }

  /// Gera uma chave determinística arredondada (~11m) para o par origem/destino.
  static String chaveRota(LatLng origem, LatLng destino) {
    final oLat = origem.latitude.toStringAsFixed(4);
    final oLng = origem.longitude.toStringAsFixed(4);
    final dLat = destino.latitude.toStringAsFixed(4);
    final dLng = destino.longitude.toStringAsFixed(4);
    return 'r_${oLat}_${oLng}__${dLat}_$dLng';
  }

  /// Recupera uma rota real em cache SQLite caso exista e não esteja expirada.
  static Future<ResultadoRotaMapa?> obterRota({
    required LatLng origem,
    required LatLng destino,
    required String origemLabel,
    required String destinoLabel,
  }) async {
    try {
      final db = await _db();
      final chave = chaveRota(origem, destino);
      final rows = await db.query(
        'mapa_rotas_cache',
        where: 'chave = ?',
        whereArgs: [chave],
        limit: 1,
      );
      if (rows.isEmpty) return null;
      final row = rows.first;
      final atualizado = DateTime.tryParse(row['atualizado_em'] as String? ?? '');
      if (atualizado == null ||
          DateTime.now().difference(atualizado).inDays > _validadeRotaDias) {
        return null;
      }
      final dist = (row['distancia_metros'] as num?)?.toDouble();
      final dur = (row['duracao_segundos'] as num?)?.toDouble();
      final rawJson = row['pontos_json'] as String? ?? '';
      if (dist == null || dur == null || rawJson.isEmpty) return null;

      final decoded = jsonDecode(rawJson);
      if (decoded is! List || decoded.length < 2) return null;
      final pontos = <LatLng>[];
      for (final par in decoded) {
        if (par is List && par.length >= 2) {
          pontos.add(
            LatLng((par[0] as num).toDouble(), (par[1] as num).toDouble()),
          );
        }
      }
      if (pontos.length < 2) return null;
      return ResultadoRotaMapa(
        pontos: pontos,
        distanciaMetros: dist,
        duracaoSegundos: dur,
        origemLabel: origemLabel,
        destinoLabel: destinoLabel,
        ehRotaRealOnline: (row['eh_rota_real'] as int? ?? 1) == 1,
      );
    } catch (_) {
      return null;
    }
  }

  /// Salva uma rota real calculada pelo OSRM no cache persistente SQLite.
  static Future<void> salvarRota({
    required LatLng origem,
    required LatLng destino,
    required ResultadoRotaMapa rota,
  }) async {
    if (!rota.ehRotaRealOnline || rota.pontos.length < 2) return;
    try {
      final db = await _db();
      final chave = chaveRota(origem, destino);
      final compactado = rota.pontos
          .map((p) => [
                double.parse(p.latitude.toStringAsFixed(5)),
                double.parse(p.longitude.toStringAsFixed(5)),
              ])
          .toList();
      await db.insert(
        'mapa_rotas_cache',
        {
          'chave': chave,
          'distancia_metros': rota.distanciaMetros,
          'duracao_segundos': rota.duracaoSegundos,
          'pontos_json': jsonEncode(compactado),
          'eh_rota_real': 1,
          'atualizado_em': DateTime.now().toIso8601String(),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } catch (_) {}
  }

  /// Busca o resumo textual em cache para uma chave de reverse geocoding.
  static Future<String?> obterResumo(String chave) async {
    try {
      final db = await _db();
      final rows = await db.query(
        'mapa_geocache',
        where: 'chave = ?',
        whereArgs: [chave],
        limit: 1,
      );
      if (rows.isNotEmpty) {
        final resumo = (rows.first['resumo'] as String? ?? '').trim();
        if (resumo.isNotEmpty) return resumo;
      }
    } catch (_) {}
    return null;
  }

  /// Persiste um resumo textual associado à coordenada no cache SQLite.
  static Future<void> salvarResumo({
    required String chave,
    required LatLng coordenada,
    required String resumo,
  }) async {
    try {
      final db = await _db();
      await db.insert(
        'mapa_geocache',
        {
          'chave': chave,
          'latitude': coordenada.latitude,
          'longitude': coordenada.longitude,
          'resumo': resumo,
          'atualizado_em': DateTime.now().toIso8601String(),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } catch (_) {}
  }

  /// Busca uma coordenada geocodificada previamente no cache SQLite.
  static Future<LatLng?> obterCoordenada(String chave) async {
    try {
      final db = await _db();
      final rows = await db.query(
        'mapa_geocache',
        where: 'chave = ?',
        whereArgs: [chave],
        limit: 1,
      );
      if (rows.isNotEmpty) {
        final lat = (rows.first['latitude'] as num?)?.toDouble();
        final lon = (rows.first['longitude'] as num?)?.toDouble();
        if (lat != null && lon != null) return LatLng(lat, lon);
      }
    } catch (_) {}
    return null;
  }

  /// Persiste uma coordenada geocodificada e seu título resumo no cache SQLite.
  static Future<void> salvarCoordenada({
    required String chave,
    required LatLng coordenada,
    required String tituloResumo,
  }) async {
    try {
      final db = await _db();
      await db.insert(
        'mapa_geocache',
        {
          'chave': chave,
          'latitude': coordenada.latitude,
          'longitude': coordenada.longitude,
          'resumo': tituloResumo,
          'atualizado_em': DateTime.now().toIso8601String(),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } catch (_) {}
  }
}
