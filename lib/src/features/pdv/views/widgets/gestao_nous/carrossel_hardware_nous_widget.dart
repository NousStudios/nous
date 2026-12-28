import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/pdv/data/gestao_financeira_nous_dados.dart';

/// Carrossel horizontal "Peças que precisamos conquistar" (1º Computador de Produção),
/// espelhando a seção 3 de `www.nousstudios.com.br/apoio.html` com fotos locais.
class CarrosselHardwareNousWidget extends StatefulWidget {
  final AppTheme theme;

  const CarrosselHardwareNousWidget({
    super.key,
    required this.theme,
  });

  @override
  State<CarrosselHardwareNousWidget> createState() =>
      _CarrosselHardwareNousWidgetState();
}

class _CarrosselHardwareNousWidgetState
    extends State<CarrosselHardwareNousWidget> {
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _rolar(int direcao) {
    if (!_scrollController.hasClients) return;
    final destino = (_scrollController.offset + (direcao * 336.0))
        .clamp(0.0, _scrollController.position.maxScrollExtent);
    _scrollController.animateTo(
      destino,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '1º COMPUTADOR DE PRODUÇÃO',
                    style: theme.getTextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: theme.secondaryTextColor,
                    ).copyWith(letterSpacing: 1.4),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Peças que precisamos conquistar',
                    style: theme.getTextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.normal,
                      color: theme.textColor,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            _BotaoSetaHardware(
              theme: theme,
              icone: Icons.chevron_left_rounded,
              tooltip: 'Anterior',
              onPressed: () => _rolar(-1),
            ),
            const SizedBox(width: 6),
            _BotaoSetaHardware(
              theme: theme,
              icone: Icons.chevron_right_rounded,
              tooltip: 'Próximo',
              onPressed: () => _rolar(1),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          'Abaixo estão duas boas opções de cada peça, explicadas de forma '
          'simples, para quem quiser acompanhar ou doar diretamente.',
          style: theme.getTextStyle(
            fontSize: 13.5,
            color: theme.secondaryTextColor,
          ).copyWith(height: 1.45),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 430,
          child: ScrollConfiguration(
            behavior: ScrollConfiguration.of(context).copyWith(
              scrollbars: false,
              dragDevices: {
                PointerDeviceKind.touch,
                PointerDeviceKind.mouse,
                PointerDeviceKind.trackpad,
              },
            ),
            child: ListView.separated(
              controller: _scrollController,
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.only(right: 4),
              itemCount: GestaoFinanceiraNousDados.pecasHardware.length,
              separatorBuilder: (_, _) => const SizedBox(width: 16),
              itemBuilder: (context, index) {
                final peca = GestaoFinanceiraNousDados.pecasHardware[index];
                return _CardPecaHardware(theme: theme, peca: peca);
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _CardPecaHardware extends StatelessWidget {
  final AppTheme theme;
  final PecaHardwareNous peca;

  const _CardPecaHardware({
    required this.theme,
    required this.peca,
  });

  @override
  Widget build(BuildContext context) {
    final largura = (MediaQuery.sizeOf(context).width * 0.82).clamp(280.0, 320.0);

    return Container(
      width: largura,
      decoration: BoxDecoration(
        color: theme.cardBackgroundColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.borderColor.withValues(alpha: 0.65)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 16 / 10,
            child: Container(
              decoration: BoxDecoration(
                color: theme.backgroundColor,
                border: Border(
                  bottom: BorderSide(
                    color: theme.borderColor.withValues(alpha: 0.6),
                  ),
                ),
              ),
              child: Image.asset(
                peca.imagemAsset,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => Center(
                  child: Icon(
                    Icons.memory_rounded,
                    size: 40,
                    color: theme.secondaryTextColor,
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    peca.titulo,
                    style: theme.getTextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.normal,
                      color: theme.textColor,
                    ).copyWith(height: 1.2),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    peca.finalidade,
                    style: theme.getTextStyle(
                      fontSize: 12.2,
                      color: theme.secondaryTextColor,
                    ).copyWith(height: 1.45),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const Spacer(),
                  for (int i = 0; i < peca.opcoes.length; i++) ...[
                    _LinhaOpcaoHardware(
                      theme: theme,
                      opcao: peca.opcoes[i],
                    ),
                    if (i < peca.opcoes.length - 1) const SizedBox(height: 8),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LinhaOpcaoHardware extends StatelessWidget {
  final AppTheme theme;
  final OpcaoHardwareNous opcao;

  const _LinhaOpcaoHardware({
    required this.theme,
    required this.opcao,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
      decoration: BoxDecoration(
        color: theme.backgroundColor.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: theme.borderColor.withValues(alpha: 0.55)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Expanded(
            child: Text(
              opcao.nome,
              style: theme.getTextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: theme.textColor,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            opcao.precoEstimado,
            style: theme.getTextStyle(
              fontSize: 11.5,
              color: theme.textColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _BotaoSetaHardware extends StatelessWidget {
  final AppTheme theme;
  final IconData icone;
  final String tooltip;
  final VoidCallback onPressed;

  const _BotaoSetaHardware({
    required this.theme,
    required this.icone,
    required this.tooltip,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: theme.cardBackgroundColor,
            shape: BoxShape.circle,
            border: Border.all(color: theme.borderColor.withValues(alpha: 0.7)),
          ),
          child: Icon(icone, size: 20, color: theme.textColor),
        ),
      ),
    );
  }
}
