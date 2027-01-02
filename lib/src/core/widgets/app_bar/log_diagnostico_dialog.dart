import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nous/src/core/services/log_diagnostico_service.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/estado_vazio_container.dart';

/// Diálogo centralizado para visualizar, copiar e limpar o log local de erros.
class LogDiagnosticoDialog extends StatefulWidget {
  const LogDiagnosticoDialog({super.key});

  static Future<void> mostrar(BuildContext context) {
    return showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (_) => const LogDiagnosticoDialog(),
    );
  }

  @override
  State<LogDiagnosticoDialog> createState() => _LogDiagnosticoDialogState();
}

class _LogDiagnosticoDialogState extends State<LogDiagnosticoDialog> {
  final ScrollController _scrollController = ScrollController();
  List<String> _linhas = const [];
  String? _caminhoArquivo;
  bool _carregando = true;
  bool _copiado = false;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _carregar() async {
    setState(() => _carregando = true);
    final linhas = await LogDiagnosticoService.lerUltimasLinhas(limite: 250);
    final caminho = await LogDiagnosticoService.obterCaminhoArquivo();
    if (!mounted) return;
    setState(() {
      _linhas = linhas.reversed.toList();
      _caminhoArquivo = caminho;
      _carregando = false;
    });
  }

  Future<void> _copiarLog() async {
    if (_linhas.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: _linhas.reversed.join('\n')));
    if (!mounted) return;
    setState(() => _copiado = true);
    Future<void>.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copiado = false);
    });
  }

  Future<void> _confirmarLimpar(AppTheme theme) async {
    final confirmou = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: theme.cardBackgroundColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: theme.borderColor),
        ),
        title: Text(
          'Limpar log de diagnóstico?',
          style: theme.getTextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: theme.textColor,
          ),
        ),
        content: Text(
          'Todas as entradas salvas localmente neste aparelho serão apagadas.',
          style: theme.getTextStyle(color: theme.secondaryTextColor),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              'Cancelar',
              style: theme.getTextStyle(color: theme.secondaryTextColor),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              'Limpar',
              style: theme.getTextStyle(
                color: theme.dangerColor,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
    if (confirmou != true) return;
    await LogDiagnosticoService.limpar();
    await _carregar();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppTheme>(
      valueListenable: ThemeController.currentTheme,
      builder: (context, theme, _) {
        return Dialog(
          backgroundColor: theme.cardBackgroundColor,
          insetPadding: const EdgeInsets.all(16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: theme.borderColor),
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 640,
              maxHeight: MediaQuery.sizeOf(context).height * 0.90,
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.bug_report_outlined,
                        color: theme.textColor,
                        size: 22,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Log de Diagnóstico',
                          style: theme.getTextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: theme.textColor,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Atualizar',
                        onPressed: _carregando ? null : _carregar,
                        icon: Icon(
                          Icons.refresh,
                          color: theme.secondaryTextColor,
                          size: 20,
                        ),
                      ),
                    ],
                  ),
                  if (_caminhoArquivo != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Arquivo local (sem envio externo): $_caminhoArquivo',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.getTextStyle(
                        fontSize: 11,
                        color: theme.secondaryTextColor,
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Flexible(
                    child: _carregando
                        ? const Padding(
                            padding: EdgeInsets.all(32),
                            child: Center(child: CircularProgressIndicator()),
                          )
                        : _linhas.isEmpty
                        ? EstadoVazioContainer(
                            theme: theme,
                            mensagem:
                                'Nenhum erro registrado neste aparelho até o momento.',
                          )
                        : Container(
                            decoration: BoxDecoration(
                              color: theme.backgroundColor.withValues(
                                alpha: 0.45,
                              ),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: theme.borderColor.withValues(alpha: 0.6),
                              ),
                            ),
                            child: Scrollbar(
                              controller: _scrollController,
                              thumbVisibility: false,
                              thickness: 0,
                              child: ListView.separated(
                                controller: _scrollController,
                                shrinkWrap: true,
                                padding: const EdgeInsets.all(12),
                                itemCount: _linhas.length,
                                separatorBuilder: (_, _) => Divider(
                                  height: 12,
                                  color: theme.borderColor.withValues(
                                    alpha: 0.35,
                                  ),
                                ),
                                itemBuilder: (_, index) => SelectableText(
                                  _linhas[index],
                                  style: theme.getTextStyle(
                                    fontSize: 11.5,
                                    color: theme.textColor,
                                  ),
                                ),
                              ),
                            ),
                          ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (_linhas.isNotEmpty)
                        TextButton.icon(
                          onPressed: () => _confirmarLimpar(theme),
                          icon: Icon(
                            Icons.delete_outline,
                            size: 18,
                            color: theme.dangerColor,
                          ),
                          label: Text(
                            'Limpar',
                            style: theme.getTextStyle(color: theme.dangerColor),
                          ),
                        ),
                      if (_linhas.isNotEmpty)
                        TextButton.icon(
                          onPressed: _copiarLog,
                          icon: Icon(
                            _copiado ? Icons.check : Icons.copy_outlined,
                            size: 18,
                            color: theme.textColor,
                          ),
                          label: Text(
                            _copiado ? 'Copiado!' : 'Copiar Log',
                            style: theme.getTextStyle(color: theme.textColor),
                          ),
                        ),
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: Text(
                          'Fechar',
                          style: theme.getTextStyle(
                            color: theme.secondaryTextColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
