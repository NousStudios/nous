import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/compras/services/carrinho_compras_service.dart';

/// Botão duplo da barra universal com animação de tambor/cilindro 3D real:
/// responde 1:1 ao arraste vertical com dedo/mouse, conclui o giro suavemente
/// ou retorna elasticamente se o arraste for curto, e trava a rodinha do mouse
/// para 1 giro limpo por rolagem.
class SlotDuploGiratorioWidget extends StatefulWidget {
  final AppTheme theme;
  final int slot;
  final int subIndice;
  final bool selecionado;
  final bool direcaoPreferidaParaCima;
  final IconData icone0;
  final IconData icone1;
  final String label0;
  final String label1;
  final GlobalKey? chaveBadgeAlvo;
  final VoidCallback onTocar;
  final ValueChanged<bool> onGirar;

  const SlotDuploGiratorioWidget({
    super.key,
    required this.theme,
    required this.slot,
    required this.subIndice,
    required this.selecionado,
    required this.direcaoPreferidaParaCima,
    required this.icone0,
    required this.icone1,
    required this.label0,
    required this.label1,
    this.chaveBadgeAlvo,
    required this.onTocar,
    required this.onGirar,
  });

  @override
  State<SlotDuploGiratorioWidget> createState() =>
      _SlotDuploGiratorioWidgetState();
}

