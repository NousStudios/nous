import 'dart:io';

import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/utils/validadores_documentos_br.dart';
import 'package:nous/src/core/widgets/card_hover_nous.dart';
import 'package:nous/src/core/widgets/estado_vazio_container.dart';
import 'package:nous/src/features/auth/models/usuario_nous.dart';
import 'package:nous/src/features/autogestao/educacao/models/curso_autogerido.dart';
import 'package:nous/src/features/autogestao/educacao/services/educacao_service.dart';
import 'package:nous/src/features/autogestao/educacao/views/dialogs/dialog_professor_acoes_curso.dart';
import 'package:nous/src/features/autogestao/educacao/views/widgets/painel_professor_curso_secoes_widget.dart';
import 'package:nous/src/features/pdv/services/imagem_service.dart';

/// Seção de gestão de matrículas no painel do professor:
/// solicitações pendentes (aceitar/recusar) e alunos matriculados com
/// layout responsivo (celular e desktop), notas privadas e remoção de aluno.
class SecaoAlunosProfessorCursoWidget extends StatelessWidget {
  final AppTheme theme;
  final CursoAutogerido curso;
  final String professorCpf;
  final Map<String, UsuarioNous> contasAlunos;
  final Map<String, String> notasPessoais;
  final void Function(String cpfNorm, String nomeFallback) onAbrirPerfil;
  final void Function(String cpfNorm) onEnviarMensagem;
  final void Function(String cpfNorm, String novaNota) onNotaPessoalAtualizada;

  const SecaoAlunosProfessorCursoWidget({
    super.key,
    required this.theme,
    required this.curso,
    required this.professorCpf,
    required this.contasAlunos,
    required this.notasPessoais,
    required this.onAbrirPerfil,
    required this.onEnviarMensagem,
    required this.onNotaPessoalAtualizada,
  });

  String _nomeAluno(String cpf, Map<String, String> fallbackMapa) {
    final norm = ValidadoresDocumentosBr.normalizarCpf(cpf);
    final conta = contasAlunos[norm];
    if (conta != null && conta.nomeExibicao.trim().isNotEmpty) {
      return conta.nomeExibicao.trim();
    }
    final nomeMapa = fallbackMapa[cpf] ?? fallbackMapa[norm];
    if (nomeMapa != null && nomeMapa.trim().isNotEmpty) {
      return nomeMapa.trim();
    }
    return 'Aluno Nous';
  }

  String? _fotoAluno(String cpfNorm) {
    final conta = contasAlunos[cpfNorm];
    if (conta == null || conta.fotoExibicao.isEmpty) return null;
    return ImagemService.resolverCaminhoExistente(conta.fotoExibicao);
  }

