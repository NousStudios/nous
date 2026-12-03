import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('nous_migracao_banco_test_');
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (MethodCall methodCall) async => tempDir.path,
    );
    BancoDadosService.resetDbInstanciaParaTestes();
  });

  tearDown(() async {
    try {
      await (await BancoDadosService.db).close();
    } catch (_) {}
    BancoDadosService.resetDbInstanciaParaTestes();
    try {
      tempDir.deleteSync(recursive: true);
    } catch (_) {}
  });

  group('Migração de Banco Antigo (BancoDadosService)', () {
    test('abre banco legado sem tabelas auxiliares, cria novas tabelas e extrai ações e gastos embutidos', () async {
      SharedPreferences.setMockInitialValues({'nous_migracao_sp_v1_concluida': true});

      // Cria manualmente um nous.db antigo (sem acoes_loja, gastos_diarios_loja, turnos_caixa, lojas_excluidas_nous)
      final pastaNous = Directory('${tempDir.path}/Nous');
      pastaNous.createSync(recursive: true);
      final caminhoDb = '${pastaNous.path}/nous.db';

      final dbLegado = await databaseFactory.openDatabase(
        caminhoDb,
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (db, _) async {
            await db.execute('''
              CREATE TABLE contas_usuarios (
                cpf TEXT PRIMARY KEY,
                dados_json TEXT NOT NULL,
                atualizado_em TEXT
              )
            ''');
            await db.execute('''
              CREATE TABLE lojas (
                id TEXT PRIMARY KEY,
                cpf_dono TEXT NOT NULL,
                dados_json TEXT NOT NULL,
                atualizado_em TEXT
              )
            ''');
            await db.execute('''
              CREATE TABLE pedidos (
                id TEXT PRIMARY KEY,
                loja_id TEXT NOT NULL,
                numero INTEGER NOT NULL,
                data_hora TEXT NOT NULL,
                status TEXT NOT NULL,
                quitado INTEGER NOT NULL,
                valor REAL NOT NULL,
                dados_json TEXT NOT NULL
              )
            ''');
            await db.execute('''
              CREATE TABLE movimentos_estoque (
                id TEXT PRIMARY KEY,
                loja_id TEXT NOT NULL,
                data_hora TEXT NOT NULL,
                dados_json TEXT NOT NULL
              )
            ''');
            await db.execute('''
              CREATE TABLE pagamentos_funcionarios (
                id TEXT PRIMARY KEY,
                loja_id TEXT NOT NULL,
                data_hora TEXT NOT NULL,
                dados_json TEXT NOT NULL
              )
            ''');
            await db.execute('''
              CREATE TABLE referencias_loja (
                id TEXT PRIMARY KEY,
                cpf_usuario TEXT NOT NULL,
                dados_json TEXT NOT NULL
              )
            ''');
            await db.execute('''
              CREATE TABLE convites (
                id TEXT PRIMARY KEY,
                cpf_destinatario TEXT NOT NULL,
                dados_json TEXT NOT NULL
              )
            ''');
          },
        ),
      );

      final lojaLegadaJson = jsonEncode({
        'id': 'loja_legada_1',
        'cpfDonoOriginal': '11122233344',
        'nome': 'Mercearia Antiga',
        'cnpj': '12345678000199',
        'acoes': [
          {
            'id': 'acao_legada_1',
            'tipo': 'vendaRegistrada',
            'autorCpf': '11122233344',
            'autorNome': 'Dono Antigo',
            'descricao': 'Venda #1 migrada',
            'dataHora': '2026-01-10T10:00:00.000',
          },
        ],
        'gastosDiarios': [
          {
            'id': 'gasto_legado_1',
            'descricao': 'Gelo',
            'valor': 18.5,
            'dataHora': '2026-01-10T11:00:00.000',
            'autorCpf': '11122233344',
            'autorNome': 'Dono Antigo',
          },
        ],
      });

      await dbLegado.insert('lojas', {
        'id': 'loja_legada_1',
        'cpf_dono': '11122233344',
        'dados_json': lojaLegadaJson,
        'atualizado_em': '2026-01-10T11:00:00.000',
      });
      await dbLegado.close();

      // Abre pelo BancoDadosService atual -> deve criar tabelas novas e migrar ações + gastos
      final dbAtual = await BancoDadosService.db;

      final tabelas = await dbAtual.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='table'",
      );
      final nomesTabelas = tabelas.map((r) => r['name'] as String).toSet();
      expect(nomesTabelas, containsAll([
        'turnos_caixa',
        'outbox_eventos',
        'corridas_frete',
        'acoes_loja',
        'gastos_diarios_loja',
        'lojas_excluidas_nous',
      ]));

      final acoesMigradas = await dbAtual.query(
        'acoes_loja',
        where: 'loja_id = ?',
        whereArgs: ['loja_legada_1'],
      );
      expect(acoesMigradas, hasLength(1));
      expect(acoesMigradas.first['id'], 'acao_legada_1');

      final gastosMigrados = await dbAtual.query(
        'gastos_diarios_loja',
        where: 'loja_id = ?',
        whereArgs: ['loja_legada_1'],
      );
      expect(gastosMigrados, hasLength(1));
      expect(gastosMigrados.first['id'], 'gasto_legado_1');
    });

    test('migra contas e lojas legadas do SharedPreferences na primeira abertura do SQLite', () async {
      const cpfLegado = '52998224725';
      SharedPreferences.setMockInitialValues({
        'nous_contas_cpf': jsonEncode([
          {
            'cpf': cpfLegado,
            'nome': 'Usuário Legado',
            'dataNascimento': '1990-01-01',
          },
        ]),
        'nous_lojas_$cpfLegado': jsonEncode([
          {
            'id': 'loja_sp_1',
            'cpfDonoOriginal': cpfLegado,
            'nome': 'Loja do SharedPreferences',
            'cnpj': '11222333000144',
          },
        ]),
      });

      final dbAtual = await BancoDadosService.db;

      final contas = await dbAtual.query(
        'contas_usuarios',
        where: 'cpf = ?',
        whereArgs: [cpfLegado],
      );
      expect(contas, hasLength(1));

      final lojas = await dbAtual.query(
        'lojas',
        where: 'id = ?',
        whereArgs: ['loja_sp_1'],
      );
      expect(lojas, hasLength(1));

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('nous_migracao_sp_v1_concluida'), isTrue);
    });
  });
}
