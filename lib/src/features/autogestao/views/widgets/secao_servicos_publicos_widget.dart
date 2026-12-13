import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/autogestao/models/servico_publico_item.dart';
import 'package:nous/src/features/autogestao/views/widgets/card_hover_autogestao.dart';

/// Primeiro bloco da tela Governança e Gestão: Serviços Públicos com
/// subcontainers em rolagem horizontal e hover independente no bloco e nos cards.
class SecaoServicosPublicosWidget extends StatefulWidget {
  final AppTheme theme;
  final VoidCallback onAbrirTodosServicos;
  final ValueChanged<ServicoPublicoItem> onAbrirServico;

  const SecaoServicosPublicosWidget({
    super.key,
    required this.theme,
    required this.onAbrirTodosServicos,
    required this.onAbrirServico,
  });

  @override
  State<SecaoServicosPublicosWidget> createState() =>
      _SecaoServicosPublicosWidgetState();
}

class _SecaoServicosPublicosWidgetState
    extends State<SecaoServicosPublicosWidget> {
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    const itens = ServicoPublicoItem.catalogo;

    return CardHoverAutogestao(
      theme: theme,
      onTap: widget.onAbrirTodosServicos,
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const SizedBox(width: 24),
              Expanded(
                child: Text(
                  'Serviços Públicos',
                  textAlign: TextAlign.center,
                  style: theme.getTextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: theme.textColor,
                  ),
                ),
              ),
              Icon(
                Icons.arrow_forward_ios_rounded,
                size: 14,
                color: theme.secondaryTextColor,
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 112,
            child: Scrollbar(
              controller: _scrollController,
              thumbVisibility: false,
              child: ListView.separated(
                controller: _scrollController,
                scrollDirection: Axis.horizontal,
                itemCount: itens.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (ctx, index) {
                  final servico = itens[index];
                  return CardHoverAutogestao(
                    theme: theme,
                    destaqueInterno: true,
                    width: 122,
                    borderRadius: 10,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 12,
                    ),
                    onTap: () => widget.onAbrirServico(servico),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          servico.icone,
                          size: 30,
                          color: theme.textColor,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          servico.titulo,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: theme.getTextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: theme.textColor,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
