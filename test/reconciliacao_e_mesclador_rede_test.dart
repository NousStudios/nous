import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/mesa_loja.dart';
import 'package:nous/src/features/pdv/models/movimento_estoque.dart';
import 'package:nous/src/features/pdv/models/pagamento_funcionario.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/models/pedido_programado.dart';
import 'package:nous/src/features/pdv/models/registro_acao.dart';
import 'package:nous/src/features/pdv/models/turno_caixa.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/services/loja/consolidador_loja_local.dart';
import 'package:nous/src/features/pdv/services/rede_local/mesclador_entidades_rede.dart';
import 'package:nous/src/features/pdv/services/rede_local/reconciliador_loja_rede.dart';

class _PdvProviderFake extends PdvProvider {
  final Map<String, Loja> _mapa = {};
  void registrar(Loja loja) => _mapa[loja.id] = loja;
  @override
  Loja? buscarPorId(String id) => _mapa[id];
}

Loja _criarLoja({
  String id = 'loja_1',
  String cpfDonoOriginal = '111.222.333-44',
  List<MesaLoja> mesas = const [],
  List<RegistroAcao> acoes = const [],
  List<PedidoLoja> pedidosLoja = const [],
  List<MovimentoEstoque> movimentosEstoque = const [],
  List<PagamentoFuncionario> pagamentosFuncionarios = const [],
  List<TurnoCaixa> turnosCaixa = const [],
  List<PedidoProgramado> pedidosProgramados = const [],
}) =>
    Loja(
      id: id,
      cpfDonoOriginal: cpfDonoOriginal,
      nome: 'Loja Teste',
      cnpj: '00.000.000/0001-00',
      telefone: '11999999999',
      endereco: 'Rua A',
      numero: '10',
      email: 'loja@nous.app',
      categorias: 'Alimentação',
      tags: '',
      mesas: mesas,
      acoes: acoes,
      pedidosLoja: pedidosLoja,
      movimentosEstoque: movimentosEstoque,
      pagamentosFuncionarios: pagamentosFuncionarios,
      turnosCaixa: turnosCaixa,
      pedidosProgramados: pedidosProgramados,
    );

PedidoLoja _criarPedido({
  required String id,
  required DateTime dataHora,
  StatusPedido status = StatusPedido.concluido,
  bool quitado = false,
  double valorPago = 0,
  DateTime? atualizadaEm,
  bool excluido = false,
}) =>
    PedidoLoja(
      id: id,
      numero: 1,
      clienteNome: 'Cliente',
      produtoNome: 'Item',
      dataHora: dataHora,
      valor: 50,
      status: status,
      quitado: quitado,
      valorPago: valorPago,
      atualizadaEm: atualizadaEm,
      excluido: excluido,
    );

