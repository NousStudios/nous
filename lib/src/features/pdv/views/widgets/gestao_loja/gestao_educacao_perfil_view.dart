import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/utils/validadores_documentos_br.dart';
import 'package:nous/src/core/widgets/card_hover_nous.dart';
import 'package:nous/src/core/widgets/estado_vazio_container.dart';
import 'package:nous/src/features/autogestao/educacao/models/curso_autogerido.dart';
import 'package:nous/src/features/autogestao/educacao/services/educacao_service.dart';
import 'package:nous/src/features/autogestao/educacao/views/dialogs/dialog_criar_curso.dart';
import 'package:nous/src/features/autogestao/educacao/views/painel_professor_curso_view.dart';
import 'package:nous/src/features/autogestao/models/prestador_servico_publico.dart';
import 'package:nous/src/features/autogestao/services/pastas_sociais_service.dart';
import 'package:nous/src/features/autogestao/services/servicos_publicos_service.dart';
import 'package:nous/src/features/pdv/models/loja.dart';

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
  bool _carregando = true;

  @override
  void initState() {
    super.initState();
    _aba = widget.abaInicial;
    EducacaoService.versaoAtualizacao.addListener(_aoAtualizar);
    _carregar();
  }

  @override
  void dispose() {
    EducacaoService.versaoAtualizacao.removeListener(_aoAtualizar);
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
    if (!mounted) return;
    setState(() {
      _cursos = filtrados;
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
        return p;
      }
    }
    final agora = DateTime.now();
    return PrestadorServicoPublico(
      id: 'prof_${widget.loja.id}',
      servicoPublicoId: 'educacao',
      cpf: cpfAlvo,
      nome: widget.nomeLogado.isNotEmpty ? widget.nomeLogado : widget.loja.nome,
      perfilProfissionalId: widget.loja.id,
      perfilProfissionalNome: widget.loja.nome,
      cargo: 'Professor(a) • ${widget.loja.nome}',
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
          backgroundColor: destaque ? theme.textColor : theme.cardBackgroundColor,
          foregroundColor: destaque ? theme.backgroundColor : theme.textColor,
          side: BorderSide(
            color: destaque ? theme.textColor : theme.borderColor,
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
            color: destaque ? theme.backgroundColor : theme.textColor,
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
          color: sel ? theme.textColor : theme.cardBackgroundColor,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: sel ? theme.textColor : theme.borderColor,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icone,
              size: 14,
              color: sel ? theme.backgroundColor : theme.secondaryTextColor,
            ),
            const SizedBox(width: 6),
            Text(
              titulo,
              style: theme.getTextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: sel ? theme.backgroundColor : theme.textColor,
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
                  'Gestão Educacional • ${widget.loja.nome}',
                  style: theme.getTextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: theme.textColor,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _botaoAcao(
                      'Novo Curso',
                      Icons.add_rounded,
                      _criarNovoCurso,
                      destaque: true,
                    ),
                    _botaoAcao(
                      'Alunos ($totalAlunos)',
                      Icons.groups_outlined,
                      () => setState(() => _aba = 1),
                    ),
                    _botaoAcao(
                      'Agenda de Aulas',
                      Icons.calendar_month_outlined,
                      () => setState(() => _aba = 2),
                    ),
                    _botaoAcao(
                      'Contratos',
                      Icons.description_outlined,
                      () => setState(() => _aba = 3),
                    ),
                    _botaoAcao(
                      'Mensagens',
                      Icons.chat_bubble_outline,
                      widget.onMensagens,
                      pontoAlerta: widget.temNovasMensagens,
                    ),
                    _botaoAcao(
                      'Financeiro',
                      Icons.account_balance_wallet_outlined,
                      widget.onFinanceiro,
                    ),
                    _botaoAcao(
                      'Relatórios',
                      Icons.bar_chart_rounded,
                      widget.onRelatorios,
                    ),
                    _botaoAcao(
                      'Perfil Público',
                      Icons.public_rounded,
                      widget.onPerfilPublico,
                    ),
                  ],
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
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => PainelProfessorCursoView(cursoId: c.id),
              ),
            ),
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

  Widget _secaoAlunos() {
    final theme = widget.theme;
    final mapaAlunos = <String, ({String nome, List<String> cursos})>{};
    for (final c in _cursos) {
      for (final cpf in c.alunosMatriculadosCpfs) {
        final norm = ValidadoresDocumentosBr.normalizarCpf(cpf);
        if (norm.isEmpty) continue;
        final nome = c.nomesAlunosPorCpf[norm] ?? 'Aluno Nous';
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
    return Column(
      children: mapaAlunos.entries.map((entry) {
        final info = entry.value;
        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: theme.cardBackgroundColor,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: theme.borderColor),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: theme.backgroundColor,
                child: Text(
                  info.nome.isNotEmpty ? info.nome[0].toUpperCase() : 'A',
                  style: theme.getTextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: theme.textColor,
                  ),
                ),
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
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _secaoAgenda() {
    final theme = widget.theme;
    final eventos = <({String curso, EventoCalendarioCurso ev})>[];
    for (final c in _cursos) {
      for (final ev in c.eventosCalendario) {
        eventos.add((curso: c.titulo, ev: ev));
      }
    }
    eventos.sort(
      (a, b) => a.ev.dataHoraInicio.compareTo(b.ev.dataHoraInicio),
    );
    if (eventos.isEmpty) {
      return EstadoVazioContainer(
        theme: theme,
        mensagem:
            'Nenhuma aula agendada.\nAbra um curso para agendar encontros e aulas ao vivo no calendário da turma.',
      );
    }
    return Column(
      children: eventos.map((item) {
        final d = item.ev.dataHoraInicio;
        final dataFmt =
            '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')} às ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: theme.cardBackgroundColor,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: theme.borderColor),
          ),
          child: Row(
            children: [
              Icon(
                Icons.event_available_outlined,
                size: 18,
                color: theme.textColor,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.ev.titulo,
                      style: theme.getTextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: theme.textColor,
                      ),
                    ),
                    Text(
                      '${item.curso} • $dataFmt',
                      style: theme.getTextStyle(
                        fontSize: 11,
                        color: theme.secondaryTextColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      }).toList(),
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
