import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/card_hover_nous.dart';
import 'package:nous/src/core/widgets/custom_app_bar.dart';
import 'package:nous/src/core/widgets/estado_vazio_container.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/autogestao/educacao/models/curso_autogerido.dart';
import 'package:nous/src/features/autogestao/educacao/services/educacao_service.dart';
import 'package:nous/src/features/chat/models/chamada_sessao.dart';
import 'package:nous/src/features/chat/services/chamada_webrtc_service.dart';
import 'package:nous/src/features/chat/views/chamada_ativa_view.dart';
import 'package:provider/provider.dart';

/// Tela de prévia da sala Ao Vivo do curso.
/// Mostra se há sessão ativa e quem está conectado antes de o usuário decidir
/// entrar ou iniciar a transmissão WebRTC.
class SalaAoVivoPreviaView extends StatefulWidget {
  final String cursoId;

  const SalaAoVivoPreviaView({super.key, required this.cursoId});

  @override
  State<SalaAoVivoPreviaView> createState() => _SalaAoVivoPreviaViewState();
}

class _SalaAoVivoPreviaViewState extends State<SalaAoVivoPreviaView> {
  final ScrollController _scrollController = ScrollController();
  CursoAutogerido? _curso;
  bool _conectando = false;

  @override
  void initState() {
    super.initState();
    EducacaoService.versaoAtualizacao.addListener(_carregar);
    _carregar();
  }

