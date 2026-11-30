import 'package:latlong2/latlong.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';

/// Helper responsável pelo schema e cache persistente SQLite (`mapa_geocache`).
class MapaGeocacheSqliteHelper {
  MapaGeocacheSqliteHelper._();

  static bool _tabelaGarantida = false;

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
      _tabelaGarantida = true;
    }
    return db;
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
