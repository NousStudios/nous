import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nous/src/core/theme/theme_controller.dart';

/// Botão minimalista, confortável e animado para ações da rede social
/// (curtir, descurtir, comentar, republicar, enviar e salvar).
/// Reproduz feedback tátil com mola suave (scale + inclinação ou rotação)
/// e contador com transição vertical discreta, seguindo as cores do tema Nous.
class BotaoAcaoSocialAnimado extends StatefulWidget {
  final AppTheme theme;
  final IconData icone;
  final Color? corIcone;
  final double tamanhoIcone;
  final bool ativo;
  final int? contagem;
  final String? tooltip;
  final bool rotacionarAoTocar;
  final bool inclinarAoAtivar;
  final bool vertical;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final VoidCallback? onTapContagem;

  const BotaoAcaoSocialAnimado({
    super.key,
    required this.theme,
    required this.icone,
    this.corIcone,
    this.tamanhoIcone = 23,
    this.ativo = false,
    this.contagem,
    this.tooltip,
    this.rotacionarAoTocar = false,
    this.inclinarAoAtivar = false,
    this.vertical = false,
    this.padding = const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
    this.onTap,
    this.onTapContagem,
  });

  @override
  State<BotaoAcaoSocialAnimado> createState() => _BotaoAcaoSocialAnimadoState();
}

class _BotaoAcaoSocialAnimadoState extends State<BotaoAcaoSocialAnimado>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _escala;
  late final Animation<double> _rotacao;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    );
    _escala = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.0, end: 0.84)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 22,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.84, end: 1.24)
            .chain(CurveTween(curve: Curves.easeOutBack)),
        weight: 44,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.24, end: 1.0)
            .chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 34,
      ),
    ]).animate(_ctrl);
    _rotacao = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic));
  }

  @override
  void didUpdateWidget(covariant BotaoAcaoSocialAnimado oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.ativo && widget.ativo) {
      _dispararAnimacao();
    }
  }

  void _dispararAnimacao() {
    if (!mounted) return;
    _ctrl.forward(from: 0.0);
  }

  void _aoTocar() {
    final callback = widget.onTap;
    if (callback == null) return;
    HapticFeedback.selectionClick();
    _dispararAnimacao();
    callback();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Widget _buildIconeAnimado(Color cor) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, child) {
        final double angulo;
        if (widget.rotacionarAoTocar) {
          angulo = _rotacao.value * 2 * 3.141592653589793;
        } else if (widget.inclinarAoAtivar) {
          final seno = _ctrl.value < 0.5
              ? -_ctrl.value * 2
              : -(1.0 - _ctrl.value) * 2;
          angulo = seno * 0.22;
        } else {
          angulo = 0.0;
        }
        return Transform.rotate(
          angle: angulo,
          child: Transform.scale(
            scale: _escala.value,
            child: child,
          ),
        );
      },
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 160),
        child: Icon(
          widget.icone,
          key: ValueKey('${widget.icone.codePoint}_${cor.toARGB32()}'),
          size: widget.tamanhoIcone,
          color: cor,
        ),
      ),
    );
  }

  Widget _buildContagem(Color cor) {
    final n = widget.contagem ?? 0;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 180),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, anim) => FadeTransition(
        opacity: anim,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.35),
            end: Offset.zero,
          ).animate(anim),
          child: child,
        ),
      ),
      child: Text(
        '$n',
        key: ValueKey(n),
        style: widget.theme.getTextStyle(
          fontSize: widget.vertical ? 11.5 : 13,
          fontWeight: widget.ativo ? FontWeight.bold : FontWeight.w600,
          color: cor,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cor = widget.corIcone ??
        (widget.ativo
            ? widget.theme.textColor
            : widget.theme.textColor.withValues(alpha: 0.90));
    final habilitado = widget.onTap != null;

    Widget conteudo;
    if (widget.vertical) {
      conteudo = InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: habilitado ? _aoTocar : null,
        child: Padding(
          padding: widget.padding,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildIconeAnimado(cor),
              if (widget.contagem != null) ...[
                const SizedBox(height: 3),
                _buildContagem(cor),
              ],
            ],
          ),
        ),
      );
    } else if (widget.contagem != null && widget.onTapContagem != null) {
      conteudo = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: habilitado ? _aoTocar : null,
            child: Padding(
              padding: widget.padding,
              child: _buildIconeAnimado(cor),
            ),
          ),
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: widget.onTapContagem,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(0, 7, 8, 7),
              child: _buildContagem(cor),
            ),
          ),
        ],
      );
    } else {
      conteudo = InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: habilitado ? _aoTocar : null,
        child: Padding(
          padding: widget.padding,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildIconeAnimado(cor),
              if (widget.contagem != null) ...[
                const SizedBox(width: 5),
                _buildContagem(cor),
              ],
            ],
          ),
        ),
      );
    }

    if (widget.tooltip != null && widget.tooltip!.isNotEmpty) {
      return Tooltip(message: widget.tooltip!, child: conteudo);
    }
    return conteudo;
  }
}
