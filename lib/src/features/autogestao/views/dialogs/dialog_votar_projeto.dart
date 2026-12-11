import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/themed_switch.dart';
import 'package:nous/src/features/autogestao/models/voto_projeto.dart';

class ResultadoVotoProjeto {
  final bool favoravel;
  final String justificativa;
  final bool ehPropostaAlternativa;

  const ResultadoVotoProjeto({
    required this.favoravel,
    required this.justificativa,
    required this.ehPropostaAlternativa,
  });
}

/// Diálogo solene de Democracia Direta:
/// exige leitura e aceite da responsabilidade pública + justificativa escrita obrigatória.
class DialogVotarProjeto extends StatefulWidget {
  final AppTheme theme;
  final String tituloProjeto;
  final bool favoravelInicial;
  final VotoProjeto? votoAnterior;

  const DialogVotarProjeto({
    super.key,
    required this.theme,
    required this.tituloProjeto,
    required this.favoravelInicial,
    this.votoAnterior,
  });

  static Future<ResultadoVotoProjeto?> mostrar(
    BuildContext context, {
    required AppTheme theme,
    required String tituloProjeto,
    required bool favoravelInicial,
    VotoProjeto? votoAnterior,
  }) {
    return showDialog<ResultadoVotoProjeto>(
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
            maxWidth: 500,
            maxHeight: MediaQuery.sizeOf(dialogCtx).height * 0.90,
          ),
          child: SingleChildScrollView(
            child: DialogVotarProjeto(
              theme: theme,
              tituloProjeto: tituloProjeto,
              favoravelInicial: favoravelInicial,
              votoAnterior: votoAnterior,
            ),
          ),
        ),
      ),
    );
  }

  @override
  State<DialogVotarProjeto> createState() => _DialogVotarProjetoState();
}

class _DialogVotarProjetoState extends State<DialogVotarProjeto> {
  late bool _favoravel;
  late bool _ehPropostaAlternativa;
  late TextEditingController _justificativaCtrl;
  bool _aceitouResponsabilidade = false;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _favoravel = widget.favoravelInicial;
    _ehPropostaAlternativa = widget.votoAnterior?.ehPropostaAlternativa ?? false;
    _justificativaCtrl = TextEditingController(
      text: widget.votoAnterior?.justificativa ?? '',
    );
  }

  @override
  void dispose() {
    _justificativaCtrl.dispose();
    super.dispose();
  }

  void _confirmar() {
    final texto = _justificativaCtrl.text.trim();
    if (!_aceitouResponsabilidade) {
      setState(
        () => _erro =
            'Você precisa declarar ciência da transparência pública do voto.',
      );
      return;
    }
    if (texto.length < 10) {
      setState(
        () => _erro =
            'Escreva uma justificativa clara (mínimo de 10 caracteres) explicando seu raciocínio.',
      );
      return;
    }
    Navigator.of(context).pop(
      ResultadoVotoProjeto(
        favoravel: _favoravel,
        justificativa: texto,
        ehPropostaAlternativa: _ehPropostaAlternativa,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final editando = widget.votoAnterior != null;

    return Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.how_to_vote_outlined, color: theme.textColor),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  editando
                      ? 'Alterar Voto Justificado'
                      : 'Registrar Voto Justificado',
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
          const SizedBox(height: 6),
          Text(
            widget.tituloProjeto,
            style: theme.getTextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: theme.textColor,
            ),
          ),
          const SizedBox(height: 12),

          // Bloco solene de transparência
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.backgroundColor.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: theme.borderColor.withValues(alpha: 0.8),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Compromisso de Democracia Direta e Transparência',
                  style: theme.getTextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                    color: theme.textColor,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'No Nous, votar não é um simples curtir ou descurtir. Seu voto e sua justificativa ficam públicos com seu nome para que toda a comunidade compreenda o seu raciocínio. ${editando ? "Como você está alterando um voto anterior, a versão anterior permanecerá registrada no histórico público de auditoria." : "Caso altere seu voto no futuro, o histórico anterior permanecerá visível para transparência."}',
                  style: theme.getTextStyle(
                    fontSize: 12,
                    color: theme.secondaryTextColor,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Seletor Positivo / Negativo
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => setState(() => _favoravel = true),
                  style: OutlinedButton.styleFrom(
                    backgroundColor: _favoravel
                        ? theme.textColor
                        : Colors.transparent,
                    foregroundColor: _favoravel
                        ? theme.backgroundColor
                        : theme.textColor,
                    side: BorderSide(color: theme.borderColor),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  icon: const Icon(Icons.thumb_up_outlined, size: 17),
                  label: Text(
                    'Voto Positivo',
                    style: theme.getTextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: _favoravel
                          ? theme.backgroundColor
                          : theme.textColor,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => setState(() => _favoravel = false),
                  style: OutlinedButton.styleFrom(
                    backgroundColor: !_favoravel
                        ? theme.dangerColor
                        : Colors.transparent,
                    foregroundColor: !_favoravel
                        ? theme.backgroundColor
                        : theme.dangerColor,
                    side: BorderSide(
                      color: !_favoravel
                          ? theme.dangerColor
                          : theme.borderColor,
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  icon: const Icon(Icons.thumb_down_outlined, size: 17),
                  label: Text(
                    'Voto Negativo',
                    style: theme.getTextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: !_favoravel
                          ? theme.backgroundColor
                          : theme.dangerColor,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Campo de Justificativa Obrigatória
          Text(
            'Justificativa do Voto (obrigatório) *',
            style: theme.getTextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: theme.textColor,
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _justificativaCtrl,
            maxLines: 4,
            style: theme.getTextStyle(fontSize: 13.5, color: theme.textColor),
            decoration: InputDecoration(
              hintText:
                  'Exponha seu raciocínio sobre este projeto, os impactos ou uma alternativa de solução...',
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
          const SizedBox(height: 12),

          // Opção de Proposta Alternativa
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Marcar como Proposta Alternativa',
                      style: theme.getTextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: theme.textColor,
                      ),
                    ),
                    Text(
                      'Destaca seu comentário como uma solução alternativa para o mesmo problema.',
                      style: theme.getTextStyle(
                        fontSize: 11.5,
                        color: theme.secondaryTextColor,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              ThemedSwitch(
                theme: theme,
                value: _ehPropostaAlternativa,
                onChanged: (v) => setState(() => _ehPropostaAlternativa = v),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Checkbox obrigatório de ciência
          InkWell(
            onTap: () => setState(
              () => _aceitouResponsabilidade = !_aceitouResponsabilidade,
            ),
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Checkbox(
                    value: _aceitouResponsabilidade,
                    activeColor: theme.textColor,
                    checkColor: theme.backgroundColor,
                    onChanged: (v) => setState(
                      () => _aceitouResponsabilidade = v ?? false,
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text(
                        'Li e concordo que meu voto e minha justificativa serão públicos e de minha responsabilidade.',
                        style: theme.getTextStyle(
                          fontSize: 12.5,
                          color: theme.textColor,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          if (_erro != null) ...[
            const SizedBox(height: 8),
            Text(
              _erro!,
              style: theme.getTextStyle(
                fontSize: 12,
                color: theme.dangerColor,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],

          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(
                  'Cancelar',
                  style: theme.getTextStyle(color: theme.secondaryTextColor),
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                onPressed: _confirmar,
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.buttonColor,
                  foregroundColor: theme.buttonTextColor,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: Text(
                  editando ? 'Confirmar Alteração' : 'Confirmar Voto Público',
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
