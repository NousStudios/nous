import 'dart:io';

import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/utils/validadores_documentos_br.dart';
import 'package:nous/src/core/widgets/card_hover_nous.dart';
import 'package:nous/src/core/widgets/estado_vazio_container.dart';
import 'package:nous/src/core/widgets/themed_text_field.dart';
import 'package:nous/src/features/auth/models/usuario_nous.dart';
import 'package:nous/src/features/auth/services/contas_nous_service.dart';
import 'package:nous/src/features/autogestao/educacao/models/curso_autogerido.dart';
import 'package:nous/src/features/autogestao/educacao/services/educacao_service.dart';
import 'package:nous/src/features/autogestao/educacao/views/dialogs/dialog_criar_curso.dart';
import 'package:nous/src/features/autogestao/educacao/views/painel_professor_curso_view.dart';
import 'package:nous/src/features/autogestao/models/prestador_servico_publico.dart';
import 'package:nous/src/features/autogestao/services/pastas_sociais_service.dart';
import 'package:nous/src/features/autogestao/services/servicos_publicos_service.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/services/imagem_service.dart';
import 'package:nous/src/features/pdv/views/widgets/educacao/agenda_aulas_calendario_widget.dart';
import 'package:nous/src/features/auth/views/perfil_social_view.dart';

/// Painel interno contextualizado para Perfis Profissionais de Educação / Professor.
/// Substitui "Nova Venda / Clientes / Produtos" por Cursos, Alunos, Agenda e Contratos.
class GestaoEducacaoPerfilView extends StatefulWidget {
  final AppTheme theme;
  final Loja loja;
  final String cpfLogado;
  final String nomeLogado;
  final bool mostrarCabecalhoAcoes;
  final int abaInicial;
  final VoidCallback onMensagens;
  final bool temNovasMensagens;
  final VoidCallback onRelatorios;
  final VoidCallback onFinanceiro;
  final VoidCallback onPerfilPublico;

  const GestaoEducacaoPerfilView({
    super.key,
    required this.theme,
    required this.loja,
    required this.cpfLogado,
    required this.nomeLogado,
    this.mostrarCabecalhoAcoes = true,
    this.abaInicial = 0,
    required this.onMensagens,
    this.temNovasMensagens = false,
    required this.onRelatorios,
    required this.onFinanceiro,
    required this.onPerfilPublico,
  });

  @override
  State<GestaoEducacaoPerfilView> createState() =>
      _GestaoEducacaoPerfilViewState();
}

class _GestaoEducacaoPerfilViewState extends State<GestaoEducacaoPerfilView> {
  late int _aba;
  List<CursoAutogerido> _cursos = const [];
  Map<String, UsuarioNous> _contasAlunos = {};
  final TextEditingController _buscaAlunoCtrl = TextEditingController();
  String _filtroAluno = '';
  bool _carregando = true;

  @override
  void initState() {
    super.initState();
    _aba = widget.abaInicial;
    EducacaoService.versaoAtualizacao.addListener(_aoAtualizar);
    _carregar();
  }

