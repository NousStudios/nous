import 'dart:io';

import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/utils/validadores_documentos_br.dart';
import 'package:nous/src/core/widgets/card_hover_nous.dart';
import 'package:nous/src/features/auth/models/usuario_nous.dart';
import 'package:nous/src/features/auth/services/contas_nous_service.dart';
import 'package:nous/src/features/auth/views/perfil_social_view.dart';
import 'package:nous/src/features/autogestao/educacao/models/curso_autogerido.dart';
import 'package:nous/src/features/autogestao/educacao/services/educacao_service.dart';
import 'package:nous/src/features/autogestao/educacao/views/painel_professor_curso_view.dart';
import 'package:nous/src/features/autogestao/educacao/views/sala_curso_view.dart';
import 'package:nous/src/features/autogestao/educacao/views/widgets/secao_bibliografia_curso_widget.dart';
import 'package:nous/src/features/chat/services/chat_service.dart';
import 'package:nous/src/features/chat/views/mensageria_view.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/services/imagem_service.dart';
import 'package:nous/src/features/pdv/views/vitrine_loja_view.dart';
import 'package:provider/provider.dart';

/// Card detalhado exibido dentro de `ProjetoSocialDetalheView` quando o projeto
/// corresponde a um `CursoAutogerido` (ex.: `proj_curso_...`), exibindo
/// estrutura, professores (com foto e botão de mensagem), contagem de alunos
/// sem expor nomes para visitantes, bibliografia pública e fluxo de solicitação
/// de matrícula com aprovação do professor.
class CursoVinculadoProjetoCardWidget extends StatefulWidget {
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

  @override
  State<CursoVinculadoProjetoCardWidget> createState() =>
      _CursoVinculadoProjetoCardWidgetState();
}

