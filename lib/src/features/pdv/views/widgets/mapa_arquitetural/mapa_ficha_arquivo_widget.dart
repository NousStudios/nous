import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/texto_rolante.dart';
import 'package:nous/src/features/pdv/models/mapa_arquitetural.dart';
import 'package:nous/src/features/pdv/services/mapa_arquitetural_service.dart';
import 'package:url_launcher/url_launcher.dart';

/// Ficha completa de um arquivo Dart:
/// - Resumo em português simples ("O que faz")
/// - Detalhes técnicos recolhíveis (classes, métodos, tabelas e doc técnica)
/// - Navegação por conexões ("Usa" e "É usado por")
/// - Link externo para ver o código-fonte online sem inchar o app
class MapaFichaArquivoWidget extends StatefulWidget {
  final AppTheme theme;
  final MapaArquiteturalDados dados;
  final MapaArquiteturalArquivo arquivo;
  final ValueChanged<MapaArquiteturalArquivo> onAbrirArquivo;

  const MapaFichaArquivoWidget({
    super.key,
    required this.theme,
    required this.dados,
    required this.arquivo,
    required this.onAbrirArquivo,
  });

  @override
  State<MapaFichaArquivoWidget> createState() => _MapaFichaArquivoWidgetState();
}

class _MapaFichaArquivoWidgetState extends State<MapaFichaArquivoWidget> {
  bool _mostrarDetalhesTecnicos = false;

