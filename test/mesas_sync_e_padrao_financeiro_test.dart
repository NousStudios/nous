import 'dart:io';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:nous/src/core/services/cofre_mestre_nativo_service.dart';
import 'package:nous/src/core/services/log_diagnostico_service.dart';
import 'package:nous/src/core/utils/dinheiro_utils.dart';
import 'package:nous/src/features/pdv/models/cargo_loja.dart';
import 'package:nous/src/features/pdv/models/categoria_loja.dart';
import 'package:nous/src/features/pdv/models/cliente.dart';
import 'package:nous/src/features/pdv/models/contrato_trabalho_membro.dart';
import 'package:nous/src/features/pdv/models/escala_trabalho_membro.dart';
import 'package:nous/src/features/pdv/models/fornecedor.dart';
import 'package:nous/src/features/pdv/models/grupo_componentes_loja.dart';
import 'package:nous/src/features/pdv/models/item_loja.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/mesa_loja.dart';
import 'package:nous/src/features/pdv/models/movimento_estoque.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/models/registro_ponto_membro.dart';
import 'package:nous/src/features/pdv/models/turno_caixa.dart';
import 'package:nous/src/features/pdv/services/loja/consolidador/consolidador_config_e_operacao.dart';
import 'package:nous/src/features/pdv/services/loja/consolidador/consolidador_lww_e_midias.dart';
import 'package:nous/src/features/pdv/services/loja/movimentos_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/pedido_edicao_helper.dart';
import 'package:nous/src/features/pdv/services/relatorios/exportador_csv_financeiro.dart';
import 'package:nous/src/features/pdv/services/servico_finalizacao_venda.dart';
import 'package:nous/src/features/pdv/services/rede_local/helpers/validador_integridade_pdv.dart';