  @override
  void dispose() {
    EducacaoService.versaoAtualizacao.removeListener(_carregar);
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _carregar() async {
    final c = await EducacaoService.obterPorId(widget.cursoId);
    if (!mounted) return;
    setState(() => _curso = c);
  }

  String _conversaIdDaSala(CursoAutogerido curso) =>
      curso.topicoForumId.isNotEmpty
          ? curso.topicoForumId
          : 'sala_${curso.id}';

  Future<void> _entrarOuIniciar(
    AppTheme theme,
    CursoAutogerido curso,
    ChamadaSessao? ativaNestaSala,
  ) async {
    if (_conectando) return;
    if (ativaNestaSala != null) {
      await ChamadaAtivaView.abrir(context, ativaNestaSala);
      return;
    }
    final usuario = context.read<AuthProvider>().contaAtual;
    if (usuario == null) return;
    setState(() => _conectando = true);
    try {
      final sessao = await ChamadaWebRtcService.instancia.iniciarChamada(
        conversaId: _conversaIdDaSala(curso),
        tipo: TipoChamada.video,
        meuCpf: usuario.cpf,
        meuNome: usuario.nomeExibicao,
        minhaFoto: usuario.foto,
        destinatarioId: curso.id,
        destinatarioNome: 'Sala ao Vivo: ${curso.titulo}',
        ehGrupo: true,
        participantesIds: {
          curso.professorCpf,
          ...curso.alunosMatriculadosCpfs,
        }.toList(),
      );
      if (!mounted) return;
      if (sessao != null) {
        await ChamadaAtivaView.abrir(context, sessao);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: theme.cardBackgroundColor,
            content: Text(
              'Não foi possível iniciar a sala de vídeo (verifique câmera/microfone ou rede).',
              style: theme.getTextStyle(color: theme.textColor),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _conectando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppTheme>(
      valueListenable: ThemeController.currentTheme,
      builder: (context, theme, _) {
        final curso = _curso;
        if (curso == null) {
          return Scaffold(
            backgroundColor: theme.backgroundColor,
            appBar: const CustomAppBar(title: 'Sala ao Vivo'),
            body: Center(
              child: CircularProgressIndicator(color: theme.textColor),
            ),
          );
        }

        final convId = _conversaIdDaSala(curso);
        return ValueListenableBuilder<ChamadaSessao?>(
          valueListenable: ChamadaWebRtcService.instancia.sessaoAtiva,
          builder: (context, sessaoGlobal, _) {
            final ativaNestaSala =
                (sessaoGlobal != null && sessaoGlobal.conversaId == convId)
                    ? sessaoGlobal
                    : null;
            final conectados = ativaNestaSala == null
                ? const <String>[]
                : ativaNestaSala.participantesIds;

            return Scaffold(
              backgroundColor: theme.backgroundColor,
              appBar: CustomAppBar(
                title: 'Ao Vivo • ${curso.titulo}',
                showBackButton: true,
              ),
              body: SafeArea(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 680),
                    child: Scrollbar(
                      controller: _scrollController,
                      child: ListView(
                        controller: _scrollController,
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                        children: [
                          CardHoverNous(
                            theme: theme,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      ativaNestaSala != null
                                          ? Icons.podcasts_rounded
                                          : Icons.screen_share_outlined,
                                      size: 22,
                                      color: theme.textColor,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        ativaNestaSala != null
                                            ? 'Transmissão em andamento'
                                            : 'Sala ao vivo disponível',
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
                                  ativaNestaSala != null
                                      ? '${conectados.length} participante(s) na sala agora. Deseja entrar na transmissão?'
                                      : 'Nenhuma pessoa conectada neste momento. Você pode iniciar a aula ao vivo ou voltar.',
                                  style: theme.getTextStyle(
                                    fontSize: 13,
                                    color: theme.secondaryTextColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'Participantes na sala (${conectados.length})',
                            style: theme.getTextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: theme.textColor,
                            ),
                          ),
                          const SizedBox(height: 8),
                          if (conectados.isEmpty)
                            EstadoVazioContainer(
                              theme: theme,
                              mensagem: 'A sala está vazia no momento.',
                            )
                          else
                            ...conectados.map((cpf) {
                              final nome = cpf == curso.professorCpf
                                  ? curso.professorNome
                                  : (curso.nomesAlunosPorCpf[cpf] ??
                                      'Participante');
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: CardHoverNous(
                                  theme: theme,
                                  borderRadius: 10,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 10,
                                  ),
                                  child: Row(
                                    children: [
                                      CircleAvatar(
                                        radius: 16,
                                        backgroundColor: theme.backgroundColor,
                                        child: Text(
                                          nome.isNotEmpty
                                              ? nome[0].toUpperCase()
                                              : 'P',
                                          style: theme.getTextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.bold,
                                            color: theme.textColor,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          nome,
                                          style: theme.getTextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w500,
                                            color: theme.textColor,
                                          ),
                                        ),
                                      ),
                                      Icon(
                                        Icons.videocam_outlined,
                                        size: 18,
                                        color: theme.secondaryTextColor,
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }),
                          const SizedBox(height: 20),
                          Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: [
                              ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: theme.buttonColor,
                                  foregroundColor: theme.buttonTextColor,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 18,
                                    vertical: 12,
                                  ),
                                ),
                                onPressed: _conectando
                                    ? null
                                    : () => _entrarOuIniciar(
                                          theme,
                                          curso,
                                          ativaNestaSala,
                                        ),
                                icon: _conectando
                                    ? SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: theme.buttonTextColor,
                                        ),
                                      )
                                    : Icon(
                                        ativaNestaSala != null
                                            ? Icons.login_rounded
                                            : Icons.videocam_outlined,
                                        size: 18,
                                      ),
                                label: Text(
                                  ativaNestaSala != null
                                      ? 'Entrar na Sala'
                                      : 'Iniciar Aula ao Vivo',
                                  style: theme.getTextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                    color: theme.buttonTextColor,
                                  ),
                                ),
                              ),
                              OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: theme.textColor,
                                  side: BorderSide(color: theme.borderColor),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 18,
                                    vertical: 12,
                                  ),
                                ),
                                onPressed: () => Navigator.of(context).pop(),
                                child: Text(
                                  'Voltar',
                                  style: theme.getTextStyle(
                                    fontSize: 13,
                                    color: theme.textColor,
                                  ),
                                ),
                              ),
                            ],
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
      },
    );
  }
}
