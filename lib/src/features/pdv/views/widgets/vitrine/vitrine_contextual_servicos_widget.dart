import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/utils/validadores_documentos_br.dart';
import 'package:nous/src/core/widgets/card_hover_nous.dart';
import 'package:nous/src/core/widgets/estado_vazio_container.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/autogestao/educacao/models/curso_autogerido.dart';
import 'package:nous/src/features/autogestao/educacao/services/educacao_service.dart';
import 'package:nous/src/features/autogestao/educacao/views/painel_professor_curso_view.dart';
import 'package:nous/src/features/autogestao/educacao/views/sala_curso_view.dart';
import 'package:nous/src/features/autogestao/saude/models/consulta_saude.dart';
import 'package:nous/src/features/autogestao/saude/services/saude_service.dart';
import 'package:nous/src/features/autogestao/saude/views/dialogs/dialog_agendar_consulta_saude.dart';
import 'package:nous/src/features/autogestao/models/prestador_servico_publico.dart';
import 'package:nous/src/features/autogestao/models/servico_publico_item.dart';
import 'package:nous/src/features/autogestao/services/servicos_publicos_service.dart';
import 'package:nous/src/features/autogestao/views/servico_publico_detalhe_view.dart';
import 'package:nous/src/features/pdv/models/loja.dart';

/// Renderiza o conteúdo principal da Vitrine Pública adaptado ao contexto do
/// Perfil Profissional (Cursos para Educação, Agendas/Consultas para Saúde,
/// Serviços para Serviços Públicos).
class VitrineContextualServicosWidget extends StatefulWidget {
  final AppTheme theme;
  final Loja loja;

  const VitrineContextualServicosWidget({
    super.key,
    required this.theme,
    required this.loja,
  });

  @override
  State<VitrineContextualServicosWidget> createState() =>
      _VitrineContextualServicosWidgetState();
}

