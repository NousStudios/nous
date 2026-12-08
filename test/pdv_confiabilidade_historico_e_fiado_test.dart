import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:nous/src/features/auth/models/usuario_nous.dart';
import 'package:nous/src/features/pdv/models/cliente.dart';
import 'package:nous/src/features/pdv/models/gasto_diario.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/movimento_estoque.dart';
import 'package:nous/src/features/pdv/models/pagamento_funcionario.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/models/registro_ponto_membro.dart';
import 'package:nous/src/features/pdv/models/turno_caixa.dart';
import 'package:nous/src/features/pdv/services/loja/clientes_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/loja/consolidador/consolidador_pedidos_e_turnos.dart';
import 'package:nous/src/features/pdv/services/loja/consolidador_loja_local.dart';
import 'package:nous/src/features/pdv/services/loja/gastos_diarios_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/loja/movimentos_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/loja/pagamentos_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/loja/pedidos_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/loja/registros_ponto_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/rede_local/helpers/sincronizador_usuarios_mesclagem_helper.dart';
import 'package:nous/src/features/pdv/views/widgets/financeiro/financeiro_acoes_helper.dart';
import 'package:nous/src/features/pdv/views/widgets/financeiro/financeiro_operacoes_helper.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<Database> _criarBancoEmMemoria() async {
  sqfliteFfiInit();
  final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
  await db.execute('''
    CREATE TABLE pedidos (
      id TEXT PRIMARY KEY,
      loja_id TEXT NOT NULL,
      numero INTEGER,
      cliente_nome TEXT,
      status TEXT,
      data_hora TEXT,
      valor REAL,
      quitado INTEGER,
      dados_json TEXT NOT NULL
    )
  ''');
  await db.execute('''
    CREATE TABLE movimentos_estoque (
      id TEXT PRIMARY KEY,
      loja_id TEXT NOT NULL,
      item_id TEXT,
      tipo TEXT,
      data_hora TEXT,
      custo_total REAL,
      dados_json TEXT NOT NULL
    )
  ''');
  await db.execute('''
    CREATE TABLE pagamentos_funcionarios (
      id TEXT PRIMARY KEY,
      loja_id TEXT NOT NULL,
      data_hora TEXT,
      valor REAL,
      dados_json TEXT NOT NULL
    )
  ''');
  await db.execute('''
    CREATE TABLE gastos_diarios_loja (
      id TEXT PRIMARY KEY,
      loja_id TEXT NOT NULL,
      data_hora TEXT,
      dados_json TEXT NOT NULL
    )
  ''');
  await db.execute('''
    CREATE TABLE clientes_loja (
      id TEXT PRIMARY KEY,
      loja_id TEXT NOT NULL,
      nome TEXT NOT NULL DEFAULT '',
      cnpj TEXT NOT NULL DEFAULT '',
      dados_json TEXT NOT NULL
    )
  ''');
  await db.execute('''
    CREATE TABLE registros_ponto_loja (
      id TEXT PRIMARY KEY,
      loja_id TEXT NOT NULL,
      cpf TEXT NOT NULL DEFAULT '',
      data_hora_entrada TEXT NOT NULL,
      dados_json TEXT NOT NULL
    )
  ''');
  return db;
}

