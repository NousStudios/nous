import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:nous/src/core/controllers/navegacao_universal_controller.dart';
import 'package:nous/src/core/services/guarda_acao_ui.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/views/casca_navegacao_universal_view.dart';
import 'package:nous/src/core/widgets/nav_bar/slot_duplo_giratorio_widget.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/compras/services/carrinho_compras_service.dart';
import 'package:nous/src/features/compras/services/helpers/efeito_pacote_carrinho_helper.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';

class _ItemSlotDuplo {
  final IconData icone0;
  final IconData icone1;
  final String label0;
  final String label1;

  const _ItemSlotDuplo({
    required this.icone0,
    required this.icone1,
    required this.label0,
    required this.label1,
  });
}

/// Barra de navegação flutuante universal do SuperApp Nous.
/// Cada um dos 5 botões é duplo e gira em tambor 3D ao arrastar verticalmente
/// ou usar a rodinha do mouse. Quando `emCasca == true`, permanece estática e
/// sobreposta às telas dentro de `CascaNavegacaoUniversalView`.
class FloatingBottomNavBar extends StatefulWidget {
  static const double larguraPadrao =
      NavegacaoUniversalController.larguraPadraoBarra;
  static const double alturaPadrao = NavegacaoUniversalController.alturaBarra;
  static const double margemInferior =
      NavegacaoUniversalController.margemInferiorBarra;
  static const double espacoReservadoInferior =
      NavegacaoUniversalController.espacoReservadoInferior;

  final double maxWidth;
  final int slotSelecionado;
  final int subIndiceSelecionado;
  final bool emCasca;

  // Mantido para compatibilidade com telas legadas
  final int? indiceSelecionado;
  final ValueChanged<int>? onTrocarIndice;

  const FloatingBottomNavBar({
    super.key,
    this.maxWidth = larguraPadrao,
    this.slotSelecionado = 0,
    this.subIndiceSelecionado = 0,
    this.emCasca = false,
    this.indiceSelecionado,
    this.onTrocarIndice,
  });

  static Future<void> salvarUltimaAba(
    String cpf,
    int slot,
    int subIndice,
  ) =>
      NavegacaoUniversalController.salvarUltimaAba(cpf, slot, subIndice);

  static Widget construirPaginaPorSlot(int slot, int subIndice) =>
      NavegacaoUniversalController.construirPaginaPorSlot(slot, subIndice);

  static Future<Widget> obterTelaInicialPorCpf(String cpf) async {
    final coord =
        await NavegacaoUniversalController.obterCoordenadasIniciaisPorCpf(cpf);
    return construirPaginaPorSlot(coord.slot, coord.subIndice);
  }

  static Future<CoordenadasBarraUniversal> obterCoordenadasIniciaisPorCpf(
    String cpf,
  ) =>
      NavegacaoUniversalController.obterCoordenadasIniciaisPorCpf(cpf);

  @override
  State<FloatingBottomNavBar> createState() => _FloatingBottomNavBarState();
}

class _FloatingBottomNavBarState extends State<FloatingBottomNavBar> {
  static const List<_ItemSlotDuplo> _slots = [
    _ItemSlotDuplo(
      icone0: Icons.shopping_cart_outlined,
      icone1: Icons.storefront_outlined,
      label0: 'Compras e Carteira',
      label1: 'Meus Perfis',
    ),
    _ItemSlotDuplo(
      icone0: Icons.person_outline,
      icone1: Icons.chat_bubble_outline_rounded,
      label0: 'Perfil Social',
      label1: 'Mensagens',
    ),
    _ItemSlotDuplo(
      icone0: Icons.search,
      icone1: Icons.play_circle_outline,
      label0: 'Busca e Mapa',
      label1: 'Player Universal',
    ),
    _ItemSlotDuplo(
      icone0: Icons.explore_outlined,
      icone1: Icons.people_alt_outlined,
      label0: 'Feed de Descoberta',
      label1: 'Feed de Amigos',
    ),
    _ItemSlotDuplo(
      icone0: Icons.hub_outlined,
      icone1: Icons.account_tree_outlined,
      label0: 'Ágora',
      label1: 'Autogestão',
    ),
  ];

  final NavegacaoUniversalController _ctrl =
      NavegacaoUniversalController.instancia;
  final GlobalKey _chaveSlotCompras = GlobalKey();
  GlobalKey? _chaveSlotComprasAnterior;

