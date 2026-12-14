import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/utils/formatadores_br.dart';
import 'package:nous/src/core/utils/validadores_documentos_br.dart';
import 'package:nous/src/core/widgets/card_hover_nous.dart';
import 'package:nous/src/core/widgets/custom_app_bar.dart';
import 'package:nous/src/core/widgets/dialog_padrao_nous.dart';
import 'package:nous/src/core/widgets/estado_vazio_container.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/autogestao/saude/models/consulta_saude.dart';
import 'package:nous/src/features/autogestao/saude/services/saude_service.dart';
import 'package:nous/src/features/autogestao/saude/views/dialogs/dialog_agendar_consulta_saude.dart';
import 'package:nous/src/features/autogestao/views/dialogs/dialog_avaliar_entidade_servico.dart';
import 'package:nous/src/features/chat/models/chamada_sessao.dart';
import 'package:nous/src/features/chat/services/chamada_webrtc_service.dart';
import 'package:nous/src/features/chat/views/chamada_ativa_view.dart';

/// Visão do Paciente na Saúde Autogerida:
/// Minhas Consultas + Teleconsulta + Receitas/Prontuário Sigiloso + Agendamento.
class SaudePacienteView extends StatefulWidget {
  const SaudePacienteView({super.key});

  @override
  State<SaudePacienteView> createState() => _SaudePacienteViewState();
}

class _SaudePacienteViewState extends State<SaudePacienteView> {
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _buscaCtrl = TextEditingController();
  List<AgendaDisponibilidadeSaude> _agendas = const [];
  List<ConsultaSaude> _minhasConsultas = const [];

  @override
  void initState() {
    super.initState();
    SaudeService.versaoAtualizacao.addListener(_carregar);
    _carregar();
  }

  @override
  void dispose() {
    SaudeService.versaoAtualizacao.removeListener(_carregar);
    _scrollController.dispose();
    _buscaCtrl.dispose();
    super.dispose();
  }

  Future<void> _carregar() async {
    final cpf = context.read<AuthProvider>().contaAtual?.cpf ?? '';
    final cpfNorm = ValidadoresDocumentosBr.normalizarCpf(cpf);
    final res = await Future.wait([
      SaudeService.listarAgendas(),
      SaudeService.listarConsultasDoUsuario(cpf),
    ]);
    if (!mounted) return;
    setState(() {
      _agendas = (res[0] as List<AgendaDisponibilidadeSaude>)
          .where((a) => a.ativo)
          .toList();
      _minhasConsultas = (res[1] as List<ConsultaSaude>)
          .where(
            (c) =>
                ValidadoresDocumentosBr.normalizarCpf(c.pacienteCpf) == cpfNorm,
          )
          .toList();
    });
  }

  Future<void> _agendar(
    AppTheme theme,
    AgendaDisponibilidadeSaude agenda,
  ) async {
    final usuario = context.read<AuthProvider>().contaAtual;
    await DialogAgendarConsultaSaude.mostrar(
      context,
      theme: theme,
      agenda: agenda,
      pacienteCpf: usuario?.cpf ?? '',
      pacienteNome: usuario?.nomeExibicao ?? 'Paciente Nous',
    );
  }

  Future<void> _entrarTeleconsulta(ConsultaSaude c) async {
    final usuario = context.read<AuthProvider>().contaAtual;
    if (usuario == null) return;
    final conversaId = 'teleconsulta_${c.id}';
    final ativa = ChamadaWebRtcService.instancia.sessaoAtiva.value;
    if (ativa != null && ativa.conversaId == conversaId) {
      if (mounted) await ChamadaAtivaView.abrir(context, ativa);
      return;
    }
    final sessao = await ChamadaWebRtcService.instancia.iniciarChamada(
      conversaId: conversaId,
      tipo: TipoChamada.video,
      meuCpf: usuario.cpf,
      meuNome: usuario.nomeExibicao,
      minhaFoto: usuario.foto,
      destinatarioId: c.medicoCpf,
      destinatarioNome: 'Teleconsulta: ${c.medicoNome}',
      ehGrupo: false,
      participantesIds: [usuario.cpf, c.medicoCpf],
    );
    if (sessao != null && mounted) {
      await ChamadaAtivaView.abrir(context, sessao);
    }
  }

