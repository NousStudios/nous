import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/core/services/relogio_rede_service.dart';
import 'package:nous/src/features/pdv/models/cliente.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/models/pedido_programado.dart';
import 'package:nous/src/features/pdv/providers/helpers/pdv_pedidos_programados_helper.dart';
import 'package:nous/src/features/pdv/services/loja/pedidos_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/lojas_service.dart';
import 'package:nous/src/features/pdv/services/outbox_pdv_service.dart';
import 'package:nous/src/features/pdv/services/rede_local/helpers/delta_loja_helper.dart';

PedidoLoja _criarPedidoFiado({
  required String id,
  required int numero,
  required String clienteId,
  required String clienteNome,
  required double valor,
  required DateTime dataHora,
  bool quitado = false,
  double valorPago = 0.0,
  List<PagamentoFiado> pagamentosFiado = const [],
  List<PagamentoParcial> pagamentosExtras = const [],
  StatusPedido status = StatusPedido.concluido,
  DateTime? atualizadaEm,
  bool excluido = false,
}) {
  return PedidoLoja(
    id: id,
    numero: numero,
    clienteId: clienteId,
    clienteNome: clienteNome,
    produtoNome: 'Item Teste #$numero',
    dataHora: dataHora,
    valor: valor,
    status: status,
    formaPagamento: pagamentosExtras.isEmpty ? 'À Prazo' : 'Misto',
    pagamentosExtras: pagamentosExtras,
    pagamentosFiado: pagamentosFiado,
    quitado: quitado,
    valorPago: valorPago,
    lojaId: 'loja_resiliencia',
    atualizadaEm: atualizadaEm,
    excluido: excluido,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    tempDir = await Directory.systemTemp.createTemp('nous_fiado_resiliencia_');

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

  group('Invariante dos Abatimentos Registrados (PedidoLoja)', () {
    test(
        'Abatimentos registrados cobrindo o total garantem estaQuitado=true mesmo com quitado=false',
        () {
      final agora = DateTime(2026, 12, 7, 14, 0);
      final pedidoInconsistente = _criarPedidoFiado(
        id: 'ped_inv_1',
        numero: 1,
        clienteId: 'cli_1',
        clienteNome: 'Maria',
        valor: 100.0,
        dataHora: agora,
        quitado: false,
        valorPago: 0.0,
        pagamentosFiado: [
          PagamentoFiado(
            id: 'pg_1',
            dataHora: agora.add(const Duration(hours: 1)),
            valor: 40.0,
            formaPagamento: 'Dinheiro',
          ),
          PagamentoFiado(
            id: 'pg_2',
            dataHora: agora.add(const Duration(hours: 2)),
            valor: 60.0,
            formaPagamento: 'Pix',
          ),
        ],
      );

      expect(pedidoInconsistente.totalAbatimentosFiado, 100.0);
      expect(pedidoInconsistente.valorPagoEfetivo, 100.0);
      expect(pedidoInconsistente.estaQuitado, isTrue);
      expect(pedidoInconsistente.aPrazoEmAberto, isFalse);
      expect(pedidoInconsistente.valorRestante, 0.0);

      // fromJson também autocura o estado persistido
      final curado = PedidoLoja.fromJson(pedidoInconsistente.toJson());
      expect(curado.quitado, isTrue);
      expect(curado.valorPago, 100.0);
      expect(curado.aPrazoEmAberto, isFalse);
      expect(curado.valorRestante, 0.0);
    });

    test(
        'Abatimento parcial em pagamentosFiado prevalece se valorPago estiver zerado',
        () {
      final agora = DateTime(2026, 12, 7, 15, 0);
      final pedidoParcial = _criarPedidoFiado(
        id: 'ped_inv_2',
        numero: 2,
        clienteId: 'cli_1',
        clienteNome: 'Maria',
        valor: 100.0,
        dataHora: agora,
        quitado: false,
        valorPago: 0.0,
        pagamentosFiado: [
          PagamentoFiado(
            id: 'pg_parcial',
            dataHora: agora.add(const Duration(minutes: 30)),
            valor: 35.0,
            formaPagamento: 'Pix',
          ),
        ],
      );

      expect(pedidoParcial.estaQuitado, isFalse);
      expect(pedidoParcial.aPrazoEmAberto, isTrue);
      expect(pedidoParcial.valorPagoEfetivo, 35.0);
      expect(pedidoParcial.valorRestante, 65.0);
    });

    test('aplicarPagamentoAPrazo quita FIFO com tolerância de centavos', () {
      final base = DateTime(2026, 12, 7, 10, 0);
      final p1 = _criarPedidoFiado(
        id: 'fifo_1',
        numero: 10,
        clienteId: 'cli_fifo',
        clienteNome: 'João',
        valor: 50.0,
        dataHora: base,
      );
      final p2 = _criarPedidoFiado(
        id: 'fifo_2',
        numero: 11,
        clienteId: 'cli_fifo',
        clienteNome: 'João',
        valor: 80.0,
        dataHora: base.add(const Duration(hours: 1)),
      );

      final aposPrimeiro = aplicarPagamentoAPrazo(
        [p1, p2],
        'cli_fifo',
        70.0,
        formaPagamento: 'Dinheiro',
      );

      expect(aposPrimeiro[0].quitado, isTrue);
      expect(aposPrimeiro[0].aPrazoEmAberto, isFalse);
      expect(aposPrimeiro[0].valorRestante, 0.0);
      expect(aposPrimeiro[0].pagamentosFiado.length, 1);
      expect(aposPrimeiro[0].pagamentosFiado.first.valor, 50.0);

      expect(aposPrimeiro[1].quitado, isFalse);
      expect(aposPrimeiro[1].aPrazoEmAberto, isTrue);
      expect(aposPrimeiro[1].valorPago, 20.0);
      expect(aposPrimeiro[1].valorRestante, 60.0);
      expect(aposPrimeiro[1].pagamentosFiado.first.valor, 20.0);

      final aposQuitacaoTotal = aplicarPagamentoAPrazo(
        aposPrimeiro,
        'cli_fifo',
        60.0,
        formaPagamento: 'Pix',
      );
      expect(aposQuitacaoTotal[1].quitado, isTrue);
      expect(aposQuitacaoTotal[1].aPrazoEmAberto, isFalse);
      expect(aposQuitacaoTotal[1].valorRestante, 0.0);
      expect(aposQuitacaoTotal[1].pagamentosFiado.length, 2);
    });
  });

  group('Consolidação, SQLite e proteção contra sobrescrita', () {
    test(
        'LojasService.salvar e salvarLojaIndividual protegem pedido já quitado contra sobrescrita antiga',
        () async {
      const cpf = '99988877766';
      final agora = DateTime(2026, 12, 7, 11, 0);
      final pedidoQuitado = _criarPedidoFiado(
        id: 'ped_prot_1',
        numero: 101,
        clienteId: 'cli_prot',
        clienteNome: 'Carlos',
        valor: 120.0,
        dataHora: agora,
        quitado: true,
        valorPago: 120.0,
        atualizadaEm: agora.add(const Duration(minutes: 10)),
        pagamentosFiado: [
          PagamentoFiado(
            id: 'pg_prot_1',
            dataHora: agora.add(const Duration(minutes: 10)),
            valor: 120.0,
            formaPagamento: 'Pix',
          ),
        ],
      );

      final lojaComQuitacao = Loja(
        id: 'loja_resiliencia',
        cpfDonoOriginal: cpf,
        nome: 'Mercado Resiliência',
        cnpj: '',
        telefone: '',
        endereco: '',
        numero: '',
        email: '',
        categorias: '',
        tags: '',
        clientesLoja: [
          Cliente(
            id: 'cli_prot',
            nome: 'Carlos',
            cnpj: '',
            telefone: '',
            endereco: '',
            numero: '',
            email: '',
            redesSociais: '',
            descricao: '',
          ),
        ],
        pedidosLoja: [pedidoQuitado],
      );

      final salvaInicial =
          await LojasService.salvarLojaIndividual(lojaComQuitacao);
      expect(salvaInicial, isNotNull);
      expect(salvaInicial!.pedidosLoja.first.quitado, isTrue);

      // Simula aparelho/estado com RAM antiga tentando sobrescrever
      final pedidoAntigo = pedidoQuitado.copyWith(
        quitado: false,
        valorPago: 0.0,
        pagamentosFiado: const [],
        atualizadaEm: agora.add(const Duration(minutes: 20)),
      );
      final lojaAntiga = lojaComQuitacao.copyWith(pedidosLoja: [pedidoAntigo]);

      final retornoIndividual =
          await LojasService.salvarLojaIndividual(lojaAntiga);
      expect(retornoIndividual, isNotNull);
      expect(retornoIndividual!.pedidosLoja.first.quitado, isTrue);
      expect(retornoIndividual.pedidosLoja.first.valorPago, 120.0);
      expect(retornoIndividual.pedidosLoja.first.pagamentosFiado.length, 1);

      // Também testa LojasService.salvar (usado por backup/cofre)
      await LojasService.salvar(cpf, [lojaAntiga]);
      final recarregada =
          await LojasService.carregarLojaPorId('loja_resiliencia');
      expect(recarregada, isNotNull);
      final pRecarregado = recarregada!.pedidosLoja
          .firstWhere((p) => p.id == 'ped_prot_1');
      expect(pRecarregado.quitado, isTrue);
      expect(pRecarregado.valorPago, 120.0);
      expect(pRecarregado.pagamentosFiado.length, 1);
    });
  });

  group('Acúmulo de pedidos durante o expediente (>150 pedidos)', () {
    test(
        'Expediente intenso não ressuscita fiados quitados nem perde fiados em aberto na janela de 80 pedidos',
        () async {
      const cpf = '55544433322';
      final inicio = DateTime(2026, 12, 7, 8, 0);
      final pedidosExpediente = <PedidoLoja>[];

      // 160 pedidos no mesmo dia:
      // - 0..19: fiados já quitados no começo do dia
      // - 20..59: fiados ainda em aberto
      // - 60..159: vendas à vista concluídas (empurram os antigos para fora dos 80 mais recentes)
      for (var i = 0; i < 160; i++) {
        final dt = inicio.add(Duration(minutes: i * 3));
        if (i < 20) {
          pedidosExpediente.add(
            _criarPedidoFiado(
              id: 'exp_quitado_$i',
              numero: 1000 + i,
              clienteId: 'cli_exp',
              clienteNome: 'Cliente Expediente',
              valor: 50.0,
              dataHora: dt,
              quitado: true,
              valorPago: 50.0,
              atualizadaEm: dt.add(const Duration(minutes: 5)),
              pagamentosFiado: [
                PagamentoFiado(
                  id: 'pg_exp_$i',
                  dataHora: dt.add(const Duration(minutes: 5)),
                  valor: 50.0,
                  formaPagamento: 'Dinheiro',
                ),
              ],
            ).copyWith(lojaId: 'loja_expediente'),
          );
        } else if (i < 60) {
          pedidosExpediente.add(
            _criarPedidoFiado(
              id: 'exp_aberto_$i',
              numero: 1000 + i,
              clienteId: 'cli_exp',
              clienteNome: 'Cliente Expediente',
              valor: 25.0,
              dataHora: dt,
            ).copyWith(lojaId: 'loja_expediente'),
          );
        } else {
          pedidosExpediente.add(
            PedidoLoja(
              id: 'exp_vista_$i',
              numero: 1000 + i,
              clienteId: null,
              clienteNome: 'Consumidor',
              produtoNome: 'Item $i',
              dataHora: dt,
              valor: 30.0,
              status: StatusPedido.concluido,
              formaPagamento: 'Pix',
              quitado: true,
              valorPago: 30.0,
              lojaId: 'loja_expediente',
            ),
          );
        }
      }

      final lojaExp = Loja(
        id: 'loja_expediente',
        cpfDonoOriginal: cpf,
        nome: 'Restaurante Cheio',
        cnpj: '',
        telefone: '',
        endereco: '',
        numero: '',
        email: '',
        categorias: '',
        tags: '',
        pedidosLoja: pedidosExpediente,
      );

      await LojasService.salvarLojaIndividual(lojaExp);
      final recarregada =
          await LojasService.carregarLojaPorId('loja_expediente');
      expect(recarregada, isNotNull);

      final emAberto = recarregada!.pedidosLoja
          .where((p) => p.aPrazoEmAberto)
          .toList();
      expect(emAberto.length, 40);
      expect(
        PedidoLoja.calcularDividaCliente(
          recarregada.pedidosLoja,
          clienteId: 'cli_exp',
          clienteNome: 'Cliente Expediente',
        ),
        closeTo(40 * 25.0, 0.001),
      );

      // Histórico completo do cliente no SQLite traz todos os 60 pedidos (20 quitados + 40 abertos)
      final historicoCliente = await PedidosRepositorioLoja.carregarPorCliente(
        lojaId: 'loja_expediente',
        clienteId: 'cli_exp',
        clienteNome: 'Cliente Expediente',
      );
      expect(historicoCliente.length, 60);
      expect(
        historicoCliente.where((p) => p.id.startsWith('exp_quitado_') && !p.aPrazoEmAberto).length,
        20,
      );
    });
  });

  group('Rede (DeltaLojaHelper), Outbox e Pedidos Programados', () {
    test(
        'DeltaLojaHelper mantém pedido quitado com pagamento recente mesmo fora dos 30 últimos',
        () {
      final agoraRede = RelogioRedeService.agora().toUtc();
      final pedidos = <PedidoLoja>[];
      // 40 pedidos à vista recentes
      for (var i = 0; i < 40; i++) {
        pedidos.add(
          PedidoLoja(
            id: 'vista_$i',
            numero: i + 1,
            clienteNome: 'Avulso',
            produtoNome: 'Café',
            dataHora: agoraRede.subtract(Duration(minutes: i)),
            valor: 10.0,
            status: StatusPedido.concluido,
            formaPagamento: 'Dinheiro',
            quitado: true,
            valorPago: 10.0,
            lojaId: 'loja_delta',
          ),
        );
      }
      // Pedido fiado antigo (há 20 dias) quitado agora (sem atualizadaEm, só PagamentoFiado recente)
      final fiadoAntigoQuitadoAgora = _criarPedidoFiado(
        id: 'fiado_antigo_quitado',
        numero: 999,
        clienteId: 'cli_d',
        clienteNome: 'Ana',
        valor: 75.0,
        dataHora: agoraRede.subtract(const Duration(days: 20)),
        quitado: true,
        valorPago: 75.0,
        pagamentosFiado: [
          PagamentoFiado(
            id: 'pg_agora',
            dataHora: agoraRede,
            valor: 75.0,
            formaPagamento: 'Pix',
          ),
        ],
      );
      pedidos.add(fiadoAntigoQuitadoAgora);

      final loja = Loja(
        id: 'loja_delta',
        cpfDonoOriginal: '123',
        nome: 'Loja Delta',
        cnpj: '',
        telefone: '',
        endereco: '',
        numero: '',
        email: '',
        categorias: '',
        tags: '',
        pedidosLoja: pedidos,
      );

      final compactada = DeltaLojaHelper.compactarParaRede(loja);
      expect(
        compactada.pedidosLoja.any((p) => p.id == 'fiado_antigo_quitado'),
        isTrue,
      );
    });

    test(
        'OutboxPdvService continua retentando após mais de 10 falhas transitórias',
        () async {
      await OutboxPdvService.enfileirarEvento(
        id: 'evt_fiado_1',
        entidadeTipo: 'pedido',
        entidadeId: 'ped_outbox_1',
        lojaId: 'loja_outbox',
        tipoEvento: 'pedido_atualizado',
        payload: {'id': 'ped_outbox_1', 'quitado': true},
      );

      for (var i = 0; i < 15; i++) {
        await OutboxPdvService.registrarFalha('evt_fiado_1', 'Sem Wi-Fi #$i');
      }

      final pendentes =
          await OutboxPdvService.listarPendentes(lojaId: 'loja_outbox');
      expect(pendentes.any((e) => e['id'] == 'evt_fiado_1'), isTrue);

      final res = await OutboxPdvService.drenarPendentes(
        lojaId: 'loja_outbox',
        despachante: (_) async => true,
      );
      expect(res.entregues, greaterThanOrEqualTo(1));
      final aposDrenagem =
          await OutboxPdvService.listarPendentes(lojaId: 'loja_outbox');
      expect(aposDrenagem.any((e) => e['id'] == 'evt_fiado_1'), isFalse);
    });

    test(
        'PdvPedidosProgramadosHelper não recria pedido programado do dia após tombstone de exclusão',
        () {
      final agora = RelogioRedeService.agora();
      final diaStr = agora.day.toString().padLeft(2, '0');
      final mesStr = agora.month.toString().padLeft(2, '0');
      final idHoje = 'prog_prog1_${agora.year}_${mesStr}_$diaStr';

      final loja = Loja(
        id: 'loja_prog',
        cpfDonoOriginal: '123',
        nome: 'Loja Prog',
        cnpj: '',
        telefone: '',
        endereco: '',
        numero: '',
        email: '',
        categorias: '',
        tags: '',
        pedidosProgramados: [
          PedidoProgramado(
            id: 'prog1',
            lojaId: 'loja_prog',
            clienteId: 'cli_p',
            clienteNome: 'Pedro',
            itens: const [],
            valorTotal: 30.0,
            horario: '09:00',
            recorrente: true,
            diasSemana: [agora.weekday],
            ativo: true,
            dataCriacao: agora.subtract(const Duration(days: 5)),
          ),
        ],
        pedidosLoja: [
          _criarPedidoFiado(
            id: idHoje,
            numero: 1,
            clienteId: 'cli_p',
            clienteNome: 'Pedro',
            valor: 30.0,
            dataHora: agora,
            quitado: true,
            valorPago: 30.0,
            excluido: true,
          ),
        ],
      );

      final res = PdvPedidosProgramadosHelper.verificarEGerar(loja);
      expect(res.pedidosGerados, isEmpty);
      expect(
        res.loja.pedidosLoja.where((p) => p.id == idHoje).length,
        1,
      );
      expect(
        res.loja.pedidosLoja.firstWhere((p) => p.id == idHoje).excluido,
        isTrue,
      );
    });
  });
}
