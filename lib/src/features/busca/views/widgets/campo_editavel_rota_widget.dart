import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/texto_rolante.dart';

/// Campo editável de ponto de rota (origem, parada ou destino) com alça de
/// arraste imediato (`ReorderableDragStartListener`), texto rente ao início e
/// `TextoRolante` quando não focado.
class CampoEditavelRotaWidget extends StatefulWidget {
  final AppTheme theme;
  final int dragIndex;
  final TextEditingController controller;
  final FocusNode focusNode;
  final String hint;
  final Widget? trailing;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSubmitted;
  final VoidCallback onTapField;

  const CampoEditavelRotaWidget({
    super.key,
    required this.theme,
    required this.dragIndex,
    required this.controller,
    required this.focusNode,
    required this.hint,
    this.trailing,
    required this.onChanged,
    required this.onSubmitted,
    required this.onTapField,
  });

  @override
  State<CampoEditavelRotaWidget> createState() =>
      _CampoEditavelRotaWidgetState();
}

class _CampoEditavelRotaWidgetState extends State<CampoEditavelRotaWidget> {
  @override
  void initState() {
    super.initState();
    widget.focusNode.addListener(_aoMudarFoco);
    widget.controller.addListener(_aoMudarTexto);
  }

  @override
  void didUpdateWidget(covariant CampoEditavelRotaWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      oldWidget.focusNode.removeListener(_aoMudarFoco);
      widget.focusNode.addListener(_aoMudarFoco);
    }
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_aoMudarTexto);
      widget.controller.addListener(_aoMudarTexto);
    }
  }

  @override
  void dispose() {
    widget.focusNode.removeListener(_aoMudarFoco);
    widget.controller.removeListener(_aoMudarTexto);
    super.dispose();
  }

  void _aoMudarFoco() {
    if (mounted) setState(() {});
  }

  void _aoMudarTexto() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final textoAtual = widget.controller.text;
    final mostrarRolante = !widget.focusNode.hasFocus && textoAtual.isNotEmpty;
    final estiloTexto = theme.getTextStyle(
      fontSize: 12.5,
      color: theme.textColor,
    );

    return Container(
      height: 38,
      padding: const EdgeInsets.only(left: 2, right: 6),
      decoration: BoxDecoration(
        color: theme.backgroundColor.withValues(alpha: 0.42),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: theme.borderColor.withValues(alpha: 0.7),
        ),
      ),
      child: Row(
        children: [
          ReorderableDragStartListener(
            index: widget.dragIndex,
            child: MouseRegion(
              cursor: SystemMouseCursors.grab,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 6),
                child: Icon(
                  Icons.drag_indicator_rounded,
                  size: 16,
                  color: theme.secondaryTextColor.withValues(alpha: 0.8),
                ),
              ),
            ),
          ),
          Expanded(
            child: mostrarRolante
                ? GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      widget.focusNode.requestFocus();
                      widget.onTapField();
                    },
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: TextoRolante(
                        texto: textoAtual,
                        style: estiloTexto,
                      ),
                    ),
                  )
                : TextField(
                    controller: widget.controller,
                    focusNode: widget.focusNode,
                    onChanged: widget.onChanged,
                    onSubmitted: widget.onSubmitted,
                    onTap: widget.onTapField,
                    style: estiloTexto,
                    decoration: InputDecoration(
                      hintText: widget.hint,
                      hintStyle: theme.getTextStyle(
                        fontSize: 12,
                        color: theme.secondaryTextColor,
                      ),
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
          ),
          ?widget.trailing,
        ],
      ),
    );
  }
}

/// Chip compacto de modalidade (Solicitar carro / moto / delivery) no painel de rotas.
class ChipModalidadeRotaWidget extends StatelessWidget {
  final AppTheme theme;
  final String label;
  final VoidCallback onTap;

  const ChipModalidadeRotaWidget({
    super.key,
    required this.theme,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
          decoration: BoxDecoration(
            color: theme.backgroundColor.withValues(alpha: 0.4),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: theme.borderColor.withValues(alpha: 0.7),
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.getTextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: theme.textColor,
            ),
          ),
        ),
      ),
    );
  }
}