  Future<void> _verProntuario(AppTheme theme, ConsultaSaude c) async {
    final d = c.dadosClinicos;
    await showDialog<void>(
      context: context,
      builder: (ctx) => DialogPadraoNous(
        theme: theme,
        maxWidth: 480,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.lock_outline, size: 18, color: theme.textColor),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Prontuário e Receita (Sigiloso)',
                    style: theme.getTextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.bold,
                      color: theme.textColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              '${c.especialidade} • ${c.medicoNome} (${c.crmRegistro})\n${FormatadoresBr.dataHora(c.dataHoraAgendada)}',
              style: theme.getTextStyle(
                fontSize: 12,
                color: theme.secondaryTextColor,
              ),
            ),
            const SizedBox(height: 12),
            if (d.motivoQueixa.isNotEmpty)
              _campoProntuario(theme, 'Motivo / Queixa', d.motivoQueixa),
            if (d.anamnese.isNotEmpty)
              _campoProntuario(theme, 'Avaliação / Anamnese', d.anamnese),
            if (d.diagnostico.isNotEmpty)
              _campoProntuario(theme, 'Diagnóstico / Conduta', d.diagnostico),
            if (d.prescricaoReceita.isNotEmpty)
              _campoProntuario(theme, 'Receita / Prescrição', d.prescricaoReceita),
            if (d.encaminhamento.isNotEmpty)
              _campoProntuario(theme, 'Encaminhamento / Exames', d.encaminhamento),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: Text(
                  'Fechar',
                  style: theme.getTextStyle(color: theme.textColor),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _campoProntuario(AppTheme theme, String titulo, String valor) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: theme.backgroundColor.withValues(alpha: 0.35),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              titulo,
              style: theme.getTextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.bold,
                color: theme.secondaryTextColor,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              valor,
              style: theme.getTextStyle(fontSize: 13, color: theme.textColor),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _avaliarConsulta(AppTheme theme, ConsultaSaude c) async {
    final res = await DialogAvaliarEntidadeServico.mostrar(
      context,
      theme: theme,
      titulo: 'Avaliar Atendimento',
      subtitulo: '${c.medicoNome} • ${c.especialidade}',
    );
    if (res == null || !mounted) return;
    final usuario = context.read<AuthProvider>().contaAtual;
    await SaudeService.avaliarConsulta(
      consultaId: c.id,
      pacienteCpf: usuario?.cpf ?? '',
      pacienteNome: usuario?.nomeExibicao ?? 'Paciente Nous',
      nota: res.nota,
      comentario: res.comentario,
    );
  }

  @override
  Widget build(BuildContext context) {
    final termo = _buscaCtrl.text.trim().toLowerCase();
    final agendasFiltradas = _agendas.where((a) {
      if (termo.isEmpty) return true;
      return a.especialidade.toLowerCase().contains(termo) ||
          a.medicoNome.toLowerCase().contains(termo) ||
          a.perfilProfissionalNome.toLowerCase().contains(termo);
    }).toList();

    return ValueListenableBuilder<AppTheme>(
      valueListenable: ThemeController.currentTheme,
      builder: (context, theme, _) {
        return Scaffold(
          backgroundColor: theme.backgroundColor,
          appBar: const CustomAppBar(
            title: 'Saúde • Paciente',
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
                      if (_minhasConsultas.isNotEmpty) ...[
                        Text(
                          'Minhas Consultas e Prontuário Sigiloso (${_minhasConsultas.length})',
                          style: theme.getTextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: theme.textColor,
                          ),
                        ),
                        const SizedBox(height: 10),
                        ..._minhasConsultas.map(
                          (c) => _cardConsulta(theme, c),
                        ),
                        const SizedBox(height: 18),
                      ],
                      Text(
                        'Marcar Nova Consulta (${agendasFiltradas.length})',
                        style: theme.getTextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: theme.textColor,
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _buscaCtrl,
                        onChanged: (_) => setState(() {}),
                        cursorColor: theme.textColor,
                        style: theme.getTextStyle(fontSize: 13),
                        decoration: InputDecoration(
                          hintText: 'Buscar por especialidade, médico ou clínica...',
                          hintStyle: theme.getTextStyle(
                            fontSize: 12.5,
                            color: theme.secondaryTextColor,
                          ),
                          prefixIcon: Icon(
                            Icons.search,
                            size: 18,
                            color: theme.secondaryTextColor,
                          ),
                          isDense: true,
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: theme.borderColor),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: theme.textColor),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (agendasFiltradas.isEmpty)
                        EstadoVazioContainer(
                          theme: theme,
                          mensagem:
                              'Nenhuma agenda médica disponível ainda. Médicos e clínicas podem publicar horários na aba Médico.',
                        )
                      else
                        ...agendasFiltradas.map(
                          (a) => Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: CardHoverNous(
                              theme: theme,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.medical_services_outlined,
                                        color: theme.textColor,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              '${a.especialidade} • ${a.medicoNome}',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: theme.getTextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.bold,
                                                color: theme.textColor,
                                              ),
                                            ),
                                            Text(
                                              '${a.crmRegistro.isNotEmpty ? '${a.crmRegistro} • ' : ''}${a.rotuloModalidade} • ${a.rotuloFinanciamento}${a.valorConsulta > 0 ? ' (${FormatadoresBr.moeda(a.valorConsulta)})' : ''}',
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
                                  const SizedBox(height: 6),
                                  Text(
                                    'Horários: ${a.diasHorariosResumo}${a.perfilProfissionalNome.isNotEmpty ? ' • ${a.perfilProfissionalNome}' : ''}',
                                    style: theme.getTextStyle(
                                      fontSize: 12,
                                      color: theme.textColor,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: theme.buttonColor,
                                      foregroundColor: theme.buttonTextColor,
                                    ),
                                    onPressed: () => _agendar(theme, a),
                                    child: Text(
                                      'Agendar Consulta',
                                      style: theme.getTextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.bold,
                                        color: theme.buttonTextColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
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

  Widget _cardConsulta(AppTheme theme, ConsultaSaude c) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: CardHoverNous(
        theme: theme,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${c.especialidade} • ${c.medicoNome}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.getTextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: theme.textColor,
                    ),
                  ),
                ),
                Text(
                  c.rotuloStatus,
                  style: theme.getTextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: theme.secondaryTextColor,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${FormatadoresBr.dataHora(c.dataHoraAgendada)} • ${c.modalidade == ModalidadeAtendimentoSaude.teleconsulta ? 'Teleconsulta' : 'Presencial'}',
              style: theme.getTextStyle(
                fontSize: 12,
                color: theme.secondaryTextColor,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: theme.textColor,
                    side: BorderSide(color: theme.borderColor),
                  ),
                  onPressed: () => _verProntuario(theme, c),
                  icon: const Icon(Icons.lock_outline, size: 15),
                  label: Text(
                    'Prontuário / Receita',
                    style: theme.getTextStyle(fontSize: 12, color: theme.textColor),
                  ),
                ),
                if (c.modalidade == ModalidadeAtendimentoSaude.teleconsulta &&
                    (c.status == StatusConsultaSaude.confirmada ||
                        c.status == StatusConsultaSaude.emAtendimento))
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: theme.buttonColor,
                      foregroundColor: theme.buttonTextColor,
                    ),
                    onPressed: () => _entrarTeleconsulta(c),
                    icon: const Icon(Icons.videocam_outlined, size: 16),
                    label: Text(
                      'Entrar na Teleconsulta',
                      style: theme.getTextStyle(
                        fontSize: 12,
                        color: theme.buttonTextColor,
                      ),
                    ),
                  ),
                if (c.status == StatusConsultaSaude.concluida &&
                    c.avaliacaoPaciente == null)
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: theme.textColor,
                      side: BorderSide(color: theme.borderColor),
                    ),
                    onPressed: () => _avaliarConsulta(theme, c),
                    icon: const Icon(Icons.star_outline_rounded, size: 15),
                    label: Text(
                      'Avaliar',
                      style: theme.getTextStyle(fontSize: 12, color: theme.textColor),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
