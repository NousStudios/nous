import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/models/referencia_loja.dart';
import 'package:nous/src/features/pdv/providers/helpers/pdv_lojas_cofre_helper.dart';
import 'package:nous/src/features/pdv/services/backup_service.dart';
import 'package:nous/src/features/pdv/services/loja/consolidador_loja_local.dart';
import 'package:nous/src/features/pdv/services/loja/lojas_excluidas_service.dart';
import 'package:nous/src/features/pdv/services/lojas_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    tempDir = await Directory.systemTemp.createTemp('nous_tombstone_fiado_');

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (MethodCall methodCall) async => tempDir.path,
    );
    SharedPreferences.setMockInitialValues({});
    BancoDadosService.resetDbInstanciaParaTestes();
  });

  tearDownAll(() async {
    try {
      await tempDir.delete(recursive: true);
    } catch (_) {}
  });

  group('Tombstone de lojas excluídas', () {
    test(
        'Loja excluída gera tombstone, não ressuscita via salvarLojaIndividual nem via backup em mesclagem',
        () async {
      const cpf = '11122233344';
      final loja = Loja(
        id: 'loja_tombstone_1',
        cpfDonoOriginal: cpf,
        nome: 'Padaria Central',
        cnpj: '',
        telefone: '',
        endereco: '',
        numero: '',
        email: '',
        categorias: '',
        tags: '',
      );

      await LojasService.salvarLojaIndividual(loja);
      expect(await LojasService.carregarLojaPorId(loja.id), isNotNull);

      final backupAntesDaExclusao = await BackupService.gerarJson();

      await PdvLojasCofreHelper.excluirLoja(
        loja: loja,
        id: loja.id,
        cpfAtual: cpf,
      );

      expect(await LojasExcluidasService.estaExcluida(loja.id), isTrue);
      expect(await LojasService.carregarLojaPorId(loja.id), isNull);
      expect(
        (await LojasService.carregar(cpf)).any((l) => l.id == loja.id),
        isFalse,
      );

      // Tentativa de ressurreição direta (ex: vinda de outro nó ou convite antigo)
      await LojasService.salvarLojaIndividual(loja);
      await LojasService.adicionarReferencia(
        cpf,
        ReferenciaLoja(lojaId: loja.id, cpfDonoOriginal: cpf),
      );
      expect(await LojasService.carregarLojaPorId(loja.id), isNull);
      expect(
        (await LojasService.carregarReferencias(cpf))
            .any((r) => r.lojaId == loja.id),
        isFalse,
      );

      // Tentativa de ressurreição via restauração de backup antigo em modo mesclagem
      await BackupService.aplicarJson(backupAntesDaExclusao, substituir: false);
      expect(await LojasService.carregarLojaPorId(loja.id), isNull);
      expect(
        (await LojasService.carregar(cpf)).any((l) => l.id == loja.id),
        isFalse,
      );
    });

    test(
        'excluirLoja remove do SQLite mesmo quando loja == null e CPF possui máscara diferente',
        () async {
      const cpfSemMascara = '55566677788';
      const cpfComMascara = '555.666.777-88';
      final loja = Loja(
        id: 'loja_tombstone_2',
        cpfDonoOriginal: cpfComMascara,
        nome: 'Mercado Bairro',
        cnpj: '',
        telefone: '',
        endereco: '',
        numero: '',
        email: '',
        categorias: '',
        tags: '',
      );

      await LojasService.salvarLojaIndividual(loja);
      expect(
        (await LojasService.carregar(cpfSemMascara)).any((l) => l.id == loja.id),
        isTrue,
      );

      await PdvLojasCofreHelper.excluirLoja(
        loja: null,
        id: loja.id,
        cpfAtual: cpfSemMascara,
        originadaDaRede: true,
      );

      expect(await LojasExcluidasService.estaExcluida(loja.id), isTrue);
      expect(await LojasService.carregarLojaPorId(loja.id), isNull);
      expect(
        (await LojasService.carregar(cpfComMascara)).any((l) => l.id == loja.id),
        isFalse,
      );
    });
  });

  group('Monotonicidade de fiado e abatimentos parciais', () {
    PedidoLoja criarPedidoAPrazo({
      required String id,
      required double valor,
      required double valorPago,
      bool quitado = false,
      List<PagamentoFiado> pagamentosFiado = const [],
      DateTime? atualizadaEm,
    }) {
      return PedidoLoja(
        id: id,
        lojaId: 'loja_fiado_1',
        numero: 42,
        dataHora: DateTime(2026, 12, 1, 10),
        itens: const [],
        valor: valor,
        formaPagamento: 'À Prazo',
        status: StatusPedido.concluido,
        clienteId: 'cli_1',
        clienteNome: 'João',
        produtoNome: 'Produto Teste',
        quitado: quitado,
        valorPago: valorPago,
        pagamentosFiado: pagamentosFiado,
        atualizadaEm: atualizadaEm,
      );
    }

    test(
        'mesclarDoisPedidos soma abatimentos parciais paralelos de nós distintos sem perder valorPago',
        () {
      final pgA = PagamentoFiado(
        id: 'pg_no_a',
        dataHora: DateTime(2026, 12, 1, 11, 0),
        valor: 30.0,
        formaPagamento: 'Dinheiro',
      );
      final pgB = PagamentoFiado(
        id: 'pg_no_b',
        dataHora: DateTime(2026, 12, 1, 11, 5),
        valor: 20.0,
        formaPagamento: 'Pix',
      );

      // Pedido de R$ 100 com entrada de R$ 10: Nó A abateu 30 (total 40), Nó B abateu 20 (total 30)
      final pedidoNoA = criarPedidoAPrazo(
        id: 'ped_1',
        valor: 100.0,
        valorPago: 40.0,
        pagamentosFiado: [pgA],
        atualizadaEm: DateTime(2026, 12, 1, 11, 0),
      );
      final pedidoNoB = criarPedidoAPrazo(
        id: 'ped_1',
        valor: 100.0,
        valorPago: 30.0,
        pagamentosFiado: [pgB],
        atualizadaEm: DateTime(2026, 12, 1, 11, 5),
      );

      final mesclado =
          ConsolidadorLojaLocal.mesclarDoisPedidos(pedidoNoA, pedidoNoB);

      expect(mesclado.pagamentosFiado.length, 2);
      expect(mesclado.valorPago, closeTo(60.0, 0.001));
      expect(mesclado.valorRestante, closeTo(40.0, 0.001));
      expect(mesclado.quitado, isFalse);
    });

    test(
        'mesclarDoisPedidos marca quitado=true quando soma de abatimentos paralelos quita o pedido',
        () {
      final pgA = PagamentoFiado(
        id: 'pg_a',
        dataHora: DateTime(2026, 12, 1, 11, 0),
        valor: 60.0,
        formaPagamento: 'Dinheiro',
      );
      final pgB = PagamentoFiado(
        id: 'pg_b',
        dataHora: DateTime(2026, 12, 1, 11, 5),
        valor: 40.0,
        formaPagamento: 'Pix',
      );

      final pedidoNoA = criarPedidoAPrazo(
        id: 'ped_2',
        valor: 100.0,
        valorPago: 60.0,
        pagamentosFiado: [pgA],
        atualizadaEm: DateTime(2026, 12, 1, 11, 0),
      );
      final pedidoNoB = criarPedidoAPrazo(
        id: 'ped_2',
        valor: 100.0,
        valorPago: 40.0,
        pagamentosFiado: [pgB],
        atualizadaEm: DateTime(2026, 12, 1, 11, 5),
      );

      final mesclado =
          ConsolidadorLojaLocal.mesclarDoisPedidos(pedidoNoA, pedidoNoB);

      expect(mesclado.quitado, isTrue);
      expect(mesclado.valorPago, closeTo(100.0, 0.001));
      expect(mesclado.valorRestante, closeTo(0.0, 0.001));
    });

    test(
        'ConsolidadorLojaLocal.consolidar com mesclarColecoesRemotas=false protege pagamentos já gravados contra corrida',
        () {
      final pgLocal = PagamentoFiado(
        id: 'pg_local_1',
        dataHora: DateTime(2026, 12, 1, 12, 0),
        valor: 45.0,
        formaPagamento: 'Dinheiro',
      );

      final pedidoComAbate = criarPedidoAPrazo(
        id: 'ped_3',
        valor: 100.0,
        valorPago: 45.0,
        pagamentosFiado: [pgLocal],
      );
      final pedidoDesatualizado = criarPedidoAPrazo(
        id: 'ped_3',
        valor: 100.0,
        valorPago: 0.0,
        pagamentosFiado: const [],
      );

      final lojaLocal = Loja(
        id: 'loja_fiado_1',
        cpfDonoOriginal: '12345678900',
        nome: 'Loja Teste',
        cnpj: '',
        telefone: '',
        endereco: '',
        numero: '',
        email: '',
        categorias: '',
        tags: '',
        pedidosLoja: [pedidoComAbate],
      );
      final lojaNovaDesatualizada = lojaLocal.copyWith(
        pedidosLoja: [pedidoDesatualizado],
      );

      final consolidada = ConsolidadorLojaLocal.consolidar(
        lojaNovaDesatualizada,
        lojaLocal,
        mesclarColecoesRemotas: false,
      );

      final pedidoFinal = consolidada.pedidosLoja.first;
      expect(pedidoFinal.valorPago, closeTo(45.0, 0.001));
      expect(pedidoFinal.pagamentosFiado.length, 1);
      expect(pedidoFinal.quitado, isFalse);
    });
  });
}
