import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/utils/formatadores_br.dart';
import 'package:nous/src/core/utils/validadores_documentos_br.dart';
import 'package:nous/src/core/widgets/card_hover_nous.dart';
import 'package:nous/src/core/widgets/custom_app_bar.dart';
import 'package:nous/src/core/widgets/estado_vazio_container.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/autogestao/educacao/models/curso_autogerido.dart';
import 'package:nous/src/features/autogestao/educacao/services/educacao_service.dart';
import 'package:nous/src/features/autogestao/educacao/views/dialogs/dialog_criar_curso.dart';
import 'package:nous/src/features/autogestao/educacao/views/painel_professor_curso_view.dart';
import 'package:nous/src/features/autogestao/models/pasta_social.dart';
import 'package:nous/src/features/autogestao/models/prestador_servico_publico.dart';
import 'package:nous/src/features/autogestao/models/servico_publico_item.dart';
import 'package:nous/src/features/autogestao/services/pastas_sociais_service.dart';
import 'package:nous/src/features/autogestao/services/servicos_publicos_service.dart';
import 'package:nous/src/features/autogestao/views/dialogs/dialog_habilitar_prestador.dart';

/// Visão do Professor na Educação Autogerida:
/// Habilitação vinculada a um Perfil Profissional, contrato/voluntariado e
/// gestão dos cursos oferecidos.
class EducacaoProfessorView extends StatefulWidget {
  const EducacaoProfessorView({super.key});

  @override
  State<EducacaoProfessorView> createState() => _EducacaoProfessorViewState();
}

class _EducacaoProfessorViewState extends State<EducacaoProfessorView> {
  final ScrollController _scrollController = ScrollController();
  PrestadorServicoPublico? _cadastroProfessor;
  List<CursoAutogerido> _meusCursos = const [];
  List<PastaSocial> _pastas = const [];

  @override
  void initState() {
    super.initState();
    ServicosPublicosService.versaoAtualizacao.addListener(_carregar);
    EducacaoService.versaoAtualizacao.addListener(_carregar);
    _carregar();
  }

