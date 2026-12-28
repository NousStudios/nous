import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/pdv/data/gestao_financeira_nous_dados.dart';

/// Carrossel horizontal "Passo a passo até ficarmos online" + grade de custos imediatos,
/// espelhando a seção 1 de `www.nousstudios.com.br/apoio.html`.
class CarrosselEtapasNousWidget extends StatefulWidget {
  final AppTheme theme;

  const CarrosselEtapasNousWidget({
    super.key,
    required this.theme,
  });

  @override
  State<CarrosselEtapasNousWidget> createState() =>
      _CarrosselEtapasNousWidgetState();
}

class _CarrosselEtapasNousWidgetState extends State<CarrosselEtapasNousWidget> {
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _rolar(int direcao) {
    if (!_scrollController.hasClients) return;
    final destino = (_scrollController.offset + (direcao * 290.0))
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
                    'O QUE VEM PRIMEIRO',
                    style: theme.getTextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: theme.secondaryTextColor,
                    ).copyWith(letterSpacing: 1.4),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Passo a passo até ficarmos online',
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
            _BotaoSetaCarrossel(
              theme: theme,
              icone: Icons.chevron_left_rounded,
              tooltip: 'Anterior',
              onPressed: () => _rolar(-1),
            ),
            const SizedBox(width: 6),
            _BotaoSetaCarrossel(
              theme: theme,
              icone: Icons.chevron_right_rounded,
              tooltip: 'Próximo',
              onPressed: () => _rolar(1),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.check_rounded,
              size: 16,
              color: theme.secondaryTextColor,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                GestaoFinanceiraNousDados.notaDominioPago,
                style: theme.getTextStyle(
                  fontSize: 13,
                  color: theme.secondaryTextColor,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 240,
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
              itemCount: GestaoFinanceiraNousDados.etapasOnline.length,
              separatorBuilder: (_, _) => const SizedBox(width: 14),
              itemBuilder: (context, index) {
                final etapa = GestaoFinanceiraNousDados.etapasOnline[index];
                return _CardEtapaOnline(theme: theme, etapa: etapa);
              },
            ),
          ),
        ),
        const SizedBox(height: 28),
        Text(
          'Custos imediatos para manter o desenvolvimento',
          style: theme.getTextStyle(
            fontSize: 19,
            fontWeight: FontWeight.normal,
            color: theme.textColor,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'São os gastos mensais e anuais que permitem continuar programando, '
          'publicando versões e protegendo o nome e o código do projeto:',
          style: theme.getTextStyle(
            fontSize: 13,
            color: theme.secondaryTextColor,
          ).copyWith(height: 1.45),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.only(top: 16),
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(color: theme.borderColor.withValues(alpha: 0.55)),
            ),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final itens = GestaoFinanceiraNousDados.custosImediatos;
              if (constraints.maxWidth < 560) {
                return Column(
                  children: [
                    for (int i = 0; i < itens.length; i++) ...[
                      _CardCustoImediato(theme: theme, custo: itens[i]),
                      if (i < itens.length - 1) const SizedBox(height: 10),
                    ],
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (int i = 0; i < itens.length; i++) ...[
                    Expanded(
                      child: _CardCustoImediato(theme: theme, custo: itens[i]),
                    ),
                    if (i < itens.length - 1) const SizedBox(width: 10),
                  ],
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

class _CardEtapaOnline extends StatelessWidget {
  final AppTheme theme;
  final EtapaOnlineNous etapa;

  const _CardEtapaOnline({
    required this.theme,
    required this.etapa,
  });

  @override
  Widget build(BuildContext context) {
    final largura = (MediaQuery.sizeOf(context).width * 0.78).clamp(245.0, 270.0);

    return Container(
      width: largura,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: theme.cardBackgroundColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: theme.borderColor.withValues(alpha: 0.65)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            etapa.numero,
            style: theme.getTextStyle(
              fontSize: 30,
              fontWeight: FontWeight.normal,
              color: theme.textColor,
            ).copyWith(height: 1.0),
          ),
          const SizedBox(height: 10),
          Text(
            etapa.titulo,
            style: theme.getTextStyle(
              fontSize: 16.5,
              fontWeight: FontWeight.w500,
              color: theme.textColor,
            ).copyWith(height: 1.25),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 8),
          Expanded(
            child: Text(
              etapa.descricao,
              style: theme.getTextStyle(
                fontSize: 12,
                color: theme.secondaryTextColor,
              ).copyWith(height: 1.48),
              overflow: TextOverflow.fade,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.only(top: 10),
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(color: theme.borderColor.withValues(alpha: 0.5)),
              ),
            ),
            child: Text(
              etapa.custo,
              style: theme.getTextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: theme.textColor,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

class _CardCustoImediato extends StatelessWidget {
  final AppTheme theme;
  final CustoImediatoNous custo;

  const _CardCustoImediato({
    required this.theme,
    required this.custo,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.backgroundColor.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: theme.borderColor.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            custo.descricao,
            style: theme.getTextStyle(
              fontSize: 12,
              color: theme.secondaryTextColor,
            ).copyWith(height: 1.35),
          ),
          const SizedBox(height: 6),
          Text(
            custo.valor,
            style: theme.getTextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: theme.textColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _BotaoSetaCarrossel extends StatelessWidget {
  final AppTheme theme;
  final IconData icone;
  final String tooltip;
  final VoidCallback onPressed;

  const _BotaoSetaCarrossel({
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
