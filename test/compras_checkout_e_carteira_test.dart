import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
// ignore: depend_on_referenced_packages
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
// ignore: depend_on_referenced_packages
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/features/banco/models/lancamento_carteira.dart';
import 'package:nous/src/features/banco/models/transacao_pagamento.dart';
import 'package:nous/src/features/banco/services/carteira_ledger_service.dart';
import 'package:nous/src/features/banco/services/dinheiro_centavos_helper.dart';
import 'package:nous/src/features/banco/services/provedor_pagamento_service.dart';
import 'package:nous/src/features/compras/models/checkout_unificado.dart';
import 'package:nous/src/features/compras/models/cupom_desconto.dart';
import 'package:nous/src/features/compras/services/checkout_unificado_service.dart';
import 'package:nous/src/features/compras/services/cupons_service.dart';
import 'package:nous/src/features/compras/services/selecao_carrinho_helper.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/services/compras_usuario_service.dart';

class _FakePathProvider extends Fake
    with MockPlatformInterfaceMixin
    implements PathProviderPlatform {
  final String _base;
  _FakePathProvider(this._base);

  @override
  Future<String?> getApplicationSupportPath() async => _base;
}

ItemVendido _item({
  required String id,
  required String nome,
  required double preco,
  int quantidade = 1,
  String variante = '',
}) {
  return ItemVendido(
    itemId: id,
    nomeItem: nome,
    precoItem: preco,
    quantidade: quantidade,
    varianteNome: variante,
  );
}

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('nous_compras_banco_test_');
    PathProviderPlatform.instance = _FakePathProvider(tempDir.path);
    BancoDadosService.resetDbInstanciaParaTestes();
    await BancoDadosService.inicializar();
  });

  tearDown(() async {
    try {
      final db = await BancoDadosService.db;
      await db.close();
    } catch (_) {}
    BancoDadosService.resetDbInstanciaParaTestes();
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
    final residual = File(p.join(tempDir.path, 'Nous', 'nous.db'));
    if (residual.existsSync()) {
      residual.deleteSync();
    }
  });

  group('DinheiroCentavosHelper — Precisão financeira absoluta', () {
    test('Converte textos BR/US e formata sem erro de ponto flutuante', () {
      expect(DinheiroCentavosHelper.deTexto('R\$ 1.250,90'), 125090);
      expect(DinheiroCentavosHelper.deTexto('19,99'), 1999);
      expect(DinheiroCentavosHelper.deTexto('19.90'), 1990);
      expect(DinheiroCentavosHelper.deTexto(''), 0);
      expect(DinheiroCentavosHelper.deDouble(0.1 + 0.2), 30);
      expect(DinheiroCentavosHelper.formatarBrl(125090), 'R\$ 1.250,90');
      expect(DinheiroCentavosHelper.formatarBrl(-500), '-R\$ 5,00');
      expect(
        DinheiroCentavosHelper.formatarBrl(0, incluirSimbolo: false),
        '0,00',
      );
    });

    test('Rateio proporcional soma exatamente o total ao centavo', () {
      final partes = DinheiroCentavosHelper.ratearProporcionalmente(
        totalCentavos: 100,
        pesos: [1, 1, 1],
      );
      expect(partes.reduce((a, b) => a + b), 100);
      expect(partes, [34, 33, 33]);

      final partesDesiguais = DinheiroCentavosHelper.ratearProporcionalmente(
        totalCentavos: 1000,
        pesos: [7000, 3000],
      );
      expect(partesDesiguais, [700, 300]);
    });
  });

  group('CupomDesconto e CuponsService — Validação fail-closed', () {
    test('Serialização fromJson/toJson/copyWith segura com nulos', () {
      final vazio = CupomDesconto.fromJson(const {});
      expect(vazio.codigo, '');
      expect(vazio.escopo, EscopoCupom.loja);
      expect(vazio.ativo, isTrue);
      expect(vazio.excluido, isFalse);

      final original = CupomDesconto(
        id: 'cp_1',
        codigo: '  nous10 ',
        descricao: '10% off',
        escopo: EscopoCupom.global,
        tipo: TipoDescontoCupom.percentualBps,
        valor: 1000,
        valorMinimoCentavos: 5000,
        descontoMaximoCentavos: 2000,
        atualizadaEm: DateTime.utc(2026, 12, 22),
      );
      final clone = CupomDesconto.fromJson(original.toJson());
      expect(clone.codigo, 'NOUS10');
      expect(clone.escopo, EscopoCupom.global);
      expect(clone.descontoMaximoCentavos, 2000);
    });

    test('Calcula percentual com teto e nunca excede o subtotal', () {
      final percComTeto = CupomDesconto(
        id: 'c1',
        codigo: 'DEZ',
        tipo: TipoDescontoCupom.percentualBps,
        valor: 1000, // 10%
        descontoMaximoCentavos: 1500, // teto R$ 15,00
        atualizadaEm: DateTime.utc(2026, 12, 22),
      );
      expect(percComTeto.calcularDescontoCentavos(10000), 1000);
      expect(percComTeto.calcularDescontoCentavos(50000), 1500);

      final fixoMaior = CupomDesconto(
        id: 'c2',
        codigo: 'FIXO50',
        tipo: TipoDescontoCupom.valorFixoCentavos,
        valor: 5000,
        atualizadaEm: DateTime.utc(2026, 12, 22),
      );
      expect(fixoMaior.calcularDescontoCentavos(3000), 3000);
    });

    test('Bloqueia cupom expirado, loja errada, mínimo não atingido e reuso', () async {
      final agora = DateTime.utc(2026, 12, 22, 12);

      await CuponsService.salvarCupom(
        CupomDesconto(
          id: 'c_exp',
          codigo: 'VENCIDO',
          escopo: EscopoCupom.global,
          valor: 1000,
          validoAte: agora.subtract(const Duration(minutes: 1)),
          atualizadaEm: agora,
        ),
      );
      final rExp = await CuponsService.validarCupom(
        codigo: 'VENCIDO',
        subtotalCentavos: 10000,
        escopoEsperado: EscopoCupom.global,
        agora: agora,
      );
      expect(rExp.valido, isFalse);

      await CuponsService.salvarCupom(
        CupomDesconto(
          id: 'c_loja',
          codigo: 'LOJA10',
          escopo: EscopoCupom.loja,
          lojaId: 'loja_A',
          tipo: TipoDescontoCupom.valorFixoCentavos,
          valor: 1000,
          valorMinimoCentavos: 5000,
          limitePorCpf: 1,
          atualizadaEm: agora,
        ),
      );
      final rLojaErrada = await CuponsService.validarCupom(
        codigo: 'LOJA10',
        subtotalCentavos: 8000,
        escopoEsperado: EscopoCupom.loja,
        lojaId: 'loja_B',
        agora: agora,
      );
      expect(rLojaErrada.valido, isFalse);

      final rMinimo = await CuponsService.validarCupom(
        codigo: 'LOJA10',
        subtotalCentavos: 4000,
        escopoEsperado: EscopoCupom.loja,
        lojaId: 'loja_A',
        agora: agora,
      );
      expect(rMinimo.valido, isFalse);

      final cupomOk = await CuponsService.validarCupom(
        codigo: 'loja10',
        subtotalCentavos: 8000,
        escopoEsperado: EscopoCupom.loja,
        lojaId: 'loja_A',
        cpfUsuario: '12345678901',
        agora: agora,
      );
      expect(cupomOk.valido, isTrue);
      expect(cupomOk.descontoCentavos, 1000);

      await CuponsService.registrarUso(
        cupom: cupomOk.cupom!,
        cpfUsuario: '12345678901',
        checkoutId: 'chk_teste_1',
        descontoCentavos: 1000,
      );

      final rReuso = await CuponsService.validarCupom(
        codigo: 'LOJA10',
        subtotalCentavos: 8000,
        escopoEsperado: EscopoCupom.loja,
        lojaId: 'loja_A',
        cpfUsuario: '123.456.789-01',
        agora: agora,
      );
      expect(rReuso.valido, isFalse);
    });
  });

  group('CarteiraLedgerService e ProvedorPagamentoSandboxLocal', () {
    test('Ledger imutável: saldo inicial zero, depósito, idempotência e bloqueio sem saldo', () async {
      const cpf = '111.222.333-44';
      expect(await CarteiraLedgerService.obterSaldoCentavos(cpf), 0);

      final dep1 = await CarteiraLedgerService.depositarSandbox(
        cpfTitular: cpf,
        valorCentavos: 10000,
        chaveIdempotencia: 'dep_001',
      );
      expect(dep1.sucesso, isTrue);
      expect(dep1.saldoAtualCentavos, 10000);

      // Repete mesma chave de idempotência -> NÃO pode creditar de novo
      final depDup = await CarteiraLedgerService.depositarSandbox(
        cpfTitular: cpf,
        valorCentavos: 10000,
        chaveIdempotencia: 'dep_001',
      );
      expect(depDup.sucesso, isTrue);
      expect(depDup.duplicadoIdempotente, isTrue);
      expect(await CarteiraLedgerService.obterSaldoCentavos(cpf), 10000);

      // Débito maior que saldo -> recusado (fail-closed)
      final debInvalido = await CarteiraLedgerService.registrarLancamento(
        cpfTitular: cpf,
        tipo: TipoLancamentoCarteira.debitoCompra,
        valorCentavos: 15000,
        chaveIdempotencia: 'deb_grande',
      );
      expect(debInvalido.sucesso, isFalse);
      expect(await CarteiraLedgerService.obterSaldoCentavos(cpf), 10000);

      // Valor zero/negativo -> recusado
      final zero = await CarteiraLedgerService.registrarLancamento(
        cpfTitular: cpf,
        tipo: TipoLancamentoCarteira.creditoDeposito,
        valorCentavos: 0,
        chaveIdempotencia: 'zero',
      );
      expect(zero.sucesso, isFalse);
    });

    test('Provedor bloqueia cobrança duplicada e realiza estorno parcial seguro', () async {
      const cpf = '99988877766';
      const provedor = ProvedorPagamentoSandboxLocal();
      await CarteiraLedgerService.depositarSandbox(
        cpfTitular: cpf,
        valorCentavos: 20000,
        chaveIdempotencia: 'dep_prov',
      );

      final c1 = await provedor.iniciarCobranca(
        checkoutId: 'chk_1',
        cpfPagador: cpf,
        valorCentavos: 12000,
        metodo: MetodoPagamentoCheckout.carteiraNous,
        chaveIdempotencia: 'idem_pag_1',
      );
      expect(c1.sucesso, isTrue);
      expect(c1.transacao?.status, StatusTransacaoPagamento.confirmado);
      expect(await CarteiraLedgerService.obterSaldoCentavos(cpf), 8000);

      // Duplo clique com mesma chave -> não debita novamente
      final c2 = await provedor.iniciarCobranca(
        checkoutId: 'chk_1',
        cpfPagador: cpf,
        valorCentavos: 12000,
        metodo: MetodoPagamentoCheckout.carteiraNous,
        chaveIdempotencia: 'idem_pag_1',
      );
      expect(c2.duplicadoIdempotente, isTrue);
      expect(await CarteiraLedgerService.obterSaldoCentavos(cpf), 8000);

      // Estorno maior que o valor pago -> bloqueado
      final estExcesso = await provedor.estornar(
        transacaoId: c1.transacao!.id,
        valorEstornoCentavos: 15000,
        chaveIdempotencia: 'est_excesso',
      );
      expect(estExcesso.sucesso, isFalse);

      // Estorno parcial válido
      final estOk = await provedor.estornar(
        transacaoId: c1.transacao!.id,
        valorEstornoCentavos: 5000,
        chaveIdempotencia: 'est_ok',
      );
      expect(estOk.sucesso, isTrue);
      expect(estOk.transacao?.status, StatusTransacaoPagamento.estornadoParcial);
      expect(await CarteiraLedgerService.obterSaldoCentavos(cpf), 13000);
      // Garante que o histórico preserva os 3 lançamentos (depósito, débito, estorno)
      final extrato = await CarteiraLedgerService.listarLancamentos(cpf);
      expect(extrato.length, 3);
    });
  });

  group('CheckoutUnificadoService e SelecaoCarrinhoHelper — Multi-loja', () {
    test('Compra de 2 lojas com cupom de loja + cupom global, rateio exato e estorno parcial', () async {
      const cpf = '55544433322';
      final agora = DateTime.now().toUtc();

      await CarteiraLedgerService.depositarSandbox(
        cpfTitular: cpf,
        valorCentavos: 50000,
        chaveIdempotencia: 'dep_multi',
      );

      await CuponsService.salvarCupom(
        CupomDesconto(
          id: 'cp_l1',
          codigo: 'PADARIA5',
          escopo: EscopoCupom.loja,
          lojaId: 'l1',
          tipo: TipoDescontoCupom.valorFixoCentavos,
          valor: 500, // R$ 5,00
          atualizadaEm: agora,
        ),
      );
      await CuponsService.salvarCupom(
        CupomDesconto(
          id: 'cp_glob',
          codigo: 'NOUS10',
          escopo: EscopoCupom.global,
          tipo: TipoDescontoCupom.percentualBps,
          valor: 1000, // 10%
          atualizadaEm: agora,
        ),
      );

      final grupos = [
        GrupoLojaCheckoutInput(
          lojaId: 'l1',
          nomeLoja: 'Padaria do Bairro',
          itens: [_item(id: 'p1', nome: 'Cesta Pães', preco: 65.00)],
          cupomLojaCodigo: 'PADARIA5',
        ),
        GrupoLojaCheckoutInput(
          lojaId: 'l2',
          nomeLoja: 'Mercado Solidário',
          itens: [_item(id: 'm1', nome: 'Arroz Orgânico', preco: 40.00)],
        ),
      ];

      // Subtotal l1 = 6500 - 500 = 6000; l2 = 4000; base global = 10000; 10% = 1000 -> total 9000
      final res = await CheckoutUnificadoService.finalizarCheckout(
        cpfComprador: cpf,
        grupos: grupos,
        metodoPagamento: MetodoPagamentoCheckout.carteiraNous,
        chaveIdempotencia: 'chk_multi_1',
        cupomGlobalCodigo: 'NOUS10',
        enderecoEntrega: 'Rua da Liberdade, 100',
      );

      expect(res.sucesso, isTrue);
      final chk = res.checkout!;
      expect(chk.status, StatusCheckoutUnificado.pago);
      expect(chk.subtotalTotalCentavos, 10500);
      expect(chk.descontosLojaTotalCentavos, 500);
      expect(chk.descontoGlobalCentavos, 1000);
      expect(chk.totalFinalCentavos, 9000);
      // Soma dos rateios bate no centavo exato
      final somaRateio = chk.subpedidos
          .fold<int>(0, (s, sub) => s + sub.descontoGlobalRateadoCentavos);
      expect(somaRateio, 1000);
      expect(await CarteiraLedgerService.obterSaldoCentavos(cpf), 41000);

      // Falha parcial: Mercado Solidário ficou sem estoque -> estorna só o subpedido dele (3600)
      final subL2 = chk.subpedidos.firstWhere((s) => s.lojaId == 'l2');
      final resEst = await CheckoutUnificadoService.cancelarSubpedidoComEstorno(
        checkoutId: chk.id,
        subpedidoId: subL2.id,
        motivo: 'Sem estoque',
      );
      expect(resEst.sucesso, isTrue);
      expect(
        resEst.checkout!.status,
        StatusCheckoutUnificado.parcialmenteCancelado,
      );
      // Padaria continua paga!
      final subL1Atual =
          resEst.checkout!.subpedidos.firstWhere((s) => s.lojaId == 'l1');
      expect(subL1Atual.status, StatusSubpedidoCheckout.pago);
      expect(await CarteiraLedgerService.obterSaldoCentavos(cpf), 44600);
    });

    test('SelecaoCarrinhoHelper calcula corretamente apenas itens marcados', () {
      final itemA = _item(id: 'a', nome: 'Item A', preco: 10.0, quantidade: 2);
      final itemB = _item(id: 'b', nome: 'Item B', preco: 30.0, quantidade: 1);
      final carrinhos = [
        CarrinhoPendenteLoja(lojaId: 'l1', loja: null, itens: [itemA, itemB]),
      ];

      final somenteA = {SelecaoCarrinhoHelper.chaveItem('l1', itemA)};
      final resumo = SelecaoCarrinhoHelper.calcularResumo(
        carrinhos: carrinhos,
        chavesSelecionadas: somenteA,
      );
      expect(resumo.totalLojasSelecionadas, 1);
      expect(resumo.totalItensSelecionados, 2);
      expect(resumo.subtotalCentavos, 2000);
      expect(resumo.totalFinalCentavos, 2000);
      expect(
        SelecaoCarrinhoHelper.tudoSelecionado(carrinhos, somenteA),
        isFalse,
      );
    });
  });
}