void main() {
  group('MescladorEntidadesRede.mesclarEntidades', () {
    test('mescla aditivamente ItemComandaMesa em mesas ocupadas respeitando janela de abertura', () {
      final abertura = DateTime(2026, 11, 30, 18, 0, 0);
      const itemBase = ItemVendido(itemId: 'i1', nomeItem: 'Suco', precoItem: 10, quantidade: 1);
      const itemNovo = ItemVendido(itemId: 'i2', nomeItem: 'Prato', precoItem: 30, quantidade: 1);
      const itemAntigo = ItemVendido(itemId: 'i0', nomeItem: 'Antigo', precoItem: 5, quantidade: 1);

      final mesaBase = MesaLoja(
        id: 'm1',
        numero: '01',
        status: StatusMesa.ocupada,
        dataHoraAbertura: abertura,
        itens: [ItemComandaMesa(id: 'cmd_1', item: itemBase, dataHora: abertura.add(const Duration(minutes: 1)))],
      );
      final mesaLocal = MesaLoja(
        id: 'm1',
        numero: '01',
        status: StatusMesa.ocupada,
        clienteNome: 'Maria',
        observacoes: 'Sem cebola',
        dataHoraAbertura: abertura,
        itens: [
          ItemComandaMesa(id: 'cmd_0', item: itemAntigo, dataHora: abertura.subtract(const Duration(minutes: 2))),
          ItemComandaMesa(id: 'cmd_1', item: itemBase, dataHora: abertura.add(const Duration(minutes: 1))),
          ItemComandaMesa(id: 'cmd_2', item: itemNovo, dataHora: abertura.add(const Duration(minutes: 3))),
        ],
      );

      final res = MescladorEntidadesRede.mesclarEntidades(
        lojaBase: _criarLoja(mesas: [mesaBase]),
        lojaLocal: _criarLoja(mesas: [mesaLocal]),
      );

      expect(res.houveCuraNoServidor, isTrue);
      final mesa = res.loja.mesas.single;
      expect(mesa.itens.map((e) => e.id).toList(), equals(['cmd_1', 'cmd_2']));
      expect(mesa.clienteNome, equals('Maria'));
      expect(mesa.observacoes, equals('Sem cebola'));
    });

    test('mescla pedidos, movimentos de estoque, pagamentos, turnos e pedidos programados', () {
      final agora = DateTime.now();
      final t0 = agora.subtract(const Duration(hours: 2));

      final base = _criarLoja(
        pedidosLoja: [_criarPedido(id: 'ped_1', dataHora: t0, status: StatusPedido.aceito)],
        movimentosEstoque: [
          MovimentoEstoque(id: 'mov_1', itemId: 'it_1', tipo: TipoMovimentoEstoque.entrada, quantidade: 5, dataHora: t0, pago: false),
        ],
        pagamentosFuncionarios: [
          PagamentoFuncionario(id: 'pag_1', cpf: '123', nome: 'João', valor: 100, dataHora: t0, pago: false),
        ],
        turnosCaixa: [
          TurnoCaixa(
            id: 'turno_1',
            dataAbertura: t0,
            status: StatusTurnoCaixa.aberto,
            movimentacoes: [
              MovimentoCaixa(id: 'mc_1', dataHora: t0.add(const Duration(minutes: 10)), tipo: TipoMovimentoCaixa.suprimento, valor: 50),
            ],
          ),
        ],
        pedidosProgramados: [
          PedidoProgramado(id: 'pp_1', lojaId: 'loja_1', clienteNome: 'Ana', itens: const [], valorTotal: 40, horario: '12:00', dataCriacao: t0, ultimaDataGerado: t0),
        ],
      );

      final local = _criarLoja(
        pedidosLoja: [
          _criarPedido(id: 'ped_1', dataHora: t0, status: StatusPedido.concluido, quitado: true, valorPago: 50),
          _criarPedido(id: 'ped_2', dataHora: agora, status: StatusPedido.concluido),
        ],
        movimentosEstoque: [
          MovimentoEstoque(id: 'mov_1', itemId: 'it_1', tipo: TipoMovimentoEstoque.entrada, quantidade: 5, dataHora: t0, pago: true),
          MovimentoEstoque(id: 'mov_2', itemId: 'it_2', tipo: TipoMovimentoEstoque.saida, quantidade: 2, dataHora: agora),
        ],
        pagamentosFuncionarios: [
          PagamentoFuncionario(id: 'pag_1', cpf: '123', nome: 'João', valor: 100, dataHora: t0, pago: true),
          PagamentoFuncionario(id: 'pag_2', cpf: '456', nome: 'Bia', valor: 80, dataHora: agora),
        ],
        turnosCaixa: [
          TurnoCaixa(
            id: 'turno_1',
            dataAbertura: t0,
            dataFechamento: agora,
            status: StatusTurnoCaixa.fechado,
            movimentacoes: [
              MovimentoCaixa(id: 'mc_2', dataHora: t0.add(const Duration(minutes: 20)), tipo: TipoMovimentoCaixa.sangria, valor: 20),
            ],
          ),
        ],
        pedidosProgramados: [
          PedidoProgramado(id: 'pp_1', lojaId: 'loja_1', clienteNome: 'Ana', itens: const [], valorTotal: 40, horario: '12:00', dataCriacao: t0, ultimaDataGerado: agora),
          PedidoProgramado(id: 'pp_2', lojaId: 'loja_1', clienteNome: 'Carlos', itens: const [], valorTotal: 25, horario: '19:00', dataCriacao: t0),
        ],
      );

      final res = MescladorEntidadesRede.mesclarEntidades(lojaBase: base, lojaLocal: local);

      expect(res.houveCuraNoServidor, isTrue);
      expect(res.loja.pedidosLoja.length, equals(2));
      expect(res.loja.pedidosLoja.firstWhere((p) => p.id == 'ped_1').status, equals(StatusPedido.concluido));
      expect(res.loja.movimentosEstoque.length, equals(2));
      expect(res.loja.movimentosEstoque.firstWhere((m) => m.id == 'mov_1').pago, isTrue);
      expect(res.loja.pagamentosFuncionarios.length, equals(2));
      expect(res.loja.pagamentosFuncionarios.firstWhere((p) => p.id == 'pag_1').pago, isTrue);
      final turno = res.loja.turnosCaixa.single;
      expect(turno.aberto, isFalse);
      expect(turno.movimentacoes.map((m) => m.id), containsAll(['mc_1', 'mc_2']));
      expect(res.loja.pedidosProgramados.length, equals(2));
      expect(res.loja.pedidosProgramados.firstWhere((p) => p.id == 'pp_1').ultimaDataGerado, equals(agora));
    });

    test('aplica janela de retencao de 2000 acoes mantendo as mais recentes', () {
      final baseTime = DateTime(2026, 11, 1);
      final acoesBase = List.generate(
        1500,
        (i) => RegistroAcao(id: 'b_$i', dataHora: baseTime.add(Duration(minutes: i)), tipo: TipoAcao.novaVenda, descricao: 'Base $i', cpfAutor: '111', nomeAutor: 'A', emailAutor: 'a@a'),
      );
      final acoesLocal = List.generate(
        700,
        (i) => RegistroAcao(id: 'l_$i', dataHora: baseTime.add(Duration(minutes: 1500 + i)), tipo: TipoAcao.novaVenda, descricao: 'Local $i', cpfAutor: '222', nomeAutor: 'B', emailAutor: 'b@b'),
      );

      final res = MescladorEntidadesRede.mesclarEntidades(
        lojaBase: _criarLoja(acoes: acoesBase),
        lojaLocal: _criarLoja(acoes: acoesLocal),
      );

      expect(res.houveCuraNoServidor, isTrue);
      expect(res.loja.acoes.length, equals(2000));
      expect(res.loja.acoes.first.id, equals('l_699'));
      expect(res.loja.acoes.any((a) => a.id == 'b_0'), isFalse);
    });
  });

  group('Tombstones (excluido == true) e LWW por atualizadaEm', () {
    test('ConsolidadorLojaLocal nao ressuscita pedido, movimento, pagamento ou turno excluido', () {
      final tAntigo = DateTime(2026, 11, 30, 10, 0);
      final tExclusao = DateTime(2026, 11, 30, 11, 0);
      final tMaisRecente = DateTime(2026, 11, 30, 12, 0);

      final pedAtivo = _criarPedido(id: 'p1', dataHora: tAntigo, status: StatusPedido.concluido, atualizadaEm: tAntigo);
      final pedExcluido = _criarPedido(id: 'p1', dataHora: tAntigo, status: StatusPedido.concluido, atualizadaEm: tExclusao, excluido: true);
      expect(ConsolidadorLojaLocal.mesclarDoisPedidos(pedAtivo, pedExcluido).excluido, isTrue);
      expect(ConsolidadorLojaLocal.mesclarDoisPedidos(pedExcluido, pedAtivo).excluido, isTrue);

      final movAtivo = MovimentoEstoque(id: 'm1', itemId: 'i1', tipo: TipoMovimentoEstoque.entrada, quantidade: 3, dataHora: tAntigo, atualizadaEm: tAntigo);
      final movExcluido = movAtivo.copyWith(excluido: true, atualizadaEm: tExclusao);
      expect(ConsolidadorLojaLocal.mesclarDoisMovimentosEstoque(movExcluido, movAtivo).excluido, isTrue);

      final pagAtivo = PagamentoFuncionario(id: 'pg1', cpf: '111', nome: 'Ana', valor: 50, dataHora: tAntigo, atualizadaEm: tAntigo);
      final pagExcluido = pagAtivo.copyWith(excluido: true, atualizadaEm: tExclusao);
      expect(ConsolidadorLojaLocal.mesclarDoisPagamentosFuncionario(pagAtivo, pagExcluido).excluido, isTrue);

      final turnoAtivo = TurnoCaixa(id: 'tc1', dataAbertura: tAntigo, atualizadaEm: tAntigo);
      final turnoExcluido = turnoAtivo.copyWith(excluido: true, atualizadaEm: tExclusao);
      expect(ConsolidadorLojaLocal.mesclarDoisTurnosCaixa(turnoExcluido, turnoAtivo).excluido, isTrue);

      final pedAtualizado = pedAtivo.copyWith(valorPago: 50, quitado: true, atualizadaEm: tMaisRecente);
      final mescladoLww = ConsolidadorLojaLocal.mesclarDoisPedidos(pedAtivo, pedAtualizado);
      expect(mescladoLww.quitado, isTrue);
      expect(mescladoLww.valorPago, equals(50));
    });

    test('MescladorEntidadesRede preserva tombstone e nao ressuscita item excluido em outro no', () {
      final tAntigo = DateTime(2026, 11, 30, 9, 0);
      final tExclusao = DateTime(2026, 11, 30, 10, 0);

      final resBaseExcluido = MescladorEntidadesRede.mesclarEntidades(
        lojaBase: _criarLoja(pedidosLoja: [_criarPedido(id: 'ped_tomb', dataHora: tAntigo, excluido: true, atualizadaEm: tExclusao)]),
        lojaLocal: _criarLoja(pedidosLoja: [_criarPedido(id: 'ped_tomb', dataHora: tAntigo, excluido: false, atualizadaEm: tAntigo)]),
      );
      expect(resBaseExcluido.loja.pedidosLoja.single.excluido, isTrue);

      final resLocalExcluido = MescladorEntidadesRede.mesclarEntidades(
        lojaBase: _criarLoja(pedidosLoja: [_criarPedido(id: 'ped_tomb', dataHora: tAntigo, excluido: false, atualizadaEm: tAntigo)]),
        lojaLocal: _criarLoja(pedidosLoja: [_criarPedido(id: 'ped_tomb', dataHora: tAntigo, excluido: true, atualizadaEm: tExclusao)]),
      );
      expect(resLocalExcluido.houveCuraNoServidor, isTrue);
      expect(resLocalExcluido.loja.pedidosLoja.single.excluido, isTrue);
    });
  });

  group('ReconciliadorLojaRede com HTTP loopback', () {
    test('reconciliarLojaMutua envia loja curada para /api/loja/atualizar e retorna estado reconciliado', () async {
      final server = await HttpServer.bind('127.0.0.1', 0);
      addTearDown(() async => await server.close(force: true));

      Map<String, dynamic>? payloadRecebido;
      String? cpfHeader;

      server.listen((HttpRequest req) async {
        if (req.method == 'POST' && req.uri.path == '/api/loja/atualizar') {
          cpfHeader = req.headers.value('x-cpf-remetente');
          payloadRecebido = jsonDecode(await utf8.decoder.bind(req).join()) as Map<String, dynamic>;
          req.response
            ..statusCode = HttpStatus.ok
            ..write('ok');
          await req.response.close();
          return;
        }
        req.response.statusCode = HttpStatus.notFound;
        await req.response.close();
      });

      final agora = DateTime.now();
      final lojaRemota = _criarLoja(
        pedidosLoja: [_criarPedido(id: 'ped_srv', dataHora: agora.subtract(const Duration(minutes: 10)), status: StatusPedido.aceito)],
      );
      final lojaLocal = _criarLoja(
        pedidosLoja: [_criarPedido(id: 'ped_local', dataHora: agora, status: StatusPedido.concluido)],
      );

      final pdvFake = _PdvProviderFake()..registrar(lojaLocal);
      final lojaFinal = await ReconciliadorLojaRede().reconciliarLojaMutua(
        ipServidor: '127.0.0.1',
        portaServidor: server.port,
        lojaRemota: lojaRemota,
        imagensAusentesNoServidor: const [],
        pdvProvider: pdvFake,
      );

      expect(cpfHeader, equals('11122233344'));
      expect(payloadRecebido, isNotNull);
      final lojaNoServidor = Loja.fromJson(payloadRecebido!);
      expect(lojaNoServidor.pedidosLoja.map((p) => p.id), containsAll(['ped_srv', 'ped_local']));
      expect(lojaFinal.pedidosLoja.map((p) => p.id), containsAll(['ped_srv', 'ped_local']));
    });

    test('enviarLojaCuradaParaServidor retorna false sem IP/porta ou em erro HTTP', () async {
      final reconciliador = ReconciliadorLojaRede();
      expect(
        await reconciliador.enviarLojaCuradaParaServidor(ipServidor: null, portaServidor: null, lojaCurada: _criarLoja()),
        isFalse,
      );

      final server = await HttpServer.bind('127.0.0.1', 0);
      addTearDown(() async => await server.close(force: true));
      server.listen((req) async {
        req.response.statusCode = HttpStatus.internalServerError;
        await req.response.close();
      });

      expect(
        await reconciliador.enviarLojaCuradaParaServidor(ipServidor: '127.0.0.1', portaServidor: server.port, lojaCurada: _criarLoja()),
        isFalse,
      );
    });
  });
}
