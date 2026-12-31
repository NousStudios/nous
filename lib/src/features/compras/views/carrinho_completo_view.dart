import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/custom_app_bar.dart';
import 'package:nous/src/core/widgets/dialog_padrao_nous.dart';
import 'package:nous/src/core/widgets/themed_text_field.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/banco/services/carteira_ledger_service.dart';
import 'package:nous/src/features/banco/services/dinheiro_centavos_helper.dart';
import 'package:nous/src/features/busca/views/busca_mapa_view.dart';
import 'package:nous/src/features/compras/models/cupom_desconto.dart';
import 'package:nous/src/features/compras/services/carrinho_compras_service.dart';
import 'package:nous/src/features/compras/services/checkout_unificado_service.dart';
import 'package:nous/src/features/compras/services/cupons_service.dart';
import 'package:nous/src/features/compras/services/selecao_carrinho_helper.dart';
import 'package:nous/src/features/compras/views/checkout_fluxo_view.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/services/compras_usuario_service.dart';
import 'package:nous/src/features/pdv/views/vitrine_loja_view.dart';
import 'package:nous/src/features/pdv/views/widgets/compras/secao_carrinho_compras_widget.dart';

/// Tela dedicada exibindo exclusivamente todos os itens do carrinho.
class CarrinhoCompletoView extends StatefulWidget {
  const CarrinhoCompletoView({super.key});

  @override
  State<CarrinhoCompletoView> createState() => _CarrinhoCompletoViewState();
}

