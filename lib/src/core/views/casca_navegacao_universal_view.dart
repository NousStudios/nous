import 'package:flutter/material.dart';
import 'package:nous/src/core/controllers/navegacao_universal_controller.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/floating_bottom_nav_bar.dart';
import 'package:nous/src/features/pdv/models/loja.dart';

/// Casca raiz soberana que mantém a `FloatingBottomNavBar` estática,
/// padronizada e sobreposta às telas dos 5 módulos duplos do SuperApp Nous.
/// Ao girar ou tocar qualquer ícone, apenas o palco de trás transita com
/// movimento sincronizado à direção do giro.
class CascaNavegacaoUniversalView extends StatefulWidget {
  final int slotInicial;
  final int subIndiceInicial;
  final Loja? lojaDestinoMapaInicial;

  const CascaNavegacaoUniversalView({
    super.key,
    this.slotInicial = 2,
    this.subIndiceInicial = 0,
    this.lojaDestinoMapaInicial,
  });

  /// Abre a casca universal limpando a pilha anterior (ex.: pós-login, logout de
  /// loja ou retorno para um módulo raiz). Se a casca já estiver montada e
  /// acessível, navega apenas no controlador mantendo a barra imóvel.
  static void abrir({
    required BuildContext context,
    int slot = 2,
    int subIndice = 0,
    bool? paraCima,
    Loja? lojaDestinoMapa,
    bool limparPilha = true,
  }) {
    final ctrl = NavegacaoUniversalController.instancia;
    if (!limparPilha && ctrl.cascaMontada) {
      ctrl.navegarPara(
        slot,
        subIndice,
        paraCima: paraCima,
        lojaDestinoMapa: lojaDestinoMapa,
      );
      Navigator.of(context).popUntil((rota) => rota.isFirst);
      return;
    }
    ctrl.navegarPara(
      slot,
      subIndice,
      paraCima: paraCima,
      lojaDestinoMapa: lojaDestinoMapa,
      salvarPreferencia: false,
    );
    final rota = PageRouteBuilder<void>(
      pageBuilder: (_, _, _) => CascaNavegacaoUniversalView(
        slotInicial: slot,
        subIndiceInicial: subIndice,
        lojaDestinoMapaInicial: lojaDestinoMapa,
      ),
      transitionDuration: const Duration(milliseconds: 220),
      transitionsBuilder: (_, animation, _, child) => FadeTransition(
        opacity: animation,
        child: child,
      ),
    );
    Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
      rota,
      (route) => false,
    );
  }

  @override
  State<CascaNavegacaoUniversalView> createState() =>
      _CascaNavegacaoUniversalViewState();
}

