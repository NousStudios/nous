import 'package:nous/src/features/banco/models/lancamento_carteira.dart';
import 'package:nous/src/features/banco/models/transacao_pagamento.dart';
import 'package:nous/src/features/banco/services/carteira_ledger_service.dart';

/// Contrato abstrato que desacopla o Checkout do gateway real de pagamento.
///
/// No futuro, basta plugar a implementação que conversa com o Servidor Mãe
/// (Pix/PSP homologado, Mercado Pago, Asaas, Pagar.me ou Stripe) sem refazer
/// nenhuma tela de Carrinho ou Checkout.
abstract class ProvedorPagamentoService {
  String get identificador;
  bool get ehSandbox;

  Future<ResultadoCobranca> iniciarCobranca({
    required String checkoutId,
    required String cpfPagador,
    required int valorCentavos,
    required MetodoPagamentoCheckout metodo,
    required String chaveIdempotencia,
    String descricao,
  });

  Future<ResultadoCobranca> estornar({
    required String transacaoId,
    required int valorEstornoCentavos,
    required String chaveIdempotencia,
    String motivo,
  });
}

class ResultadoCobranca {
  final bool sucesso;
  final bool duplicadoIdempotente;
  final TransacaoPagamento? transacao;
  final String erro;

  const ResultadoCobranca({
    required this.sucesso,
    this.duplicadoIdempotente = false,
    this.transacao,
    this.erro = '',
  });
}

/// Implementação local de Sandbox (não realiza cobrança bancária real).
/// Aplica todas as travas de idempotência, valor positivo e ledger atômico.
class ProvedorPagamentoSandboxLocal implements ProvedorPagamentoService {
  const ProvedorPagamentoSandboxLocal();

  @override
  String get identificador => 'nous_sandbox_local';

  @override
  bool get ehSandbox => true;

