import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/services/educacao_perfil_catalogo.dart';

/// Sincroniza a rotação de múltiplas disciplinas (a cada 10 segundos) para
/// que o ícone e o nome da disciplina exibida mudem exatamente juntos.
class RotacaoDisciplinaEducacaoBuilder extends StatefulWidget {
  final Loja? loja;
  final String subcategoria;
  final String disciplina;
  final List<String> disciplinas;
  final Widget Function(BuildContext context, String disciplinaAtiva) builder;

  const RotacaoDisciplinaEducacaoBuilder({
    super.key,
    this.loja,
    this.subcategoria = '',
    this.disciplina = '',
    this.disciplinas = const [],
    required this.builder,
  });

  @override
  State<RotacaoDisciplinaEducacaoBuilder> createState() =>
      _RotacaoDisciplinaEducacaoBuilderState();
}

class _RotacaoDisciplinaEducacaoBuilderState
    extends State<RotacaoDisciplinaEducacaoBuilder> {
  Timer? _timerRotacao;
  int _indiceAtual = 0;

  bool get _ehInstituicao => widget.loja != null
      ? widget.loja!.ehInstituicaoEnsino
      : widget.subcategoria == EducacaoPerfilCatalogo.subcategoriaInstituicao;

  List<String> get _listaDisciplinas {
    if (widget.loja != null) {
      return widget.loja!.disciplinasEfetivasEducacao;
    }
    if (widget.disciplinas.isNotEmpty) {
      return widget.disciplinas
          .map((d) => d.trim())
          .where((d) => d.isNotEmpty)
          .toList();
    }
    final d = widget.disciplina.trim();
    return d.isNotEmpty ? [d] : const [];
  }

  @override
  void initState() {
    super.initState();
    _configurarTimer();
  }

  @override
  void didUpdateWidget(covariant RotacaoDisciplinaEducacaoBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    final antigo = oldWidget.loja?.disciplinasEfetivasEducacao.join('|') ??
        '${oldWidget.disciplina}|${oldWidget.disciplinas.join("|")}';
    final novo = widget.loja?.disciplinasEfetivasEducacao.join('|') ??
        '${widget.disciplina}|${widget.disciplinas.join("|")}';
    if (antigo != novo || _ehInstituicao) {
      _indiceAtual = 0;
      _configurarTimer();
    }
  }

  void _configurarTimer() {
    _timerRotacao?.cancel();
    _timerRotacao = null;
    if (!_ehInstituicao && _listaDisciplinas.length > 1) {
      _timerRotacao = Timer.periodic(const Duration(seconds: 5), (_) {
        if (!mounted) return;
        setState(() {
          _indiceAtual = (_indiceAtual + 1) % _listaDisciplinas.length;
        });
      });
    }
  }

  @override
  void dispose() {
    _timerRotacao?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lista = _listaDisciplinas;
    final ativa = (_ehInstituicao || lista.isEmpty)
        ? ''
        : lista[_indiceAtual % lista.length];
    return widget.builder(context, ativa);
  }
}

/// Renderiza o ícone contextual de um perfil de Educação:
/// - Instituição de Ensino: ícone de escola;
/// - Professor de Filosofia: coruja vetorial minimalista;
/// - Professor com múltiplas disciplinas: rotaciona os ícones a cada 10 segundos.
class IconePerfilEducacaoWidget extends StatefulWidget {
  final Loja? loja;
  final String subcategoria;
  final String disciplina;
  final List<String> disciplinas;
  final double size;
  final Color color;

  const IconePerfilEducacaoWidget({
    super.key,
    this.loja,
    this.subcategoria = '',
    this.disciplina = '',
    this.disciplinas = const [],
    this.size = 24,
    required this.color,
  });

  @override
  State<IconePerfilEducacaoWidget> createState() =>
      _IconePerfilEducacaoWidgetState();
}

class _IconePerfilEducacaoWidgetState extends State<IconePerfilEducacaoWidget> {
  Timer? _timerRotacao;
  int _indiceAtual = 0;

  bool get _ehInstituicao => widget.loja != null
      ? widget.loja!.ehInstituicaoEnsino
      : widget.subcategoria == EducacaoPerfilCatalogo.subcategoriaInstituicao;

  List<String> get _listaDisciplinas {
    if (widget.loja != null) {
      return widget.loja!.disciplinasEfetivasEducacao;
    }
    if (widget.disciplinas.isNotEmpty) {
      return widget.disciplinas
          .map((d) => d.trim())
          .where((d) => d.isNotEmpty)
          .toList();
    }
    final d = widget.disciplina.trim();
    return d.isNotEmpty ? [d] : const [];
  }

  @override
  void initState() {
    super.initState();
    _configurarTimer();
  }

  @override
  void didUpdateWidget(covariant IconePerfilEducacaoWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    final antigo = oldWidget.loja?.disciplinasEfetivasEducacao.join('|') ??
        '${oldWidget.disciplina}|${oldWidget.disciplinas.join("|")}';
    final novo = widget.loja?.disciplinasEfetivasEducacao.join('|') ??
        '${widget.disciplina}|${widget.disciplinas.join("|")}';
    if (antigo != novo || _ehInstituicao) {
      _indiceAtual = 0;
      _configurarTimer();
    }
  }