class _CursoVinculadoProjetoCardWidgetState
    extends State<CursoVinculadoProjetoCardWidget> {
  final Map<String, UsuarioNous> _contasProfessores = {};

  Future<CursoAutogerido?> _buscarCurso() async {
    final todos = await EducacaoService.listarCursos();
    CursoAutogerido? encontrado;
    for (final c in todos) {
      if (c.projetoVinculadoId == widget.projetoId ||
          'proj_${c.id}' == widget.projetoId) {
        encontrado = c;
        break;
      }
    }
    if (encontrado != null) {
      final profNorm =
          ValidadoresDocumentosBr.normalizarCpf(encontrado.professorCpf);
      if (profNorm.isNotEmpty && !_contasProfessores.containsKey(profNorm)) {
        try {
          final conta = await ContasNousService.buscarPorCpf(profNorm);
          if (conta != null) {
            _contasProfessores[profNorm] = conta;
          }
        } catch (_) {}
      }
    }
    return encontrado;
  }

  void _abrirMensagemProfessor(String profCpfNorm) {
    final meuCpf = ValidadoresDocumentosBr.normalizarCpf(widget.cpfLogado);
    if (meuCpf.isEmpty || profCpfNorm.isEmpty) return;
    final conversaId = ChatService.conversaIdEntreUsuarios(meuCpf, profCpfNorm);
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => MensageriaView(
          modoLoja: false,
          conversaInicialId: conversaId,
        ),
      ),
    );
  }

  Future<void> _abrirPerfilProfessor(
    CursoAutogerido curso,
    String profCpfNorm,
    String nomeExibicao,
  ) async {
    if (curso.perfilProfissionalId.isNotEmpty) {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => VitrineLojaView(
            lojaId: curso.perfilProfissionalId,
          ),
        ),
      );
      return;
    }
    var usuario = _contasProfessores[profCpfNorm];
    if (usuario == null && profCpfNorm.isNotEmpty) {
      try {
        usuario = await ContasNousService.buscarPorCpf(profCpfNorm);
      } catch (_) {}
    }
    usuario ??= UsuarioNous(
      cpf: profCpfNorm,
      nome: nomeExibicao,
      apelido: '',
      foto: '',
      dataNascimento: '',
    );
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PerfilSocialView(
          usuarioAlvo: usuario,
          mostrarBotaoVoltar: true,
        ),
      ),
    );
  }

  String _limparPrefixoProf(String nome) =>
      nome.replaceFirst(RegExp(r'^prof\.?\s+', caseSensitive: false), '').trim();

  Widget _barraProfessor(
    BuildContext context, {
    required AppTheme theme,
    required CursoAutogerido curso,
    required String profCpfNorm,
    required String nomeExibicao,
    required String? fotoCaminho,
    required bool ehProprioProfessor,
    required bool podeEnviarMensagem,
  }) {
    final nomeLimpo =
        nomeExibicao.isNotEmpty ? _limparPrefixoProf(nomeExibicao) : 'Professor';
    return CardHoverNous(
      theme: theme,
      borderRadius: 10,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      onTap: () => _abrirPerfilProfessor(curso, profCpfNorm, nomeLimpo),
      child: Row(
        children: [
          CircleAvatar(
            radius: 17,
            backgroundColor: theme.cardBackgroundColor,
            backgroundImage:
                fotoCaminho != null ? FileImage(File(fotoCaminho)) : null,
            child: fotoCaminho == null
                ? Text(
                    nomeLimpo.isNotEmpty ? nomeLimpo[0].toUpperCase() : 'P',
                    style: theme.getTextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: theme.textColor,
                    ),
                  )
                : null,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              nomeLimpo,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.getTextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: theme.textColor,
              ),
            ),
          ),
          if (podeEnviarMensagem && !ehProprioProfessor)
            IconButton(
              tooltip: 'Enviar mensagem ao docente',
              visualDensity: VisualDensity.compact,
              icon: Icon(
                Icons.chat_bubble_outline_rounded,
                size: 18,
                color: theme.textColor,
              ),
              onPressed: () => _abrirMensagemProfessor(profCpfNorm),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    return ValueListenableBuilder<int>(
      valueListenable: EducacaoService.versaoAtualizacao,
      builder: (context, _, _) {
        return FutureBuilder<CursoAutogerido?>(
          future: _buscarCurso(),
          builder: (context, snap) {
            final curso = snap.data;
            if (curso == null) return const SizedBox.shrink();

            final cpfNorm =
                ValidadoresDocumentosBr.normalizarCpf(widget.cpfLogado);
            final profCpfNorm =
                ValidadoresDocumentosBr.normalizarCpf(curso.professorCpf);
            final ehProf = cpfNorm.isNotEmpty && profCpfNorm == cpfNorm;
            final matriculado =
                cpfNorm.isNotEmpty && curso.alunoEstaMatriculado(cpfNorm);
            final pendente =
                cpfNorm.isNotEmpty && curso.alunoEstaPendente(cpfNorm);
            final perfilLoja = curso.perfilProfissionalId.isNotEmpty
                ? context
                    .watch<PdvProvider>()
                    .buscarPorId(curso.perfilProfissionalId)
                : null;
            final contaProf = _contasProfessores[profCpfNorm];
            final nomeProfessorExibicao =
                (contaProf?.nomeExibicao.trim().isNotEmpty ?? false)
                    ? contaProf!.nomeExibicao.trim()
                    : ((perfilLoja?.nomeExibicaoPublica.trim().isNotEmpty ??
                            false)
                        ? perfilLoja!.nomeExibicaoPublica.trim()
                        : (curso.professorNome.trim().isNotEmpty
                            ? curso.professorNome.trim()
                            : curso.perfilProfissionalNome.trim()));
            final fotoRaw = (contaProf?.fotoExibicao.trim().isNotEmpty ?? false)
                ? contaProf!.fotoExibicao.trim()
                : (perfilLoja?.logo ?? '');
            final fotoCaminho = fotoRaw.isNotEmpty
                ? ImagemService.resolverCaminhoExistente(fotoRaw)
                : null;
            final totalAlunos = curso.alunosMatriculadosCpfs.length;
            final totalPendentes = curso.alunosPendentesCpfs.length;
            final textoContagemAlunos = totalAlunos == 0
                ? 'Nenhum aluno matriculado ainda.'
                : totalAlunos == 1
                    ? '1 aluno matriculado'
                    : '$totalAlunos alunos matriculados';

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
                  const SizedBox(height: 12),
                  Text(
                    'Professores',
                    style: theme.getTextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold,
                      color: theme.textColor,
                    ),
                  ),
                  const SizedBox(height: 6),
                  _barraProfessor(
                    context,
                    theme: theme,
                    curso: curso,
                    profCpfNorm: profCpfNorm,
                    nomeExibicao: nomeProfessorExibicao,
                    fotoCaminho: fotoCaminho,
                    ehProprioProfessor: ehProf,
                    podeEnviarMensagem: cpfNorm.isNotEmpty,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Alunos Matriculados',
                    style: theme.getTextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold,
                      color: theme.textColor,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    textoContagemAlunos,
                    style: theme.getTextStyle(
                      fontSize: 12,
                      color: theme.secondaryTextColor,
                    ),
                  ),
                  if (curso.bibliografiaAtiva.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      'Bibliografia (${curso.bibliografiaAtiva.length})',
                      style: theme.getTextStyle(
                        fontSize: 12.5,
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
                  const SizedBox(height: 14),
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
                          label: Text(
                            totalPendentes > 0
                                ? 'Gerenciar Curso ($totalPendentes pendente(s))'
                                : 'Gerenciar Curso',
                          ),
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
                      else if (pendente) ...[
                        OutlinedButton.icon(
                          onPressed: null,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: theme.secondaryTextColor,
                            side: BorderSide(color: theme.borderColor),
                          ),
                          icon: const Icon(Icons.hourglass_top_rounded, size: 16),
                          label: const Text('Solicitação Pendente'),
                        ),
                        TextButton(
                          onPressed: () async {
                            await EducacaoService.recusarOuCancelarMatricula(
                              cursoId: curso.id,
                              alunoCpf: cpfNorm,
                            );
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Solicitação de matrícula cancelada.'),
                              ),
                            );
                          },
                          child: Text(
                            'Cancelar Solicitação',
                            style: theme.getTextStyle(
                              fontSize: 12,
                              color: theme.dangerColor,
                            ),
                          ),
                        ),
                      ] else if (cpfNorm.isNotEmpty)
                        OutlinedButton.icon(
                          onPressed: () async {
                            await EducacaoService.solicitarMatricula(
                              cursoId: curso.id,
                              alunoCpf: cpfNorm,
                              alunoNome: widget.nomeLogado.isNotEmpty
                                  ? widget.nomeLogado
                                  : 'Aluno Nous',
                            );
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Solicitação enviada! Aguarde a aprovação do professor.',
                                ),
                              ),
                            );
                          },
                          style: OutlinedButton.styleFrom(
                            foregroundColor: theme.textColor,
                            side: BorderSide(color: theme.borderColor),
                          ),
                          icon: const Icon(Icons.how_to_reg_outlined, size: 16),
                          label: const Text('Solicitar Matrícula'),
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
