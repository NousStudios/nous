import 'dart:convert';

import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/features/banco/models/transacao_pagamento.dart';
import 'package:nous/src/features/banco/services/carteira_ledger_service.dart';
import 'package:nous/src/features/banco/services/dinheiro_centavos_helper.dart';
import 'package:nous/src/features/banco/services/provedor_pagamento_service.dart';
import 'package:nous/src/features/compras/models/checkout_unificado.dart';
import 'package:nous/src/features/compras/models/cupom_desconto.dart';
import 'package:nous/src/features/compras/services/carrinho_compras_service.dart';
import 'package:nous/src/features/compras/services/cupons_service.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/services/compras_usuario_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Dados de entrada de uma loja selecionada para o Checkout Unificado.
class GrupoLojaCheckoutInput {
  final String lojaId;
  final String nomeLoja;
  final List<ItemVendido> itens;
  final String? cupomLojaCodigo;
  final int freteCentavos;

  const GrupoLojaCheckoutInput({
    required this.lojaId,
    required this.nomeLoja,
    required this.itens,
    this.cupomLojaCodigo,
    this.freteCentavos = 0,
  });
}

/// Resultado da criação/finalização do Checkout Unificado.
class ResultadoCheckoutUnificado {
  final bool sucesso;
  final CheckoutUnificado? checkout;
  final TransacaoPagamento? transacao;
  final bool duplicadoIdempotente;
  final String erro;

  const ResultadoCheckoutUnificado({
    required this.sucesso,
    this.checkout,
    this.transacao,
    this.duplicadoIdempotente = false,
    this.erro = '',
  });
}

/// Motor soberano do Checkout Unificado Multi-Loja (Pedido Pai -> N Subpedidos).
class CheckoutUnificadoService {
  CheckoutUnificadoService._();

  static const String tabelaCheckouts = 'checkouts_unificados';

  static String _normalizarCpf(String cpf) =>
      cpf.replaceAll(RegExp(r'\D'), '');

