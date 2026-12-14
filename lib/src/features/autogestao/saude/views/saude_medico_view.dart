import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/utils/formatadores_br.dart';
import 'package:nous/src/core/utils/validadores_documentos_br.dart';
import 'package:nous/src/core/widgets/card_hover_nous.dart';
import 'package:nous/src/core/widgets/custom_app_bar.dart';
import 'package:nous/src/core/widgets/estado_vazio_container.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/autogestao/models/pasta_social.dart';
import 'package:nous/src/features/autogestao/models/prestador_servico_publico.dart';
import 'package:nous/src/features/autogestao/models/servico_publico_item.dart';
import 'package:nous/src/features/autogestao/saude/models/consulta_saude.dart';
import 'package:nous/src/features/autogestao/saude/services/saude_service.dart';
import 'package:nous/src/features/autogestao/saude/views/dialogs/dialog_atendimento_medico.dart';
import 'package:nous/src/features/autogestao/saude/views/dialogs/dialog_publicar_agenda_saude.dart';
import 'package:nous/src/features/autogestao/services/pastas_sociais_service.dart';
import 'package:nous/src/features/autogestao/services/servicos_publicos_service.dart';
import 'package:nous/src/features/autogestao/views/dialogs/dialog_habilitar_prestador.dart';
import 'package:nous/src/features/chat/models/chamada_sessao.dart';
import 'package:nous/src/features/chat/services/chamada_webrtc_service.dart';
import 'package:nous/src/features/chat/views/chamada_ativa_view.dart';

/// Visão do Médico / Profissional de Saúde na Saúde Autogerida:
/// Habilitação (Perfil Profissional + CRM + Contrato), Agenda/Plantões e
/// Fila de Pacientes com prontuário sigiloso + registro público no Cargo.
class SaudeMedicoView extends StatefulWidget {
  const SaudeMedicoView({super.key});

  @override
  State<SaudeMedicoView> createState() => _SaudeMedicoViewState();
}

class _SaudeMedicoViewState extends State<SaudeMedicoView> {
  final ScrollController _scrollController = ScrollController();
  PrestadorServicoPublico? _cadastroMedico;
  List<AgendaDisponibilidadeSaude> _minhasAgendas = const [];
  List<ConsultaSaude> _filaConsultas = const [];
  List<PastaSocial> _pastas = const [];

  @override
  void initState() {
    super.initState();
    ServicosPublicosService.versaoAtualizacao.addListener(_carregar);
    SaudeService.versaoAtualizacao.addListener(_carregar);
    _carregar();
  }

