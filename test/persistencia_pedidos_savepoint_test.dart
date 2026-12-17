import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/models/registro_acao.dart';
import 'package:nous/src/features/pdv/services/loja/lojas_persistencia_helper.dart';
import 'package:nous/src/features/pdv/services/loja/pedidos_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/lojas_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory dirTemp;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    SharedPreferences.setMockInitialValues({});

    dirTemp = await Directory.systemTemp.createTemp('nous_savepoint_test_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => dirTemp.path,
    );
    await BancoDadosService.db;
  });

  tearDownAll(() async {
    BancoDadosService.resetDbInstanciaParaTestes();
    if (dirTemp.existsSync()) {
      try {
        await dirTemp.delete(recursive: true);
      } catch (_) {}
    }
  });

  test(
    'SAVEPOINT impede que falha em tabela auxiliar cause rollback dos pedidos',
    () async {
      final db = await BancoDadosService.db;
      const lojaId = 'loja_savepoint_1';

      // Força uma falha real de SQLite apenas na tabela auxiliar acoes_loja
      await db.execute('DROP TABLE IF EXISTS acoes_loja;');

      final pedido = PedidoLoja(
        id: 'ped_savepoint_1',
        numero: 1,
        clienteId: 'cli_1',
        clienteNome: 'Cliente Marmita',
        produtoNome: 'Marmita G',
        dataHora: DateTime(2026, 12, 17, 11, 30),
        valor: 28.0,
        status: StatusPedido.concluido,
        formaPagamento: 'Pix',
        quitado: true,
        valorPago: 28.0,
        lojaId: lojaId,
      );

      final acao = RegistroAcao(
        id: 'acao_savepoint_1',
        dataHora: DateTime(2026, 12, 17, 11, 30),
        tipo: TipoAcao.novaVenda,
        descricao: 'Venda #1',
        cpfAutor: '11122233344',
        nomeAutor: 'Operador',
        emailAutor: '',
      );

      final loja = Loja(
        id: lojaId,
        cpfDonoOriginal: '11122233344',
        nome: 'Marmitaria Teste',
        cnpj: '',
        telefone: '',
        endereco: '',
        numero: '',
        email: '',
        categorias: '',
        tags: '',
        pedidosLoja: [pedido],
        acoes: [acao],
      );

      final salva = await LojasService.salvarLojaIndividual(loja);
      expect(salva, isNotNull);

      // O pedido DEVE estar persistido no SQLite apesar da falha em acoes_loja
      final pedidoNoBanco = await PedidosRepositorioLoja.buscarPorId(
        lojaId,
        pedido.id,
      );
      expect(pedidoNoBanco, isNotNull);
      expect(pedidoNoBanco!.valor, 28.0);
      expect(pedidoNoBanco.clienteNome, 'Cliente Marmita');

      // O erro parcial deve ter sido registrado para alerta ao operador
      final erros = LojasPersistenciaHelper.consumirErrosParciais(lojaId);
      expect(erros, isNotEmpty);
      expect(erros.first, contains('acoes_loja'));
    },
  );
}