  static Future<void> garantirTabelas([Database? dbExterno]) async {
    final db = dbExterno ?? await BancoDadosService.db;
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tabelaCheckouts (
        id TEXT PRIMARY KEY,
        cpf_comprador TEXT NOT NULL,
        chave_idempotencia TEXT NOT NULL UNIQUE,
        status TEXT NOT NULL,
        metodo_pagamento TEXT NOT NULL,
        total_final_centavos INTEGER NOT NULL,
        transacao_pagamento_id TEXT,
        dados_json TEXT NOT NULL,
        excluido INTEGER NOT NULL DEFAULT 0,
        criada_em TEXT NOT NULL,
        atualizada_em TEXT NOT NULL
      );
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_checkouts_cpf
      ON $tabelaCheckouts (cpf_comprador, excluido, criada_em DESC);
    ''');
  }

  /// Calcula em centavos o subtotal de uma lista de itens validando quantidade/preço.
  static int calcularSubtotalItensCentavos(List<ItemVendido> itens) {
    int soma = 0;
    for (final item in itens) {
      if (item.quantidade <= 0) continue;
      final unit = DinheiroCentavosHelper.deDouble(item.precoUnitario);
      if (unit < 0) continue;
      soma += unit * item.quantidade;
    }
    return soma;
  }

  /// Busca um checkout pelo ID.
  static Future<CheckoutUnificado?> buscarPorId(String id) async {
    final db = await BancoDadosService.db;
    await garantirTabelas(db);
    final rows = await db.query(
      tabelaCheckouts,
      where: 'id = ? AND excluido = 0',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final jsonStr = rows.first['dados_json']?.toString() ?? '';
    if (jsonStr.isEmpty) return null;
    return CheckoutUnificado.fromJson(
      jsonDecode(jsonStr) as Map<String, dynamic>,
    );
  }

  /// Busca um checkout pela chave de idempotência.
  static Future<CheckoutUnificado?> buscarPorIdempotencia(String chave) async {
    final db = await BancoDadosService.db;
    await garantirTabelas(db);
    final rows = await db.query(
      tabelaCheckouts,
      where: 'chave_idempotencia = ? AND excluido = 0',
      whereArgs: [chave.trim()],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final jsonStr = rows.first['dados_json']?.toString() ?? '';
    if (jsonStr.isEmpty) return null;
    return CheckoutUnificado.fromJson(
      jsonDecode(jsonStr) as Map<String, dynamic>,
    );
  }

  /// Lista checkouts unificados de um CPF (paginado, pronto para Servidor Mãe).
  static Future<List<CheckoutUnificado>> listarPorCpf(
    String cpf, {
    int limite = 30,
    int offset = 0,
  }) async {
    final cpfLimpo = _normalizarCpf(cpf);
    if (cpfLimpo.isEmpty) return const [];
    final db = await BancoDadosService.db;
    await garantirTabelas(db);
    final rows = await db.query(
      tabelaCheckouts,
      where: 'cpf_comprador = ? AND excluido = 0',
      whereArgs: [cpfLimpo],
      orderBy: 'criada_em DESC',
      limit: limite.clamp(1, 100),
      offset: offset < 0 ? 0 : offset,
    );
    return rows
        .map((r) => r['dados_json']?.toString() ?? '')
        .where((s) => s.isNotEmpty)
        .map((s) =>
            CheckoutUnificado.fromJson(jsonDecode(s) as Map<String, dynamic>))
        .toList();
  }

  static Future<void> _salvarCheckout(CheckoutUnificado checkout) async {
    final db = await BancoDadosService.db;
    await garantirTabelas(db);
    await db.insert(
      tabelaCheckouts,
      {
        'id': checkout.id,
        'cpf_comprador': _normalizarCpf(checkout.cpfComprador),
        'chave_idempotencia': checkout.chaveIdempotencia,
        'status': checkout.status.name,
        'metodo_pagamento': checkout.metodoPagamento.name,
        'total_final_centavos': checkout.totalFinalCentavos,
        'transacao_pagamento_id': checkout.transacaoPagamentoId,
        'dados_json': jsonEncode(checkout.toJson()),
        'excluido': checkout.excluido ? 1 : 0,
        'criada_em': checkout.criadaEm.toUtc().toIso8601String(),
        'atualizada_em': checkout.atualizadaEm.toUtc().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Finaliza uma compra unificada de 1 ou mais lojas com validação completa
  /// de cupons, rateio exato em centavos, idempotência e cobrança segura.
  static Future<ResultadoCheckoutUnificado> finalizarCheckout({
    required String cpfComprador,
    required List<GrupoLojaCheckoutInput> grupos,
    required MetodoPagamentoCheckout metodoPagamento,
    required String chaveIdempotencia,
    String? cupomGlobalCodigo,
    String enderecoEntrega = '',
    String observacao = '',
    ProvedorPagamentoService provedor = const ProvedorPagamentoSandboxLocal(),
    PdvProvider? pdvParaLimparCarrinho,
  }) async {
    final chave = chaveIdempotencia.trim();
    final cpfLimpo = _normalizarCpf(cpfComprador);

    if (chave.isEmpty) {
      return const ResultadoCheckoutUnificado(
        sucesso: false,
        erro: 'Chave de idempotência obrigatória.',
      );
    }

    // 1. Idempotência: se o mesmo checkout já foi criado, devolve o existente
    final existente = await buscarPorIdempotencia(chave);
    if (existente != null) {
      final txExistente = existente.transacaoPagamentoId != null
          ? await CarteiraLedgerService.buscarTransacaoPorId(
              existente.transacaoPagamentoId!,
            )
          : null;
      return ResultadoCheckoutUnificado(
        sucesso: true,
        checkout: existente,
        transacao: txExistente,
        duplicadoIdempotente: true,
      );
    }

    final gruposValidos = grupos.where((g) => g.itens.isNotEmpty).toList();
    if (gruposValidos.isEmpty) {
      return const ResultadoCheckoutUnificado(
        sucesso: false,
        erro: 'Selecione ao menos um item para finalizar a compra.',
      );
    }

    final agora = DateTime.now().toUtc();
    final checkoutId = 'chk_${agora.microsecondsSinceEpoch}_${chave.hashCode.abs()}';

    // 2. Valida subtotais e cupons individuais por loja
    final subpedidosBase = <SubpedidoCheckout>[];
    final cuponsLojaUsados = <({CupomDesconto cupom, int desconto})>[];
    final pesosParaGlobal = <int>[];

    for (final grupo in gruposValidos) {
      final subtotal = calcularSubtotalItensCentavos(grupo.itens);
      if (subtotal <= 0) {
        return ResultadoCheckoutUnificado(
          sucesso: false,
          erro: 'A loja "${grupo.nomeLoja}" possui apenas itens sem preço válido.',
        );
      }

      int descontoLoja = 0;
      String? codLojaAplicado;
      final codRaw = grupo.cupomLojaCodigo?.trim() ?? '';
      if (codRaw.isNotEmpty) {
        final validacao = await CuponsService.validarCupom(
          codigo: codRaw,
          subtotalCentavos: subtotal,
          escopoEsperado: EscopoCupom.loja,
          lojaId: grupo.lojaId,
          cpfUsuario: cpfLimpo,
          agora: agora,
        );
        if (!validacao.valido || validacao.cupom == null) {
          return ResultadoCheckoutUnificado(
            sucesso: false,
            erro: 'Cupom da loja "${grupo.nomeLoja}": ${validacao.erro}',
          );
        }
        descontoLoja = validacao.descontoCentavos;
        codLojaAplicado = validacao.cupom!.codigoNormalizado;
        cuponsLojaUsados.add((cupom: validacao.cupom!, desconto: descontoLoja));
      }

      final liquidoAntesGlobal = (subtotal - descontoLoja).clamp(0, subtotal);
      pesosParaGlobal.add(liquidoAntesGlobal);

      subpedidosBase.add(
        SubpedidoCheckout(
          id: 'sub_${checkoutId}_${grupo.lojaId}',
          lojaId: grupo.lojaId,
          nomeLoja: grupo.nomeLoja,
          itens: grupo.itens,
          subtotalCentavos: subtotal,
          cupomLojaCodigo: codLojaAplicado,
          descontoLojaCentavos: descontoLoja,
          freteCentavos: grupo.freteCentavos < 0 ? 0 : grupo.freteCentavos,
        ),
      );
    }

    // 3. Valida cupom global do Nous e rateia proporcionalmente ao centavo exato
    final baseElegivelGlobal = pesosParaGlobal.fold<int>(0, (s, p) => s + p);
    int descontoGlobal = 0;
    CupomDesconto? cupomGlobalAplicado;

    final codGlobalRaw = cupomGlobalCodigo?.trim() ?? '';
    if (codGlobalRaw.isNotEmpty) {
      final validacaoGlobal = await CuponsService.validarCupom(
        codigo: codGlobalRaw,
        subtotalCentavos: baseElegivelGlobal,
        escopoEsperado: EscopoCupom.global,
        cpfUsuario: cpfLimpo,
        agora: agora,
      );
      if (!validacaoGlobal.valido || validacaoGlobal.cupom == null) {
        return ResultadoCheckoutUnificado(
          sucesso: false,
          erro: 'Cupom Nous: ${validacaoGlobal.erro}',
        );
      }
      cupomGlobalAplicado = validacaoGlobal.cupom;
      descontoGlobal = validacaoGlobal.descontoCentavos;
    }

    final rateios = DinheiroCentavosHelper.ratearProporcionalmente(
      totalCentavos: descontoGlobal,
      pesos: pesosParaGlobal,
    );

    final subpedidos = <SubpedidoCheckout>[
      for (int i = 0; i < subpedidosBase.length; i++)
        subpedidosBase[i].copyWith(descontoGlobalRateadoCentavos: rateios[i]),
    ];

    final checkoutInicial = CheckoutUnificado(
      id: checkoutId,
      cpfComprador: cpfLimpo,
      subpedidos: subpedidos,
      cupomGlobalCodigo: cupomGlobalAplicado?.codigoNormalizado,
      descontoGlobalCentavos: descontoGlobal,
      metodoPagamento: metodoPagamento,
      status: StatusCheckoutUnificado.aguardandoPagamento,
      chaveIdempotencia: chave,
      enderecoEntrega: enderecoEntrega.trim(),
      observacao: observacao.trim(),
      criadaEm: agora,
      atualizadaEm: agora,
    );

    // 4. Processa o pagamento através do contrato ProvedorPagamentoService
    final resPag = await provedor.iniciarCobranca(
      checkoutId: checkoutId,
      cpfPagador: cpfLimpo,
      valorCentavos: checkoutInicial.totalFinalCentavos,
      metodo: metodoPagamento,
      chaveIdempotencia: 'pag_$chave',
      descricao:
          'Compra unificada (${subpedidos.length} ${subpedidos.length == 1 ? 'loja' : 'lojas'})',
    );

    if (!resPag.sucesso || resPag.transacao == null) {
      return ResultadoCheckoutUnificado(
        sucesso: false,
        transacao: resPag.transacao,
        erro: resPag.erro.isNotEmpty
            ? resPag.erro
            : 'Não foi possível concluir o pagamento.',
      );
    }

    final pagoAgora =
        resPag.transacao!.status == StatusTransacaoPagamento.confirmado;
    final subpedidosFinais = pagoAgora
        ? subpedidos
            .map((s) => s.copyWith(status: StatusSubpedidoCheckout.pago))
            .toList()
        : subpedidos;

    final checkoutFinal = checkoutInicial.copyWith(
      subpedidos: subpedidosFinais,
      status: pagoAgora
          ? StatusCheckoutUnificado.pago
          : StatusCheckoutUnificado.aguardandoPagamento,
      transacaoPagamentoId: resPag.transacao!.id,
      atualizadaEm: DateTime.now().toUtc(),
    );

    await _salvarCheckout(checkoutFinal);

    // 5. Registra o uso dos cupons apenas após checkout salvo com sucesso
    for (final itemCupom in cuponsLojaUsados) {
      await CuponsService.registrarUso(
        cupom: itemCupom.cupom,
        cpfUsuario: cpfLimpo,
        checkoutId: checkoutId,
        descontoCentavos: itemCupom.desconto,
      );
    }
    if (cupomGlobalAplicado != null && descontoGlobal > 0) {
      await CuponsService.registrarUso(
        cupom: cupomGlobalAplicado,
        cpfUsuario: cpfLimpo,
        checkoutId: checkoutId,
        descontoCentavos: descontoGlobal,
      );
    }

    // 6. Remove apenas os itens comprados do carrinho (preserva itens não marcados!)
    if (pdvParaLimparCarrinho != null) {
      await _removerItensCompradosDoCarrinho(
        pdvParaLimparCarrinho,
        gruposValidos,
        cpfLimpo,
      );
    }

    return ResultadoCheckoutUnificado(
      sucesso: true,
      checkout: checkoutFinal,
      transacao: resPag.transacao,
    );
  }

  /// Cancela um único subpedido (ex.: falta de estoque em 1 das 3 lojas) e
  /// estorna **apenas o valor líquido daquele subpedido**, mantendo as demais lojas intactas.
  static Future<ResultadoCheckoutUnificado> cancelarSubpedidoComEstorno({
    required String checkoutId,
    required String subpedidoId,
    required String motivo,
    ProvedorPagamentoService provedor = const ProvedorPagamentoSandboxLocal(),
  }) async {
    final checkout = await buscarPorId(checkoutId);
    if (checkout == null) {
      return const ResultadoCheckoutUnificado(
        sucesso: false,
        erro: 'Checkout não encontrado.',
      );
    }

    final idx = checkout.subpedidos.indexWhere((s) => s.id == subpedidoId);
    if (idx < 0) {
      return const ResultadoCheckoutUnificado(
        sucesso: false,
        erro: 'Subpedido não encontrado neste checkout.',
      );
    }

    final sub = checkout.subpedidos[idx];
    if (sub.status == StatusSubpedidoCheckout.cancelado) {
      return ResultadoCheckoutUnificado(sucesso: true, checkout: checkout);
    }

    int valorEstornado = 0;
    TransacaoPagamento? txAtualizada;

    if (checkout.transacaoPagamentoId != null &&
        sub.status == StatusSubpedidoCheckout.pago &&
        sub.totalCentavos > 0) {
      final resEstorno = await provedor.estornar(
        transacaoId: checkout.transacaoPagamentoId!,
        valorEstornoCentavos: sub.totalCentavos,
        chaveIdempotencia: 'est_${checkoutId}_$subpedidoId',
        motivo: 'Estorno loja "${sub.nomeLoja}": $motivo',
      );
      if (!resEstorno.sucesso) {
        return ResultadoCheckoutUnificado(
          sucesso: false,
          erro: resEstorno.erro,
        );
      }
      valorEstornado = sub.totalCentavos;
      txAtualizada = resEstorno.transacao;
    }

    final novosSubs = List<SubpedidoCheckout>.from(checkout.subpedidos);
    novosSubs[idx] = sub.copyWith(
      status: StatusSubpedidoCheckout.cancelado,
      motivoCancelamento: motivo.trim(),
      valorEstornadoCentavos: valorEstornado,
    );

    final todosCancelados =
        novosSubs.every((s) => s.status == StatusSubpedidoCheckout.cancelado);
    final novoStatus = todosCancelados
        ? StatusCheckoutUnificado.cancelado
        : StatusCheckoutUnificado.parcialmenteCancelado;

    final atualizado = checkout.copyWith(
      subpedidos: novosSubs,
      status: novoStatus,
      atualizadaEm: DateTime.now().toUtc(),
    );
    await _salvarCheckout(atualizado);

    return ResultadoCheckoutUnificado(
      sucesso: true,
      checkout: atualizado,
      transacao: txAtualizada,
    );
  }

  static Future<void> _removerItensCompradosDoCarrinho(
    PdvProvider pdv,
    List<GrupoLojaCheckoutInput> grupos,
    String cpfComprador,
  ) async {
    final carrinhosAtuais =
        await ComprasUsuarioService.carregarCarrinhosPendentes(
      pdv,
      cpfUsuario: cpfComprador,
    );
    for (final grupo in grupos) {
      final carrinho =
          carrinhosAtuais.where((c) => c.lojaId == grupo.lojaId).firstOrNull;
      if (carrinho == null) continue;
      final restantes = List<ItemVendido>.from(carrinho.itens);
      for (final comprado in grupo.itens) {
        final idx = restantes.indexWhere(
          (i) =>
              i.itemId == comprado.itemId &&
              i.varianteNome == comprado.varianteNome,
        );
        if (idx >= 0) {
          restantes.removeAt(idx);
        }
      }
      await ComprasUsuarioService.salvarCarrinhoPendente(
        grupo.lojaId,
        restantes,
        cpfUsuario: cpfComprador,
      );
    }
    await CarrinhoComprasService.sincronizarContagemTotal(
      pdv,
      cpfUsuario: cpfComprador,
    );
  }
}
