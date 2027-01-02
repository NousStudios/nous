import 'package:flutter/foundation.dart';
import 'dart:async';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';

/// Armazena preferências de negócio do usuário/loja diretamente no SQLite
/// para que sobrevivam a trocas de máquina e façam parte do Backup Soberano.
/// Faz migração transparente de chaves legadas do SharedPreferences e emite
/// notificações reativas quando preferências sincronizadas chegam da rede.
class PreferenciasSoberanasService {
  PreferenciasSoberanasService._();

  static Database? _ultimoDb;

  /// Hook registrado pela camada de rede para despachar preferências em tempo real.
  static void Function(String chave, String valor, String atualizadoEm)?
      aoSalvarSincronizavel;

  static final StreamController<Set<String>> _aoAtualizarRemotasController =
      StreamController<Set<String>>.broadcast();

  /// Stream emitida após `mesclarRemotas` atualizar uma ou mais chaves no SQLite.
  static Stream<Set<String>> get aoAtualizarRemotas =>
      _aoAtualizarRemotasController.stream;

  /// Chaves estritamente locais (hardware, fila offline, cursor de sync ou credencial local).
  static bool ehChaveSincronizavel(String chave) {
    if (chave.isEmpty) return false;
    const prefixosLocais = [
      'biometria_',
      'nous_google_oauth_',
      'nous_servidor_externo_nuvem',
      'chat_ultima_sync_',
      'timeline_ultima_sync_',
      'nous_dispensas_pendentes_envio',
      'convites_excluidos_tombstones',
      'convites_pendentes_envio',
      'convites_pendentes_remocao',
      'nous_notificacoes_dispensadas_loja_',
    ];
    for (final prefixo in prefixosLocais) {
      if (chave.startsWith(prefixo)) return false;
    }
    return true;
  }

