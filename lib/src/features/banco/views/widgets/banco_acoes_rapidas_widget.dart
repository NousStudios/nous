import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';

class AcaoBancoItem {
  final String titulo;
  final IconData icone;
  final String descricao;
  final String detalhesFuturo;
  final String? badge;

  const AcaoBancoItem({
    required this.titulo,
    required this.icone,
    required this.descricao,
    required this.detalhesFuturo,
    this.badge,
  });
}

/// Carrossel horizontal de botões circulares (clareza estilo Nubank) no tema Nous.
class BancoAcoesRapidasWidget extends StatelessWidget {
  final AppTheme theme;
  final List<AcaoBancoItem> acoes;
  final ValueChanged<AcaoBancoItem> onTapAcao;

  const BancoAcoesRapidasWidget({
    super.key,
    required this.theme,
    required this.acoes,
    required this.onTapAcao,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 108,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: acoes.length,
        separatorBuilder: (_, _) => const SizedBox(width: 14),
        itemBuilder: (ctx, i) {
          final acao = acoes[i];
          return _BotaoCircularAcao(
            theme: theme,
            acao: acao,
            onTap: () => onTapAcao(acao),
          );
        },
      ),
    );
  }
}

class _BotaoCircularAcao extends StatefulWidget {
  final AppTheme theme;
  final AcaoBancoItem acao;
  final VoidCallback onTap;

  const _BotaoCircularAcao({
    required this.theme,
    required this.acao,
    required this.onTap,
  });

  @override
  State<_BotaoCircularAcao> createState() => _BotaoCircularAcaoState();
}

class _BotaoCircularAcaoState extends State<_BotaoCircularAcao> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final acao = widget.acao;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: SizedBox(
          width: 72,
          child: Column(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 140),
                    curve: Curves.easeOut,
                    width: 62,
                    height: 62,
                    decoration: BoxDecoration(
                      color: _hover
                          ? theme.borderColor.withValues(alpha: 0.25)
                          : theme.cardBackgroundColor,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: _hover
                            ? theme.textColor
                            : theme.borderColor.withValues(alpha: 0.65),
                        width: 1.0,
                      ),
                    ),
                    child: Icon(
                      acao.icone,
                      size: 24,
                      color: theme.textColor,
                    ),
                  ),
                  if (acao.badge != null)
                    Positioned(
                      bottom: -4,
                      left: 6,
                      right: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 1.5,
                        ),
                        decoration: BoxDecoration(
                          color: theme.buttonColor,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          acao.badge!,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.getTextStyle(
                            fontSize: 8.5,
                            fontWeight: FontWeight.bold,
                            color: theme.buttonTextColor,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                acao.titulo,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.getTextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: theme.textColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
