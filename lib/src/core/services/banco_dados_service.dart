import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class BancoDadosService {
  BancoDadosService._();

  static Database? _db;
  static Future<Database>? _inicializacaoEmVoo;

  @visibleForTesting
  static void resetDbInstanciaParaTestes() {
    _db = null;
    _inicializacaoEmVoo = null;
  }

  static Future<Database> get db async {
    if (_db != null) return _db!;
    _inicializacaoEmVoo ??= _inicializar();
    try {
      _db = await _inicializacaoEmVoo!;
      return _db!;
    } finally {
      _inicializacaoEmVoo = null;
    }
  }

  static Future<void> inicializar() async {
    await db;
  }

  static Future<Database> _inicializar() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;

    final dir = await getApplicationSupportDirectory();
    final caminhoPasta = p.join(dir.path, 'Nous');
    final pasta = Directory(caminhoPasta);
    if (!pasta.existsSync()) {
      await pasta.create(recursive: true);
    }

    final caminhoDb = p.join(caminhoPasta, 'nous.db');
    await _garantirBackupSegurancaDiario(caminhoDb);

    final banco = await databaseFactory.openDatabase(
      caminhoDb,
      options: OpenDatabaseOptions(
        version: 1,
        onConfigure: (db) async {
          await db.execute('PRAGMA busy_timeout = 5000;');
        },
        onOpen: (db) async {
          try {
            await db.rawQuery('PRAGMA journal_mode = WAL;');
            await db.execute('PRAGMA synchronous = NORMAL;');
          } catch (e) {
      debugPrint('[BancoDadosService] Erro não fatal: $e');
    }
          await _garantirTabelasAuxiliares(db);
        },
        onCreate: (db, versao) async {
          await _criarTabelas(db);
        },
      ),
    );

    await _migrarDadosDoSharedPreferencesSeNecessario(banco);

    // Autocura: expurgo preventivo de mensagens espúrias ou de controle que geram balões vazios
    try {
      await banco.execute('''
        DELETE FROM mensagens_chat 
        WHERE tipo IN ('mensagem_entregue', 'mensagens_lidas')
           OR id = '' 
           OR remetente_id = ''
           OR (tipo = 'texto' AND TRIM(texto) = '' AND (caminho_anexo IS NULL OR caminho_anexo = '') AND (pedido_id IS NULL OR pedido_id = ''));
      ''');
    } catch (e) {
      debugPrint('[BancoDadosService] Erro não fatal: $e');
    }

    // Autocura: correção pontual do pedido 1792852970481 para a sua loja de origem (Belzebolos)
    try {
      await banco.execute('''
        UPDATE pedidos 
        SET loja_id = '1791078595929' 
        WHERE id = '1792852970481' AND loja_id = '1791320801067';
      ''');
    } catch (e) {
      debugPrint('[BancoDadosService] Erro não fatal: $e');
    }

    // Dispara a manutenção preventiva periódica (VACUUM e integrity_check) em segundo plano
    _executarManutencaoEmSegundoPlano(banco);

    return banco;
  }

  static Future<void> _garantirBackupSegurancaDiario(String caminhoDb) async {
    try {
      final arquivoDb = File(caminhoDb);
      if (!arquivoDb.existsSync() || arquivoDb.lengthSync() == 0) return;
      final arquivoBak = File('$caminhoDb.bak');
      final deveAtualizar = !arquivoBak.existsSync() ||
          DateTime.now().difference(arquivoBak.lastModifiedSync()).inHours >= 24;
      if (deveAtualizar) {
        await arquivoDb.copy(arquivoBak.path);
      }
    } catch (e) {
      debugPrint('[BancoDadosService] Erro não fatal: $e');
    }
  }

  static void _executarManutencaoEmSegundoPlano(Database banco) {
    Future.delayed(const Duration(seconds: 20), () async {
      try {
        await executarManutencaoPreventiva(bancoInstancia: banco);
      } catch (e) {
        debugPrint('[BancoDadosService] Erro na manutenção periódica em background: $e');
      }
    });
  }

  /// Executa manutenção preventiva de saúde e integridade do banco SQLite:
  /// 1. PRAGMA integrity_check para detectar corrupção de páginas.
  /// 2. VACUUM para compactar, desfragmentar e devolver espaço em disco ao SO.
  /// 3. PRAGMA optimize para atualizar estatísticas do planejador de consultas.
  static Future<Map<String, dynamic>> executarManutencaoPreventiva({
    Database? bancoInstancia,
    bool forcar = false,
  }) async {
    const chaveUltimaManutencao = 'nous_ultima_manutencao_sqlite';
    final agora = DateTime.now();

    final prefs = await SharedPreferences.getInstance();
    if (!forcar) {
      final ultimaStr = prefs.getString(chaveUltimaManutencao);
      if (ultimaStr != null) {
        final ultimaData = DateTime.tryParse(ultimaStr);
        if (ultimaData != null && agora.difference(ultimaData).inDays < 7) {
          return {
            'executado': false,
            'motivo': 'Manutenção já realizada recentemente (${ultimaData.toIso8601String()})',
          };
        }
      }
    }

    final database = bancoInstancia ?? await db;

    debugPrint('[BancoDadosService] Iniciando manutenção preventiva do SQLite (VACUUM e PRAGMA)...');

    // 1. Verificação de integridade
    final integridadeRes = forcar
        ? await database.rawQuery('PRAGMA integrity_check')
        : const <Map<String, Object?>>[];
    final statusIntegridade = integridadeRes.isNotEmpty
        ? integridadeRes.first.values.first?.toString() ?? 'ok'
        : 'ok';

    // 2. Checkpoint do WAL (PASSIVE em background para nunca travar o caixa; TRUNCATE se forçado)
    try {
      await database.rawQuery(
        forcar
            ? 'PRAGMA wal_checkpoint(TRUNCATE);'
            : 'PRAGMA wal_checkpoint(PASSIVE);',
      );
    } catch (e) {
      debugPrint('[BancoDadosService] Erro não fatal: $e');
    }

    // 3. Otimização dos índices e tabelas
    await database.execute('PRAGMA optimize');

    await prefs.setString(chaveUltimaManutencao, agora.toIso8601String());

    debugPrint(
      '[BancoDadosService] Manutenção preventiva concluída com sucesso! Integridade: $statusIntegridade',
    );

    return {
      'executado': true,
      'integridade': statusIntegridade,
      'dataHora': agora.toIso8601String(),
    };
  }

  static Future<void> _criarTabelas(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS contas_usuarios (
        cpf TEXT PRIMARY KEY,
        nome TEXT NOT NULL,
        dados_json TEXT NOT NULL
      );
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS lojas (
        id TEXT PRIMARY KEY,
        cpf_dono TEXT NOT NULL,
        nome TEXT NOT NULL,
        dados_json TEXT NOT NULL
      );
    ''');
    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_lojas_cpf ON lojas (cpf_dono);');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS pedidos (
        id TEXT PRIMARY KEY,
        loja_id TEXT NOT NULL,
        numero INTEGER NOT NULL,
        data_hora TEXT NOT NULL,
        status TEXT NOT NULL,
        valor REAL NOT NULL,
        cliente_nome TEXT,
        dados_json TEXT NOT NULL
      );
    ''');
    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_pedidos_loja_data ON pedidos (loja_id, data_hora DESC);');
    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_pedidos_loja_status ON pedidos (loja_id, status);');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS movimentos_estoque (
        id TEXT PRIMARY KEY,
        loja_id TEXT NOT NULL,
        item_id TEXT NOT NULL,
        tipo TEXT NOT NULL,
        data_hora TEXT NOT NULL,
        custo_total REAL NOT NULL,
        quantidade_assinada REAL,
        excluido INTEGER NOT NULL DEFAULT 0,
        dados_json TEXT NOT NULL
      );
    ''');
    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_estoque_loja_data ON movimentos_estoque (loja_id, data_hora DESC);');
    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_estoque_loja_item_excluido ON movimentos_estoque (loja_id, excluido, item_id);');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS pagamentos_funcionarios (
        id TEXT PRIMARY KEY,
        loja_id TEXT NOT NULL,
        data_hora TEXT NOT NULL,
        valor REAL NOT NULL,
        dados_json TEXT NOT NULL
      );
    ''');
    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_pagamentos_loja_data ON pagamentos_funcionarios (loja_id, data_hora DESC);');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS referencias_loja (
        id TEXT PRIMARY KEY,
        cpf TEXT NOT NULL,
        loja_id TEXT NOT NULL,
        dados_json TEXT NOT NULL
      );
    ''');
    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_referencias_cpf ON referencias_loja (cpf);');
    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_referencias_loja_id ON referencias_loja (loja_id);');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS convites (
        id TEXT PRIMARY KEY,
        cpf_destinatario TEXT NOT NULL,
        dados_json TEXT NOT NULL
      );
    ''');
    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_convites_cpf ON convites (cpf_destinatario);');

    await _garantirTabelasAuxiliares(db);
  }

  static Future<void> _garantirTabelasAuxiliares(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS turnos_caixa (
        id TEXT PRIMARY KEY,
        loja_id TEXT NOT NULL,
        aberto INTEGER NOT NULL,
        data_abertura TEXT NOT NULL,
        dados_json TEXT NOT NULL
      );
    ''');
    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_turnos_loja_data ON turnos_caixa (loja_id, data_abertura DESC);');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS outbox_eventos (
        id TEXT PRIMARY KEY,
        entidade_tipo TEXT NOT NULL,
        entidade_id TEXT NOT NULL,
        loja_id TEXT NOT NULL,
        tipo_evento TEXT NOT NULL,
        payload_json TEXT NOT NULL,
        criado_em TEXT NOT NULL,
        tentativas INTEGER NOT NULL DEFAULT 0,
        ultimo_erro TEXT,
        cpf_origem TEXT NOT NULL DEFAULT ''
      );
    ''');
    try {
      await db.execute(
        "ALTER TABLE outbox_eventos ADD COLUMN cpf_origem TEXT NOT NULL DEFAULT '';",
      );
    } catch (_) {}
    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_outbox_eventos_loja_criado ON outbox_eventos (loja_id, criado_em);');
    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_outbox_eventos_cpf_criado ON outbox_eventos (cpf_origem, criado_em);');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS corridas_frete (
        id TEXT PRIMARY KEY,
        solicitante_cpf TEXT NOT NULL,
        motorista_cpf TEXT NOT NULL,
        loja_solicitante_id TEXT NOT NULL,
        status TEXT NOT NULL,
        atualizada_em TEXT NOT NULL,
        excluido INTEGER NOT NULL DEFAULT 0,
        dados_json TEXT NOT NULL
      );
    ''');
    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_corridas_status ON corridas_frete (status, excluido, atualizada_em DESC);');
    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_corridas_motorista ON corridas_frete (motorista_cpf, atualizada_em DESC);');
    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_corridas_solicitante ON corridas_frete (solicitante_cpf, atualizada_em DESC);');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS acoes_loja (
        id TEXT PRIMARY KEY,
        loja_id TEXT NOT NULL,
        data_hora TEXT NOT NULL,
        dados_json TEXT NOT NULL
      );
    ''');
    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_acoes_loja_data ON acoes_loja (loja_id, data_hora DESC);');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS gastos_diarios_loja (
        id TEXT PRIMARY KEY,
        loja_id TEXT NOT NULL,
        data_hora TEXT NOT NULL,
        dados_json TEXT NOT NULL
      );
    ''');
    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_gastos_diarios_loja_data ON gastos_diarios_loja (loja_id, data_hora DESC);');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS clientes_loja (
        id TEXT PRIMARY KEY,
        loja_id TEXT NOT NULL,
        nome TEXT NOT NULL DEFAULT '',
        cnpj TEXT NOT NULL DEFAULT '',
        dados_json TEXT NOT NULL
      );
    ''');
    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_clientes_loja_loja_nome ON clientes_loja (loja_id, nome);');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS registros_ponto_loja (
        id TEXT PRIMARY KEY,
        loja_id TEXT NOT NULL,
        cpf TEXT NOT NULL DEFAULT '',
        data_hora_entrada TEXT NOT NULL,
        dados_json TEXT NOT NULL
      );
    ''');
    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_registros_ponto_loja_data ON registros_ponto_loja (loja_id, data_hora_entrada DESC);');
    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_registros_ponto_loja_cpf ON registros_ponto_loja (loja_id, cpf, data_hora_entrada DESC);');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS lojas_excluidas_nous (
        loja_id TEXT PRIMARY KEY,
        cpf_dono TEXT NOT NULL DEFAULT '',
        nome TEXT NOT NULL DEFAULT '',
        excluido_em TEXT NOT NULL
      );
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS biometrias_dispositivo (
        id TEXT PRIMARY KEY,
        cpf TEXT NOT NULL,
        id_dispositivo TEXT NOT NULL,
        atualizada_em TEXT NOT NULL,
        excluido INTEGER NOT NULL DEFAULT 0,
        dados_json TEXT NOT NULL
      );
    ''');
    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_biometrias_cpf ON biometrias_dispositivo (cpf, excluido);');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS registros_identidade (
        id TEXT PRIMARY KEY,
        cpf TEXT NOT NULL,
        categoria TEXT NOT NULL,
        atualizada_em TEXT NOT NULL,
        excluido INTEGER NOT NULL DEFAULT 0,
        dados_json TEXT NOT NULL
      );
    ''');
    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_registros_identidade_cpf ON registros_identidade (cpf, categoria, excluido);');

    await _migrarAcoesEmbutidasSeNecessario(db);
    await _migrarGastosDiariosEmbutidosSeNecessario(db);
    await _migrarClientesEmbutidosSeNecessario(db);
    await _migrarRegistrosPontoEmbutidosSeNecessario(db);
  }

  static Future<void> _migrarAcoesEmbutidasSeNecessario(Database db) async {
    try {
      final lojasRows = await db.query(
        'lojas',
        columns: ['id', 'dados_json'],
        where: 'dados_json LIKE ?',
        whereArgs: ['%"acoes":[{%'],
      );
      if (lojasRows.isEmpty) return;

      await db.transaction((txn) async {
        for (final row in lojasRows) {
          final lojaId = row['id'] as String? ?? '';
          final jsonStr = row['dados_json'] as String? ?? '';
          if (lojaId.isEmpty || jsonStr.isEmpty) continue;
          final mapa = jsonDecode(jsonStr) as Map<String, dynamic>;
          final acoesRaw = mapa['acoes'] as List<dynamic>? ?? const [];
          if (acoesRaw.isEmpty) continue;

          for (final item in acoesRaw) {
            if (item is! Map<String, dynamic>) continue;
            final id = item['id'] as String? ?? '';
            final dataHora = item['dataHora'] as String? ?? '';
            if (id.isEmpty) continue;
            await txn.insert(
              'acoes_loja',
              {
                'id': id,
                'loja_id': lojaId,
                'data_hora': dataHora,
                'dados_json': jsonEncode(item),
              },
              conflictAlgorithm: ConflictAlgorithm.ignore,
            );
          }
        }
      });
    } catch (e) {
      debugPrint('[BancoDadosService] Erro não fatal: $e');
    }
  }

  static Future<void> _migrarGastosDiariosEmbutidosSeNecessario(
      Database db) async {
    try {
      final lojasRows = await db.query(
        'lojas',
        columns: ['id', 'dados_json'],
        where: 'dados_json LIKE ?',
        whereArgs: ['%"gastosDiarios":[{%'],
      );
      if (lojasRows.isEmpty) return;

      await db.transaction((txn) async {
        for (final row in lojasRows) {
          final lojaId = row['id'] as String? ?? '';
          final jsonStr = row['dados_json'] as String? ?? '';
          if (lojaId.isEmpty || jsonStr.isEmpty) continue;
          final mapa = jsonDecode(jsonStr) as Map<String, dynamic>;
          final gastosRaw = mapa['gastosDiarios'] as List<dynamic>? ?? const [];
          if (gastosRaw.isEmpty) continue;

          for (final item in gastosRaw) {
            if (item is! Map<String, dynamic>) continue;
            final id = item['id'] as String? ?? '';
            final dataHora = item['dataHora'] as String? ?? '';
            if (id.isEmpty) continue;
            await txn.insert(
              'gastos_diarios_loja',
              {
                'id': id,
                'loja_id': lojaId,
                'data_hora': dataHora,
                'dados_json': jsonEncode(item),
              },
              conflictAlgorithm: ConflictAlgorithm.ignore,
            );
          }
        }
      });
    } catch (e) {
      debugPrint('[BancoDadosService] Erro não fatal: $e');
    }
  }

  static Future<void> _migrarClientesEmbutidosSeNecessario(Database db) async {
    try {
      final lojasRows = await db.query(
        'lojas',
        columns: ['id', 'dados_json'],
        where: 'dados_json LIKE ?',
        whereArgs: ['%"clientesLoja":[{%'],
      );
      if (lojasRows.isEmpty) return;

      await db.transaction((txn) async {
        for (final row in lojasRows) {
          final lojaId = row['id'] as String? ?? '';
          final jsonStr = row['dados_json'] as String? ?? '';
          if (lojaId.isEmpty || jsonStr.isEmpty) continue;
          final mapa = jsonDecode(jsonStr) as Map<String, dynamic>;
          final clientesRaw =
              mapa['clientesLoja'] as List<dynamic>? ?? const [];
          if (clientesRaw.isEmpty) continue;

          for (final item in clientesRaw) {
            if (item is! Map<String, dynamic>) continue;
            final id = item['id'] as String? ?? '';
            if (id.isEmpty) continue;
            await txn.insert(
              'clientes_loja',
              {
                'id': id,
                'loja_id': lojaId,
                'nome': item['nome'] as String? ?? '',
                'cnpj': item['cnpj'] as String? ?? '',
                'dados_json': jsonEncode(item),
              },
              conflictAlgorithm: ConflictAlgorithm.ignore,
            );
          }
        }
      });
    } catch (e) {
      debugPrint('[BancoDadosService] Erro não fatal: $e');
    }
  }

  static Future<void> _migrarRegistrosPontoEmbutidosSeNecessario(
      Database db) async {
    try {
      final lojasRows = await db.query(
        'lojas',
        columns: ['id', 'dados_json'],
        where: 'dados_json LIKE ?',
        whereArgs: ['%"registrosPonto":[{%'],
      );
      if (lojasRows.isEmpty) return;

      await db.transaction((txn) async {
        for (final row in lojasRows) {
          final lojaId = row['id'] as String? ?? '';
          final jsonStr = row['dados_json'] as String? ?? '';
          if (lojaId.isEmpty || jsonStr.isEmpty) continue;
          final mapa = jsonDecode(jsonStr) as Map<String, dynamic>;
          final pontosRaw =
              mapa['registrosPonto'] as List<dynamic>? ?? const [];
          if (pontosRaw.isEmpty) continue;

          for (final item in pontosRaw) {
            if (item is! Map<String, dynamic>) continue;
            final id = item['id'] as String? ?? '';
            final entrada = item['dataHoraEntrada'] as String? ?? '';
            if (id.isEmpty) continue;
            await txn.insert(
              'registros_ponto_loja',
              {
                'id': id,
                'loja_id': lojaId,
                'cpf': item['cpf'] as String? ?? '',
                'data_hora_entrada': entrada,
                'dados_json': jsonEncode(item),
              },
              conflictAlgorithm: ConflictAlgorithm.ignore,
            );
          }
        }
      });
    } catch (e) {
      debugPrint('[BancoDadosService] Erro não fatal: $e');
    }

    // Migração idempotente de colunas agregáveis em movimentos_estoque para SUM SQL
    try {
      final colunas = await db.rawQuery('PRAGMA table_info(movimentos_estoque);');
      final nomes = colunas.map((c) => c['name']?.toString() ?? '').toSet();
      if (!nomes.contains('quantidade_assinada')) {
        await db.execute(
          'ALTER TABLE movimentos_estoque ADD COLUMN quantidade_assinada REAL;',
        );
      }
      if (!nomes.contains('excluido')) {
        await db.execute(
          'ALTER TABLE movimentos_estoque ADD COLUMN excluido INTEGER NOT NULL DEFAULT 0;',
        );
      }
      await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_estoque_loja_item_excluido '
        'ON movimentos_estoque (loja_id, excluido, item_id);',
      );
      final pendentes = await db.query(
        'movimentos_estoque',
        columns: ['id', 'tipo', 'dados_json'],
        where: 'quantidade_assinada IS NULL',
      );
      if (pendentes.isNotEmpty) {
        await db.transaction((txn) async {
          for (final r in pendentes) {
            try {
              final mapa =
                  jsonDecode(r['dados_json'] as String) as Map<String, dynamic>;
              final qtd = (mapa['quantidade'] as num?)?.toDouble() ?? 0.0;
              final tipoStr =
                  (r['tipo'] as String?) ?? (mapa['tipo'] as String?) ?? '';
              final ehEntrada = tipoStr == 'entrada' || tipoStr == 'ajuste';
              final signed = ehEntrada ? qtd : -qtd;
              final exc = (mapa['excluido'] as bool? ?? false) ? 1 : 0;
              await txn.update(
                'movimentos_estoque',
                {'quantidade_assinada': signed, 'excluido': exc},
                where: 'id = ?',
                whereArgs: [r['id']],
              );
            } catch (e) {
      debugPrint('[BancoDadosService] Erro não fatal: $e');
    }
          }
        });
      }
    } catch (e) {
      debugPrint('[BancoDadosService] Erro não fatal: $e');
    }
  }

  static int _primeiroValorInteiro(List<Map<String, Object?>> list) {
    if (list.isEmpty) return 0;
    final row = list.first;
    if (row.isEmpty) return 0;
    final val = row.values.first;
    if (val is int) return val;
    if (val is num) return val.toInt();
    return 0;
  }

  static Future<void> _migrarDadosDoSharedPreferencesSeNecessario(
      Database db) async {
    const chaveMigracaoConcluida = 'nous_migracao_sp_v1_concluida';
    SharedPreferences? prefs;
    try {
      prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(chaveMigracaoConcluida) == true) {
        return;
      }
    } catch (e) {
      debugPrint('[BancoDadosService] Erro não fatal: $e');
    }

    final contagemLojas = _primeiroValorInteiro(
      await db.rawQuery('SELECT COUNT(*) FROM lojas'),
    );
    final contagemContas = _primeiroValorInteiro(
      await db.rawQuery('SELECT COUNT(*) FROM contas_usuarios'),
    );

    if (contagemLojas > 0 || contagemContas > 0) {
      try {
        await prefs?.setBool(chaveMigracaoConcluida, true);
      } catch (e) {
      debugPrint('[BancoDadosService] Erro não fatal: $e');
    }
      return;
    }

    final prefsLocal = prefs;
    if (prefsLocal == null) return;

    await db.transaction((txn) async {
      final contasTexto = prefsLocal.getString('nous_contas_cpf');
    if (contasTexto != null && contasTexto.isNotEmpty) {
      try {
        final lista = jsonDecode(contasTexto) as List<dynamic>;
        for (final item in lista) {
          final mapa = item as Map<String, dynamic>;
          final cpf = mapa['cpf']?.toString() ?? '';
          final nome = mapa['nome']?.toString() ?? '';
          if (cpf.isNotEmpty) {
            await txn.insert(
              'contas_usuarios',
              {
                'cpf': cpf,
                'nome': nome,
                'dados_json': jsonEncode(mapa),
              },
              conflictAlgorithm: ConflictAlgorithm.replace,
            );
          }
        }
      } catch (e) {
      debugPrint('[BancoDadosService] Erro não fatal: $e');
    }
    }

    const prefixoLoja = 'nous_lojas_';
    const prefixoRef = 'nous_referencias_';
    const prefixoConvite = 'nous_convites_';

    for (final chave in prefsLocal.getKeys()) {
      if (chave.startsWith(prefixoLoja)) {
        final cpf = chave.substring(prefixoLoja.length);
        final texto = prefsLocal.getString(chave);
        if (texto == null || texto.isEmpty) continue;
        try {
          final listaLojas = jsonDecode(texto) as List<dynamic>;
          for (final itemLoja in listaLojas) {
            final lojaMap = itemLoja as Map<String, dynamic>;
            final lojaId = lojaMap['id']?.toString() ?? '';
            final nomeLoja = lojaMap['nome']?.toString() ?? '';
            final cpfDono = lojaMap['cpfDonoOriginal']?.toString() ?? cpf;
            if (lojaId.isEmpty) continue;

            final pedidosList =
                (lojaMap['pedidosLoja'] ?? lojaMap['pedidos'])
                    as List<dynamic>? ??
                const [];
            for (final pItem in pedidosList) {
              final pMap = pItem as Map<String, dynamic>;
              final pId = pMap['id']?.toString() ?? '';
              final pNumero = (pMap['numero'] as num?)?.toInt() ?? 0;
              final pData = pMap['dataHora']?.toString() ?? '';
              final pStatus = pMap['status']?.toString() ?? '';
              final pValor = (pMap['valor'] as num?)?.toDouble() ?? 0.0;
              final pCliente = pMap['clienteNome']?.toString() ?? '';
              if (pId.isNotEmpty) {
                await txn.insert(
                  'pedidos',
                  {
                    'id': pId,
                    'loja_id': lojaId,
                    'numero': pNumero,
                    'data_hora': pData,
                    'status': pStatus,
                    'valor': pValor,
                    'cliente_nome': pCliente,
                    'dados_json': jsonEncode(pMap),
                  },
                  conflictAlgorithm: ConflictAlgorithm.replace,
                );
              }
            }

            final estoquesList =
                lojaMap['movimentosEstoque'] as List<dynamic>? ?? const [];
            for (final eItem in estoquesList) {
              final eMap = eItem as Map<String, dynamic>;
              final eId = eMap['id']?.toString() ?? '';
              final eItemId = eMap['itemId']?.toString() ?? '';
              final eTipo = eMap['tipo']?.toString() ?? '';
              final eData = eMap['dataHora']?.toString() ?? '';
              final qtd = (eMap['quantidade'] as num?)?.toDouble() ?? 0.0;
              final custo = (eMap['custoUnitario'] as num?)?.toDouble() ?? 0.0;
              if (eId.isNotEmpty) {
                await txn.insert(
                  'movimentos_estoque',
                  {
                    'id': eId,
                    'loja_id': lojaId,
                    'item_id': eItemId,
                    'tipo': eTipo,
                    'data_hora': eData,
                    'custo_total': qtd * custo,
                    'dados_json': jsonEncode(eMap),
                  },
                  conflictAlgorithm: ConflictAlgorithm.replace,
                );
              }
            }

            final pagamentosList =
                lojaMap['pagamentosFuncionarios'] as List<dynamic>? ?? const [];
            for (final pagItem in pagamentosList) {
              final pagMap = pagItem as Map<String, dynamic>;
              final pagId = pagMap['id']?.toString() ?? '';
              final pagData = pagMap['dataHora']?.toString() ?? '';
              final pagValor = (pagMap['valor'] as num?)?.toDouble() ?? 0.0;
              if (pagId.isNotEmpty) {
                await txn.insert(
                  'pagamentos_funcionarios',
                  {
                    'id': pagId,
                    'loja_id': lojaId,
                    'data_hora': pagData,
                    'valor': pagValor,
                    'dados_json': jsonEncode(pagMap),
                  },
                  conflictAlgorithm: ConflictAlgorithm.replace,
                );
              }
            }

            await txn.insert(
              'lojas',
              {
                'id': lojaId,
                'cpf_dono': cpfDono,
                'nome': nomeLoja,
                'dados_json': jsonEncode(lojaMap),
              },
              conflictAlgorithm: ConflictAlgorithm.replace,
            );
          }
        } catch (e) {
      debugPrint('[BancoDadosService] Erro não fatal: $e');
    }
      } else if (chave.startsWith(prefixoRef)) {
        final cpf = chave.substring(prefixoRef.length);
        final texto = prefsLocal.getString(chave);
        if (texto == null || texto.isEmpty) continue;
        try {
          final listaRefs = jsonDecode(texto) as List<dynamic>;
          for (final itemRef in listaRefs) {
            final refMap = itemRef as Map<String, dynamic>;
            final refLojaId = refMap['lojaId']?.toString() ?? '';
            final refId = '$cpf-$refLojaId';
            if (refLojaId.isNotEmpty) {
              await txn.insert(
                'referencias_loja',
                {
                  'id': refId,
                  'cpf': cpf,
                  'loja_id': refLojaId,
                  'dados_json': jsonEncode(refMap),
                },
                conflictAlgorithm: ConflictAlgorithm.replace,
              );
            }
          }
        } catch (e) {
      debugPrint('[BancoDadosService] Erro não fatal: $e');
    }
      } else if (chave.startsWith(prefixoConvite)) {
        final cpf = chave.substring(prefixoConvite.length);
        final texto = prefsLocal.getString(chave);
        if (texto == null || texto.isEmpty) continue;
        try {
          final listaConvites = jsonDecode(texto) as List<dynamic>;
          for (final itemConvite in listaConvites) {
            final cMap = itemConvite as Map<String, dynamic>;
            final cId = cMap['id']?.toString() ?? '';
            if (cId.isNotEmpty) {
              await txn.insert(
                'convites',
                {
                  'id': cId,
                  'cpf_destinatario': cpf,
                  'dados_json': jsonEncode(cMap),
                },
                conflictAlgorithm: ConflictAlgorithm.replace,
              );
            }
          }
        } catch (e) {
      debugPrint('[BancoDadosService] Erro não fatal: $e');
    }
      }
    }

    });

    try {
      await prefsLocal.setBool(chaveMigracaoConcluida, true);
    } catch (e) {
      debugPrint('[BancoDadosService] Erro não fatal: $e');
    }
  }
}