  static Future<Database> _obterDb() async {
    final db = await BancoDadosService.db;
    if (!identical(_ultimoDb, db)) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS preferencias_usuario (
          chave TEXT PRIMARY KEY,
          valor TEXT NOT NULL,
          atualizado_em TEXT NOT NULL
        );
      ''');
      _ultimoDb = db;
    }
    return db;
  }

  /// Lê uma lista de strings associada a [chave], migrando do SharedPreferences se necessário.
  static Future<List<String>> obterLista(String chave) async {
    try {
      final db = await _obterDb();
      final rows = await db.query(
        'preferencias_usuario',
        columns: ['valor'],
        where: 'chave = ?',
        whereArgs: [chave],
        limit: 1,
      );

      if (rows.isNotEmpty) {
        final raw = rows.first['valor']?.toString() ?? '[]';
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          return decoded.map((e) => e.toString()).toList();
        }
      }

      // Fallback transparente de chaves legadas no SharedPreferences
      final prefs = await SharedPreferences.getInstance();
      final legado = prefs.getStringList(chave);
      if (legado != null && legado.isNotEmpty) {
        await salvarLista(chave, legado);
        return legado;
      }
    } catch (e) {
      debugPrint('[PreferenciasSoberanasService] Erro não fatal: $e');
    }
    return <String>[];
  }

  /// Persiste uma lista de strings no SQLite (e mantém espelho no SharedPreferences para compatibilidade).
  static Future<void> salvarLista(
    String chave,
    List<String> valores, {
    bool notificarRede = true,
  }) async {
    try {
      final unicos = valores.toSet().toList();
      final valorJson = jsonEncode(unicos);
      final agoraIso = DateTime.now().toIso8601String();
      final db = await _obterDb();
      await db.insert(
        'preferencias_usuario',
        {
          'chave': chave,
          'valor': valorJson,
          'atualizado_em': agoraIso,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(chave, unicos);
      if (notificarRede && ehChaveSincronizavel(chave)) {
        aoSalvarSincronizavel?.call(chave, valorJson, agoraIso);
      }
    } catch (e) {
      debugPrint('[PreferenciasSoberanasService] Erro não fatal: $e');
    }
  }

  /// Lê uma string associada a [chave], migrando do SharedPreferences se necessário.
  static Future<String?> obterTexto(String chave) async {
    try {
      final db = await _obterDb();
      final rows = await db.query(
        'preferencias_usuario',
        columns: ['valor'],
        where: 'chave = ?',
        whereArgs: [chave],
        limit: 1,
      );

      if (rows.isNotEmpty) {
        final raw = rows.first['valor']?.toString();
        if (raw != null && raw.isNotEmpty) {
          return raw;
        }
      }

      final prefs = await SharedPreferences.getInstance();
      final legado = prefs.getString(chave);
      if (legado != null && legado.isNotEmpty) {
        await salvarTexto(chave, legado);
        return legado;
      }
    } catch (e) {
      debugPrint('[PreferenciasSoberanasService] Erro não fatal: $e');
    }
    return null;
  }

  /// Persiste uma string no SQLite (e mantém espelho no SharedPreferences para compatibilidade).
  static Future<void> salvarTexto(
    String chave,
    String valor, {
    bool notificarRede = true,
  }) async {
    try {
      final agoraIso = DateTime.now().toIso8601String();
      final db = await _obterDb();
      await db.insert(
        'preferencias_usuario',
        {
          'chave': chave,
          'valor': valor,
          'atualizado_em': agoraIso,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(chave, valor);
      if (notificarRede && ehChaveSincronizavel(chave)) {
        aoSalvarSincronizavel?.call(chave, valor, agoraIso);
      }
    } catch (e) {
      debugPrint('[PreferenciasSoberanasService] Erro não fatal: $e');
    }
  }

  /// Exporta todas as preferências para o Backup JSON.
  static Future<List<Map<String, dynamic>>> exportarTodas() async {
    try {
      final db = await _obterDb();
      return await db.query('preferencias_usuario');
    } catch (_) {
      return const [];
    }
  }

  /// Restaura preferências do Backup JSON mesclando listas sem sobrescrever dados locais mais ricos.
  static Future<void> importarTodas(List<dynamic> itens) async {
    if (itens.isEmpty) return;
    try {
      final db = await _obterDb();
      for (final item in itens) {
        if (item is! Map<String, dynamic>) continue;
        final chave = item['chave']?.toString() ?? '';
        final valor = item['valor']?.toString() ?? '';
        if (chave.isEmpty || valor.isEmpty) continue;

        final existentes = await db.query(
          'preferencias_usuario',
          columns: ['valor'],
          where: 'chave = ?',
          whereArgs: [chave],
          limit: 1,
        );

        if (existentes.isEmpty) {
          await db.insert(
            'preferencias_usuario',
            Map<String, dynamic>.from(item),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        } else {
          // Mescla listas se ambas forem JSON array
          try {
            final localDec = jsonDecode(existentes.first['valor']?.toString() ?? '[]');
            final remDec = jsonDecode(valor);
            if (localDec is List && remDec is List) {
              final mesclada = {
                ...localDec.map((e) => e.toString()),
                ...remDec.map((e) => e.toString()),
              }.toList();
              await salvarLista(chave, mesclada);
            }
          } catch (e) {
      debugPrint('[PreferenciasSoberanasService] Erro não fatal: $e');
    }
        }
      }
    } catch (e) {
      debugPrint('[PreferenciasSoberanasService] Erro não fatal: $e');
    }
  }

  static final RegExp _regexCpfNaChave = RegExp(r'\d{11}');

  /// Verifica estritamente se a [chave] pertence ao [cpf] informado.
  /// Chaves sem CPF (como `mapa_ultima_regiao` ou chaves legadas sem dono)
  /// NÃO são mais exportadas nem aceitas como globais em `preferencias_cpf_sync`.
  /// Para chaves compostas `nota_pessoal_prof_<prof>_...`, somente o CPF do
  /// professor (primeiro bloco após o prefixo) é considerado proprietário.
  static bool ehChaveDoCpfEstrita(String chave, String cpf) {
    if (!ehChaveSincronizavel(chave)) return false;
    final cpfLimpo = cpf.replaceAll(RegExp(r'\D'), '');
    if (cpfLimpo.length != 11) return false;
    if (chave.startsWith('nota_pessoal_prof_')) {
      final resto = chave.substring('nota_pessoal_prof_'.length);
      return resto.startsWith('${cpfLimpo}_');
    }
    final cpfsNaChave =
        _regexCpfNaChave.allMatches(chave).map((m) => m.group(0)!).toList();
    if (cpfsNaChave.isEmpty) return false;
    return cpfsNaChave.contains(cpfLimpo);
  }

  /// Mantido por compatibilidade com callers existentes; agora delega para a
  /// verificação estrita por CPF para impedir vazamento de chaves sem dono.
  static bool ehChaveDoCpfOuGlobal(String chave, String cpf) =>
      ehChaveDoCpfEstrita(chave, cpf);

  /// Exporta preferências pessoais pertencentes exclusivamente ao [cpf].
  static Future<List<Map<String, dynamic>>> exportarDoCpf(String cpf) async {
    final cpfLimpo = cpf.replaceAll(RegExp(r'\D'), '');
    if (cpfLimpo.length != 11) return const [];
    try {
      final todas = await exportarTodas();
      return todas
          .where((item) =>
              ehChaveDoCpfEstrita(item['chave']?.toString() ?? '', cpfLimpo))
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  /// Remove do SQLite e do SharedPreferences todas as chaves que começam com [prefixo].
  static Future<void> removerPorPrefixo(String prefixo) async {
    if (prefixo.isEmpty) return;
    try {
      final db = await _obterDb();
      final rows = await db.query(
        'preferencias_usuario',
        columns: ['chave'],
        where: 'chave LIKE ?',
        whereArgs: ['$prefixo%'],
      );
      await db.delete(
        'preferencias_usuario',
        where: 'chave LIKE ?',
        whereArgs: ['$prefixo%'],
      );
      final prefs = await SharedPreferences.getInstance();
      for (final row in rows) {
        final chave = row['chave']?.toString() ?? '';
        if (chave.isNotEmpty) {
          await prefs.remove(chave);
        }
      }
      for (final chave in prefs.getKeys().toList()) {
        if (chave.startsWith(prefixo)) {
          await prefs.remove(chave);
        }
      }
    } catch (e) {
      debugPrint('[PreferenciasSoberanasService] Erro ao remover prefixo: $e');
    }
  }

  /// Mescla preferências remotas usando LWW por `atualizado_em`,
  /// espelhando para [SharedPreferences] e notificando listeners reativos.
  static Future<Set<String>> mesclarRemotas(List<dynamic> itens) async {
    if (itens.isEmpty) return const {};
    final chavesAtualizadas = <String>{};
    try {
      final db = await _obterDb();
      final prefs = await SharedPreferences.getInstance();
      for (final item in itens) {
        if (item is! Map) continue;
        final chave = item['chave']?.toString() ?? '';
        final valor = item['valor']?.toString() ?? '';
        final atualizadoRemoto = DateTime.tryParse(
          item['atualizado_em']?.toString() ?? '',
        );
        if (chave.isEmpty || !ehChaveSincronizavel(chave)) continue;

        final existentes = await db.query(
          'preferencias_usuario',
          columns: ['valor', 'atualizado_em'],
          where: 'chave = ?',
          whereArgs: [chave],
          limit: 1,
        );
        var deveGravar = false;
        var valorFinal = valor;
        if (existentes.isEmpty) {
          deveGravar = true;
        } else if (chave.startsWith('nous_notificacoes_dispensadas_')) {
          // União monotônica de notificações já dispensadas: nunca apaga dispensas
          // locais quando outro dispositivo envia uma lista menor/mais antiga.
          try {
            final localList =
                (jsonDecode(existentes.first['valor']?.toString() ?? '[]')
                        as List)
                    .map((e) => e.toString())
                    .toSet();
            final remoteList = (jsonDecode(valor) as List)
                .map((e) => e.toString())
                .toSet();
            final uniao = {...localList, ...remoteList}.toList();
            if (uniao.length > localList.length) {
              valorFinal = jsonEncode(uniao);
              deveGravar = true;
            }
          } catch (e) {
      debugPrint('[PreferenciasSoberanasService] Erro não fatal: $e');
    }
        } else {
          final atualizadoLocal = DateTime.tryParse(
            existentes.first['atualizado_em']?.toString() ?? '',
          );
          if (atualizadoRemoto != null &&
              (atualizadoLocal == null ||
                  atualizadoRemoto.isAfter(atualizadoLocal))) {
            deveGravar = true;
          }
        }

        if (deveGravar) {
          final isoEfetivo =
              atualizadoRemoto?.toIso8601String() ??
              item['atualizado_em']?.toString() ??
              DateTime.now().toIso8601String();
          await db.insert(
            'preferencias_usuario',
            {
              'chave': chave,
              'valor': valorFinal,
              'atualizado_em': isoEfetivo,
            },
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
          await _espelharEmSharedPreferences(prefs, chave, valorFinal);
          chavesAtualizadas.add(chave);
        }
      }
      if (chavesAtualizadas.isNotEmpty) {
        _aoAtualizarRemotasController.add(chavesAtualizadas);
      }
    } catch (e) {
      debugPrint('[PreferenciasSoberanasService] Erro não fatal: $e');
    }
    return chavesAtualizadas;
  }

  static Future<void> _espelharEmSharedPreferences(
    SharedPreferences prefs,
    String chave,
    String valor,
  ) async {
    final limpo = valor.trimLeft();
    if (limpo.startsWith('[')) {
      try {
        final decoded = jsonDecode(valor);
        if (decoded is List) {
          await prefs.setStringList(
            chave,
            decoded.map((e) => e.toString()).toList(),
          );
          return;
        }
      } catch (e) {
        debugPrint('[PreferenciasSoberanasService] Erro não fatal: $e');
      }
    }
    await prefs.setString(chave, valor);
  }
}
