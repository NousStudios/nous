import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/themed_text_field.dart';
import 'package:nous/src/features/auth/models/registro_identidade.dart';

class ResultadoNovoRegistroIdentidade {
  final CategoriaRegistroIdentidade categoria;
  final CamadaVisibilidadeIdentidade camada;
  final String titulo;
  final String descricao;

  const ResultadoNovoRegistroIdentidade({
    required this.categoria,
    required this.camada,
    required this.titulo,
    required this.descricao,
  });
}

/// Diálogo para o titular registrar um novo item modular na Identidade do Usuário.
class AdicionarRegistroIdentidadeDialog extends StatefulWidget {
  final AppTheme theme;

  const AdicionarRegistroIdentidadeDialog({
    super.key,
    required this.theme,
  });

  static Future<ResultadoNovoRegistroIdentidade?> mostrar(
    BuildContext context, {
    required AppTheme theme,
  }) {
    return showDialog<ResultadoNovoRegistroIdentidade>(
      context: context,
      builder: (ctx) => AdicionarRegistroIdentidadeDialog(theme: theme),
    );
  }

  @override
  State<AdicionarRegistroIdentidadeDialog> createState() =>
      _AdicionarRegistroIdentidadeDialogState();
}

class _AdicionarRegistroIdentidadeDialogState
    extends State<AdicionarRegistroIdentidadeDialog> {
  CategoriaRegistroIdentidade _categoria = CategoriaRegistroIdentidade.saude;
  CamadaVisibilidadeIdentidade _camada =
      CamadaVisibilidadeIdentidade.privadoAutorizado;
  final _tituloCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  String? _erro;

  @override
  void dispose() {
    _tituloCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  String _nomeCategoria(CategoriaRegistroIdentidade c) {
    switch (c) {
      case CategoriaRegistroIdentidade.saude:
        return 'Saúde';
      case CategoriaRegistroIdentidade.patrimonio:
        return 'Patrimônio';
      case CategoriaRegistroIdentidade.juridico:
        return 'Jurídico';
      case CategoriaRegistroIdentidade.documento:
        return 'Documento';
    }
  }

  String _nomeCamada(CamadaVisibilidadeIdentidade v) {
    switch (v) {
      case CamadaVisibilidadeIdentidade.publico:
        return 'Público';
      case CamadaVisibilidadeIdentidade.emergencia:
        return 'Emergência';
      case CamadaVisibilidadeIdentidade.privadoAutorizado:
        return 'Sigiloso';
    }
  }

  void _salvar() {
    final titulo = _tituloCtrl.text.trim();
    if (titulo.isEmpty) {
      setState(() => _erro = 'Informe um título para o registro.');
      return;
    }
    Navigator.of(context).pop(
      ResultadoNovoRegistroIdentidade(
        categoria: _categoria,
        camada: _camada,
        titulo: titulo,
        descricao: _descCtrl.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    return Dialog(
      backgroundColor: theme.cardBackgroundColor,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: theme.borderColor),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 460,
          maxHeight: MediaQuery.sizeOf(context).height * 0.90,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Novo Registro de Identidade',
                textAlign: TextAlign.center,
                style: theme.getTextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: theme.textColor,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Categoria',
                style: theme.getTextStyle(
                  fontSize: 12,
                  color: theme.secondaryTextColor,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final cat in CategoriaRegistroIdentidade.values)
                    ChoiceChip(
                      label: Text(_nomeCategoria(cat)),
                      selected: _categoria == cat,
                      onSelected: (_) => setState(() => _categoria = cat),
                      selectedColor: theme.buttonColor,
                      backgroundColor: theme.backgroundColor,
                      labelStyle: theme.getTextStyle(
                        fontSize: 11.5,
                        color: _categoria == cat
                            ? theme.buttonTextColor
                            : theme.textColor,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'Visibilidade',
                style: theme.getTextStyle(
                  fontSize: 12,
                  color: theme.secondaryTextColor,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final cam in CamadaVisibilidadeIdentidade.values)
                    ChoiceChip(
                      label: Text(_nomeCamada(cam)),
                      selected: _camada == cam,
                      onSelected: (_) => setState(() => _camada = cam),
                      selectedColor: theme.buttonColor,
                      backgroundColor: theme.backgroundColor,
                      labelStyle: theme.getTextStyle(
                        fontSize: 11.5,
                        color: _camada == cam
                            ? theme.buttonTextColor
                            : theme.textColor,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              ThemedTextField(
                theme: theme,
                controller: _tituloCtrl,
                label: 'Título do registro',
                obrigatorio: true,
                onChanged: (_) {
                  if (_erro != null) setState(() => _erro = null);
                },
              ),
              const SizedBox(height: 10),
              ThemedTextField(
                theme: theme,
                controller: _descCtrl,
                label: 'Detalhes ou observações (opcional)',
                linhas: 3,
              ),
              if (_erro != null) ...[
                const SizedBox(height: 8),
                Text(
                  _erro!,
                  textAlign: TextAlign.center,
                  style: theme.getTextStyle(
                    fontSize: 11.5,
                    color: theme.dangerColor,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                runSpacing: 8,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(
                      'Cancelar',
                      style: theme.getTextStyle(color: theme.secondaryTextColor),
                    ),
                  ),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: theme.buttonColor,
                      foregroundColor: theme.buttonTextColor,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: _salvar,
                    child: Text(
                      'Salvar Registro',
                      style: theme.getTextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: theme.buttonTextColor,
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
  }
}