void main() {
  group('Confiabilidade Financeira, Fiado e Consolidação', () {
    test(
      'mesclarPagamentoMonotonico não quita silenciosamente acréscimo de valor em pedido já quitado',
      () {
        final baseQuitado = PedidoLoja(
          id: 'ped-edit-1',
          numero: 101,
          clienteNome: 'Ana',
          produtoNome: 'Marmita',
          dataHora: DateTime(2026, 12, 1, 12, 0),
          valor: 100.0,
          status: StatusPedido.concluido,
          formaPagamento: 'À Prazo',
          quitado: true,
          valorPago: 100.0,
          pagamentosFiado: [
            PagamentoFiado(
              id: 'pg-100',
              dataHora: DateTime(2026, 12, 1, 15, 0),
              valor: 100.0,
              formaPagamento: 'Pix',
            ),
          ],
          atualizadaEm: DateTime.utc(2026, 12, 1, 15, 0),
        );

        final editadoParaMais = baseQuitado.copyWith(
          valor: 120.0,
          quitado: false,
          valorPago: 100.0,
          atualizadaEm: DateTime.utc(2026, 12, 1, 16, 0),
        );

        final res = ConsolidadorPedidosETurnos.mesclarPagamentoMonotonico(
          baseQuitado,
          editadoParaMais,
          valorReferencia: 120.0,
        );

        expect(res.quitado, isFalse);
        expect(res.valorPago, closeTo(100.0, 0.001));
      },
    );

    test(
      'reconciliarTurnoComPedidos atualiza atualizadaEm e recalcula Eletrônico e À Prazo',
      () {
        final abertura = DateTime(2026, 12, 2, 8, 0);
        final fechamento = DateTime(2026, 12, 2, 18, 0);
        final turnoFechado = TurnoCaixa(
          id: 'turno-1',
          dataAbertura: abertura,
          dataFechamento: fechamento,
          status: StatusTurnoCaixa.fechado,
          saldoInicial: 100.0,
          vendasDinheiroFechamento: 50.0,
          vendasEletronicoFechamento: 0.0,
          vendasAPrazoFechamento: 0.0,
          saldoEsperadoFechamento: 150.0,
          atualizadaEm: DateTime.utc(2026, 12, 2, 18, 0),
        );

        final pedidoDinheiro = PedidoLoja(
          id: 'p-din',
          numero: 1,
          clienteNome: 'Cliente A',
          produtoNome: 'Suco',
          dataHora: DateTime(2026, 12, 2, 10, 0),
          valor: 50.0,
          status: StatusPedido.concluido,
          formaPagamento: 'Dinheiro',
          quitado: true,
        );
        final pedidoPixAtrasado = PedidoLoja(
          id: 'p-pix',
          numero: 2,
          clienteNome: 'Cliente B',
          produtoNome: 'Prato',
          dataHora: DateTime(2026, 12, 2, 14, 0),
          valor: 75.0,
          status: StatusPedido.concluido,
          formaPagamento: 'Pix',
          quitado: true,
        );

        final semMudanca = ConsolidadorPedidosETurnos.reconciliarTurnoComPedidos(
          turnoFechado,
          [pedidoDinheiro],
        );
        expect(identical(semMudanca, turnoFechado), isTrue);

        final reconciliado =
            ConsolidadorPedidosETurnos.reconciliarTurnoComPedidos(
          turnoFechado,
          [pedidoDinheiro, pedidoPixAtrasado],
        );
        expect(reconciliado.vendasEletronicoFechamento, closeTo(75.0, 0.001));
        expect(reconciliado.atualizadaEm, isNot(turnoFechado.atualizadaEm));
      },
    );

    test(
      'consolidarPedidos preserva pedido novo recente (virada da meia-noite) e descarta zumbi > 24h',
      () {
        final agora = DateTime.now();
        final recente = PedidoLoja(
          id: 'novo-recente',
          numero: 1,
          clienteNome: 'Noturno',
          produtoNome: 'Lanche',
          dataHora: agora.subtract(const Duration(minutes: 20)),
          valor: 30.0,
          status: StatusPedido.novo,
        );
        final zumbi = PedidoLoja(
          id: 'novo-zumbi',
          numero: 2,
          clienteNome: 'Antigo',
          produtoNome: 'Lanche',
          dataHora: agora.subtract(const Duration(hours: 30)),
          valor: 30.0,
          status: StatusPedido.novo,
        );

        final consolidados = ConsolidadorPedidosETurnos.consolidarPedidos(
          locais: [recente, zumbi],
          novos: const [],
        );

        expect(consolidados.map((p) => p.id), contains('novo-recente'));
        expect(consolidados.map((p) => p.id), isNot(contains('novo-zumbi')));
      },
    );

    test(
      'podarJanelaMemoria limita histórico em RAM mas preserva 100% dos ativos e dívidas em aberto',
      () {
        final agora = DateTime.now();
        final concluidos = List.generate(
          200,
          (i) => PedidoLoja(
            id: 'conc-$i',
            numero: i + 1,
            clienteNome: 'Cli $i',
            produtoNome: 'Item',
            dataHora: agora.subtract(Duration(hours: i)),
            valor: 10.0,
            status: StatusPedido.concluido,
            formaPagamento: 'Dinheiro',
            quitado: true,
          ),
        );
        final dividaMuitoAntiga = PedidoLoja(
          id: 'fiado-2-anos',
          numero: 999,
          clienteNome: 'Devedor Antigo',
          produtoNome: 'Compra Grande',
          dataHora: agora.subtract(const Duration(days: 730)),
          valor: 500.0,
          status: StatusPedido.concluido,
          formaPagamento: 'À Prazo',
          quitado: false,
        );

        final loja = Loja(
          id: 'loja-ram',
          nome: 'Loja Teste',
          cnpj: '',
          telefone: '',
          endereco: '',
          numero: '',
          email: '',
          categorias: '',
          tags: '',
          pedidosLoja: [...concluidos, dividaMuitoAntiga],
        );

        final podada = ConsolidadorLojaLocal.podarJanelaMemoria(
          loja,
          limitePedidosHistorico: 100,
        );

        expect(podada.pedidosLoja.length, 101);
        expect(
          podada.pedidosLoja.any((p) => p.id == 'fiado-2-anos'),
          isTrue,
        );
      },
    );

    test(
      'Loja.toJson(incluirColecoesExtraidas: false) não serializa as 6 coleções extraídas',
      () {
        final loja = Loja(
          id: 'loja-json',
          nome: 'Mercearia',
          cnpj: '',
          telefone: '',
          endereco: '',
          numero: '',
          email: '',
          categorias: '',
          tags: '',
          pedidosLoja: [
            PedidoLoja(
              id: 'p1',
              numero: 1,
              clienteNome: 'Teste',
              produtoNome: 'Arroz',
              dataHora: DateTime(2026, 1, 1),
              valor: 20.0,
            ),
          ],
        );

        final mapBase = loja.toJson(incluirColecoesExtraidas: false);
        expect(mapBase['nome'], 'Mercearia');
        expect(mapBase['pedidosLoja'], isEmpty);
        expect(mapBase['movimentosEstoque'], isEmpty);
        expect(mapBase['pagamentosFuncionarios'], isEmpty);
        expect(mapBase['turnosCaixa'], isEmpty);
        expect(mapBase['acoes'], isEmpty);
        expect(mapBase['gastosDiarios'], isEmpty);
        expect(mapBase['clientesLoja'], isEmpty);
        expect(mapBase['registrosPonto'], isEmpty);
      },
    );

    test(
      'filtrarVendas encontra fiado quitado em Dinheiro e ignora acentos na busca',
      () {
        final pedido = PedidoLoja(
          id: 'p-fiado-din',
          numero: 42,
          clienteNome: 'João da Silva',
          produtoNome: 'Açaí 500ml',
          dataHora: DateTime(2026, 12, 1, 10, 0),
          valor: 25.0,
          status: StatusPedido.concluido,
          formaPagamento: 'À Prazo',
          quitado: true,
          valorPago: 25.0,
          pagamentosFiado: [
            PagamentoFiado(
              id: 'pg-1',
              dataHora: DateTime(2026, 12, 2, 11, 0),
              valor: 25.0,
              formaPagamento: 'Dinheiro',
            ),
          ],
        );

        final filtrados = FinanceiroAcoesHelper.filtrarVendas(
          todosPedidos: [pedido],
          desde: null,
          ate: null,
          formaFiltroVendas: 'Dinheiro',
          termoBusca: 'joao',
        );

        expect(filtrados.length, 1);
        expect(filtrados.first.id, 'p-fiado-din');
      },
    );
  });

  group('Busca Universal no SQLite (Pedidos de 2 Anos Atrás e Pendências)', () {
    test(
      'encontra pedido de 2 anos atrás por nome sem acento, produto sem acento, número 0042 e data',
      () async {
        final db = await _criarBancoEmMemoria();
        addTearDown(() => db.close());

        final dataAntiga = DateTime(2024, 3, 15, 14, 30);
        final pedidoAntigo = PedidoLoja(
          id: 'ped-2024',
          numero: 42,
          clienteId: 'cli-jose',
          clienteNome: 'José Conceição',
          produtoNome: 'Açaí Tradicional',
          dataHora: dataAntiga,
          valor: 38.50,
          status: StatusPedido.concluido,
          formaPagamento: 'Pix',
          quitado: true,
        );

        await PedidosRepositorioLoja.salvarLote(
          db,
          'loja-1',
          [pedidoAntigo],
        );

        final porNomeSemAcento = await PedidosRepositorioLoja.buscarPorTermo(
          lojaId: 'loja-1',
          termo: 'jose conceicao',
          executor: db,
        );
        expect(porNomeSemAcento.map((p) => p.id), contains('ped-2024'));

        final porProdutoSemAcento = await PedidosRepositorioLoja.buscarPorTermo(
          lojaId: 'loja-1',
          termo: 'acai',
          executor: db,
        );
        expect(porProdutoSemAcento.map((p) => p.id), contains('ped-2024'));

        final porNumeroComZeros = await PedidosRepositorioLoja.buscarPorTermo(
          lojaId: 'loja-1',
          termo: '0042',
          executor: db,
        );
        expect(porNumeroComZeros.map((p) => p.id), contains('ped-2024'));

        final porDataHumana = await PedidosRepositorioLoja.buscarPorTermo(
          lojaId: 'loja-1',
          termo: '15/03/2024',
          executor: db,
        );
        expect(porDataHumana.map((p) => p.id), contains('ped-2024'));

        final porClienteId =
            await PedidosRepositorioLoja.carregarPorCliente(
          lojaId: 'loja-1',
          clienteId: 'cli-jose',
          clienteNome: 'Jose Conceicao',
          executor: db,
        );
        expect(porClienteId.map((p) => p.id), contains('ped-2024'));

        // Pedido legado sem clienteId deve ser encontrado por nome mesmo sem acento
        final pedidoLegado = PedidoLoja(
          id: 'ped-legado-2024',
          numero: 43,
          clienteNome: 'José Conceição',
          produtoNome: 'Café',
          dataHora: dataAntiga,
          valor: 8.0,
          status: StatusPedido.concluido,
          formaPagamento: 'Dinheiro',
          quitado: true,
        );
        await PedidosRepositorioLoja.salvarLote(db, 'loja-1', [pedidoLegado]);

        final porClienteLegadoSemAcento =
            await PedidosRepositorioLoja.carregarPorCliente(
          lojaId: 'loja-1',
          clienteId: '',
          clienteNome: 'Jose Conceicao',
          executor: db,
        );
        expect(
          porClienteLegadoSemAcento.map((p) => p.id),
          contains('ped-legado-2024'),
        );
      },
    );

    test(
      'carregarParaMemoria preserva despesas não pagas antigas além do limite de janela',
      () async {
        final db = await _criarBancoEmMemoria();
        addTearDown(() => db.close());

        final base = DateTime(2026, 12, 1);
        final movAntigoNaoPago = MovimentoEstoque(
          id: 'mov-antigo-np',
          itemId: 'item-1',
          tipo: TipoMovimentoEstoque.entrada,
          quantidade: 10,
          custoUnitario: 20.0,
          formaPagamento: 'À Prazo',
          pago: false,
          dataHora: DateTime(2024, 1, 10),
        );
        final movsRecentes = List.generate(
          5,
          (i) => MovimentoEstoque(
            id: 'mov-rec-$i',
            itemId: 'item-1',
            tipo: TipoMovimentoEstoque.entrada,
            quantidade: 1,
            custoUnitario: 20.0,
            formaPagamento: 'Pix',
            pago: true,
            dataHora: base.add(Duration(days: i)),
          ),
        );
        await MovimentosRepositorioLoja.salvarLote(
          db,
          'loja-1',
          [movAntigoNaoPago, ...movsRecentes],
        );

        final carregadosMov = await MovimentosRepositorioLoja.carregarParaMemoria(
          'loja-1',
          limite: 3,
          executor: db,
        );
        expect(carregadosMov.map((m) => m.id), contains('mov-antigo-np'));

        final pagAntigoNaoPago = PagamentoFuncionario(
          id: 'pag-antigo-np',
          cpf: '11122233344',
          nome: 'Carlos',
          valor: 150.0,
          formaPagamento: 'À Prazo',
          pago: false,
          dataHora: DateTime(2024, 2, 10),
        );
        final pagsRecentes = List.generate(
          4,
          (i) => PagamentoFuncionario(
            id: 'pag-rec-$i',
            cpf: '11122233344',
            nome: 'Carlos',
            valor: 100.0,
            formaPagamento: 'Pix',
            pago: true,
            dataHora: base.add(Duration(days: i)),
          ),
        );
        await PagamentosRepositorioLoja.salvarLote(
          db,
          'loja-1',
          [pagAntigoNaoPago, ...pagsRecentes],
        );
        final carregadosPag = await PagamentosRepositorioLoja.carregarParaMemoria(
          'loja-1',
          limite: 2,
          executor: db,
        );
        expect(carregadosPag.map((p) => p.id), contains('pag-antigo-np'));

        final gastoAntigoNaoPago = GastoDiario(
          id: 'gasto-antigo-np',
          descricao: 'Energia',
          valor: 320.0,
          formaPagamento: 'À Prazo',
          pago: false,
          dataHora: DateTime(2024, 2, 15),
        );
        final gastosRecentes = List.generate(
          4,
          (i) => GastoDiario(
            id: 'gasto-rec-$i',
            descricao: 'Água $i',
            valor: 50.0,
            formaPagamento: 'Pix',
            pago: true,
            dataHora: base.add(Duration(days: i)),
          ),
        );
        await GastosDiariosRepositorioLoja.salvarLote(
          db,
          'loja-1',
          [gastoAntigoNaoPago, ...gastosRecentes],
        );
        final carregadosGasto =
            await GastosDiariosRepositorioLoja.carregarParaMemoria(
          'loja-1',
          limite: 2,
          executor: db,
        );
        expect(carregadosGasto.map((g) => g.id), contains('gasto-antigo-np'));

        // Verifica também que a tabela pedidos recebeu JSON válido
        final rawRows = await db.query('pedidos');
        for (final row in rawRows) {
          expect(jsonDecode(row['dados_json'] as String), isA<Map>());
        }
      },
    );

    test(
      'ClientesRepositorioLoja e RegistrosPontoRepositorioLoja persistem, respeitam tombstones e preservam ponto em aberto',
      () async {
        final db = await _criarBancoEmMemoria();
        addTearDown(() => db.close());

        final cliAtivo = Cliente(
          id: 'cli-1',
          nome: 'Maria Clara',
          cnpj: '12345678901',
          atualizadaEm: DateTime.utc(2026, 12, 8),
        );
        final cliExcluido = Cliente(
          id: 'cli-2',
          nome: 'Cliente Apagado',
          excluido: true,
          atualizadaEm: DateTime.utc(2026, 12, 8),
        );
        await ClientesRepositorioLoja.salvarLote(
          db,
          'loja-1',
          [cliAtivo, cliExcluido],
        );

        final clientesCarregados =
            await ClientesRepositorioLoja.carregarParaMemoria(
          'loja-1',
          executor: db,
        );
        expect(clientesCarregados.map((c) => c.id), ['cli-1']);

        final pontoAbertoAntigo = RegistroPontoMembro(
          id: 'pt-aberto',
          cpf: '11122233344',
          dataHoraEntrada: DateTime(2025, 1, 10, 8, 0),
          atualizadaEm: DateTime.utc(2025, 1, 10, 8, 0),
        );
        final pontosFechados = List.generate(
          5,
          (i) => RegistroPontoMembro(
            id: 'pt-fech-$i',
            cpf: '11122233344',
            dataHoraEntrada: DateTime(2026, 12, 1 + i, 8, 0),
            dataHoraSaida: DateTime(2026, 12, 1 + i, 17, 0),
          ),
        );
        await RegistrosPontoRepositorioLoja.salvarLote(
          db,
          'loja-1',
          [pontoAbertoAntigo, ...pontosFechados],
        );

        final pontosCarregados =
            await RegistrosPontoRepositorioLoja.carregarParaMemoria(
          'loja-1',
          limite: 2,
          executor: db,
        );
        expect(pontosCarregados.map((p) => p.id), contains('pt-aberto'));
      },
    );

    test(
      'obterPagamentosDoPeriodo e obterMovimentosDoPeriodo filtram tombstones excluido=true e contaLocalPrecisaEnvio detecta chaveTrocaPublica',
      () {
        final agora = DateTime(2026, 12, 8, 10, 0);
        final loja = Loja(
          id: 'loja-tomb',
          nome: 'Teste',
          cnpj: '',
          telefone: '',
          endereco: '',
          numero: '',
          email: '',
          categorias: '',
          tags: '',
          pagamentosFuncionarios: [
            PagamentoFuncionario(
              id: 'pag-ok',
              cpf: '111',
              nome: 'A',
              valor: 100,
              dataHora: agora,
            ),
            PagamentoFuncionario(
              id: 'pag-ex',
              cpf: '111',
              nome: 'B',
              valor: 50,
              dataHora: agora,
              excluido: true,
            ),
          ],
          movimentosEstoque: [
            MovimentoEstoque(
              id: 'mov-ok',
              itemId: 'i1',
              tipo: TipoMovimentoEstoque.entrada,
              quantidade: 2,
              custoUnitario: 10,
              dataHora: agora,
            ),
            MovimentoEstoque(
              id: 'mov-ex',
              itemId: 'i1',
              tipo: TipoMovimentoEstoque.entrada,
              quantidade: 5,
              custoUnitario: 10,
              dataHora: agora,
              excluido: true,
            ),
          ],
        );

        expect(
          FinanceiroOperacoesHelper.obterPagamentosDoPeriodo(
            loja: loja,
            desde: null,
            ate: null,
          ).map((p) => p.id),
          ['pag-ok'],
        );
        expect(
          FinanceiroOperacoesHelper.obterMovimentosDoPeriodo(
            loja: loja,
            desde: null,
            ate: null,
          ).map((m) => m.id),
          ['mov-ok'],
        );

        final contaLocal = UsuarioNous(
          cpf: '11122233344',
          nome: 'Usuário',
          dataNascimento: '01/01/1990',
          chavePublica: 'pub-ed25519',
          chaveTrocaPublica: 'pub-x25519',
        );
        final contaSrvSemChave = UsuarioNous(
          cpf: '11122233344',
          nome: 'Usuário',
          dataNascimento: '01/01/1990',
        );
        expect(
          SincronizadorUsuariosMesclagemHelper.contaLocalPrecisaEnvio(
            contaLocal,
            contaSrvSemChave,
          ),
          isTrue,
        );
      },
    );
  });
}