  void _configurarTimer() {
    _timerRotacao?.cancel();
    _timerRotacao = null;
    if (!_ehInstituicao && _listaDisciplinas.length > 1) {
      _timerRotacao = Timer.periodic(const Duration(seconds: 5), (_) {
        if (!mounted) return;
        setState(() {
          _indiceAtual = (_indiceAtual + 1) % _listaDisciplinas.length;
        });
      });
    }
  }

  @override
  void dispose() {
    _timerRotacao?.cancel();
    super.dispose();
  }

  Widget _construirIconeDisciplina(String disc) {
    final size = widget.size;
    final color = widget.color;
    final assetPath = EducacaoPerfilCatalogo.assetIconeParaDisciplina(disc);
    if (assetPath != null) {
      return Image.asset(
        assetPath,
        key: ValueKey('img_$disc'),
        width: size,
        height: size,
        color: color,
        colorBlendMode: BlendMode.srcIn,
        fit: BoxFit.contain,
        errorBuilder: (_, _, _) => EducacaoPerfilCatalogo.ehFilosofia(disc)
            ? SizedBox(
                width: size,
                height: size,
                child: CustomPaint(
                  painter: _CorujaFilosofiaPainter(color: color),
                ),
              )
            : Icon(
                EducacaoPerfilCatalogo.iconeParaDisciplina(disc),
                size: size,
                color: color,
              ),
      );
    }

    if (EducacaoPerfilCatalogo.ehFilosofia(disc)) {
      return SizedBox(
        key: ValueKey('coruja_$disc'),
        width: size,
        height: size,
        child: CustomPaint(painter: _CorujaFilosofiaPainter(color: color)),
      );
    }

    if (disc.trim().isNotEmpty) {
      return Icon(
        EducacaoPerfilCatalogo.iconeParaDisciplina(disc),
        key: ValueKey('ico_$disc'),
        size: size,
        color: color,
      );
    }

    return Icon(
      Icons.school_outlined,
      key: const ValueKey('ico_padrao'),
      size: size,
      color: color,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_ehInstituicao) {
      return Icon(
        Icons.account_balance_outlined,
        size: widget.size,
        color: widget.color,
      );
    }

    final lista = _listaDisciplinas;
    if (lista.isEmpty) {
      return Icon(
        Icons.school_outlined,
        size: widget.size,
        color: widget.color,
      );
    }

    if (lista.length == 1) {
      return _construirIconeDisciplina(lista.first);
    }

    final discAtual = lista[_indiceAtual % lista.length];
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 350),
      child: _construirIconeDisciplina(discAtual),
    );
  }
}

class _CorujaFilosofiaPainter extends CustomPainter {
  final Color color;

  const _CorujaFilosofiaPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = (size.width * 0.08).clamp(1.3, 2.6)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    final w = size.width;
    final h = size.height;

    // Contorno da cabeça e orelhas da coruja
    final corpo = Path()
      ..moveTo(w * 0.24, h * 0.22)
      ..lineTo(w * 0.34, h * 0.30)
      ..quadraticBezierTo(w * 0.50, h * 0.25, w * 0.66, h * 0.30)
      ..lineTo(w * 0.76, h * 0.22)
      ..quadraticBezierTo(w * 0.82, h * 0.52, w * 0.72, h * 0.78)
      ..quadraticBezierTo(w * 0.50, h * 0.90, w * 0.28, h * 0.78)
      ..quadraticBezierTo(w * 0.18, h * 0.52, w * 0.24, h * 0.22)
      ..close();
    canvas.drawPath(corpo, stroke);

    // Olhos grandes
    final eyeR = w * 0.11;
    final leftEye = Offset(w * 0.38, h * 0.45);
    final rightEye = Offset(w * 0.62, h * 0.45);
    canvas.drawCircle(leftEye, eyeR, stroke);
    canvas.drawCircle(rightEye, eyeR, stroke);

    // Pupilas
    canvas.drawCircle(leftEye, eyeR * 0.38, fill);
    canvas.drawCircle(rightEye, eyeR * 0.38, fill);

    // Bico triangular
    final bico = Path()
      ..moveTo(w * 0.45, h * 0.54)
      ..lineTo(w * 0.55, h * 0.54)
      ..lineTo(w * 0.50, h * 0.64)
      ..close();
    canvas.drawPath(bico, fill);

    // Detalhe das asas / peito
    final asa = Path()
      ..moveTo(w * 0.34, h * 0.68)
      ..quadraticBezierTo(w * 0.50, h * 0.76, w * 0.66, h * 0.68);
    canvas.drawPath(asa, stroke);
  }

  @override
  bool shouldRepaint(covariant _CorujaFilosofiaPainter oldDelegate) {
    return oldDelegate.color != color;
  }
}