  @override
  void didUpdateWidget(covariant MapaFichaArquivoWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.arquivo.id != widget.arquivo.id) {
      _mostrarDetalhesTecnicos = false;
    }
  }

  Future<void> _abrirCodigoOnline() async {
    final uri = Uri.parse(
      MapaArquiteturalService.urlArquivoGitHub(widget.arquivo),
    );
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final arq = widget.arquivo;
    final mod = widget.dados.modulosPorId[arq.mod];
    final usadosPor = widget.dados.usadoPor[arq.id] ?? const <String>[];
    final temTecnico = arq.techDoc.isNotEmpty ||
        arq.classes.isNotEmpty ||
        arq.methods.isNotEmpty ||
        arq.tables.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: theme.cardBackgroundColor.withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: theme.borderColor.withValues(alpha: 0.6)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextoRolante(
                          texto: arq.file,
                          style: theme.getTextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: theme.textColor,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'lib/src/${arq.id}',
                          style: theme.getTextStyle(
                            fontSize: 11,
                            color: theme.secondaryTextColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  _seloSaude(theme, arq),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  _chipInfo(theme, mod?.label ?? arq.mod),
                  _chipInfo(theme, arq.rotuloCamadaAtual),
                  _chipInfo(
                    theme,
                    '${MapaArquiteturalService.formatarNumeroMilhar(arq.lines)} linhas',
                  ),
                  if (arq.curated) _chipInfo(theme, 'Explicação curada'),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                'O que este arquivo faz',
                style: theme.getTextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: theme.textColor,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                arq.summary.isNotEmpty
                    ? arq.summary
                    : 'Arquivo parte do módulo ${mod?.label ?? arq.mod}.',
                style: theme
                    .getTextStyle(
                      fontSize: 13,
                      color: theme.secondaryTextColor,
                    )
                    .copyWith(height: 1.45),
              ),
              const SizedBox(height: 14),
              OutlinedButton.icon(
                onPressed: _abrirCodigoOnline,
                style: OutlinedButton.styleFrom(
                  foregroundColor: theme.textColor,
                  side: BorderSide(
                    color: theme.borderColor.withValues(alpha: 0.75),
                  ),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                icon: const Icon(Icons.open_in_new_rounded, size: 16),
                label: Text(
                  'Ver código-fonte no GitHub',
                  style: theme.getTextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: theme.textColor,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (temTecnico) ...[
          const SizedBox(height: 12),
          _blocoTecnico(theme, arq),
        ],
        const SizedBox(height: 12),
        _blocoConexoes(
          theme: theme,
          titulo: 'Usa (${arq.deps.length})',
          vazio: 'Não depende diretamente de outros arquivos do app.',
          ids: arq.deps,
        ),
        const SizedBox(height: 12),
        _blocoConexoes(
          theme: theme,
          titulo: 'É usado por (${usadosPor.length})',
          vazio: 'Nenhum outro arquivo importa este arquivo diretamente.',
          ids: usadosPor,
        ),
      ],
    );
  }

  Widget _blocoTecnico(AppTheme theme, MapaArquiteturalArquivo arq) {
    return Container(
      decoration: BoxDecoration(
        color: theme.cardBackgroundColor.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.borderColor.withValues(alpha: 0.55)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () {
              setState(() {
                _mostrarDetalhesTecnicos = !_mostrarDetalhesTecnicos;
              });
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Icon(
                    Icons.code_rounded,
                    size: 18,
                    color: theme.secondaryTextColor,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Detalhes técnicos',
                      style: theme.getTextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: theme.textColor,
                      ),
                    ),
                  ),
                  Icon(
                    _mostrarDetalhesTecnicos
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    size: 20,
                    color: theme.secondaryTextColor,
                  ),
                ],
              ),
            ),
          ),
          if (_mostrarDetalhesTecnicos)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (arq.techDoc.isNotEmpty) ...[
                    Text(
                      arq.techDoc,
                      style: theme
                          .getTextStyle(
                            fontSize: 12,
                            color: theme.secondaryTextColor,
                          )
                          .copyWith(height: 1.4),
                    ),
                    const SizedBox(height: 10),
                  ],
                  if (arq.classes.isNotEmpty)
                    _secaoListaCurta(theme, 'Classes', arq.classes),
                  if (arq.methods.isNotEmpty)
                    _secaoListaCurta(theme, 'Principais funções', arq.methods),
                  if (arq.tables.isNotEmpty)
                    _secaoListaCurta(theme, 'Tabelas SQLite', arq.tables),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _secaoListaCurta(AppTheme theme, String titulo, List<String> itens) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            titulo,
            style: theme.getTextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: theme.textColor,
            ),
          ),
          const SizedBox(height: 5),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: itens.map((t) => _chipInfo(theme, t)).toList(),
          ),
        ],
      ),
    );
  }

  Widget _blocoConexoes({
    required AppTheme theme,
    required String titulo,
    required String vazio,
    required List<String> ids,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.cardBackgroundColor.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.borderColor.withValues(alpha: 0.55)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            titulo,
            style: theme.getTextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: theme.textColor,
            ),
          ),
          const SizedBox(height: 8),
          if (ids.isEmpty)
            Text(
              vazio,
              style: theme.getTextStyle(
                fontSize: 12,
                color: theme.secondaryTextColor,
              ),
            )
          else
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: ids.map((id) {
                final destino = widget.dados.arquivosPorId[id];
                final label = destino?.file ?? id.split('/').last;
                return InkWell(
                  onTap: destino == null
                      ? null
                      : () => widget.onAbrirArquivo(destino),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: theme.backgroundColor.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: theme.borderColor.withValues(alpha: 0.5),
                      ),
                    ),
                    child: Text(
                      label,
                      style: theme.getTextStyle(
                        fontSize: 11,
                        color: destino != null
                            ? theme.textColor
                            : theme.secondaryTextColor,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
        ],
      ),
    );
  }

  Widget _seloSaude(AppTheme theme, MapaArquiteturalArquivo arq) {
    final (String texto, Color cor) = switch (arq.saude) {
      SaudeArquivoMapa.acimaTeto => ('Acima do teto', theme.dangerColor),
      SaudeArquivoMapa.atencao => ('Atenção', theme.textColor),
      SaudeArquivoMapa.saudavel => ('Saudável', theme.secondaryTextColor),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: cor.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: cor.withValues(alpha: 0.45)),
      ),
      child: Text(
        texto,
        style: theme.getTextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: cor,
        ),
      ),
    );
  }

  Widget _chipInfo(AppTheme theme, String texto) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: theme.backgroundColor.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: theme.borderColor.withValues(alpha: 0.4)),
      ),
      child: Text(
        texto,
        style: theme.getTextStyle(
          fontSize: 11,
          color: theme.secondaryTextColor,
        ),
      ),
    );
  }
}