  @override
  void didUpdateWidget(covariant GestaoEducacaoPerfilView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.abaInicial != widget.abaInicial) {
      _aba = widget.abaInicial;
    }
    if (oldWidget.loja.id != widget.loja.id ||
        oldWidget.cpfLogado != widget.cpfLogado) {
      _carregar();
    }
  }

  @override
  void dispose() {
    EducacaoService.versaoAtualizacao.removeListener(_aoAtualizar);
    _buscaAlunoCtrl.dispose();
    super.dispose();
  }

  void _aoAtualizar() {
    if (mounted) _carregar();
  }

  Future<void> _carregar() async {
    final todos = await EducacaoService.listarCursos();
    final cpfDono = ValidadoresDocumentosBr.normalizarCpf(
      widget.loja.cpfDonoOriginal,
    );
    final cpfLogado = ValidadoresDocumentosBr.normalizarCpf(widget.cpfLogado);
    final filtrados = todos.where((c) {
      if (c.perfilProfissionalId.isNotEmpty &&
          c.perfilProfissionalId == widget.loja.id) {
        return true;
      }
      final cpfProf = ValidadoresDocumentosBr.normalizarCpf(c.professorCpf);
      return cpfProf.isNotEmpty &&
          (cpfProf == cpfDono || cpfProf == cpfLogado);
    }).toList();
    final novasContas = Map<String, UsuarioNous>.from(_contasAlunos);
    final cpfsUnicos = filtrados
        .expand((c) => c.alunosMatriculadosCpfs)
        .map(ValidadoresDocumentosBr.normalizarCpf)
        .where((cpf) => cpf.isNotEmpty)
        .toSet();
    for (final cpf in cpfsUnicos) {
      if (novasContas.containsKey(cpf)) continue;
      try {
        final conta = await ContasNousService.buscarPorCpf(cpf);
        if (conta != null) {
          novasContas[cpf] = conta;
        }
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() {
      _cursos = filtrados;
      _contasAlunos = novasContas;
      _carregando = false;
    });
  }

  Future<PrestadorServicoPublico> _resolverPrestador() async {
    final existentes = await ServicosPublicosService.listarPrestadores(
      servicoPublicoId: 'educacao',
    );
    final cpfAlvo = ValidadoresDocumentosBr.normalizarCpf(widget.cpfLogado);
    for (final p in existentes) {
      if (p.perfilProfissionalId == widget.loja.id ||
          ValidadoresDocumentosBr.normalizarCpf(p.cpf) == cpfAlvo) {
        return p.copyWith(
          nome: widget.loja.nomeExibicaoPublica,
          perfilProfissionalId: widget.loja.id,
          perfilProfissionalNome: widget.loja.nomeExibicaoPublica,
        );
      }
    }
    final agora = DateTime.now();
    return PrestadorServicoPublico(
      id: 'prof_${widget.loja.id}',
      servicoPublicoId: 'educacao',
      cpf: cpfAlvo,
      nome: widget.loja.nomeExibicaoPublica,
      perfilProfissionalId: widget.loja.id,
      perfilProfissionalNome: widget.loja.nomeExibicaoPublica,
      cargo: widget.loja.ehInstituicaoEnsino
          ? 'Instituição de Ensino • ${widget.loja.nome}'
          : 'Professor(a) • ${widget.loja.disciplinaEducacao.isNotEmpty ? widget.loja.disciplinaEducacao : widget.loja.nome}',
      criadoEm: agora,
      atualizadaEm: agora,
    );
  }

  Future<void> _criarNovoCurso() async {
    final prestador = await _resolverPrestador();
    final pastas = await PastasSociaisService.listarTodas();
    if (!mounted) return;
    final criado = await DialogCriarCurso.mostrar(
      context,
      theme: widget.theme,
      professor: prestador,
      pastasDisponiveis: pastas,
    );
    if (criado != null && mounted) {
      await _carregar();
    }
  }

  Widget _botaoAcao(
    String label,
    IconData icone,
    VoidCallback onTap, {
    bool destaque = false,
    bool pontoAlerta = false,
  }) {
    final theme = widget.theme;
    return SizedBox(
      height: 40,
      child: OutlinedButton.icon(
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          backgroundColor: theme.cardBackgroundColor,
          foregroundColor: theme.textColor,
          side: BorderSide(
            color: destaque
                ? theme.textColor.withValues(alpha: 0.75)
                : theme.borderColor,
            width: destaque ? 1.3 : 1,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12),
        ),
        icon: Stack(
          clipBehavior: Clip.none,
          children: [
            Icon(icone, size: 16),
            if (pontoAlerta)
              Positioned(
                right: -3,
                top: -3,
                child: Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: theme.dangerColor,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
          ],
        ),
        label: Text(
          label,
          style: theme.getTextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: theme.textColor,
          ),
        ),
      ),
    );
  }

  Widget _chipAba(int idx, String titulo, IconData icone) {
    final theme = widget.theme;
    final sel = _aba == idx;
    return InkWell(
      onTap: () => setState(() => _aba = idx),
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: sel
              ? theme.buttonColor.withValues(alpha: 0.16)
              : theme.cardBackgroundColor,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: sel ? theme.buttonColor : theme.borderColor,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icone,
              size: 14,
              color: sel ? theme.textColor : theme.secondaryTextColor,
            ),
            const SizedBox(width: 6),
            Text(
              titulo,
              style: theme.getTextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: sel ? theme.textColor : theme.secondaryTextColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final totalAlunos = _cursos
        .expand((c) => c.alunosMatriculadosCpfs)
        .map(ValidadoresDocumentosBr.normalizarCpf)
        .where((c) => c.isNotEmpty)
        .toSet()
        .length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.mostrarCabecalhoAcoes)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: theme.cardBackgroundColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: theme.borderColor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Cursos e Gestão Acadêmica • ${widget.loja.nomeExibicaoPublica}',
                  style: theme.getTextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: theme.textColor,
                  ),
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _botaoAcao(
                        'Novo Curso',
                        Icons.add_rounded,
                        _criarNovoCurso,
                        destaque: true,
                      ),
                      const SizedBox(width: 8),
                      _botaoAcao(
                        'Alunos ($totalAlunos)',
                        Icons.groups_outlined,
                        () => setState(() => _aba = 1),
                      ),
                      const SizedBox(width: 8),
                      _botaoAcao(
                        'Agenda de Aulas',
                        Icons.calendar_month_outlined,
                        () => setState(() => _aba = 2),
                      ),
                      const SizedBox(width: 8),
                      _botaoAcao(
                        'Contratos',
                        Icons.description_outlined,
                        () => setState(() => _aba = 3),
                      ),
                      const SizedBox(width: 8),
                      _botaoAcao(
                        'Mensagens',
                        Icons.chat_bubble_outline,
                        widget.onMensagens,
                        pontoAlerta: widget.temNovasMensagens,
                      ),
                      const SizedBox(width: 8),
                      _botaoAcao(
                        'Financeiro',
                        Icons.account_balance_wallet_outlined,
                        widget.onFinanceiro,
                      ),
                      const SizedBox(width: 8),
                      _botaoAcao(
                        'Relatórios',
                        Icons.bar_chart_rounded,
                        widget.onRelatorios,
                      ),
                      const SizedBox(width: 8),
                      _botaoAcao(
                        'Perfil Público',
                        Icons.public_rounded,
                        widget.onPerfilPublico,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _chipAba(0, 'Cursos (${_cursos.length})', Icons.school_outlined),
              const SizedBox(width: 8),
              _chipAba(1, 'Alunos ($totalAlunos)', Icons.people_outline),
              const SizedBox(width: 8),
              _chipAba(2, 'Agenda de Aulas', Icons.event_note_outlined),
              const SizedBox(width: 8),
              _chipAba(3, 'Contratos & Finanças', Icons.handshake_outlined),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (_carregando)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
          )
        else if (_aba == 0)
          _secaoCursos()
        else if (_aba == 1)
          _secaoAlunos()
        else if (_aba == 2)
          _secaoAgenda()
        else
          _secaoContratos(),
      ],
    );
  }

  Widget _secaoCursos() {
    final theme = widget.theme;
    if (_cursos.isEmpty) {
      return Column(
        children: [
          EstadoVazioContainer(
            theme: theme,
            mensagem:
                'Nenhum curso oferecido ainda.\nCrie seu primeiro curso neste perfil para exibir no Perfil Público, Ágora e Feed.',
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _criarNovoCurso,
            icon: const Icon(Icons.add, size: 16),
            label: const Text('Criar Primeiro Curso'),
          ),
        ],
      );
    }
    return Column(
      children: _cursos.map((c) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: CardHoverNous(
            theme: theme,
            onTap: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => PainelProfessorCursoView(cursoId: c.id),
                ),
              );
              if (mounted) _carregar();
            },
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          c.titulo,
                          style: theme.getTextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: theme.textColor,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: theme.backgroundColor,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: theme.borderColor),
                        ),
                        child: Text(
                          c.tema,
                          style: theme.getTextStyle(
                            fontSize: 11,
                            color: theme.secondaryTextColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${c.rotuloFinanciamento} • ${c.modulos.length} módulo(s) • ${c.totalAulas} aula(s) • ${c.alunosMatriculadosCpfs.length} aluno(s)',
                    style: theme.getTextStyle(
                      fontSize: 12,
                      color: theme.secondaryTextColor,
                    ),
                  ),
                  if (c.projetoVinculadoId.isEmpty) ...[
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: () async {
                        await EducacaoService.publicarProjetoNaAgoraSeFaltar(
                          c.id,
                        );
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Curso publicado como Projeto na Ágora e no Feed!',
                            ),
                          ),
                        );
                      },
                      icon: const Icon(Icons.campaign_outlined, size: 15),
                      label: const Text('Publicar na Ágora e Feed'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Future<void> _abrirPerfilPublicoAluno(
    String cpfNorm,
    String nomeFallback,
  ) async {
    var usuario = _contasAlunos[cpfNorm];
    if (usuario == null) {
      try {
        usuario = await ContasNousService.buscarPorCpf(cpfNorm);
      } catch (_) {}
    }
    usuario ??= UsuarioNous(
      cpf: cpfNorm,
      nome: nomeFallback,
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

  Widget _secaoAlunos() {
    final theme = widget.theme;
    final mapaAlunos = <String, ({String nome, List<String> cursos})>{};
    for (final c in _cursos) {
      for (final cpf in c.alunosMatriculadosCpfs) {
        final norm = ValidadoresDocumentosBr.normalizarCpf(cpf);
        if (norm.isEmpty) continue;
        final conta = _contasAlunos[norm];
        final nome = (conta != null && conta.nomeExibicao.trim().isNotEmpty)
            ? conta.nomeExibicao.trim()
            : (c.nomesAlunosPorCpf[norm] ?? 'Aluno Nous');
        final atual = mapaAlunos[norm];
        if (atual == null) {
          mapaAlunos[norm] = (nome: nome, cursos: [c.titulo]);
        } else {
          atual.cursos.add(c.titulo);
        }
      }
    }
    if (mapaAlunos.isEmpty) {
      return EstadoVazioContainer(
        theme: theme,
        mensagem:
            'Nenhum aluno matriculado ainda.\nQuando estudantes se matricularem nos seus cursos, eles aparecerão aqui.',
      );
    }

    final termo = _filtroAluno.trim().toLowerCase();
    final filtrados = mapaAlunos.entries.where((entry) {
      if (termo.isEmpty) return true;
      return entry.value.nome.toLowerCase().contains(termo);
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: ThemedTextField(
            theme: theme,
            controller: _buscaAlunoCtrl,
            label: 'Pesquisar aluno por nome',
            onChanged: (v) => setState(() => _filtroAluno = v),
          ),
        ),
        if (filtrados.isEmpty)
          EstadoVazioContainer(
            theme: theme,
            mensagem: 'Nenhum aluno encontrado para "${_filtroAluno.trim()}".',
          )
        else
          ...filtrados.map((entry) {
            final cpfNorm = entry.key;
            final info = entry.value;
            final conta = _contasAlunos[cpfNorm];
            final fotoCaminho = conta != null && conta.fotoExibicao.isNotEmpty
                ? ImagemService.resolverCaminhoExistente(conta.fotoExibicao)
                : null;
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: CardHoverNous(
                theme: theme,
                borderRadius: 10,
                padding: const EdgeInsets.all(12),
                onTap: () => _abrirPerfilPublicoAluno(cpfNorm, info.nome),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 18,
                      backgroundColor: theme.backgroundColor,
                      backgroundImage: fotoCaminho != null
                          ? FileImage(File(fotoCaminho))
                          : null,
                      child: fotoCaminho == null
                          ? Text(
                              info.nome.isNotEmpty
                                  ? info.nome[0].toUpperCase()
                                  : 'A',
                              style: theme.getTextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: theme.textColor,
                              ),
                            )
                          : null,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            info.nome,
                            style: theme.getTextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: theme.textColor,
                            ),
                          ),
                          Text(
                            'Matriculado em: ${info.cursos.join(', ')}',
                            style: theme.getTextStyle(
                              fontSize: 11,
                              color: theme.secondaryTextColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: theme.secondaryTextColor,
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }

  Widget _secaoAgenda() {
    return AgendaAulasCalendarioWidget(
      theme: widget.theme,
      cursos: _cursos,
      onEventoAlterado: _carregar,
    );
  }

  Widget _secaoContratos() {
    final theme = widget.theme;
    if (_cursos.isEmpty) {
      return EstadoVazioContainer(
        theme: theme,
        mensagem:
            'Sem contratos registrados.\nAs condições de remuneração, voluntariado ou financiamento por Pasta de cada curso aparecem aqui.',
      );
    }
    return Column(
      children: _cursos.map((c) {
        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: theme.cardBackgroundColor,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: theme.borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                c.titulo,
                style: theme.getTextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: theme.textColor,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Modalidade: ${c.rotuloFinanciamento}'
                '${c.valorCurso > 0 ? ' • Valor aluno: R\$ ${c.valorCurso.toStringAsFixed(2)}' : ''}'
                '${c.remuneracaoProfessor > 0 ? ' • Remuneração: R\$ ${c.remuneracaoProfessor.toStringAsFixed(2)}' : ''}',
                style: theme.getTextStyle(
                  fontSize: 12,
                  color: theme.secondaryTextColor,
                ),
              ),
              if (c.pastaFinanciadoraNome.isNotEmpty)
                Text(
                  'Pasta financiadora: ${c.pastaFinanciadoraNome}',
                  style: theme.getTextStyle(
                    fontSize: 11,
                    color: theme.secondaryTextColor,
                  ),
                ),
              if (c.contratoProfessorResumo.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  'Contrato: ${c.contratoProfessorResumo}',
                  style: theme.getTextStyle(
                    fontSize: 11,
                    color: theme.textColor,
                  ),
                ),
              ],
            ],
          ),
        );
      }).toList(),
    );
  }
}