  @override
  void dispose() {
    ServicosPublicosService.versaoAtualizacao.removeListener(_carregar);
    EducacaoService.versaoAtualizacao.removeListener(_carregar);
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _carregar() async {
    final cpf = context.read<AuthProvider>().contaAtual?.cpf ?? '';
    final norm = ValidadoresDocumentosBr.normalizarCpf(cpf);
    final res = await Future.wait([
      ServicosPublicosService.obterPrestadorDoUsuario(
        servicoPublicoId: 'educacao',
        cpf: cpf,
      ),
      EducacaoService.listarCursos(),
      PastasSociaisService.listarTodas(),
    ]);
    if (!mounted) return;
    final todosCursos = res[1] as List<CursoAutogerido>;
    setState(() {
      _cadastroProfessor = res[0] as PrestadorServicoPublico?;
      _meusCursos = todosCursos
          .where(
            (c) => ValidadoresDocumentosBr.normalizarCpf(c.professorCpf) == norm,
          )
          .toList();
      _pastas = res[2] as List<PastaSocial>;
    });
  }

  Future<void> _habilitarOuEditar(AppTheme theme) async {
    final usuario = context.read<AuthProvider>().contaAtual;
    final servico = ServicoPublicoItem.porId('educacao')!;
    await DialogHabilitarPrestador.mostrar(
      context,
      theme: theme,
      servico: servico,
      cpfUsuario: usuario?.cpf ?? '',
      nomeUsuario: usuario?.nomeExibicao ?? 'Professor Nous',
      pastasDisponiveis: _pastas,
      existente: _cadastroProfessor,
    );
  }

  Future<void> _criarCurso(AppTheme theme) async {
    final prof = _cadastroProfessor;
    if (prof == null) {
      await _habilitarOuEditar(theme);
      return;
    }
    final criado = await DialogCriarCurso.mostrar(
      context,
      theme: theme,
      professor: prof,
      pastasDisponiveis: _pastas,
    );
    if (criado != null && mounted) {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => PainelProfessorCursoView(cursoId: criado.id),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppTheme>(
      valueListenable: ThemeController.currentTheme,
      builder: (context, theme, _) {
        final prof = _cadastroProfessor;

        return Scaffold(
          backgroundColor: theme.backgroundColor,
          appBar: const CustomAppBar(
            title: 'Educação • Professor',
            showBackButton: true,
          ),
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 820),
                child: Scrollbar(
                  controller: _scrollController,
                  child: ListView(
                    controller: _scrollController,
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                    children: [
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: theme.cardBackgroundColor,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: theme.borderColor.withValues(alpha: 0.65),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              prof == null
                                  ? 'Habilite-se como Professor na Rede Nous'
                                  : '${prof.cargo}${prof.especialidade.isNotEmpty ? ' • ${prof.especialidade}' : ''}',
                              style: theme.getTextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                                color: theme.textColor,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              prof == null
                                  ? 'Vincule seu Perfil Profissional, apresente sua formação/diploma e defina se atua de forma voluntária, financiada por Pasta Social ou remuneração direta.'
                                  : 'Vínculo: ${prof.rotuloVinculo}${prof.valorRemuneracaoMensal > 0 ? ' (${FormatadoresBr.moeda(prof.valorRemuneracaoMensal)}/mês)' : ''} • Registro: ${prof.numeroRegistroOficial}',
                              style: theme.getTextStyle(
                                fontSize: 12.5,
                                color: theme.secondaryTextColor,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: theme.buttonColor,
                                    foregroundColor: theme.buttonTextColor,
                                  ),
                                  onPressed: () => _habilitarOuEditar(theme),
                                  icon: const Icon(Icons.badge_outlined, size: 16),
                                  label: Text(
                                    prof == null
                                        ? 'Habilitar como Professor'
                                        : 'Editar Cadastro e Contrato',
                                    style: theme.getTextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.bold,
                                      color: theme.buttonTextColor,
                                    ),
                                  ),
                                ),
                                if (prof != null)
                                  OutlinedButton.icon(
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: theme.textColor,
                                      side: BorderSide(color: theme.borderColor),
                                    ),
                                    onPressed: () => _criarCurso(theme),
                                    icon: const Icon(Icons.add, size: 17),
                                    label: Text(
                                      'Criar Novo Curso',
                                      style: theme.getTextStyle(
                                        fontSize: 12.5,
                                        color: theme.textColor,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      Text(
                        'Meus Cursos Oferecidos (${_meusCursos.length})',
                        style: theme.getTextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: theme.textColor,
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (_meusCursos.isEmpty)
                        EstadoVazioContainer(
                          theme: theme,
                          mensagem: prof == null
                              ? 'Habilite seu cadastro de Professor acima para publicar seu primeiro curso.'
                              : 'Você ainda não publicou cursos. Toque em "Criar Novo Curso" acima.',
                        )
                      else
                        ..._meusCursos.map((c) {
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: CardHoverNous(
                              theme: theme,
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) =>
                                      PainelProfessorCursoView(cursoId: c.id),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.cast_for_education_outlined,
                                    color: theme.textColor,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          c.titulo,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.getTextStyle(
                                            fontSize: 14.5,
                                            fontWeight: FontWeight.bold,
                                            color: theme.textColor,
                                          ),
                                        ),
                                        Text(
                                          '${c.alunosMatriculadosCpfs.length} aluno(s) • ${c.modulos.length} módulo(s) • ${c.eventosCalendario.length} evento(s)',
                                          style: theme.getTextStyle(
                                            fontSize: 12,
                                            color: theme.secondaryTextColor,
                                          ),
                                        ),
                                        if (c.descricao.trim().isNotEmpty) ...[
                                          const SizedBox(height: 3),
                                          Text(
                                            c.descricao.trim(),
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: theme.getTextStyle(
                                              fontSize: 12,
                                              color: theme.textColor,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  PopupMenuButton<String>(
                                    tooltip: 'Opções do curso',
                                    icon: Icon(
                                      Icons.more_vert,
                                      size: 18,
                                      color: theme.secondaryTextColor,
                                    ),
                                    color: theme.cardBackgroundColor,
                                    onSelected: (acao) async {
                                      if (acao == 'editar' && prof != null) {
                                        await DialogCriarCurso.mostrar(
                                          context,
                                          theme: theme,
                                          professor: prof,
                                          pastasDisponiveis: _pastas,
                                          cursoExistente: c,
                                        );
                                      } else if (acao == 'excluir') {
                                        final ok = await showDialog<bool>(
                                          context: context,
                                          builder: (ctx) => AlertDialog(
                                            backgroundColor:
                                                theme.cardBackgroundColor,
                                            title: Text(
                                              'Excluir Curso',
                                              style: theme.getTextStyle(
                                                fontSize: 16,
                                                fontWeight: FontWeight.bold,
                                                color: theme.textColor,
                                              ),
                                            ),
                                            content: Text(
                                              'Deseja excluir o curso "${c.titulo}"?',
                                              style: theme.getTextStyle(
                                                fontSize: 13,
                                                color: theme.textColor,
                                              ),
                                            ),
                                            actions: [
                                              TextButton(
                                                onPressed: () =>
                                                    Navigator.of(ctx)
                                                        .pop(false),
                                                child: Text(
                                                  'Cancelar',
                                                  style: theme.getTextStyle(
                                                    color: theme
                                                        .secondaryTextColor,
                                                  ),
                                                ),
                                              ),
                                              TextButton(
                                                onPressed: () =>
                                                    Navigator.of(ctx)
                                                        .pop(true),
                                                child: Text(
                                                  'Excluir',
                                                  style: theme.getTextStyle(
                                                    fontWeight: FontWeight.bold,
                                                    color: theme.dangerColor,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        );
                                        if (ok == true) {
                                          await EducacaoService.excluirCurso(
                                            c.id,
                                          );
                                        }
                                      }
                                    },
                                    itemBuilder: (_) => [
                                      if (prof != null)
                                        PopupMenuItem<String>(
                                          value: 'editar',
                                          child: Row(
                                            children: [
                                              Icon(
                                                Icons.edit_outlined,
                                                size: 17,
                                                color: theme.textColor,
                                              ),
                                              const SizedBox(width: 10),
                                              Text(
                                                'Editar curso',
                                                style: theme.getTextStyle(
                                                  fontSize: 13,
                                                  color: theme.textColor,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      PopupMenuItem<String>(
                                        value: 'excluir',
                                        child: Row(
                                          children: [
                                            Icon(
                                              Icons.delete_outline,
                                              size: 17,
                                              color: theme.dangerColor,
                                            ),
                                            const SizedBox(width: 10),
                                            Text(
                                              'Excluir curso',
                                              style: theme.getTextStyle(
                                                fontSize: 13,
                                                color: theme.dangerColor,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          );
                        }),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