class _SlotDuploGiratorioWidgetState extends State<SlotDuploGiratorioWidget>
    with TickerProviderStateMixin {
  static const double _raioCilindro = 15.0;
  static const double _distanciaArrasteGiro = 44.0;
  static const Duration _duracaoGiro = Duration(milliseconds: 360);
  static const Duration _duracaoRetorno = Duration(milliseconds: 240);
  static const Duration _travaRodaMouse = Duration(milliseconds: 300);

  late final AnimationController _giroController;
  late final AnimationController _pulsoController;
  late Animation<double> _curvaGiro;
  late Animation<double> _pulsoEscala;

  int _subDeOrigem = 0;
  int _subDeDestino = 0;

  /// `+1.0`: conteúdo sobe (arraste/rolagem para cima).
  /// `-1.0`: conteúdo desce (arraste/rolagem para baixo).
  double _sinalDirecao = 1.0;

  bool _emArraste = false;
  bool _emHover = false;
  double _progressoArraste = 0.0;
  DateTime? _ultimoGiroPorRoda;

  @override
  void initState() {
    super.initState();
    _subDeOrigem = widget.subIndice;
    _subDeDestino = widget.subIndice;
    _sinalDirecao = widget.direcaoPreferidaParaCima ? 1.0 : -1.0;

    _giroController = AnimationController(
      vsync: this,
      duration: _duracaoGiro,
      value: 1.0,
    );
    _curvaGiro = CurvedAnimation(
      parent: _giroController,
      curve: Curves.easeOutCubic,
    );

    _pulsoController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    );
    _pulsoEscala = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.0, end: 1.16)
            .chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 42,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.16, end: 1.0)
            .chain(CurveTween(curve: Curves.easeOutBack)),
        weight: 58,
      ),
    ]).animate(_pulsoController);
  }

  @override
  void dispose() {
    _giroController.dispose();
    _pulsoController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant SlotDuploGiratorioWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.subIndice != widget.subIndice) {
      final mudouPeloProprioGiro =
          _subDeDestino == widget.subIndice && _giroController.isAnimating;
      if (!mudouPeloProprioGiro) {
        _iniciarAnimacaoGiro(
          origem: oldWidget.subIndice,
          destino: widget.subIndice,
          paraCima: widget.direcaoPreferidaParaCima,
          deProgresso: 0.0,
        );
      }
    }
  }

  void _iniciarAnimacaoGiro({
    required int origem,
    required int destino,
    required bool paraCima,
    required double deProgresso,
  }) {
    _subDeOrigem = origem;
    _subDeDestino = destino;
    _sinalDirecao = paraCima ? 1.0 : -1.0;
    _emArraste = false;
    _progressoArraste = deProgresso;
    final restante = (1.0 - deProgresso).clamp(0.28, 1.0);
    _giroController.duration = Duration(
      milliseconds: (_duracaoGiro.inMilliseconds * restante).round(),
    );
    _curvaGiro = Tween<double>(begin: deProgresso, end: 1.0).animate(
      CurvedAnimation(
        parent: _giroController,
        curve: Curves.easeOutQuart,
      ),
    );
    _giroController.forward(from: 0.0);
    _pulsoController.forward(from: 0.0);
  }

  void _animarRetornoOrigem(double deProgresso) {
    _emArraste = false;
    final restante = deProgresso.clamp(0.18, 1.0);
    _giroController.duration = Duration(
      milliseconds: (_duracaoRetorno.inMilliseconds * restante).round(),
    );
    _curvaGiro = Tween<double>(begin: deProgresso, end: 0.0).animate(
      CurvedAnimation(
        parent: _giroController,
        curve: Curves.easeOutCubic,
      ),
    );
    _giroController.forward(from: 0.0).whenComplete(() {
      if (!mounted) return;
      setState(() {
        _subDeDestino = _subDeOrigem;
        _curvaGiro = const AlwaysStoppedAnimation<double>(1.0);
        _giroController.value = 1.0;
        _progressoArraste = 0.0;
      });
    });
  }

  void _executarGiroDiscreto(bool paraCima, {double deProgresso = 0.0}) {
    final origem = widget.subIndice;
    final alvo = origem == 0 ? 1 : 0;
    unawaited(HapticFeedback.selectionClick());
    _iniciarAnimacaoGiro(
      origem: origem,
      destino: alvo,
      paraCima: paraCima,
      deProgresso: deProgresso,
    );
    widget.onGirar(paraCima);
  }

  void _aoRolarMouse(PointerScrollEvent evento) {
    final agora = DateTime.now();
    if (_ultimoGiroPorRoda != null &&
        agora.difference(_ultimoGiroPorRoda!) < _travaRodaMouse) {
      return;
    }
    if (evento.scrollDelta.dy.abs() < 4) return;
    _ultimoGiroPorRoda = agora;
    final paraCima = evento.scrollDelta.dy < 0;
    _executarGiroDiscreto(paraCima);
  }

  void _aoIniciarArraste(DragStartDetails details) {
    _giroController.stop();
    _subDeOrigem = widget.subIndice;
    _subDeDestino = widget.subIndice == 0 ? 1 : 0;
    _emArraste = true;
    _progressoArraste = 0.0;
    _curvaGiro = const AlwaysStoppedAnimation<double>(0.0);
  }

  void _aoAtualizarArraste(DragUpdateDetails details) {
    final delta = details.primaryDelta ?? 0.0;
    if (delta == 0.0) return;

    final deslocamento = -delta / _distanciaArrasteGiro;
    setState(() {
      if (_progressoArraste == 0.0) {
        _sinalDirecao = deslocamento >= 0 ? 1.0 : -1.0;
      }
      final contribuicao = deslocamento * _sinalDirecao;
      final novoProgresso = _progressoArraste + contribuicao;
      if (novoProgresso < 0.0) {
        _sinalDirecao = -_sinalDirecao;
        _progressoArraste = (-novoProgresso).clamp(0.0, 0.92);
      } else {
        _progressoArraste = novoProgresso.clamp(0.0, 0.92);
      }
      _giroController.value = _progressoArraste;
    });
  }

  void _aoFinalizarArraste(DragEndDetails details) {
    final vy = details.primaryVelocity ?? 0.0;
    final paraCima = _sinalDirecao >= 0;
    final velocidadeFavoravel =
        (paraCima && vy < -160) || (!paraCima && vy > 160);
    final velocidadeOposta =
        (paraCima && vy > 260) || (!paraCima && vy < -260);

    if (!velocidadeOposta && (_progressoArraste >= 0.30 || velocidadeFavoravel)) {
      _executarGiroDiscreto(paraCima, deProgresso: _progressoArraste);
    } else if (_progressoArraste > 0.0) {
      _animarRetornoOrigem(_progressoArraste);
    } else {
      _emArraste = false;
    }
  }

  Widget _construirFaceIcone({
    required IconData icone,
    required double anguloRad,
    required bool selecionado,
    required bool mostrarBadgeCarrinho,
  }) {
    final cosseno = math.cos(anguloRad).clamp(0.0, 1.0);
    final opacidade = math.pow(cosseno, 0.65).toDouble().clamp(0.0, 1.0);
    if (opacidade <= 0.02) return const SizedBox.shrink();

    final dy = math.sin(anguloRad) * _raioCilindro;
    final escala = 0.72 + (0.28 * cosseno);

    final matriz = Matrix4.identity()
      ..setEntry(3, 2, 0.0045)
      ..translateByDouble(0.0, dy, 0.0, 1.0)
      ..rotateX(-anguloRad)
      ..scaleByDouble(escala, escala, 1.0, 1.0);

    return Opacity(
      opacity: opacidade,
      child: Transform(
        alignment: Alignment.center,
        transform: matriz,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            Icon(
              icone,
              size: 24,
              color: selecionado
                  ? widget.theme.textColor
                  : (_emHover
                      ? widget.theme.textColor.withValues(alpha: 0.88)
                      : widget.theme.secondaryTextColor),
            ),
            if (mostrarBadgeCarrinho)
              Positioned(
                right: -7,
                top: -5,
                child: ValueListenableBuilder<int>(
                  valueListenable:
                      CarrinhoComprasService.totalItensNoCarrinho,
                  builder: (context, total, _) {
                    if (total <= 0) return const SizedBox.shrink();
                    return Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: widget.theme.dangerColor,
                        shape: BoxShape.circle,
                      ),
                      constraints: const BoxConstraints(
                        minWidth: 16,
                        minHeight: 16,
                      ),
                      child: Text(
                        total > 99 ? '99+' : '$total',
                        textAlign: TextAlign.center,
                        style: widget.theme.getTextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                          color: widget.theme.buttonTextColor,
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _construirIndicador({required bool ativo}) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      width: ativo ? 16 : 6,
      height: 3,
      decoration: BoxDecoration(
        color: ativo
            ? (widget.selecionado
                ? widget.theme.buttonColor
                : (_emHover
                    ? widget.theme.buttonColor.withValues(alpha: 0.65)
                    : widget.theme.secondaryTextColor.withValues(alpha: 0.65)))
            : widget.theme.secondaryTextColor.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final rotuloAtual =
        widget.subIndice == 0 ? widget.label0 : widget.label1;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) {
        if (!_emHover) setState(() => _emHover = true);
      },
      onExit: (_) {
        if (_emHover) setState(() => _emHover = false);
      },
      child: Listener(
        onPointerSignal: (sinal) {
          if (sinal is PointerScrollEvent) {
            _aoRolarMouse(sinal);
          }
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onVerticalDragStart: _aoIniciarArraste,
          onVerticalDragUpdate: _aoAtualizarArraste,
          onVerticalDragEnd: _aoFinalizarArraste,
          onVerticalDragCancel: () {
            if (_emArraste && _progressoArraste > 0.0) {
              _animarRetornoOrigem(_progressoArraste);
            } else {
              _emArraste = false;
            }
          },
          onTap: () {
            unawaited(HapticFeedback.selectionClick());
            widget.onTocar();
          },
          child: Tooltip(
            message: '$rotuloAtual (Deslize para alternar)',
            child: Stack(
              alignment: Alignment.center,
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOutCubic,
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  height: 46,
                  decoration: BoxDecoration(
                    color: _emHover && !widget.selecionado
                        ? widget.theme.textColor.withValues(alpha: 0.055)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(23),
                  ),
                ),
                SizedBox(
                  height: 58,
                  child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _construirIndicador(ativo: widget.subIndice == 0),
                const SizedBox(height: 3),
                SizedBox(
                  key: widget.chaveBadgeAlvo,
                  width: 40,
                  height: 28,
                  child: AnimatedBuilder(
                    animation: Listenable.merge([
                      _giroController,
                      _pulsoController,
                    ]),
                    builder: (context, _) {
                      final t = _emArraste
                          ? _progressoArraste
                          : _curvaGiro.value.clamp(0.0, 1.0);
                      final escalaPulso =
                          _pulsoController.isAnimating ? _pulsoEscala.value : 1.0;

                      final iconeOrigem =
                          _subDeOrigem == 0 ? widget.icone0 : widget.icone1;
                      final iconeDestino =
                          _subDeDestino == 0 ? widget.icone0 : widget.icone1;

                      final mostrandoRepouso = _subDeOrigem == _subDeDestino ||
                          (!_emArraste && t >= 0.999);

                      Widget conteudo;
                      if (mostrandoRepouso) {
                        conteudo = _construirFaceIcone(
                          icone: widget.subIndice == 0
                              ? widget.icone0
                              : widget.icone1,
                          anguloRad: 0.0,
                          selecionado: widget.selecionado,
                          mostrarBadgeCarrinho:
                              widget.slot == 0 && widget.subIndice == 0,
                        );
                      } else {
                        // Tambor 3D real: ambas as faces giram simultaneamente
                        // sem fade artificial ou corte entre frames.
                        final anguloSaida = -_sinalDirecao * (math.pi / 2) * t;
                        final anguloEntrada =
                            _sinalDirecao * (math.pi / 2) * (1.0 - t);

                        conteudo = Stack(
                          clipBehavior: Clip.none,
                          alignment: Alignment.center,
                          children: [
                            _construirFaceIcone(
                              icone: iconeOrigem,
                              anguloRad: anguloSaida,
                              selecionado: widget.selecionado,
                              mostrarBadgeCarrinho:
                                  widget.slot == 0 && _subDeOrigem == 0,
                            ),
                            _construirFaceIcone(
                              icone: iconeDestino,
                              anguloRad: anguloEntrada,
                              selecionado: widget.selecionado,
                              mostrarBadgeCarrinho:
                                  widget.slot == 0 && _subDeDestino == 0,
                            ),
                          ],
                        );
                      }

                      return Transform.scale(
                        scale: escalaPulso,
                        child: conteudo,
                      );
                    },
                  ),
                ),
                const SizedBox(height: 3),
                _construirIndicador(ativo: widget.subIndice == 1),
              ],
            ),
          ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