  @override
  Future<ResultadoCobranca> iniciarCobranca({
    required String checkoutId,
    required String cpfPagador,
    required int valorCentavos,
    required MetodoPagamentoCheckout metodo,
    required String chaveIdempotencia,
    String descricao = '',
  }) async {
    final cpfLimpo = cpfPagador.replaceAll(RegExp(r'\D'), '');
    final chave = chaveIdempotencia.trim();

    if (checkoutId.trim().isEmpty) {
      return const ResultadoCobranca(
        sucesso: false,
        erro: 'Identificador do checkout inválido.',
      );
    }
    if (chave.isEmpty) {
      return const ResultadoCobranca(
        sucesso: false,
        erro: 'Chave de idempotência obrigatória.',
      );
    }
    if (valorCentavos <= 0) {
      return const ResultadoCobranca(
        sucesso: false,
        erro: 'O valor do pagamento deve ser maior que zero.',
      );
    }

    // 1. Idempotência: se a mesma intenção já existe, retorna sem cobrar de novo
    final existente =
        await CarteiraLedgerService.buscarTransacaoPorIdempotencia(chave);
    if (existente != null) {
      return ResultadoCobranca(
        sucesso: existente.status != StatusTransacaoPagamento.falhou,
        duplicadoIdempotente: true,
        transacao: existente,
        erro: existente.mensagemErro,
      );
    }

    final agora = DateTime.now().toUtc();
    final txId = 'tx_${agora.microsecondsSinceEpoch}_${chave.hashCode.abs()}';

    // 2. Combinação direta com a loja (offline-first, sem débito online)
    if (metodo == MetodoPagamentoCheckout.combinarComLoja) {
      final tx = TransacaoPagamento(
        id: txId,
        checkoutId: checkoutId,
        cpfPagador: cpfLimpo,
        metodo: metodo,
        status: StatusTransacaoPagamento.pendente,
        valorCentavos: valorCentavos,
        chaveIdempotencia: chave,
        provedor: identificador,
        sandbox: true,
        criadaEm: agora,
        atualizadaEm: agora,
      );
      await CarteiraLedgerService.salvarTransacao(tx);
      return ResultadoCobranca(sucesso: true, transacao: tx);
    }

    // 3. Pix Online (estrutura preparada: gera intenção pendente sem cobrar)
    if (metodo == MetodoPagamentoCheckout.pixOnline) {
      final codigoSimulado =
          'NOUS-PIX-SANDBOX-${checkoutId.hashCode.abs()}-$valorCentavos';
      final tx = TransacaoPagamento(
        id: txId,
        checkoutId: checkoutId,
        cpfPagador: cpfLimpo,
        metodo: metodo,
        status: StatusTransacaoPagamento.pendente,
        valorCentavos: valorCentavos,
        chaveIdempotencia: chave,
        provedor: identificador,
        codigoExterno: codigoSimulado,
        copiaColaPix: codigoSimulado,
        sandbox: true,
        criadaEm: agora,
        atualizadaEm: agora,
      );
      await CarteiraLedgerService.salvarTransacao(tx);
      return ResultadoCobranca(sucesso: true, transacao: tx);
    }

    // 4. Carteira Nous: exige CPF e saldo real no ledger imutável
    if (cpfLimpo.isEmpty) {
      return const ResultadoCobranca(
        sucesso: false,
        erro: 'Entre com seu CPF para pagar usando a Carteira Nous.',
      );
    }

    final resDebito = await CarteiraLedgerService.registrarLancamento(
      cpfTitular: cpfLimpo,
      tipo: TipoLancamentoCarteira.debitoCompra,
      valorCentavos: valorCentavos,
      chaveIdempotencia: 'deb_$chave',
      checkoutId: checkoutId,
      transacaoId: txId,
      descricao: descricao.isNotEmpty
          ? descricao
          : 'Compra unificada #$checkoutId',
      sandbox: true,
    );

    if (!resDebito.sucesso) {
      final txFalha = TransacaoPagamento(
        id: txId,
        checkoutId: checkoutId,
        cpfPagador: cpfLimpo,
        metodo: metodo,
        status: StatusTransacaoPagamento.falhou,
        valorCentavos: valorCentavos,
        chaveIdempotencia: chave,
        provedor: identificador,
        mensagemErro: resDebito.erro,
        sandbox: true,
        criadaEm: agora,
        atualizadaEm: agora,
      );
      await CarteiraLedgerService.salvarTransacao(txFalha);
      return ResultadoCobranca(
        sucesso: false,
        transacao: txFalha,
        erro: resDebito.erro,
      );
    }

    final txConfirmada = TransacaoPagamento(
      id: txId,
      checkoutId: checkoutId,
      cpfPagador: cpfLimpo,
      metodo: metodo,
      status: StatusTransacaoPagamento.confirmado,
      valorCentavos: valorCentavos,
      chaveIdempotencia: chave,
      provedor: identificador,
      codigoExterno: resDebito.lancamento?.id ?? '',
      sandbox: true,
      criadaEm: agora,
      atualizadaEm: agora,
    );
    await CarteiraLedgerService.salvarTransacao(txConfirmada);
    return ResultadoCobranca(
      sucesso: true,
      duplicadoIdempotente: resDebito.duplicadoIdempotente,
      transacao: txConfirmada,
    );
  }

  @override
  Future<ResultadoCobranca> estornar({
    required String transacaoId,
    required int valorEstornoCentavos,
    required String chaveIdempotencia,
    String motivo = 'Estorno de subpedido',
  }) async {
    final res = await CarteiraLedgerService.estornarTransacao(
      transacaoId: transacaoId,
      valorEstornoCentavos: valorEstornoCentavos,
      chaveIdempotencia: chaveIdempotencia,
      motivo: motivo,
    );
    if (!res.sucesso) {
      return ResultadoCobranca(sucesso: false, erro: res.erro);
    }
    final txAtualizada =
        await CarteiraLedgerService.buscarTransacaoPorId(transacaoId);
    return ResultadoCobranca(
      sucesso: true,
      duplicadoIdempotente: res.duplicadoIdempotente,
      transacao: txAtualizada,
    );
  }
}
