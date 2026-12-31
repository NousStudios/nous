import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/card_hover_nous.dart';
import 'package:nous/src/core/widgets/estado_vazio_container.dart';
import 'package:nous/src/core/widgets/texto_rolante.dart';
import 'package:nous/src/features/pdv/models/mapa_arquitetural.dart';
import 'package:nous/src/features/pdv/services/mapa_arquitetural_service.dart';

/// Lista filtrável de arquivos de um módulo (ou de resultados de busca),
/// com chips por camada e indicador visual de saúde (teto de linhas).
class MapaListaArquivosWidget extends StatelessWidget {
  final AppTheme theme;
  final List<MapaArquiteturalArquivo> arquivos;
  final String? camadaSelecionada;
  final String? arquivoSelecionadoId;
  final bool mostrarModuloNoSubtitulo;
  final ValueChanged<String?> onSelecionarCamada;
  final ValueChanged<MapaArquiteturalArquivo> onSelecionarArquivo;

  const MapaListaArquivosWidget({
    super.key,
    required this.theme,
    required this.arquivos,
    this.camadaSelecionada,
    this.arquivoSelecionadoId,
    this.mostrarModuloNoSubtitulo = false,
    required this.onSelecionarCamada,
    required this.onSelecionarArquivo,
  });

  static const List<String> _ordemCamadas = [
    'views',
    'widgets',
    'dialogs',
    'state',
    'services',
    'models',
    'outros',
  ];

  @override
  Widget build(BuildContext context) {
    final contagemPorCamada = <String, int>{};
    for (final arq in arquivos) {
      contagemPorCamada[arq.layer] = (contagemPorCamada[arq.layer] ?? 0) + 1;
    }

    final filtrados = camadaSelecionada == null
        ? arquivos
        : arquivos
            .where((a) => a.layer == camadaSelecionada)
            .toList(growable: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (contagemPorCamada.length > 1) ...[
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _chipCamada(
                  label: 'Todos (${arquivos.length})',
                  ativo: camadaSelecionada == null,
                  onTap: () => onSelecionarCamada(null),
                ),
                const SizedBox(width: 6),
                for (final camada in _ordemCamadas)
                  if ((contagemPorCamada[camada] ?? 0) > 0) ...[
                    _chipCamada(
                      label:
                          '${MapaArquiteturalArquivo.rotuloCamada(camada)} (${contagemPorCamada[camada]})',
                      ativo: camadaSelecionada == camada,
                      onTap: () => onSelecionarCamada(camada),
                    ),
                    const SizedBox(width: 6),
                  ],
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        if (filtrados.isEmpty)
          EstadoVazioContainer(
            theme: theme,
            mensagem:
                'Nenhum arquivo encontrado. Limpe o filtro de camada ou busque outro termo.',
          )
        else
          ...filtrados.map(_cardArquivo),
      ],
    );
  }

  Widget _chipCamada({
    required String label,
    required bool ativo,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: ativo
              ? theme.buttonColor
              : theme.cardBackgroundColor.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: ativo
                ? theme.buttonColor
                : theme.borderColor.withValues(alpha: 0.55),
          ),
        ),
        child: Text(
          label,
          style: theme.getTextStyle(
            fontSize: 11,
            fontWeight: ativo ? FontWeight.w700 : FontWeight.w500,
            color: ativo ? theme.buttonTextColor : theme.textColor,
          ),
        ),
      ),
    );
  }

  Widget _cardArquivo(MapaArquiteturalArquivo arq) {
    final selecionado = arq.id == arquivoSelecionadoId;
    final fmt = MapaArquiteturalService.formatarNumeroMilhar;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: CardHoverNous(
        theme: theme,
        onTap: () => onSelecionarArquivo(arq),
        borderRadius: 11,
        selecionado: selecionado,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 5),
              child: _indicadorSaude(arq.saude),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextoRolante(
                          texto: arq.file,
                          style: theme.getTextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: theme.textColor,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${fmt(arq.lines)} l.',
                        style: theme.getTextStyle(
                          fontSize: 11,
                          color: _corSaude(arq.saude),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    mostrarModuloNoSubtitulo
                        ? '${arq.mod} • ${arq.rotuloCamadaAtual}'
                        : (arq.sub.isNotEmpty
                            ? '${arq.sub} • ${arq.rotuloCamadaAtual}'
                            : arq.rotuloCamadaAtual),
                    style: theme.getTextStyle(
                      fontSize: 11,
                      color: theme.secondaryTextColor.withValues(alpha: 0.9),
                    ),
                  ),
                  if (arq.summary.isNotEmpty) ...[
                    const SizedBox(height: 5),
                    Text(
                      arq.summary,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme
                          .getTextStyle(
                            fontSize: 12,
                            color: theme.secondaryTextColor,
                          )
                          .copyWith(height: 1.3),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 4),
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Icon(
                Icons.chevron_right_rounded,
                size: 16,
                color: theme.secondaryTextColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _indicadorSaude(SaudeArquivoMapa saude) {
    return Container(
      width: 9,
      height: 9,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: _corSaude(saude),
      ),
    );
  }

  Color _corSaude(SaudeArquivoMapa saude) {
    switch (saude) {
      case SaudeArquivoMapa.acimaTeto:
        return theme.dangerColor;
      case SaudeArquivoMapa.atencao:
        return theme.textColor;
      case SaudeArquivoMapa.saudavel:
        return theme.secondaryTextColor;
    }
  }
}