  Widget _avatarAluno(String nome, String? fotoCaminho) {
    return CircleAvatar(
      radius: 20,
      backgroundColor: theme.backgroundColor,
      backgroundImage: fotoCaminho != null ? FileImage(File(fotoCaminho)) : null,
      child: fotoCaminho == null
          ? Text(
              nome.isNotEmpty ? nome[0].toUpperCase() : 'A',
              style: theme.getTextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: theme.textColor,
              ),
            )
          : null,
    );
  }

  Future<void> _confirmarRemoverAluno(
    BuildContext context,
    String cpfNorm,
    String nome,
  ) async {
    final ok = await PainelProfessorCursoSecoesWidget.confirmarRemocao(
      context,
      theme,
      titulo: 'Remover Aluno do Curso',
      mensagem:
          'Deseja remover "$nome" do curso "${curso.titulo}"? O aluno perderá acesso à sala do curso.',
      rotuloBotao: 'Remover Aluno',
    );
    if (!ok) return;
    await EducacaoService.sairDoCurso(cursoId: curso.id, alunoCpf: cpfNorm);
  }

  Future<void> _confirmarRecusarSolicitacao(
    BuildContext context,
    String cpfNorm,
    String nome,
  ) async {
    final ok = await PainelProfessorCursoSecoesWidget.confirmarRemocao(
      context,
      theme,
      titulo: 'Recusar Solicitação',
      mensagem: 'Deseja recusar a solicitação de matrícula de "$nome"?',
      rotuloBotao: 'Recusar',
    );
    if (!ok) return;
    await EducacaoService.recusarOuCancelarMatricula(
      cursoId: curso.id,
      alunoCpf: cpfNorm,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (curso.alunosPendentesCpfs.isNotEmpty) ...[
          Text(
            'Solicitações de Matrícula (${curso.alunosPendentesCpfs.length})',
            style: theme.getTextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.bold,
              color: theme.textColor,
            ),
          ),
          const SizedBox(height: 8),
          ...curso.alunosPendentesCpfs.map((cpf) {
            final cpfNorm = ValidadoresDocumentosBr.normalizarCpf(cpf);
            final nome = _nomeAluno(cpf, curso.nomesAlunosPendentesPorCpf);
            final fotoCaminho = _fotoAluno(cpfNorm);
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: CardHoverNous(
                theme: theme,
                borderRadius: 10,
                padding: const EdgeInsets.all(12),
                onTap: () => onAbrirPerfil(cpfNorm, nome),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        _avatarAluno(nome, fotoCaminho),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                nome,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: theme.getTextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.bold,
                                  color: theme.textColor,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Aguardando aprovação da matrícula',
                                style: theme.getTextStyle(
                                  fontSize: 11.5,
                                  color: theme.secondaryTextColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Enviar mensagem',
                          icon: Icon(
                            Icons.chat_bubble_outline_rounded,
                            size: 18,
                            color: theme.textColor,
                          ),
                          onPressed: () => onEnviarMensagem(cpfNorm),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: theme.buttonColor,
                            foregroundColor: theme.buttonTextColor,
                          ),
                          onPressed: () => EducacaoService.aprovarMatricula(
                            cursoId: curso.id,
                            alunoCpf: cpfNorm,
                            alunoNome: nome,
                          ),
                          icon: const Icon(Icons.check_rounded, size: 16),
                          label: Text(
                            'Aceitar',
                            style: theme.getTextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: theme.buttonTextColor,
                            ),
                          ),
                        ),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: theme.dangerColor,
                            side: BorderSide(color: theme.dangerColor),
                          ),
                          onPressed: () =>
                              _confirmarRecusarSolicitacao(context, cpfNorm, nome),
                          icon: Icon(
                            Icons.close_rounded,
                            size: 16,
                            color: theme.dangerColor,
                          ),
                          label: Text(
                            'Recusar',
                            style: theme.getTextStyle(
                              fontSize: 12,
                              color: theme.dangerColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),
          const SizedBox(height: 16),
        ],
        Text(
          'Alunos Matriculados e Notas Privadas (${curso.alunosMatriculadosCpfs.length})',
          style: theme.getTextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.bold,
            color: theme.textColor,
          ),
        ),
        const SizedBox(height: 8),
        if (curso.alunosMatriculadosCpfs.isEmpty)
          EstadoVazioContainer(
            theme: theme,
            mensagem: 'Nenhum aluno matriculado neste curso ainda.',
          )
        else
          ...curso.alunosMatriculadosCpfs.map((cpf) {
            final cpfNorm = ValidadoresDocumentosBr.normalizarCpf(cpf);
            final nome = _nomeAluno(cpf, curso.nomesAlunosPorCpf);
            final fotoCaminho = _fotoAluno(cpfNorm);
            final notasDoAluno = curso.notasVisiveisPara(cpf);
            final temNotaPessoal = (notasPessoais[cpfNorm] ?? '').isNotEmpty;
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: CardHoverNous(
                theme: theme,
                borderRadius: 10,
                padding: const EdgeInsets.all(12),
                onTap: () => onAbrirPerfil(cpfNorm, nome),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        _avatarAluno(nome, fotoCaminho),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                nome,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: theme.getTextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: theme.textColor,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Progresso: ${(curso.progressoDoAluno(cpf) * 100).round()}% • ${notasDoAluno.length} nota(s) lançada(s)${temNotaPessoal ? ' • Nota pessoal' : ''}',
                                style: theme.getTextStyle(
                                  fontSize: 12,
                                  color: theme.secondaryTextColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        IconButton(
                          tooltip: temNotaPessoal
                              ? 'Ver/editar nota pessoal'
                              : 'Criar nota pessoal',
                          icon: Icon(
                            temNotaPessoal
                                ? Icons.sticky_note_2_rounded
                                : Icons.sticky_note_2_outlined,
                            size: 19,
                            color: theme.textColor,
                          ),
                          onPressed: () async {
                            final nova = await DialogProfessorAcoesCurso
                                .editarNotaPessoalAluno(
                              context,
                              theme: theme,
                              professorCpf: professorCpf,
                              cursoId: curso.id,
                              alunoCpf: cpfNorm,
                              alunoNome: nome,
                            );
                            if (nova != null) {
                              onNotaPessoalAtualizada(cpfNorm, nova);
                            }
                          },
                        ),
                        IconButton(
                          tooltip: 'Enviar mensagem',
                          icon: Icon(
                            Icons.chat_bubble_outline_rounded,
                            size: 18,
                            color: theme.textColor,
                          ),
                          onPressed: () => onEnviarMensagem(cpfNorm),
                        ),
                        const Spacer(),
                        IconButton(
                          tooltip: 'Remover aluno do curso',
                          icon: Icon(
                            Icons.person_remove_outlined,
                            size: 19,
                            color: theme.dangerColor,
                          ),
                          onPressed: () =>
                              _confirmarRemoverAluno(context, cpfNorm, nome),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: theme.textColor,
                          side: BorderSide(color: theme.borderColor),
                        ),
                        onPressed: () =>
                            DialogProfessorAcoesCurso.lancarNotaPrivada(
                          context,
                          theme: theme,
                          curso: curso,
                          alunoCpf: cpf,
                          alunoNome: nome,
                        ),
                        child: Text(
                          'Lançar Nota',
                          style: theme.getTextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: theme.textColor,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }
}