class _VitrineContextualServicosWidgetState
    extends State<VitrineContextualServicosWidget> {
  List<CursoAutogerido> _cursos = const [];
  List<AgendaDisponibilidadeSaude> _agendas = const [];
  List<PrestadorServicoPublico> _prestadores = const [];
  bool _carregando = true;

  @override
  void initState() {
    super.initState();
    EducacaoService.versaoAtualizacao.addListener(_carregar);
    SaudeService.versaoAtualizacao.addListener(_carregar);
    ServicosPublicosService.versaoAtualizacao.addListener(_carregar);
    _carregar();
  }

  @override
  void dispose() {
    EducacaoService.versaoAtualizacao.removeListener(_carregar);
    SaudeService.versaoAtualizacao.removeListener(_carregar);
    ServicosPublicosService.versaoAtualizacao.removeListener(_carregar);
    super.dispose();
  }

  Future<void> _carregar() async {
    final loja = widget.loja;
    final cpfDono = ValidadoresDocumentosBr.normalizarCpf(loja.cpfDonoOriginal);
    if (loja.ehEducacao) {
      final todos = await EducacaoService.listarCursos();
      final filtrados = todos.where((c) {
        if (c.perfilProfissionalId == loja.id) return true;
        return cpfDono.isNotEmpty &&
            ValidadoresDocumentosBr.normalizarCpf(c.professorCpf) == cpfDono;
      }).toList();
      if (!mounted) return;
      setState(() {
        _cursos = filtrados;
        _carregando = false;
      });
      return;
    }

    if (loja.ehSaude) {
      final todas = await SaudeService.listarAgendas();
      final filtradas = todas.where((a) {
        if (!a.ativo) return false;
        if (a.perfilProfissionalId == loja.id) return true;
        return cpfDono.isNotEmpty &&
            ValidadoresDocumentosBr.normalizarCpf(a.medicoCpf) == cpfDono;
      }).toList();
      if (!mounted) return;
      setState(() {
        _agendas = filtradas;
        _carregando = false;
      });
      return;
    }

    final todosPrest = await ServicosPublicosService.listarPrestadores();
    final filtrados = todosPrest.where((p) {
      if (p.perfilProfissionalId == loja.id) return true;
      return cpfDono.isNotEmpty &&
          ValidadoresDocumentosBr.normalizarCpf(p.cpf) == cpfDono;
    }).toList();
    if (!mounted) return;
    setState(() {
      _prestadores = filtrados;
      _carregando = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    if (_carregando) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 28),
        child: Center(
          child: CircularProgressIndicator(color: theme.textColor),
        ),
      );
    }

    if (widget.loja.ehEducacao) return _buildCursos(context, theme);
    if (widget.loja.ehSaude) return _buildAgendasSaude(context, theme);
    return _buildServicos(context, theme);
  }

  Widget _buildCursos(BuildContext context, AppTheme theme) {
    final usuario = context.watch<AuthProvider>().contaAtual;
    final cpfLogado = ValidadoresDocumentosBr.normalizarCpf(usuario?.cpf ?? '');

    if (_cursos.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: EstadoVazioContainer(
          theme: theme,
          mensagem: 'Nenhum curso publicado por este perfil ainda.',
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: _cursos.map((c) {
          final ehProf =
              ValidadoresDocumentosBr.normalizarCpf(c.professorCpf) == cpfLogado;
          final matriculado =
              cpfLogado.isNotEmpty && c.alunoEstaMatriculado(cpfLogado);
          final precoTxt = c.valorCurso > 0
              ? ' • R\$ ${c.valorCurso.toStringAsFixed(2).replaceAll('.', ',')}'
              : '';

          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: CardHoverNous(
              theme: theme,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    c.titulo,
                    style: theme.getTextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: theme.textColor,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${c.tema} • ${c.rotuloFinanciamento}$precoTxt',
                    style: theme.getTextStyle(
                      fontSize: 12,
                      color: theme.secondaryTextColor,
                    ),
                  ),
                  if (c.descricao.trim().isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      c.descricao,
                      style: theme.getTextStyle(
                        fontSize: 12.5,
                        color: theme.textColor,
                      ),
                    ),
                  ],
                  if (c.modulos.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Módulos (${c.modulos.length}):',
                      style: theme.getTextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: theme.textColor,
                      ),
                    ),
                    const SizedBox(height: 4),
                    for (final m in c.modulos)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 2),
                        child: Text(
                          '• ${m.titulo} (${m.aulas.length} aula(s))',
                          style: theme.getTextStyle(
                            fontSize: 12,
                            color: theme.secondaryTextColor,
                          ),
                        ),
                      ),
                  ],
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (ehProf)
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: theme.buttonColor,
                            foregroundColor: theme.buttonTextColor,
                          ),
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) =>
                                  PainelProfessorCursoView(cursoId: c.id),
                            ),
                          ),
                          icon: const Icon(Icons.edit_note, size: 16),
                          label: Text(
                            'Gerenciar Curso',
                            style: theme.getTextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: theme.buttonTextColor,
                            ),
                          ),
                        )
                      else if (matriculado)
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: theme.buttonColor,
                            foregroundColor: theme.buttonTextColor,
                          ),
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => SalaCursoView(cursoId: c.id),
                            ),
                          ),
                          icon: const Icon(Icons.school_outlined, size: 16),
                          label: Text(
                            'Abrir Sala do Curso',
                            style: theme.getTextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: theme.buttonTextColor,
                            ),
                          ),
                        )
                      else if (usuario != null && c.alunoEstaPendente(usuario.cpf))
                        OutlinedButton.icon(
                          onPressed: null,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: theme.secondaryTextColor,
                            side: BorderSide(color: theme.borderColor),
                          ),
                          icon: const Icon(Icons.hourglass_top_rounded, size: 16),
                          label: Text(
                            'Solicitação Pendente',
                            style: theme.getTextStyle(
                              fontSize: 12,
                              color: theme.secondaryTextColor,
                            ),
                          ),
                        )
                      else
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: theme.buttonColor,
                            foregroundColor: theme.buttonTextColor,
                          ),
                          onPressed: usuario == null
                              ? null
                              : () async {
                                  await EducacaoService.solicitarMatricula(
                                    cursoId: c.id,
                                    alunoCpf: usuario.cpf,
                                    alunoNome: usuario.nomeExibicao,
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
                          icon: const Icon(
                            Icons.add_circle_outline,
                            size: 16,
                          ),
                          label: Text(
                            'Solicitar Matrícula',
                            style: theme.getTextStyle(
                              fontSize: 12,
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
          );
        }).toList(),
      ),
    );
  }

  Widget _buildAgendasSaude(BuildContext context, AppTheme theme) {
    final usuario = context.watch<AuthProvider>().contaAtual;
    if (_agendas.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: EstadoVazioContainer(
          theme: theme,
          mensagem: 'Nenhuma agenda de atendimento publicada ainda.',
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: _agendas.map((a) {
          final valorTxt = a.valorConsulta > 0
              ? ' • R\$ ${a.valorConsulta.toStringAsFixed(2).replaceAll('.', ',')}'
              : '';
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: CardHoverNous(
              theme: theme,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${a.especialidade} • ${a.rotuloModalidade}',
                    style: theme.getTextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.bold,
                      color: theme.textColor,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${a.diasHorariosResumo} • ${a.rotuloFinanciamento}$valorTxt',
                    style: theme.getTextStyle(
                      fontSize: 12,
                      color: theme.secondaryTextColor,
                    ),
                  ),
                  if (a.crmRegistro.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      'Registro: ${a.crmRegistro}',
                      style: theme.getTextStyle(
                        fontSize: 11.5,
                        color: theme.secondaryTextColor,
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: theme.buttonColor,
                      foregroundColor: theme.buttonTextColor,
                    ),
                    onPressed: usuario == null
                        ? null
                        : () => DialogAgendarConsultaSaude.mostrar(
                              context,
                              theme: theme,
                              agenda: a,
                              pacienteCpf: usuario.cpf,
                              pacienteNome: usuario.nomeExibicao,
                            ),
                    icon: const Icon(Icons.event_available_outlined, size: 16),
                    label: Text(
                      'Agendar Consulta',
                      style: theme.getTextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: theme.buttonTextColor,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildServicos(BuildContext context, AppTheme theme) {
    if (_prestadores.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: EstadoVazioContainer(
          theme: theme,
          mensagem: 'Nenhum serviço público habilitado neste perfil ainda.',
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: _prestadores.map((p) {
          final area = ServicoPublicoItem.porId(p.servicoPublicoId);
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: CardHoverNous(
              theme: theme,
              onTap: area == null
                  ? null
                  : () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) =>
                              ServicoPublicoDetalheView(servico: area),
                        ),
                      ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${p.cargo}${p.especialidade.isNotEmpty ? ' • ${p.especialidade}' : ''}',
                    style: theme.getTextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: theme.textColor,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${area?.titulo ?? p.servicoPublicoId} • ${p.rotuloVinculo}',
                    style: theme.getTextStyle(
                      fontSize: 12,
                      color: theme.secondaryTextColor,
                    ),
                  ),
                  if (p.qualificacaoResumo.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      p.qualificacaoResumo,
                      style: theme.getTextStyle(
                        fontSize: 12,
                        color: theme.textColor,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}
