import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/card_hover_nous.dart';
import 'package:nous/src/core/widgets/dialog_padrao_nous.dart';
import 'package:nous/src/core/widgets/themed_switch.dart';
import 'package:nous/src/core/widgets/themed_text_field.dart';
import 'package:nous/src/features/autogestao/educacao/models/curso_autogerido.dart';
import 'package:nous/src/features/autogestao/educacao/services/educacao_service.dart';
import 'package:nous/src/features/autogestao/models/pasta_social.dart';
import 'package:nous/src/features/autogestao/models/prestador_servico_publico.dart';

/// Modal para o Professor criar ou editar um curso livre/autogerido.
class DialogCriarCurso extends StatefulWidget {
  final AppTheme theme;
  final PrestadorServicoPublico professor;
  final List<PastaSocial> pastasDisponiveis;
  final CursoAutogerido? cursoExistente;

  const DialogCriarCurso({
    super.key,
    required this.theme,
    required this.professor,
    required this.pastasDisponiveis,
    this.cursoExistente,
  });

  static Future<CursoAutogerido?> mostrar(
    BuildContext context, {
    required AppTheme theme,
    required PrestadorServicoPublico professor,
    required List<PastaSocial> pastasDisponiveis,
    CursoAutogerido? cursoExistente,
  }) {
    return showDialog<CursoAutogerido>(
      context: context,
      builder: (_) => DialogCriarCurso(
        theme: theme,
        professor: professor,
        pastasDisponiveis: pastasDisponiveis,
        cursoExistente: cursoExistente,
      ),
    );
  }

  @override
  State<DialogCriarCurso> createState() => _DialogCriarCursoState();
}

class _DialogCriarCursoState extends State<DialogCriarCurso> {
  final _tituloCtrl = TextEditingController();
  final _temaCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _valorCursoCtrl = TextEditingController();
  final _remuneracaoCtrl = TextEditingController();
  final _contratoCtrl = TextEditingController();

  ModeloFinanciamentoCurso _modelo =
      ModeloFinanciamentoCurso.gratuitoVoluntario;
  String _pastaId = '';
  bool _criarNaAgora = false;
  String? _erro;
  bool _salvando = false;

  @override
  void initState() {
    super.initState();
    final ex = widget.cursoExistente;
    if (ex != null) {
      _tituloCtrl.text = ex.titulo;
      _temaCtrl.text = ex.tema;
      _descCtrl.text = ex.descricao;
      _modelo = ex.modeloFinanciamento;
      _pastaId = ex.pastaFinanciadoraId;
      if (ex.valorCurso > 0) {
        _valorCursoCtrl.text = ex.valorCurso.toStringAsFixed(2);
      }
      if (ex.remuneracaoProfessor > 0) {
        _remuneracaoCtrl.text = ex.remuneracaoProfessor.toStringAsFixed(2);
      }
      _contratoCtrl.text = ex.contratoProfessorResumo;
      return;
    }
    _pastaId = widget.professor.pastaFinanciadoraId;
    if (widget.professor.valorRemuneracaoMensal > 0) {
      _remuneracaoCtrl.text =
          widget.professor.valorRemuneracaoMensal.toStringAsFixed(2);
    }
    _contratoCtrl.text = widget.professor.contratoResumo;
  }

  @override
  void dispose() {
    _tituloCtrl.dispose();
    _temaCtrl.dispose();
    _descCtrl.dispose();
    _valorCursoCtrl.dispose();
    _remuneracaoCtrl.dispose();
    _contratoCtrl.dispose();
    super.dispose();
  }

  double _parseValor(String raw) {
    var s = raw.trim().replaceAll('R\$', '').replaceAll(' ', '');
    if (s.isEmpty) return 0.0;
    if (s.contains(',')) s = s.replaceAll('.', '').replaceAll(',', '.');
    final v = double.tryParse(s) ?? 0.0;
    return v < 0 ? 0.0 : v;
  }