void main() {
  group('ConsolidadorConfigEOperacao.mesclarDuasMesas — anti-ressurreição', () {
    final t1 = DateTime.utc(2026, 12, 15, 19, 0, 0);
    final t2 = DateTime.utc(2026, 12, 15, 19, 15, 0);

    final itemTeste = ItemComandaMesa(
      id: 'it_1',
      item: const ItemVendido(
        itemId: 'prod_1',
        nomeItem: 'Suco',
        precoItem: 12.0,
        quantidade: 2,
      ),
      autorCpf: '11122233344',
      autorNome: 'Garçom',
      dataHora: t1,
    );

    test('mesa encerrada com atualizadaEm mais novo vence ocupada em ambas as direções', () {
      final ocupada = MesaLoja(
        id: 'm1',
        numero: '01',
        status: StatusMesa.ocupada,
        clienteNome: 'João',
        dataHoraAbertura: t1,
        itens: [itemTeste],
        atualizadaEm: t1,
      );
      final encerrada = MesaLoja(
        id: 'm1',
        numero: '01',
        status: StatusMesa.livre,
        clienteNome: '',
        dataHoraAbertura: null,
        itens: const [],
        atualizadaEm: t2,
      );

      final res1 = ConsolidadorConfigEOperacao.mesclarDuasMesas(encerrada, ocupada);
      expect(res1.status, StatusMesa.livre);
      expect(res1.itens, isEmpty);

      final res2 = ConsolidadorConfigEOperacao.mesclarDuasMesas(ocupada, encerrada);
      expect(res2.status, StatusMesa.livre);
      expect(res2.itens, isEmpty);
    });

    test('no empate exato de atualizadaEm, mesa livre vazia vence ocupada', () {
      final ocupada = MesaLoja(
        id: 'm2',
        numero: '02',
        status: StatusMesa.ocupada,
        dataHoraAbertura: t1,
        itens: [itemTeste],
        atualizadaEm: t1,
      );
      final encerradaEmpatada = MesaLoja(
        id: 'm2',
        numero: '02',
        status: StatusMesa.livre,
        dataHoraAbertura: null,
        itens: const [],
        atualizadaEm: t1,
      );

      final res1 = ConsolidadorConfigEOperacao.mesclarDuasMesas(
        encerradaEmpatada,
        ocupada,
      );
      expect(res1.status, StatusMesa.livre);
      expect(res1.itens, isEmpty);

      final res2 = ConsolidadorConfigEOperacao.mesclarDuasMesas(
        ocupada,
        encerradaEmpatada,
      );
      expect(res2.status, StatusMesa.livre);
      expect(res2.itens, isEmpty);
    });

    test('mesa com atualizadaEm preenchido vence mesa legada sem timestamp', () {
      final ocupadaLegada = MesaLoja(
        id: 'm3',
        numero: '03',
        status: StatusMesa.ocupada,
        dataHoraAbertura: t1,
        itens: [itemTeste],
        atualizadaEm: null,
      );
      final encerradaComCarimbo = MesaLoja(
        id: 'm3',
        numero: '03',
        status: StatusMesa.livre,
        itens: const [],
        atualizadaEm: t2,
      );

      final res = ConsolidadorConfigEOperacao.mesclarDuasMesas(
        encerradaComCarimbo,
        ocupadaLegada,
      );
      expect(res.status, StatusMesa.livre);
      expect(res.itens, isEmpty);
    });

    test('duas mesas ocupadas da mesma sessão mesclam itens sem perda', () {
      final item2 = ItemComandaMesa(
        id: 'it_2',
        item: const ItemVendido(
          itemId: 'prod_2',
          nomeItem: 'Salgado',
          precoItem: 8.0,
          quantidade: 1,
        ),
        autorCpf: '11122233344',
        autorNome: 'Garçom',
        dataHora: t2,
      );
      final a = MesaLoja(
        id: 'm4',
        numero: '04',
        status: StatusMesa.ocupada,
        dataHoraAbertura: t1,
        itens: [itemTeste],
        atualizadaEm: t1,
      );
      final b = MesaLoja(
        id: 'm4',
        numero: '04',
        status: StatusMesa.ocupada,
        dataHoraAbertura: t1,
        itens: [item2],
        atualizadaEm: t2,
      );

      final res = ConsolidadorConfigEOperacao.mesclarDuasMesas(a, b);
      expect(res.status, StatusMesa.ocupada);
      expect(res.itens.map((e) => e.id).toSet(), {'it_1', 'it_2'});
    });
  });

  group('ConsolidadorLwwEMidias.mesclarDoisClientes', () {
    final t1 = DateTime.utc(2026, 12, 15, 18, 0, 0);
    final t2 = DateTime.utc(2026, 12, 15, 19, 0, 0);

    test('tombstone de cliente excluído não é ressuscitado por versão antiga', () {
      final antigo = Cliente(
        id: 'c1',
        nome: 'Maria',
        atualizadaEm: t1,
        excluido: false,
      );
      final excluido = Cliente(
        id: 'c1',
        nome: 'Maria',
        atualizadaEm: t2,
        excluido: true,
      );

      final res = ConsolidadorLwwEMidias.mesclarDoisClientes(excluido, antigo);
      expect(res.excluido, isTrue);
    });
  });

  group('PedidoEdicaoHelper e integridade financeira', () {
    const lojaBase = Loja(
      id: 'loja_teste',
      nome: 'Loja Teste',
      cnpj: '00000000000100',
      telefone: '',
      endereco: 'Rua A',
      numero: '10',
      email: 'teste@nous.local',
      categorias: 'Restaurante',
      tags: '',
    );

    test('ajusta desconto ao bruto e recalcula troco ao editar itens', () {
      final original = PedidoLoja(
        id: 'p1',
        numero: 1,
        clienteNome: 'Cliente',
        produtoNome: '2x Pizza',
        dataHora: DateTime.utc(2026, 12, 15, 19, 0),
        valor: 60.0,
        desconto: 40.0,
        formaPagamento: 'Dinheiro',
        valorRecebido: 100.0,
        troco: 40.0,
        quitado: true,
        valorPago: 60.0,
        itens: const [
          ItemVendido(
            itemId: 'i1',
            nomeItem: 'Pizza',
            precoItem: 50.0,
            quantidade: 2,
          ),
        ],
      );

      // Remove 1 pizza -> bruto cai para 50, mas desconto era 40 (ok).
      // Se reduzir para item de 30 -> bruto = 30 < desconto 40 -> deve clampar desconto para 30!
      final editado = PedidoEdicaoHelper.aplicarEdicaoItens(
        pedidoOriginal: original,
        itensAtualizados: const [
          ItemVendido(
            itemId: 'i2',
            nomeItem: 'Refri',
            precoItem: 30.0,
            quantidade: 1,
          ),
        ],
        novoTotal: 0.0,
        observacao: 'Ajustado',
      );

      expect(editado.desconto, 30.0);
      expect(editado.atualizadaEm, isNotNull);
      final validacao =
          ValidadorIntegridadePdv.validarPedido(editado, lojaBase);
      expect(validacao.valido, isTrue, reason: validacao.motivo);
    });

    test('pedido de mesa dividido (Dinheiro + À Prazo + Troco) passa na validação', () {
      final pedidoMesa = PedidoLoja(
        id: 'p_mesa_1',
        numero: 10,
        clienteId: 'cli_1',
        clienteNome: 'Carlos',
        produtoNome: '2x Lanche',
        dataHora: DateTime.utc(2026, 12, 15, 19, 30),
        atualizadaEm: DateTime.utc(2026, 12, 15, 19, 30),
        valor: 50.0,
        formaPagamento: '',
        pagamentosExtras: const [
          PagamentoParcial(forma: 'Dinheiro', valor: 30.0),
          PagamentoParcial(forma: 'À Prazo', valor: 25.0),
        ],
        valorRecebido: 30.0,
        troco: 5.0,
        quitado: false,
        valorPago: 25.0,
        status: StatusPedido.concluido,
        itens: const [
          ItemVendido(
            itemId: 'lanche_1',
            nomeItem: 'Lanche',
            precoItem: 25.0,
            quantidade: 2,
          ),
        ],
      );

      final validacao =
          ValidadorIntegridadePdv.validarPedido(pedidoMesa, lojaBase);
      expect(validacao.valido, isTrue, reason: validacao.motivo);
      final liquidos = pedidoMesa.pagamentosLiquidos;
      expect(liquidos.length, 2);
      expect(liquidos[0].forma, 'Dinheiro');
      expect(liquidos[0].valor, 25.0);
      expect(liquidos[1].forma, 'À Prazo');
      expect(liquidos[1].valor, 25.0);
    });
  });

  group('LWW, Tombstones e JSON dos 6 modelos PDV (catálogo, fornecedor, cargo, caixa)', () {
    final t1 = DateTime.utc(2026, 12, 15, 17, 0);
    final t2 = DateTime.utc(2026, 12, 15, 18, 0);

    test('ItemLoja: preço mais novo vence e tombstone não ressuscita', () {
      final antigo = ItemLoja(
        id: 'it1',
        nome: 'Café',
        preco: '5,00',
        atualizadaEm: t1,
      );
      final novo = antigo.copyWith(preco: '7,50', atualizadaEm: t2);
      final mesclado = ConsolidadorLwwEMidias.mesclarDoisItens(novo, antigo);
      expect(mesclado.preco, '7,50');

      final excluido = novo.copyWith(excluido: true, atualizadaEm: t2);
      final mescladoExc =
          ConsolidadorLwwEMidias.mesclarDoisItens(excluido, antigo);
      expect(mescladoExc.excluido, isTrue);
      expect(mescladoExc.ativoEfetivo, isFalse);

      // Compatibilidade com JSON legado sem atualizadaEm/excluido
      final legado = ItemLoja.fromJson({'id': 'leg', 'nome': 'Chá'});
      expect(legado.atualizadaEm, isNull);
      expect(legado.excluido, isFalse);
    });

    test('CategoriaLoja, GrupoComponentesLoja, Fornecedor e CargoLoja respeitam LWW e tombstone', () {
      final catA = CategoriaLoja(id: 'c1', nome: 'Bebidas', atualizadaEm: t1);
      final catB = catA.copyWith(nome: 'Bebidas Geladas', atualizadaEm: t2);
      expect(
        ConsolidadorLwwEMidias.mesclarDuasCategorias(catB, catA).nome,
        'Bebidas Geladas',
      );

      final grpA = GrupoComponentesLoja(id: 'g1', nome: 'Molhos', atualizadaEm: t1);
      final grpExc = grpA.copyWith(excluido: true, atualizadaEm: t2);
      expect(
        ConsolidadorLwwEMidias.mesclarDoisGruposComponentes(grpExc, grpA).excluido,
        isTrue,
      );

      final fornA = Fornecedor(
        id: 'f1',
        nome: 'Distribuidora A',
        dataCriacao: t1,
        atualizadaEm: t1,
      );
      final fornExc = fornA.copyWith(excluido: true, atualizadaEm: t2);
      expect(
        ConsolidadorLwwEMidias.mesclarDoisFornecedores(fornExc, fornA).excluido,
        isTrue,
      );

      final cargoA = CargoLoja(id: 'cg1', nome: 'Caixa', atualizadaEm: t1);
      final cargoB = cargoA.copyWith(nome: 'Caixa Sênior', atualizadaEm: t2);
      expect(
        ConsolidadorConfigEOperacao.mesclarDoisCargos(cargoB, cargoA).nome,
        'Caixa Sênior',
      );
    });

    test('RegistroPontoMembro preserva saída monotônica e MovimentoCaixa serializa LWW', () {
      final pontoAberto = RegistroPontoMembro(
        id: 'pt1',
        cpf: '11122233344',
        dataHoraEntrada: t1,
        atualizadaEm: t1,
      );
      final pontoFechado = pontoAberto.copyWith(
        dataHoraSaida: t2,
        atualizadaEm: t2,
      );
      final mesclado = ConsolidadorConfigEOperacao.mesclarDoisPontos(
        pontoAberto,
        pontoFechado,
      );
      expect(mesclado.dataHoraSaida, t2);

      final mov = MovimentoCaixa.novo(
        tipo: TipoMovimentoCaixa.suprimento,
        valor: 50.0,
        motivo: 'Reforço',
      );
      final json = mov.toJson();
      final restaurado = MovimentoCaixa.fromJson(json);
      expect(restaurado.atualizadaEm, isNotNull);
      expect(restaurado.excluido, isFalse);
      expect(restaurado.valor, 50.0);
    });

    test('ContratoTrabalhoMembro, EscalaTrabalhoMembro e Loja.toVisaoPublica filtram tombstones', () {
      final c1 = ContratoTrabalhoMembro(
        id: 'ct1',
        cpf: '11122233344',
        valorPadrao: 100,
        dataInicio: t1,
        atualizadaEm: t1,
      );
      final c2 = c1.copyWith(valorPadrao: 150, atualizadaEm: t2);
      expect(
        ConsolidadorConfigEOperacao.mesclarDoisContratos(c2, c1).valorPadrao,
        150,
      );

      final e1 = EscalaTrabalhoMembro(
        id: 'es1',
        cpf: '11122233344',
        horarioEntrada: '08:00',
        atualizadaEm: t1,
      );
      final e2 = e1.copyWith(horarioEntrada: '09:00', atualizadaEm: t2);
      expect(
        ConsolidadorConfigEOperacao.mesclarDuasEscalas(e2, e1).horarioEntrada,
        '09:00',
      );

      final lojaComTombstones = Loja(
        id: 'l1',
        nome: 'Loja',
        cnpj: '',
        telefone: '',
        endereco: '',
        numero: '',
        email: '',
        categorias: '',
        tags: '',
        itensLoja: [
          ItemLoja(id: 'i1', nome: 'Ativo', atualizadaEm: t1),
          ItemLoja(id: 'i2', nome: 'Removido', excluido: true, atualizadaEm: t2),
        ],
        categoriasLoja: [
          CategoriaLoja(id: 'cat1', nome: 'Ativa', atualizadaEm: t1),
          CategoriaLoja(id: 'cat2', nome: 'Removida', excluido: true, atualizadaEm: t2),
        ],
        cargosPersonalizados: [
          CargoLoja(id: 'cg1', nome: 'Ativo', atualizadaEm: t1),
          CargoLoja(id: 'cg2', nome: 'Removido', excluido: true, atualizadaEm: t2),
        ],
      );

      final publica = lojaComTombstones.toVisaoPublica();
      expect(publica.itensLoja.map((i) => i.id), ['i1']);
      expect(publica.categoriasLoja.map((c) => c.id), ['cat1']);
      expect(publica.cargosPersonalizados.map((c) => c.id), ['cg1']);
    });
  });

  group('DinheiroUtils, Compactação de Tombstones e Exportador CSV', () {
    test('DinheiroUtils elimina erro de ponto flutuante (0.1 + 0.2 == 0.30)', () {
      expect(DinheiroUtils.somar([0.1, 0.2]), 0.3);
      expect(DinheiroUtils.arredondarCentavos(10.004), 10.0);
      expect(DinheiroUtils.arredondarCentavos(10.006), 10.01);
    });

    test('compactarTombstonesAntigos remove excluídos > 365 dias e preserva recentes', () {
      final ref = DateTime.utc(2026, 12, 15);
      final antigo = ref.subtract(const Duration(days: 400));
      final recente = ref.subtract(const Duration(days: 10));

      final loja = Loja(
        id: 'l_comp',
        nome: 'Loja Compacta',
        cnpj: '',
        telefone: '',
        endereco: '',
        numero: '',
        email: '',
        categorias: '',
        tags: '',
        itensLoja: [
          ItemLoja(id: 'ativo', nome: 'Ativo', atualizadaEm: antigo),
          ItemLoja(id: 'exc_antigo', nome: 'Antigo', excluido: true, atualizadaEm: antigo),
          ItemLoja(id: 'exc_recente', nome: 'Recente', excluido: true, atualizadaEm: recente),
        ],
      );

      final compactada = ConsolidadorConfigEOperacao.compactarTombstonesAntigos(
        loja,
        referenciaUtc: ref,
      );
      expect(
        compactada.itensLoja.map((i) => i.id).toList(),
        ['ativo', 'exc_recente'],
      );
    });

    test('ExportadorCsvFinanceiro gera BOM UTF-8, separador ; e escapa campos', () {
      const loja = Loja(
        id: 'l_csv',
        nome: 'Padaria; Central',
        cnpj: '',
        telefone: '',
        endereco: '',
        numero: '',
        email: '',
        categorias: '',
        tags: '',
      );
      final venda = PedidoLoja(
        id: 'v1',
        numero: 7,
        clienteNome: 'João "Silva"',
        produtoNome: 'Pão',
        dataHora: DateTime(2026, 12, 15, 10, 30),
        valor: 15.5,
        formaPagamento: 'Pix',
        quitado: true,
        valorPago: 15.5,
        status: StatusPedido.concluido,
      );

      final csv = ExportadorCsvFinanceiro.gerarConteudoCsv(
        loja: loja,
        periodo: 'Hoje',
        vendasConcluidas: [venda],
        pedidosComFiado: [venda],
        desde: null,
        ate: null,
        pagamentos: const [],
        gastos: const [],
        saidaEstoque: 5.0,
      );

      expect(csv.startsWith('\uFEFF'), isTrue);
      expect(csv, contains('"Padaria; Central"'));
      expect(csv, contains('"João ""Silva"""'));
      expect(csv, contains('Total de Entradas;15,50'));
      expect(csv, contains('Lucro Bruto;10,50'));
      expect(csv, contains('#7;15/12/2026 10:30'));
    });

    test('LogDiagnosticoService grava e rotaciona mantendo no máximo maxLinhas', () async {
      final dir = await Directory.systemTemp.createTemp('nous_log_test_');
      try {
        await LogDiagnosticoService.registrar(
          'Teste',
          'Linha de diagnóstico 1',
          diretorioBase: dir,
        );
        await LogDiagnosticoService.registrar(
          'Teste',
          'Linha de diagnóstico 2',
          diretorioBase: dir,
        );
        final linhas = await LogDiagnosticoService.lerUltimasLinhas(
          limite: 10,
          diretorioBase: dir,
        );
        expect(linhas.length, 2);
        expect(linhas.last, contains('Linha de diagnóstico 2'));
      } finally {
        if (dir.existsSync()) dir.deleteSync(recursive: true);
      }
    });

    test('Stress Test SQLite: calcularMapaSaldosPorLoja com 10.000 movimentos roda em < 500ms', () async {
      sqfliteFfiInit();
      final db = await databaseFactoryFfi.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (db, _) async {
            await db.execute('''
              CREATE TABLE movimentos_estoque (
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
              'CREATE INDEX idx_estoque_loja_item_excluido '
              'ON movimentos_estoque (loja_id, excluido, item_id);',
            );
          },
        ),
      );
      try {
        final baseData = DateTime.utc(2026, 1, 1);
        await db.transaction((txn) async {
          final batch = txn.batch();
          for (var i = 0; i < 10000; i++) {
            final itemIdx = i % 50; // 50 produtos, 200 movimentos cada
            final ehEntrada = (i ~/ 50) % 2 == 0; // 100 entradas (+5) e 100 saídas (-2) -> +300 por item
            final qtd = ehEntrada ? 5.0 : 2.0; // +3 a cada par -> +300 por item
            final mov = MovimentoEstoque(
              id: 'm_$i',
              itemId: 'item_$itemIdx',
              tipo: ehEntrada
                  ? TipoMovimentoEstoque.entrada
                  : TipoMovimentoEstoque.saida,
              quantidade: qtd,
              dataHora: baseData.add(Duration(minutes: i)),
            );
            batch.insert('movimentos_estoque', {
              'id': mov.id,
              'loja_id': 'loja_stress',
              'item_id': mov.itemId,
              'tipo': mov.tipo.name,
              'data_hora': mov.dataHora.toIso8601String(),
              'custo_total': 0.0,
              'quantidade_assinada': mov.quantidadeComSinal,
              'excluido': 0,
              'dados_json': '{}',
            });
          }
          await batch.commit(noResult: true);
        });

        final sw = Stopwatch()..start();
        final saldos = await MovimentosRepositorioLoja.calcularMapaSaldosPorLoja(
          'loja_stress',
          executor: db,
        );
        sw.stop();

        expect(saldos.length, 50);
        expect(saldos['item_0'], 300.0);
        expect(saldos['item_49'], 300.0);
        expect(sw.elapsedMilliseconds, lessThan(500));
      } finally {
        await db.close();
      }
    });

    test('ServicoFinalizacaoVenda unifica validações de desconto, troco e pagamentos múltiplos', () {
      const itens = [
        ItemVendido(itemId: 'i1', nomeItem: 'Pastel', precoItem: 10.0, quantidade: 2),
      ];

      // 1. Rejeita desconto maior que o bruto
      final erroDesconto = ServicoFinalizacaoVenda.montarPedido(
        numero: 1,
        lojaId: 'l1',
        itens: itens,
        pagamentos: const [PagamentoParcial(forma: 'Dinheiro', valor: 0)],
        statusInicial: StatusPedido.concluido,
        clienteNome: 'Cliente',
        produtoNome: '2x Pastel',
        comanda: '',
        desconto: 25.0,
      );
      expect(erroDesconto.valido, isFalse);

      // 2. Rejeita troco sem Dinheiro
      final erroTroco = ServicoFinalizacaoVenda.montarPedido(
        numero: 2,
        lojaId: 'l1',
        itens: itens,
        pagamentos: const [PagamentoParcial(forma: 'Pix', valor: 30.0)],
        statusInicial: StatusPedido.concluido,
        clienteNome: 'Cliente',
        produtoNome: '2x Pastel',
        comanda: '',
      );
      expect(erroTroco.valido, isFalse);

      // 3. Aceita pagamento misto Dinheiro (com troco) + Pix, formaPagamento == ''
      final okMisto = ServicoFinalizacaoVenda.montarPedido(
        numero: 3,
        lojaId: 'l1',
        itens: itens,
        pagamentos: const [
          PagamentoParcial(forma: 'Dinheiro', valor: 15.0),
          PagamentoParcial(forma: 'Pix', valor: 10.0),
        ],
        statusInicial: StatusPedido.concluido,
        clienteNome: 'Cliente',
        produtoNome: '2x Pastel',
        comanda: 'Comanda',
      );
      expect(okMisto.valido, isTrue);
      final p = okMisto.pedido!;
      expect(p.formaPagamento, '');
      expect(p.pagamentosExtras.length, 2);
      expect(p.valor, 20.0);
      expect(p.troco, 5.0);
      expect(p.quitado, isTrue);
      expect(p.atualizadaEm, isNotNull);
    });

    test('CofreMestreNativoService cifra/decifra chave privada com AES-GCM e preserva legado', () async {
      final chaveTeste = SecretKey(List<int>.generate(32, (i) => i + 7));
      CofreMestreNativoService.definirChaveMestraParaTeste(chaveTeste);
      try {
        const privHexOriginal =
            '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';
        final cifrada =
            await CofreMestreNativoService.cifrarChavePrivada(privHexOriginal);
        expect(CofreMestreNativoService.ehCifrada(cifrada), isTrue);
        expect(cifrada, isNot(contains(privHexOriginal)));

        final decifrada =
            await CofreMestreNativoService.decifrarChavePrivada(cifrada);
        expect(decifrada, privHexOriginal);

        // Chave legada (sem prefixo enc:v1:) continua legível para migração automática
        final legada =
            await CofreMestreNativoService.decifrarChavePrivada(privHexOriginal);
        expect(legada, privHexOriginal);

        // Chave mestra diferente não consegue decifrar
        CofreMestreNativoService.definirChaveMestraParaTeste(
          SecretKey(List<int>.generate(32, (i) => 200 - i)),
        );
        final invalida =
            await CofreMestreNativoService.decifrarChavePrivada(cifrada);
        expect(invalida, isEmpty);
      } finally {
        CofreMestreNativoService.limparCache();
      }
    });
  });
}