  @override
  void dispose() {
    ServicosPublicosService.versaoAtualizacao.removeListener(_carregar);
    SaudeService.versaoAtualizacao.removeListener(_carregar);
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _carregar() async {
    final cpf = context.read<AuthProvider>().contaAtual?.cpf ?? '';
    final cpfNorm = ValidadoresDocumentosBr.normalizarCpf(cpf);
    final res = await Future.wait([
      ServicosPublicosService.obterPrestadorDoUsuario(
        servicoPublicoId: 'saude',
        cpf: cpf,
      ),
      SaudeService.listarAgendas(),
      SaudeService.listarConsultasDoUsuario(cpf),
      PastasSociaisService.listarTodas(),
    ]);
    if (!mounted) return;
    setState(() {
      _cadastroMedico = res[0] as PrestadorServicoPublico?;
      _minhasAgendas = (res[1] as List<AgendaDisponibilidadeSaude>)
          .where(
            (a) => ValidadoresDocumentosBr.normalizarCpf(a.medicoCpf) == cpfNorm,
          )
          .toList();
      _filaConsultas = (res[2] as List<ConsultaSaude>)
          .where(
            (c) => ValidadoresDocumentosBr.normalizarCpf(c.medicoCpf) == cpfNorm,
          )
          .toList();
      _pastas = res[3] as List<PastaSocial>;
    });
  }

  Future<void> _habilitarOuEditar(AppTheme theme) async {
    final usuario = context.read<AuthProvider>().contaAtual;
    final servico = ServicoPublicoItem.porId('saude')!;
    await DialogHabilitarPrestador.mostrar(
      context,
      theme: theme,
      servico: servico,
      cpfUsuario: usuario?.cpf ?? '',
      nomeUsuario: usuario?.nomeExibicao ?? 'Médico Nous',
      pastasDisponiveis: _pastas,
      existente: _cadastroMedico,
    );
  }

  Future<void> _iniciarTeleconsulta(ConsultaSaude c) async {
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
      destinatarioId: c.pacienteCpf,
      destinatarioNome: 'Consulta: ${c.pacienteNome}',
      ehGrupo: false,
      participantesIds: [usuario.cpf, c.pacienteCpf],
    );
    if (sessao != null && mounted) {
      await SaudeService.atualizarStatusConsulta(
        consultaId: c.id,
        novoStatus: StatusConsultaSaude.emAtendimento,
      );
      if (mounted) await ChamadaAtivaView.abrir(context, sessao);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppTheme>(
      valueListenable: ThemeController.currentTheme,
      builder: (context, theme, _) {
        final med = _cadastroMedico;
        return Scaffold(
          backgroundColor: theme.backgroundColor,
          appBar: const CustomAppBar(
            title: 'Saúde • Médico',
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
                              med == null
                                  ? 'Habilite-se como Profissional de Saúde'
                                  : '${med.cargo}${med.especialidade.isNotEmpty ? ' • ${med.especialidade}' : ''}',
                              style: theme.getTextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                                color: theme.textColor,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              med == null
                                  ? 'Vincule seu Perfil Profissional (ou Clínica), apresente seu CRM/COREN/CRP e defina sua atuação voluntária, financiada por pasta ou particular.'
                                  : 'Registro: ${med.numeroRegistroOficial} • Vínculo: ${med.rotuloVinculo}',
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
                                    med == null
                                        ? 'Habilitar Cadastro Médico'
                                        : 'Editar Cadastro / CRM',
                                    style: theme.getTextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.bold,
                                      color: theme.buttonTextColor,
                                    ),
                                  ),
                                ),
                                if (med != null)
                                  OutlinedButton.icon(
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: theme.textColor,
                                      side: BorderSide(color: theme.borderColor),
                                    ),
                                    onPressed: () =>
                                        DialogPublicarAgendaSaude.mostrar(
                                      context,
                                      theme: theme,
                                      medico: med,
                                    ),
                                    icon: const Icon(Icons.add, size: 16),
                                    label: Text(
                                      'Publicar Agenda / Plantão',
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
                        'Minhas Agendas Ativas (${_minhasAgendas.length})',
                        style: theme.getTextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.bold,
                          color: theme.textColor,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (_minhasAgendas.isEmpty)
                        EstadoVazioContainer(
                          theme: theme,
                          mensagem: 'Nenhuma agenda publicada ainda.',
                        )
                      else
                        ..._minhasAgendas.map(
                          (a) => Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: CardHoverNous(
                              theme: theme,
                              child: Text(
                                '${a.especialidade} • ${a.rotuloModalidade} • ${a.diasHorariosResumo}',
                                style: theme.getTextStyle(
                                  fontSize: 13,
                                  color: theme.textColor,
                                ),
                              ),
                            ),
                          ),
                        ),
                      const SizedBox(height: 18),
                      Text(
                        'Fila de Pacientes e Consultas (${_filaConsultas.length})',
                        style: theme.getTextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.bold,
                          color: theme.textColor,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (_filaConsultas.isEmpty)
                        EstadoVazioContainer(
                          theme: theme,
                          mensagem: 'Nenhum paciente agendado ainda.',
                        )
                      else
                        ..._filaConsultas.map((c) => _cardConsulta(theme, c)),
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
    final ativa = c.status != StatusConsultaSaude.concluida &&
        c.status != StatusConsultaSaude.cancelada;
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
                    '${c.pacienteNome} • ${c.especialidade}',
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
              '${FormatadoresBr.dataHora(c.dataHoraAgendada)} • Queixa (sigilosa): ${c.dadosClinicos.motivoQueixa}',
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
                if (c.status == StatusConsultaSaude.solicitada)
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: theme.textColor,
                      side: BorderSide(color: theme.borderColor),
                    ),
                    onPressed: () => SaudeService.atualizarStatusConsulta(
                      consultaId: c.id,
                      novoStatus: StatusConsultaSaude.confirmada,
                    ),
                    child: Text(
                      'Confirmar',
                      style: theme.getTextStyle(
                        fontSize: 12,
                        color: theme.textColor,
                      ),
                    ),
                  ),
                if (ativa &&
                    c.modalidade == ModalidadeAtendimentoSaude.teleconsulta)
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: theme.textColor,
                      side: BorderSide(color: theme.borderColor),
                    ),
                    onPressed: () => _iniciarTeleconsulta(c),
                    icon: const Icon(Icons.videocam_outlined, size: 16),
                    label: Text(
                      'Teleconsulta',
                      style: theme.getTextStyle(
                        fontSize: 12,
                        color: theme.textColor,
                      ),
                    ),
                  ),
                if (ativa)
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: theme.buttonColor,
                      foregroundColor: theme.buttonTextColor,
                    ),
                    onPressed: () => DialogAtendimentoMedico.mostrar(
                      context,
                      theme: theme,
                      consulta: c,
                    ),
                    icon: const Icon(
                      Icons.assignment_turned_in_outlined,
                      size: 16,
                    ),
                    label: Text(
                      'Atender / Emitir Receita',
                      style: theme.getTextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: theme.buttonTextColor,
                      ),
                    ),
                  ),
                if (c.status == StatusConsultaSaude.concluida)
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: theme.textColor,
                      side: BorderSide(color: theme.borderColor),
                    ),
                    onPressed: () => DialogAtendimentoMedico.mostrar(
                      context,
                      theme: theme,
                      consulta: c,
                    ),
                    icon: const Icon(Icons.lock_outline, size: 15),
                    label: Text(
                      'Ver / Editar Prontuário',
                      style: theme.getTextStyle(
                        fontSize: 12,
                        color: theme.textColor,
                      ),
                    ),
                  ),
                if (ativa)
                  TextButton(
                    onPressed: () => SaudeService.atualizarStatusConsulta(
                      consultaId: c.id,
                      novoStatus: StatusConsultaSaude.cancelada,
                    ),
                    child: Text(
                      'Cancelar',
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
  }
}