  Future<void> _salvar() async {
    final titulo = _tituloCtrl.text.trim();
    final desc = _descCtrl.text.trim();
    if (titulo.length < 3 || desc.length < 10) {
      setState(() {
        _erro =
            'Informe um título e uma descrição do curso (mín. 10 caracteres).';
      });
      return;
    }
    final valorCurso = _parseValor(_valorCursoCtrl.text);
    final remun = _parseValor(_remuneracaoCtrl.text);
    if (_modelo == ModeloFinanciamentoCurso.pagoDireto && valorCurso <= 0) {
      setState(() => _erro = 'Informe o valor do curso para pagamento direto.');
      return;
    }

    setState(() {
      _salvando = true;
      _erro = null;
    });

    try {
      final pasta =
          widget.pastasDisponiveis.where((p) => p.id == _pastaId).firstOrNull;

      final ex = widget.cursoExistente;
      final valorFinal = _modelo == ModeloFinanciamentoCurso.pagoDireto ||
              _modelo == ModeloFinanciamentoCurso.misto
          ? valorCurso
          : 0.0;
      final CursoAutogerido? resultado = ex != null
          ? await EducacaoService.atualizarCurso(
              cursoId: ex.id,
              titulo: titulo,
              tema: _temaCtrl.text.trim(),
              descricao: desc,
              modeloFinanciamento: _modelo,
              valorCurso: valorFinal,
            )
          : await EducacaoService.criarCurso(
              titulo: titulo,
              tema: _temaCtrl.text.trim(),
              descricao: desc,
              professorCpf: widget.professor.cpf,
              professorNome: widget.professor.nome,
              perfilProfissionalId: widget.professor.perfilProfissionalId,
              perfilProfissionalNome: widget.professor.perfilProfissionalNome,
              modeloFinanciamento: _modelo,
              pastaFinanciadoraId: pasta?.id ?? '',
              pastaFinanciadoraNome: pasta?.nome ?? '',
              valorCurso: valorFinal,
              remuneracaoProfessor:
                  _modelo == ModeloFinanciamentoCurso.gratuitoVoluntario
                      ? 0.0
                      : remun,
              contratoProfessorResumo: _contratoCtrl.text.trim(),
              criarProjetoNaAgora: _criarNaAgora,
            );

      if (mounted) Navigator.of(context).pop(resultado);
    } catch (_) {
      if (mounted) {
        setState(() => _erro = 'Erro ao publicar curso. Tente novamente.');
      }
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    return DialogPadraoNous(
      theme: theme,
      maxWidth: 520,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.cursoExistente == null
                ? 'Publicar Novo Curso Autogerido'
                : 'Editar Curso Autogerido',
            textAlign: TextAlign.center,
            style: theme.getTextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: theme.textColor,
            ),
          ),
          const SizedBox(height: 12),
          ThemedTextField(
            theme: theme,
            controller: _tituloCtrl,
            label: 'Título do curso',
            obrigatorio: true,
          ),
          const SizedBox(height: 10),
          ThemedTextField(
            theme: theme,
            controller: _temaCtrl,
            label: 'Tema / Disciplina (ex.: Programação, História, Agroecologia)',
          ),
          const SizedBox(height: 10),
          ThemedTextField(
            theme: theme,
            controller: _descCtrl,
            label: 'Ementa e objetivo do curso',
            obrigatorio: true,
            linhas: 3,
          ),
          const SizedBox(height: 12),
          Text(
            'Modelo de financiamento (livre)',
            style: theme.getTextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: theme.textColor,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: ModeloFinanciamentoCurso.values.map((m) {
              final ativo = _modelo == m;
              final rotulo = switch (m) {
                ModeloFinanciamentoCurso.gratuitoVoluntario =>
                  'Gratuito / Voluntário',
                ModeloFinanciamentoCurso.financiadoPasta =>
                  'Financiado por Pasta',
                ModeloFinanciamentoCurso.pagoDireto => 'Pago Direto',
                ModeloFinanciamentoCurso.misto => 'Misto',
              };
              return CardHoverNous(
                theme: theme,
                selecionado: ativo,
                borderRadius: 10,
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                onTap: () => setState(() => _modelo = m),
                child: Text(
                  rotulo,
                  style: theme.getTextStyle(
                    fontSize: 11.5,
                    fontWeight: ativo ? FontWeight.bold : FontWeight.normal,
                    color: theme.textColor,
                  ),
                ),
              );
            }).toList(),
          ),
          if (_modelo == ModeloFinanciamentoCurso.pagoDireto ||
              _modelo == ModeloFinanciamentoCurso.misto) ...[
            const SizedBox(height: 10),
            ThemedTextField(
              theme: theme,
              controller: _valorCursoCtrl,
              label: 'Valor direto ao aluno (R\$)',
              tipoDeTeclado:
                  const TextInputType.numberWithOptions(decimal: true),
            ),
          ],
          if (_modelo == ModeloFinanciamentoCurso.financiadoPasta ||
              _modelo == ModeloFinanciamentoCurso.misto) ...[
            const SizedBox(height: 10),
            ThemedTextField(
              theme: theme,
              controller: _remuneracaoCtrl,
              label: 'Orçamento / Remuneração solicitada à Pasta (R\$)',
              tipoDeTeclado:
                  const TextInputType.numberWithOptions(decimal: true),
            ),
            if (widget.pastasDisponiveis.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: widget.pastasDisponiveis.map((p) {
                  final sel = _pastaId == p.id;
                  return CardHoverNous(
                    theme: theme,
                    selecionado: sel,
                    borderRadius: 10,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    onTap: () => setState(() => _pastaId = sel ? '' : p.id),
                    child: Text(
                      p.nome,
                      style: theme.getTextStyle(
                        fontSize: 11.5,
                        color: theme.textColor,
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ],
          const SizedBox(height: 10),
          ThemedTextField(
            theme: theme,
            controller: _contratoCtrl,
            label: 'Contrato / carga horária pública do professor',
            linhas: 2,
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Publicar também como Projeto na Ágora (para votação e financiamento coletivo)',
                  style: theme.getTextStyle(
                    fontSize: 12,
                    color: theme.textColor,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              ThemedSwitch(
                theme: theme,
                value: _criarNaAgora,
                onChanged: (v) => setState(() => _criarNaAgora = v),
              ),
            ],
          ),
          if (_erro != null) ...[
            const SizedBox(height: 8),
            Text(
              _erro!,
              style: theme.getTextStyle(fontSize: 12, color: theme.dangerColor),
            ),
          ],
          const SizedBox(height: 14),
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
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  backgroundColor: theme.buttonColor,
                  foregroundColor: theme.buttonTextColor,
                  side: BorderSide(color: theme.borderColor),
                ),
                onPressed: _salvando ? null : _salvar,
                child: Text(
                  _salvando ? 'Publicando...' : 'Publicar Curso',
                  style: theme.getTextStyle(
                    fontSize: 12.5,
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