class _CascaNavegacaoUniversalViewState
    extends State<CascaNavegacaoUniversalView>
    with SingleTickerProviderStateMixin {
  final NavegacaoUniversalController _ctrl =
      NavegacaoUniversalController.instancia;

  late final AnimationController _transicaoController;
  late Widget _paginaAtual;
  Widget? _paginaSaindo;
  String _chaveAtual = '';
  int _ultimaSequenciaAplicada = -1;
  int _direcaoVertical = 0;
  int _direcaoHorizontal = 1;

  @override
  void initState() {
    super.initState();
    _ctrl.registrarCascaMontada(
      slotInicial: widget.slotInicial,
      subIndiceInicial: widget.subIndiceInicial,
      lojaDestinoMapaInicial: widget.lojaDestinoMapaInicial,
    );
    _chaveAtual = '${_ctrl.slotAtivo}_${_ctrl.subIndiceAtivo}';
    _paginaAtual = _construirPagina(
      _ctrl.slotAtivo,
      _ctrl.subIndiceAtivo,
      lojaDestinoMapa: _ctrl.consumirLojaDestinoMapa(),
    );

    _transicaoController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
      value: 1.0,
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed && _paginaSaindo != null) {
          if (!mounted) return;
          setState(() {
            _paginaSaindo = null;
          });
        }
      });

    _ctrl.addListener(_aoMudarNavegacao);
  }

  @override
  void dispose() {
    _ctrl.removeListener(_aoMudarNavegacao);
    _ctrl.desregistrarCasca();
    _transicaoController.dispose();
    super.dispose();
  }

  Widget _construirPagina(int slot, int subIndice, {Loja? lojaDestinoMapa}) {
    final sufixoLoja =
        (slot == 2 && subIndice == 0 && lojaDestinoMapa != null)
            ? '_${lojaDestinoMapa.id}'
            : '';
    return KeyedSubtree(
      key: ValueKey('palco_${slot}_$subIndice$sufixoLoja'),
      child: RepaintBoundary(
        child: NavegacaoUniversalController.construirPaginaPorSlot(
          slot,
          subIndice,
          lojaDestinoMapa: lojaDestinoMapa,
        ),
      ),
    );
  }

  void _aoMudarNavegacao() {
    if (!mounted) return;
    final novaChave = '${_ctrl.slotAtivo}_${_ctrl.subIndiceAtivo}';
    final transicao = _ctrl.ultimaTransicao;
    final lojaPendente = _ctrl.consumirLojaDestinoMapa();

    if (novaChave == _chaveAtual && lojaPendente == null) {
      setState(() {});
      return;
    }

    if (transicao != null && transicao.sequencia == _ultimaSequenciaAplicada) {
      return;
    }
    _ultimaSequenciaAplicada = transicao?.sequencia ?? _ultimaSequenciaAplicada;

    final direcaoVert = transicao?.direcaoVertical ?? 0;
    final slotOrig = transicao?.slotOrigem ?? _ctrl.slotAtivo;
    final slotDest = transicao?.slotDestino ?? _ctrl.slotAtivo;
    final direcaoHoriz = slotDest >= slotOrig ? 1 : -1;

    setState(() {
      _paginaSaindo = _paginaAtual;
      _chaveAtual = novaChave;
      _paginaAtual = _construirPagina(
        _ctrl.slotAtivo,
        _ctrl.subIndiceAtivo,
        lojaDestinoMapa: lojaPendente,
      );
      _direcaoVertical = direcaoVert;
      _direcaoHorizontal = direcaoHoriz;
    });

    _transicaoController.duration = Duration(
      milliseconds: direcaoVert != 0 ? 380 : 300,
    );
    _transicaoController.forward(from: 0.0);
  }

  Widget _animarEntrada(Widget child) {
    if (_direcaoVertical != 0) {
      final curva = CurvedAnimation(
        parent: _transicaoController,
        curve: Curves.easeOutQuart,
      );
      final slide = Tween<Offset>(
        begin: Offset(0.0, _direcaoVertical * 1.0),
        end: Offset.zero,
      ).animate(curva);
      final escala = Tween<double>(begin: 0.975, end: 1.0).animate(curva);
      final fade = Tween<double>(begin: 0.72, end: 1.0).animate(
        CurvedAnimation(
          parent: _transicaoController,
          curve: const Interval(0.0, 0.65, curve: Curves.easeOut),
        ),
      );
      return FadeTransition(
        opacity: fade,
        child: SlideTransition(
          position: slide,
          child: ScaleTransition(scale: escala, child: child),
        ),
      );
    }

    final curva = CurvedAnimation(
      parent: _transicaoController,
      curve: Curves.easeOutCubic,
    );
    final slide = Tween<Offset>(
      begin: Offset(_direcaoHorizontal * 0.14, 0.0),
      end: Offset.zero,
    ).animate(curva);
    final fade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _transicaoController,
        curve: const Interval(0.0, 0.75, curve: Curves.easeOut),
      ),
    );
    return FadeTransition(
      opacity: fade,
      child: SlideTransition(position: slide, child: child),
    );
  }

  Widget _animarSaida(Widget child) {
    if (_direcaoVertical != 0) {
      final curva = CurvedAnimation(
        parent: _transicaoController,
        curve: Curves.easeOutQuart,
      );
      final slide = Tween<Offset>(
        begin: Offset.zero,
        end: Offset(0.0, -_direcaoVertical * 0.34),
      ).animate(curva);
      final escala = Tween<double>(begin: 1.0, end: 0.965).animate(curva);
      final fade = Tween<double>(begin: 1.0, end: 0.0).animate(
        CurvedAnimation(
          parent: _transicaoController,
          curve: const Interval(0.0, 0.85, curve: Curves.easeInOut),
        ),
      );
      return FadeTransition(
        opacity: fade,
        child: SlideTransition(
          position: slide,
          child: ScaleTransition(scale: escala, child: child),
        ),
      );
    }

    final curva = CurvedAnimation(
      parent: _transicaoController,
      curve: Curves.easeOutCubic,
    );
    final slide = Tween<Offset>(
      begin: Offset.zero,
      end: Offset(-_direcaoHorizontal * 0.09, 0.0),
    ).animate(curva);
    final fade = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _transicaoController,
        curve: const Interval(0.0, 0.65, curve: Curves.easeOut),
      ),
    );
    return FadeTransition(
      opacity: fade,
      child: SlideTransition(position: slide, child: child),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tecladoAberto = MediaQuery.viewInsetsOf(context).bottom > 50;

    return ValueListenableBuilder<AppTheme>(
      valueListenable: ThemeController.currentTheme,
      builder: (context, theme, _) {
        final ocultarBarra = _ctrl.barraOculta || tecladoAberto;

        return DentroDaCascaUniversalScope(
          dentroDaCasca: true,
          child: ColoredBox(
            color: theme.backgroundColor,
            child: Stack(
              fit: StackFit.expand,
              children: [
                // Camada de trás: apenas as telas dos módulos se movem.
                Positioned.fill(
                  child: ClipRect(
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (_paginaSaindo != null)
                          IgnorePointer(
                            child: _animarSaida(_paginaSaindo!),
                          ),
                        _paginaSaindo != null
                            ? _animarEntrada(_paginaAtual)
                            : _paginaAtual,
                      ],
                    ),
                  ),
                ),
                // Camada frontal: barra universal 100% estática e padronizada.
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: RepaintBoundary(
                    child: IgnorePointer(
                      ignoring: ocultarBarra,
                      child: AnimatedSlide(
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOutCubic,
                        offset: ocultarBarra
                            ? const Offset(0, 1.35)
                            : Offset.zero,
                        child: AnimatedOpacity(
                          duration: const Duration(milliseconds: 180),
                          opacity: ocultarBarra ? 0.0 : 1.0,
                          child: const FloatingBottomNavBar(
                            maxWidth:
                                NavegacaoUniversalController.larguraPadraoBarra,
                            emCasca: true,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
