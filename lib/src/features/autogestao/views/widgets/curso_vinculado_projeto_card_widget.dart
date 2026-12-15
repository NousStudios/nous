import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/utils/validadores_documentos_br.dart';
import 'package:nous/src/features/autogestao/educacao/models/curso_autogerido.dart';
import 'package:nous/src/features/autogestao/educacao/services/educacao_service.dart';
import 'package:nous/src/features/autogestao/educacao/views/painel_professor_curso_view.dart';
import 'package:nous/src/features/autogestao/educacao/views/sala_curso_view.dart';
import 'package:nous/src/features/autogestao/educacao/views/widgets/secao_bibliografia_curso_widget.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/views/vitrine_loja_view.dart';
import 'package:provider/provider.dart';

/// Card detalhado exibido dentro de `ProjetoSocialDetalheView` quando o projeto
/// corresponde a um `CursoAutogerido` (ex.: `proj_curso_...`), expondo
/// professor, módulos, agenda, lista de alunos matriculados e acesso direto.
class CursoVinculadoProjetoCardWidget extends StatelessWidget {
  final AppTheme theme;
  final String projetoId;
  final String cpfLogado;
  final String nomeLogado;

  const CursoVinculadoProjetoCardWidget({
    super.key,
    required this.theme,
    required this.projetoId,
    required this.cpfLogado,
    required this.nomeLogado,
  });

  Future<CursoAutogerido?> _buscarCurso() async {
    final todos = await EducacaoService.listarCursos();
    for (final c in todos) {
      if (c.projetoVinculadoId == projetoId || 'proj_${c.id}' == projetoId) {
        return c;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: EducacaoService.versaoAtualizacao,
      builder: (context, _, _) {
        return FutureBuilder<CursoAutogerido?>(
          future: _buscarCurso(),
          builder: (context, snap) {
            final curso = snap.data;
            if (curso == null) return const SizedBox.shrink();

            final cpfNorm = ValidadoresDocumentosBr.normalizarCpf(cpfLogado);
            final ehProf = cpfNorm.isNotEmpty &&
                ValidadoresDocumentosBr.normalizarCpf(curso.professorCpf) ==
                    cpfNorm;
            final matriculado =
                cpfNorm.isNotEmpty && curso.alunoEstaMatriculado(cpfNorm);
            final perfilLoja = curso.perfilProfissionalId.isNotEmpty
                ? context
                    .watch<PdvProvider>()
                    .buscarPorId(curso.perfilProfissionalId)
                : null;
            final nomeProfessorExibicao =
                (perfilLoja?.nomeExibicaoPublica.trim().isNotEmpty ?? false)
                    ? perfilLoja!.nomeExibicaoPublica.trim()
                    : (curso.professorNome.trim().isNotEmpty
                        ? curso.professorNome.trim()
                        : curso.perfilProfissionalNome.trim());

            return Container(
              margin: const EdgeInsets.only(top: 14),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: theme.cardBackgroundColor,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: theme.borderColor),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.school_outlined,
                        size: 18,
                        color: theme.textColor,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Detalhes do Curso • ${curso.tema}',
                          style: theme.getTextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: theme.textColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Modalidade: ${curso.rotuloFinanciamento}'
                    '${curso.valorCurso > 0 ? ' • R\$ ${curso.valorCurso.toStringAsFixed(2)}' : ''}\n'
                    'Estrutura: ${curso.modulos.length} módulo(s) • ${curso.totalAulas} aula(s) • ${curso.eventosCalendario.length} encontro(s) agendado(s)',
                    style: theme.getTextStyle(
                      fontSize: 12,
                      color: theme.secondaryTextColor,
                    ),
                  ),
                  if (curso.perfilProfissionalId.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    InkWell(
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => VitrineLojaView(
                            lojaId: curso.perfilProfissionalId,
                          ),
                        ),
                      ),
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.person_pin_outlined,
                              size: 15,
                              color: theme.textColor,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'Professor(a): ${nomeProfessorExibicao.isNotEmpty ? nomeProfessorExibicao.replaceFirst(RegExp(r'^prof\.?\s+', caseSensitive: false), '') : 'Ver Perfil'}',
                              style: theme.getTextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: theme.textColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Text(
                    'Alunos Matriculados (${curso.alunosMatriculadosCpfs.length})',
                    style: theme.getTextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold,
                      color: theme.textColor,
                    ),
                  ),
                  const SizedBox(height: 6),
                  if (curso.alunosMatriculadosCpfs.isEmpty)
                    Text(
                      'Nenhum aluno matriculado ainda.',
                      style: theme.getTextStyle(
                        fontSize: 12,
                        color: theme.secondaryTextColor,
                      ),
                    )
                  else
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: curso.alunosMatriculadosCpfs.map((cpf) {
                        final norm = ValidadoresDocumentosBr.normalizarCpf(cpf);
                        final nome =
                            curso.nomesAlunosPorCpf[norm] ??
                            curso.nomesAlunosPorCpf[cpf] ??
                            'Aluno Nous';
                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: theme.backgroundColor,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: theme.borderColor),
                          ),
                          child: Text(
                            nome,
                            style: theme.getTextStyle(
                              fontSize: 11.5,
                              color: theme.textColor,
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  if (curso.bibliografiaAtiva.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      'Bibliografia (${curso.bibliografiaAtiva.length})',
                      style: theme.getTextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: theme.textColor,
                      ),
                    ),
                    const SizedBox(height: 6),
                    SecaoBibliografiaCursoWidget(
                      theme: theme,
                      curso: curso,
                      podeEditar: false,
                    ),
                  ],
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (ehProf)
                        OutlinedButton.icon(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) =>
                                  PainelProfessorCursoView(cursoId: curso.id),
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: theme.textColor,
                            side: BorderSide(color: theme.borderColor),
                          ),
                          icon: const Icon(Icons.settings_outlined, size: 16),
                          label: const Text('Gerenciar Curso'),
                        )
                      else if (matriculado)
                        OutlinedButton.icon(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => SalaCursoView(cursoId: curso.id),
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: theme.textColor,
                            side: BorderSide(color: theme.borderColor),
                          ),
                          icon: const Icon(Icons.menu_book_outlined, size: 16),
                          label: const Text('Abrir Sala do Curso'),
                        )
                      else if (cpfNorm.isNotEmpty)
                        OutlinedButton.icon(
                          onPressed: () async {
                            await EducacaoService.matricularAluno(
                              cursoId: curso.id,
                              alunoCpf: cpfNorm,
                              alunoNome: nomeLogado.isNotEmpty
                                  ? nomeLogado
                                  : 'Aluno Nous',
                            );
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Matrícula realizada!'),
                              ),
                            );
                          },
                          style: OutlinedButton.styleFrom(
                            foregroundColor: theme.textColor,
                            side: BorderSide(color: theme.borderColor),
                          ),
                          icon: const Icon(Icons.how_to_reg_outlined, size: 16),
                          label: const Text('Matricular-se'),
                        ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