  @override
  void initState() {
    super.initState();
    _chaveSlotComprasAnterior = EfeitoPacoteCarrinhoHelper.chaveSlotCompras;
    EfeitoPacoteCarrinhoHelper.chaveSlotCompras = _chaveSlotCompras;
    CarrinhoComprasService.ultimoItemAdicionado
        .addListener(_aoDetectarItemNoCarrinho);

    if (!widget.emCasca) {
      final slot = widget.indiceSelecionado ?? widget.slotSelecionado;
      _ctrl.sincronizarMemoriaSlot(slot, widget.subIndiceSelecionado);
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      try {
        final pdv = context.read<PdvProvider>();
        unawaited(CarrinhoComprasService.sincronizarContagemTotal(pdv));
      } catch (_) {}
    });
  }

  void _aoDetectarItemNoCarrinho() {
    if (!mounted) return;
    _ctrl.focarCarrinhoSeNecessario();
  }

  @override
  void dispose() {
    if (EfeitoPacoteCarrinhoHelper.chaveSlotCompras == _chaveSlotCompras) {
      EfeitoPacoteCarrinhoHelper.chaveSlotCompras = _chaveSlotComprasAnterior;
    }
    CarrinhoComprasService.ultimoItemAdicionado
        .removeListener(_aoDetectarItemNoCarrinho);
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant FloatingBottomNavBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.emCasca) {
      final slot = widget.indiceSelecionado ?? widget.slotSelecionado;
      _ctrl.sincronizarMemoriaSlot(slot, widget.subIndiceSelecionado);
    }
  }

  String _obterCpfSeguro() {
    try {
      return context.read<AuthProvider>().cpf;
    } catch (_) {
      return '';
    }
  }

  void _aoGirarSlot(int slot, bool paraCima) {
    final cpf = _obterCpfSeguro();
    if (widget.emCasca) {
      _ctrl.girarSlot(slot, paraCima, cpf: cpf);
      return;
    }
    GuardaAcaoUi.executarSincrono('nav_universal', () {
      _ctrl.girarSlot(slot, paraCima, cpf: cpf, salvarPreferencia: true);
      final destinoSub = _ctrl.subIndiceDoSlot(slot);
      CascaNavegacaoUniversalView.abrir(
        context: context,
        slot: slot,
        subIndice: destinoSub,
        paraCima: paraCima,
        limparPilha: !_ctrl.cascaMontada,
      );
    });
  }

  void _aoTocarSlot(int slot) {
    if (widget.onTrocarIndice != null) {
      widget.onTrocarIndice!(slot);
      return;
    }
    final cpf = _obterCpfSeguro();
    if (widget.emCasca) {
      _ctrl.tocarSlot(slot, cpf: cpf);
      return;
    }
    GuardaAcaoUi.executarSincrono('nav_universal', () {
      final subDestino = _ctrl.subIndiceDoSlot(slot);
      final slotAtual = widget.indiceSelecionado ?? widget.slotSelecionado;
      if (slot == slotAtual && subDestino == widget.subIndiceSelecionado) {
        if (Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
        }
        return;
      }
      CascaNavegacaoUniversalView.abrir(
        context: context,
        slot: slot,
        subIndice: subDestino,
        limparPilha: !_ctrl.cascaMontada,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.emCasca && MediaQuery.viewInsetsOf(context).bottom > 50) {
      return const SizedBox.shrink();
    }

    final larguraDaTela = MediaQuery.sizeOf(context).width;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final larguraEfetiva = widget.emCasca
        ? FloatingBottomNavBar.larguraPadrao
        : widget.maxWidth;
    final sobra = larguraDaTela - larguraEfetiva;
    final margemLateral = (sobra / 2).clamp(0.0, larguraDaTela / 2);

    return ValueListenableBuilder<AppTheme>(
      valueListenable: ThemeController.currentTheme,
      builder: (context, theme, _) {
        return ListenableBuilder(
          listenable: _ctrl,
          builder: (context, _) {
            final slotAtivo = widget.emCasca
                ? _ctrl.slotAtivo
                : (widget.indiceSelecionado ?? widget.slotSelecionado);
            final subAtivo = widget.emCasca
                ? _ctrl.subIndiceAtivo
                : widget.subIndiceSelecionado;
            final alinhamentoPilula = -1.0 + (slotAtivo / (_slots.length - 1)) * 2.0;

            return Padding(
              padding: EdgeInsets.fromLTRB(
                margemLateral + 20,
                0,
                margemLateral + 20,
                FloatingBottomNavBar.margemInferior + bottomInset,
              ),
              child: Container(
                height: FloatingBottomNavBar.alturaPadrao,
                decoration: BoxDecoration(
                  color: theme.cardBackgroundColor,
                  borderRadius: BorderRadius.circular(29),
                  border: Border.all(
                    color: theme.borderColor.withValues(alpha: 0.6),
                    width: 1.2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: theme.textColor.withValues(alpha: 0.14),
                      blurRadius: 14,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      // Pílula de destaque que desliza suavemente para o slot ativo.
                      AnimatedAlign(
                        duration: const Duration(milliseconds: 280),
                        curve: Curves.easeOutCubic,
                        alignment: Alignment(alinhamentoPilula, 0),
                        child: FractionallySizedBox(
                          widthFactor: 1 / _slots.length,
                          child: Center(
                            child: Container(
                              margin: const EdgeInsets.symmetric(horizontal: 4),
                              height: 46,
                              decoration: BoxDecoration(
                                color: theme.textColor.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(23),
                              ),
                            ),
                          ),
                        ),
                      ),
                      Row(
                        children: List.generate(_slots.length, (slot) {
                          final item = _slots[slot];
                          final subIndice = _ctrl.subIndiceDoSlot(slot);
                          final selecionado =
                              slot == slotAtivo && subIndice == subAtivo;

                          return Expanded(
                            child: SlotDuploGiratorioWidget(
                              theme: theme,
                              slot: slot,
                              subIndice: subIndice,
                              selecionado: selecionado,
                              direcaoPreferidaParaCima:
                                  _ctrl.ultimaDirecaoParaCimaDoSlot(slot),
                              icone0: item.icone0,
                              icone1: item.icone1,
                              label0: item.label0,
                              label1: item.label1,
                              chaveBadgeAlvo:
                                  slot == 0 ? _chaveSlotCompras : null,
                              onTocar: () => _aoTocarSlot(slot),
                              onGirar: (paraCima) =>
                                  _aoGirarSlot(slot, paraCima),
                            ),
                          );
                        }),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
