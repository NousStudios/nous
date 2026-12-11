import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/autogestao/models/pasta_social.dart';
import 'package:nous/src/features/autogestao/services/pastas_sociais_service.dart';

/// Diálogo centralizado para criação de uma nova Pasta de Gestão Social.
class DialogCriarPastaSocial extends StatefulWidget {
  final AppTheme theme;
  final String criadorCpf;
  final String criadorNome;

  const DialogCriarPastaSocial({
    super.key,
    required this.theme,
    required this.criadorCpf,
    required this.criadorNome,
  });

  static Future<PastaSocial?> mostrar(
    BuildContext context, {
    required AppTheme theme,
    required String criadorCpf,
    required String criadorNome,
  }) {
    return showDialog<PastaSocial>(
      context: context,
      builder: (dialogCtx) => Dialog(
        backgroundColor: theme.cardBackgroundColor,
        insetPadding: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: theme.borderColor),
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 480,
            maxHeight: MediaQuery.sizeOf(dialogCtx).height * 0.90,
          ),
          child: SingleChildScrollView(
            child: DialogCriarPastaSocial(
              theme: theme,
              criadorCpf: criadorCpf,
              criadorNome: criadorNome,
            ),
          ),
        ),
      ),
    );
  }

  @override
  State<DialogCriarPastaSocial> createState() => _DialogCriarPastaSocialState();
}

class _DialogCriarPastaSocialState extends State<DialogCriarPastaSocial> {
  final TextEditingController _nomeCtrl = TextEditingController();
  final TextEditingController _descricaoCtrl = TextEditingController();
  NivelPastaSocial _nivel = NivelPastaSocial.bairro;
  bool _salvando = false;

  @override
  void dispose() {
    _nomeCtrl.dispose();
    _descricaoCtrl.dispose();
    super.dispose();
  }

  Future<void> _criar() async {
    final nome = _nomeCtrl.text.trim();
    if (nome.isEmpty || _salvando) return;
    setState(() => _salvando = true);
    try {
      final pasta = await PastasSociaisService.criarPasta(
        nome: nome,
        nivel: _nivel,
        descricao: _descricaoCtrl.text.trim(),
        criadorCpf: widget.criadorCpf,
        criadorNome: widget.criadorNome,
      );
      if (mounted) Navigator.of(context).pop(pasta);
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    return Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.create_new_folder_outlined, color: theme.textColor),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Nova Pasta de Gestão Social',
                  style: theme.getTextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: theme.textColor,
                  ),
                ),
              ),
              IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: Icon(Icons.close, color: theme.secondaryTextColor),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Cada pasta funciona como uma conta pública transparente e grupo coletivo para propor, votar e financiar projetos.',
            style: theme.getTextStyle(
              fontSize: 12.5,
              color: theme.secondaryTextColor,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Nome da Pasta *',
            style: theme.getTextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: theme.textColor,
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _nomeCtrl,
            style: theme.getTextStyle(fontSize: 14, color: theme.textColor),
            decoration: InputDecoration(
              hintText: 'Ex.: Bairro Centro, Saúde Popular, Associação...',
              hintStyle: theme.getTextStyle(
                fontSize: 13,
                color: theme.secondaryTextColor,
              ),
              filled: true,
              fillColor: theme.backgroundColor.withValues(alpha: 0.45),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: theme.borderColor),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(
                  color: theme.borderColor.withValues(alpha: 0.6),
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Abrangência / Escopo',
            style: theme.getTextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: theme.textColor,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: NivelPastaSocial.values.map((nivel) {
              final selecionado = _nivel == nivel;
              return ChoiceChip(
                label: Text(
                  nivel.rotulo,
                  style: theme.getTextStyle(
                    fontSize: 12,
                    fontWeight:
                        selecionado ? FontWeight.bold : FontWeight.normal,
                    color: selecionado
                        ? theme.backgroundColor
                        : theme.textColor,
                  ),
                ),
                selected: selecionado,
                selectedColor: theme.textColor,
                backgroundColor: theme.backgroundColor.withValues(alpha: 0.4),
                side: BorderSide(color: theme.borderColor),
                onSelected: (_) => setState(() => _nivel = nivel),
              );
            }).toList(),
          ),
          const SizedBox(height: 14),
          Text(
            'Finalidade e Descrição',
            style: theme.getTextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: theme.textColor,
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _descricaoCtrl,
            maxLines: 3,
            style: theme.getTextStyle(fontSize: 13.5, color: theme.textColor),
            decoration: InputDecoration(
              hintText:
                  'Explique o propósito desta pasta e como o orçamento será deliberado...',
              hintStyle: theme.getTextStyle(
                fontSize: 12.5,
                color: theme.secondaryTextColor,
              ),
              filled: true,
              fillColor: theme.backgroundColor.withValues(alpha: 0.45),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: theme.borderColor),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(
                  color: theme.borderColor.withValues(alpha: 0.6),
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: _salvando ? null : () => Navigator.of(context).pop(),
                child: Text(
                  'Cancelar',
                  style: theme.getTextStyle(color: theme.secondaryTextColor),
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                onPressed: _salvando ? null : _criar,
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.buttonColor,
                  foregroundColor: theme.buttonTextColor,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: Text(
                  _salvando ? 'Criando...' : 'Criar Pasta',
                  style: theme.getTextStyle(
                    fontWeight: FontWeight.bold,
                    color: theme.buttonTextColor,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