class _CarrinhoCompletoViewState extends State<CarrinhoCompletoView> {
  bool _carregando = true;
  bool _selecaoInicializada = false;
  int _saldoBrlCentavos = 0;
  List<CarrinhoPendenteLoja> _carrinhos = [];
  Set<String> _chavesSelecionadas = {};
  final Map<String, String> _cuponsAplicadosLoja = {};
  final Map<String, int> _descontosPorLojaCentavos = {};
  String? _cupomGlobalAplicado;
  int _descontoGlobalCentavos = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _carregarDados());
  }

  Future<void> _carregarDados() async {
    if (!mounted) return;
    final auth = context.read<AuthProvider>();
    final pdv = context.read<PdvProvider>();
    final cpf = auth.contaAtual?.cpf ?? auth.cpf;

    final cpfCarrinho = auth.modoVisitante ? null : cpf;
    final carrinhos = await ComprasUsuarioService.carregarCarrinhosPendentes(
      pdv,
      cpfUsuario: cpfCarrinho,
    );
    await CarrinhoComprasService.sincronizarContagemTotal(
      pdv,
      cpfUsuario: cpfCarrinho,
    );
    final saldo = auth.modoVisitante
        ? 0
        : await CarteiraLedgerService.obterSaldoCentavos(cpf);

    final todasChaves = SelecaoCarrinhoHelper.selecionarTudo(carrinhos);
    final novaSelecao = _selecaoInicializada
        ? _chavesSelecionadas.intersection(todasChaves)
        : todasChaves;

    if (!mounted) return;
    setState(() {
      _carrinhos = carrinhos;
      _saldoBrlCentavos = saldo;
      _chavesSelecionadas = novaSelecao;
      _selecaoInicializada = true;
      _carregando = false;
    });
    await _recalcularCuponsAplicados();
  }

  Future<void> _recalcularCuponsAplicados() async {
    final auth = context.read<AuthProvider>();
    final cpf = auth.contaAtual?.cpf ?? auth.cpf;
    final novosDescontos = <String, int>{};
    final lojasRemover = <String>[];

    for (final entry in _cuponsAplicadosLoja.entries) {
      final carrinho =
          _carrinhos.where((c) => c.lojaId == entry.key).firstOrNull;
      if (carrinho == null) {
        lojasRemover.add(entry.key);
        continue;
      }
      final itensSel = carrinho.itens
          .where((i) => _chavesSelecionadas
              .contains(SelecaoCarrinhoHelper.chaveItem(carrinho.lojaId, i)))
          .toList();
      final sub = CheckoutUnificadoService.calcularSubtotalItensCentavos(
        itensSel,
      );
      if (sub <= 0) {
        novosDescontos[entry.key] = 0;
        continue;
      }
      final val = await CuponsService.validarCupom(
        codigo: entry.value,
        subtotalCentavos: sub,
        escopoEsperado: EscopoCupom.loja,
        lojaId: entry.key,
        cpfUsuario: cpf,
      );
      if (val.valido) {
        novosDescontos[entry.key] = val.descontoCentavos;
      } else {
        lojasRemover.add(entry.key);
      }
    }

    int descGlobal = 0;
    String? codGlobal = _cupomGlobalAplicado;
    if (codGlobal != null) {
      final resumoSemGlobal = SelecaoCarrinhoHelper.calcularResumo(
        carrinhos: _carrinhos,
        chavesSelecionadas: _chavesSelecionadas,
        descontosPorLojaCentavos: novosDescontos,
      );
      final base = (resumoSemGlobal.subtotalCentavos -
              resumoSemGlobal.descontosLojaCentavos)
          .clamp(0, resumoSemGlobal.subtotalCentavos);
      final valGlobal = await CuponsService.validarCupom(
        codigo: codGlobal,
        subtotalCentavos: base,
        escopoEsperado: EscopoCupom.global,
        cpfUsuario: cpf,
      );
      if (valGlobal.valido) {
        descGlobal = valGlobal.descontoCentavos;
      } else {
        codGlobal = null;
      }
    }

    if (!mounted) return;
    setState(() {
      for (final id in lojasRemover) {
        _cuponsAplicadosLoja.remove(id);
      }
      _descontosPorLojaCentavos
        ..clear()
        ..addAll(novosDescontos);
      _cupomGlobalAplicado = codGlobal;
      _descontoGlobalCentavos = descGlobal;
    });
  }

  Future<void> _alterarQuantidade(
    CarrinhoPendenteLoja carrinho,
    ItemVendido item,
    int novaQuantidade,
  ) async {
    final auth = context.read<AuthProvider>();
    final cpfCarrinho = auth.modoVisitante ? null : (auth.contaAtual?.cpf ?? auth.cpf);
    final pdv = context.read<PdvProvider>();
    await CarrinhoComprasService.atualizarQuantidadeItem(
      pdv: pdv,
      lojaId: carrinho.lojaId,
      itemId: item.itemId,
      varianteNome: item.varianteNome,
      novaQuantidade: novaQuantidade,
      cpfUsuario: cpfCarrinho,
    );
    await _carregarDados();
  }

  Future<void> _confirmarLimparCarrinho(
    CarrinhoPendenteLoja carrinho,
    AppTheme theme,
  ) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: theme.cardBackgroundColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: theme.borderColor),
        ),
        title: Text(
          'Limpar carrinho?',
          style: theme.getTextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: theme.dangerColor,
          ),
        ),
        content: Text(
          'Todos os itens de "${carrinho.loja?.nome ?? 'esta loja'}" serão removidos do seu carrinho.',
          style: theme.getTextStyle(
            fontSize: 13,
            color: theme.secondaryTextColor,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              'Cancelar',
              style: theme.getTextStyle(color: theme.secondaryTextColor),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              'Limpar',
              style: theme.getTextStyle(
                color: theme.dangerColor,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
    if (confirmar != true || !mounted) return;
    final auth = context.read<AuthProvider>();
    final cpfCarrinho = auth.modoVisitante ? null : (auth.contaAtual?.cpf ?? auth.cpf);
    final pdv = context.read<PdvProvider>();
    await CarrinhoComprasService.limparCarrinhoLoja(
      pdv: pdv,
      lojaId: carrinho.lojaId,
      cpfUsuario: cpfCarrinho,
    );
    await _carregarDados();
  }

  Future<void> _abrirDialogoCupom({
    required AppTheme theme,
    required EscopoCupom escopo,
    CarrinhoPendenteLoja? carrinho,
  }) async {
    final ctrl = TextEditingController();
    String erroLocal = '';
    final auth = context.read<AuthProvider>();
    final cpf = auth.contaAtual?.cpf ?? auth.cpf;

    final resultado = await showDialog<({String codigo, int desconto})>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDlg) => DialogPadraoNous(
          theme: theme,
          maxWidth: 400,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                escopo == EscopoCupom.global
                    ? 'Cupom Nous'
                    : 'Cupom • ${carrinho?.loja?.nome ?? 'Loja'}',
                style: theme.getTextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: theme.textColor,
                ),
              ),
              const SizedBox(height: 10),
              ThemedTextField(
                controller: ctrl,
                theme: theme,
                label: 'Código do cupom',
              ),
              if (erroLocal.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  erroLocal,
                  style: theme.getTextStyle(
                    fontSize: 12,
                    color: theme.dangerColor,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: Text(
                      'Cancelar',
                      style: theme.getTextStyle(color: theme.secondaryTextColor),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: theme.buttonColor,
                      foregroundColor: theme.buttonTextColor,
                    ),
                    onPressed: () async {
                      int baseCentavos = 0;
                      if (escopo == EscopoCupom.loja && carrinho != null) {
                        final itensSel = carrinho.itens
                            .where((i) => _chavesSelecionadas.contains(
                                SelecaoCarrinhoHelper.chaveItem(
                                    carrinho.lojaId, i)))
                            .toList();
                        baseCentavos = CheckoutUnificadoService
                            .calcularSubtotalItensCentavos(itensSel);
                      } else {
                        final r = SelecaoCarrinhoHelper.calcularResumo(
                          carrinhos: _carrinhos,
                          chavesSelecionadas: _chavesSelecionadas,
                          descontosPorLojaCentavos: _descontosPorLojaCentavos,
                        );
                        baseCentavos = (r.subtotalCentavos -
                                r.descontosLojaCentavos)
                            .clamp(0, r.subtotalCentavos);
                      }

                      final val = await CuponsService.validarCupom(
                        codigo: ctrl.text,
                        subtotalCentavos: baseCentavos,
                        escopoEsperado: escopo,
                        lojaId: carrinho?.lojaId,
                        cpfUsuario: cpf,
                      );
                      if (!ctx.mounted) return;
                      if (!val.valido || val.cupom == null) {
                        setStateDlg(() => erroLocal = val.erro);
                        return;
                      }
                      Navigator.of(ctx).pop((
                        codigo: val.cupom!.codigoNormalizado,
                        desconto: val.descontoCentavos,
                      ));
                    },
                    child: Text(
                      'Aplicar',
                      style: theme.getTextStyle(
                        fontWeight: FontWeight.bold,
                        color: theme.buttonTextColor,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    ctrl.dispose();

    if (resultado == null || !mounted) return;
    setState(() {
      if (escopo == EscopoCupom.loja && carrinho != null) {
        _cuponsAplicadosLoja[carrinho.lojaId] = resultado.codigo;
        _descontosPorLojaCentavos[carrinho.lojaId] = resultado.desconto;
      } else {
        _cupomGlobalAplicado = resultado.codigo;
        _descontoGlobalCentavos = resultado.desconto;
      }
    });
  }

  Future<void> _abrirCheckoutUnificado(AppTheme theme) async {
    final auth = context.read<AuthProvider>();
    final pdv = context.read<PdvProvider>();
    final cpf = auth.contaAtual?.cpf ?? auth.cpf;

    final grupos = SelecaoCarrinhoHelper.montarGruposSelecionados(
      carrinhos: _carrinhos,
      chavesSelecionadas: _chavesSelecionadas,
      cuponsPorLoja: _cuponsAplicadosLoja,
    );
    if (grupos.isEmpty) return;

    final resumo = SelecaoCarrinhoHelper.calcularResumo(
      carrinhos: _carrinhos,
      chavesSelecionadas: _chavesSelecionadas,
      descontosPorLojaCentavos: _descontosPorLojaCentavos,
      descontoGlobalCentavos: _descontoGlobalCentavos,
    );

    final resultado = await Navigator.of(context).push<ResultadoCheckoutUnificado>(
      PageRouteBuilder<ResultadoCheckoutUnificado>(
        transitionDuration: const Duration(milliseconds: 280),
        pageBuilder: (_, _, _) => CheckoutFluxoView(
          cpfComprador: cpf,
          grupos: grupos,
          resumo: resumo,
          saldoCarteiraCentavos: _saldoBrlCentavos,
          cupomGlobalCodigo: _cupomGlobalAplicado,
          pdv: pdv,
        ),
        transitionsBuilder: (_, anim, _, child) => SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(1.0, 0.0),
            end: Offset.zero,
          ).animate(CurvedAnimation(parent: anim, curve: Curves.easeOutCubic)),
          child: child,
        ),
      ),
    );

    if (resultado == null || !resultado.sucesso || !mounted) return;

    setState(() {
      _cupomGlobalAplicado = null;
      _descontoGlobalCentavos = 0;
      for (final g in grupos) {
        _cuponsAplicadosLoja.remove(g.lojaId);
        _descontosPorLojaCentavos.remove(g.lojaId);
      }
    });

    await _carregarDados();
    if (!mounted) return;

    final chk = resultado.checkout!;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Compra registrada (${chk.subpedidos.length} ${chk.subpedidos.length == 1 ? 'loja' : 'lojas'}) • Total ${DinheiroCentavosHelper.formatarBrl(chk.totalFinalCentavos)}',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final resumo = SelecaoCarrinhoHelper.calcularResumo(
      carrinhos: _carrinhos,
      chavesSelecionadas: _chavesSelecionadas,
      descontosPorLojaCentavos: _descontosPorLojaCentavos,
      descontoGlobalCentavos: _descontoGlobalCentavos,
    );

    return ValueListenableBuilder<AppTheme>(
      valueListenable: ThemeController.currentTheme,
      builder: (context, theme, _) {
        return Scaffold(
          backgroundColor: theme.backgroundColor,
          appBar: const CustomAppBar(
            title: 'Meu Carrinho',
            showBackButton: true,
          ),
          body: _carregando
              ? Center(
                  child: CircularProgressIndicator(color: theme.textColor),
                )
              : Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 600),
                    child: RefreshIndicator(
                      color: theme.textColor,
                      onRefresh: _carregarDados,
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
                        children: [
                          SecaoCarrinhoComprasWidget(
                            theme: theme,
                            carrinhos: _carrinhos,
                            chavesSelecionadas: _chavesSelecionadas,
                            resumo: resumo,
                            cuponsAplicadosLoja: _cuponsAplicadosLoja,
                            descontosPorLojaCentavos: _descontosPorLojaCentavos,
                            cupomGlobalAplicado: _cupomGlobalAplicado,
                            onExplorarProdutos: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => const BuscaMapaView(),
                                ),
                              );
                            },
                            onContinuarCompra: (c) {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) =>
                                      VitrineLojaView(lojaId: c.lojaId),
                                ),
                              );
                            },
                            onLimparCarrinho: (c) =>
                                _confirmarLimparCarrinho(c, theme),
                            onAlterarQuantidade: _alterarQuantidade,
                            onAlternarSelecionarTudo: (marcar) {
                              setState(() {
                                _chavesSelecionadas = marcar
                                    ? SelecaoCarrinhoHelper.selecionarTudo(
                                        _carrinhos,
                                      )
                                    : <String>{};
                              });
                              _recalcularCuponsAplicados();
                            },
                            onAlternarSelecionarLoja: (carrinho, marcar) {
                              setState(() {
                                for (final item in carrinho.itens) {
                                  final k = SelecaoCarrinhoHelper.chaveItem(
                                    carrinho.lojaId,
                                    item,
                                  );
                                  if (marcar) {
                                    _chavesSelecionadas.add(k);
                                  } else {
                                    _chavesSelecionadas.remove(k);
                                  }
                                }
                              });
                              _recalcularCuponsAplicados();
                            },
                            onAlternarSelecionarItem: (carrinho, item, marcar) {
                              final k = SelecaoCarrinhoHelper.chaveItem(
                                carrinho.lojaId,
                                item,
                              );
                              setState(() {
                                if (marcar) {
                                  _chavesSelecionadas.add(k);
                                } else {
                                  _chavesSelecionadas.remove(k);
                                }
                              });
                              _recalcularCuponsAplicados();
                            },
                            onAbrirCupomLoja: (c) => _abrirDialogoCupom(
                              theme: theme,
                              escopo: EscopoCupom.loja,
                              carrinho: c,
                            ),
                            onRemoverCupomLoja: (c) {
                              setState(() {
                                _cuponsAplicadosLoja.remove(c.lojaId);
                                _descontosPorLojaCentavos.remove(c.lojaId);
                              });
                              _recalcularCuponsAplicados();
                            },
                            onAbrirCupomGlobal: () => _abrirDialogoCupom(
                              theme: theme,
                              escopo: EscopoCupom.global,
                            ),
                            onRemoverCupomGlobal: () {
                              setState(() {
                                _cupomGlobalAplicado = null;
                                _descontoGlobalCentavos = 0;
                              });
                            },
                            onFinalizarSelecionados: () =>
                                _abrirCheckoutUnificado(theme),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
        );
      },
    );
  }
}
