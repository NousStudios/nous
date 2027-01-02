import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:nous/src/core/controllers/navegacao_universal_controller.dart';
import 'package:nous/src/core/services/guarda_acao_ui.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/services/janela_windows_service.dart';
import 'package:nous/src/core/widgets/custom_app_bar.dart';
import 'package:nous/src/core/widgets/floating_bottom_nav_bar.dart';
import 'package:nous/src/core/utils/validadores_documentos_br.dart';
import 'package:nous/src/core/widgets/texto_rolante.dart';
import 'package:nous/src/features/autogestao/educacao/models/curso_autogerido.dart';
import 'package:nous/src/features/autogestao/educacao/services/educacao_service.dart';
import 'package:nous/src/features/auth/views/login_view.dart';
import 'package:nous/src/features/notificacoes/providers/notificacoes_provider.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/views/dados_perfil_view.dart';
import 'package:nous/src/features/pdv/views/vitrine_loja_view.dart';
import 'package:nous/src/features/pdv/views/widgets/criar_perfil_dialog.dart';
import 'package:nous/src/core/widgets/estado_vazio_container.dart';
import 'package:nous/src/features/pdv/views/widgets/sincronizacao_rede_dialog.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/delivery/models/veiculo_motorista.dart';
import 'package:nous/src/features/pdv/services/educacao_perfil_catalogo.dart';
import 'package:nous/src/features/pdv/services/imagem_service.dart';
import 'package:nous/src/features/pdv/services/rede_local/cliente_rede_local.dart';
import 'package:nous/src/features/pdv/services/rede_local/helpers/servidor_auto_start_service.dart';
import 'package:nous/src/features/pdv/services/rede_local/servidor_rede_local.dart';
import 'package:nous/src/features/pdv/views/widgets/educacao/icone_perfil_educacao_widget.dart';

class PerfisPdvView extends StatefulWidget {
  final bool abrirSincronizacaoInicial;

  const PerfisPdvView({
    super.key,
    this.abrirSincronizacaoInicial = false,
  });

  @override
  State<PerfisPdvView> createState() => _PerfisPdvViewState();
}

class _PerfisPdvViewState extends State<PerfisPdvView> {
  static const double _larguraMaximaConteudo = 600;
  List<CursoAutogerido> _cursosEducacao = const [];

  @override
  void initState() {
    super.initState();
    ThemeController.isLoginScreen = false;
    EducacaoService.versaoAtualizacao.addListener(_carregarCursos);
    unawaited(_carregarCursos());
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final pdv = context.read<PdvProvider>();
      final auth = context.read<AuthProvider>();

      final plataforma = Theme.of(context).platform;
      if (plataforma != TargetPlatform.windows &&
          plataforma != TargetPlatform.linux &&
          plataforma != TargetPlatform.macOS) {
        unawaited(
          ClienteRedeLocal().tentarAutoConectarSeDisponivel(pdv, auth),
        );
      }
      unawaited(ClienteRedeLocal().verificarAtualizacaoLocal());

      if (widget.abrirSincronizacaoInicial && mounted) {
        SincronizacaoRedeDialog.mostrar(
          context,
          theme: ThemeController.currentTheme.value,
        );
      }
    });
  }

  @override
  void dispose() {
    EducacaoService.versaoAtualizacao.removeListener(_carregarCursos);
    super.dispose();
  }

  Future<void> _carregarCursos() async {
    final cursos = await EducacaoService.listarCursos();
    if (!mounted) return;
    setState(() => _cursosEducacao = cursos);
  }

  String _resumoProximaAulaProfessor(Loja loja) {
    final cpfDono = ValidadoresDocumentosBr.normalizarCpf(loja.cpfDonoOriginal);
    final agora = DateTime.now();
    final limitePassado = agora.subtract(const Duration(minutes: 30));
    EventoCalendarioCurso? proximo;
    for (final c in _cursosEducacao) {
      final ehDoPerfil = (c.perfilProfissionalId.isNotEmpty &&
              c.perfilProfissionalId == loja.id) ||
          (cpfDono.isNotEmpty &&
              ValidadoresDocumentosBr.normalizarCpf(c.professorCpf) == cpfDono);
      if (!ehDoPerfil) continue;
      for (final ev in c.eventosCalendario) {
        if (ev.dataHoraInicio.isBefore(limitePassado)) continue;
        if (proximo == null ||
            ev.dataHoraInicio.isBefore(proximo.dataHoraInicio)) {
          proximo = ev;
        }
      }
    }
    if (proximo == null) return 'Sem aulas agendadas';
    final dt = proximo.dataHoraInicio;
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    final hoje = DateTime(agora.year, agora.month, agora.day);
    final dataEv = DateTime(dt.year, dt.month, dt.day);
    final diff = dataEv.difference(hoje).inDays;
    final quando = diff == 0
        ? 'Hoje'
        : (diff == 1
            ? 'Amanhã'
            : '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}');
    return 'Próx. aula: ${proximo.titulo} ($quando $hh:$mm)';
  }

  String _categoriaCard(Loja loja) {
    if (loja.ehEducacao) {
      final discs = loja.disciplinasEfetivasEducacao;
      if (discs.isNotEmpty) return discs.join(' • ');
      return loja.ehInstituicaoEnsino ? 'Instituição de Ensino' : 'Educação';
    }
    if (loja.ehFretesEViagens) return 'Fretes e Viagens';
    return loja.categorias.trim().isNotEmpty
        ? loja.categorias.trim()
        : 'Comércio';
  }

  String _statusCard(Loja loja) {
    if (loja.ehEducacao) {
      return _resumoProximaAulaProfessor(loja);
    }
    final aberta = loja.abertaEfetiva;
    final prox = loja.agendamento.resumoProximoHorario(DateTime.now());
    final base = aberta ? 'Aberta' : 'Fechada';
    return prox.isNotEmpty ? '$base • $prox' : base;
  }

  Future<void> _aoTentarCriarPerfil(BuildContext context, AppTheme theme) async {
    final auth = context.read<AuthProvider>();
    if (auth.modoVisitante) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: theme.cardBackgroundColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: theme.borderColor),
          ),
          title: Text(
            'Modo Visitante',
            style: theme.getTextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: theme.textColor,
            ),
          ),
          content: Text(
            'Você está no modo visitante. Entre com sua Conta Nous para criar ou administrar uma loja.',
            style: theme.getTextStyle(
              fontSize: 13,
              color: theme.secondaryTextColor,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(
                'Entendi',
                style: theme.getTextStyle(color: theme.secondaryTextColor),
              ),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(ctx).pop();
                auth.sair();
                context.read<PdvProvider>().limparSessao();
                _handleLogout(context);
              },
              child: Text(
                'Fazer Login',
                style: theme.getTextStyle(
                  fontWeight: FontWeight.bold,
                  color: theme.textColor,
                ),
              ),
            ),
          ],
        ),
      );
      return;
    }
    showCriarPerfilDialog(context);
  }

  void _handleLogout(BuildContext context) {
    unawaited(ServidorAutoStartService.registrarLogoutExplicito(true));
    unawaited(ServidorRedeLocal().parar());
    context.read<AuthProvider>().sair();
    context.read<PdvProvider>().limparSessao();
    context.read<NotificacoesProvider>().limpar();
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (context) => const LoginView()),
      (route) => false,
    );
  }

  Widget _blocoComTitulo({
    required AppTheme theme,
    required String titulo,
    required Widget conteudo,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.backgroundColor.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: theme.borderColor.withValues(alpha: 0.6),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Text(
              titulo,
              style: theme.getTextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(height: 16),
          conteudo,
        ],
      ),
    );
  }

  Widget _wrapDeLojas({
    required BuildContext context,
    required AppTheme theme,
    required List<Loja> lojas,
  }) {
    final auth = context.read<AuthProvider>();
    final cpfLimpo = auth.cpf.replaceAll(RegExp(r'\D'), '');
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: lojas.map((loja) {
        final ehMembro = !auth.modoVisitante &&
            cpfLimpo.isNotEmpty &&
            (loja.id == PdvProvider.idLojaColetivaNous ||
                loja.membros.any(
                  (m) => m.cpf.replaceAll(RegExp(r'\D'), '') == cpfLimpo,
                ));
        final iconeCard = loja.ehFretesEViagens
            ? (loja.configuracaoMotorista?.veiculoAtivo?.tipo.icone ??
                Icons.two_wheeler_rounded)
            : Icons.storefront;
        void abrirPerfil() {
          GuardaAcaoUi.executarSincrono('abrir_loja_${loja.id}', () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (context) => ehMembro
                    ? DadosPerfilView(
                        lojaId: loja.id,
                        abaInicial:
                            loja.ehEducacao ? AbaLoja.loja : AbaLoja.gestao,
                      )
                    : VitrineLojaView(
                        lojaId: loja.id,
                        lojaFallback: loja,
                      ),
              ),
            );
          });
        }

        if (loja.ehEducacao) {
          return RotacaoDisciplinaEducacaoBuilder(
            loja: loja,
            builder: (context, disciplinaAtiva) {
              final subcat = loja.ehInstituicaoEnsino
                  ? EducacaoPerfilCatalogo.subcategoriaInstituicao
                  : EducacaoPerfilCatalogo.subcategoriaProfessor;
              return _PerfilCard(
                theme: theme,
                icon: iconeCard,
                iconePersonalizado: IconePerfilEducacaoWidget(
                  subcategoria: subcat,
                  disciplina: disciplinaAtiva,
                  size: 32,
                  color: theme.textColor,
                ),
                label: loja.nomeExibicaoPublica,
                categoria: disciplinaAtiva.isNotEmpty
                    ? disciplinaAtiva
                    : _categoriaCard(loja),
                statusInfo: _statusCard(loja),
                destaqueStatus: false,
                logoUrl: loja.logo,
                onTap: abrirPerfil,
              );
            },
          );
        }

        return _PerfilCard(
          theme: theme,
          icon: iconeCard,
          label: loja.nomeExibicaoPublica,
          categoria: _categoriaCard(loja),
          statusInfo: _statusCard(loja),
          destaqueStatus: loja.abertaEfetiva,
          logoUrl: loja.logo,
          onTap: abrirPerfil,
        );
      }).toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pdvProvider = context.watch<PdvProvider>();

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.f11): () {
          JanelaWindowsService.alternarTelaCheia();
        },
      },
      child: Focus(
        autofocus: true,
        child: ValueListenableBuilder<AppTheme>(
          valueListenable: ThemeController.currentTheme,
          builder: (context, theme, child) {
            final authProvider = context.watch<AuthProvider>();
            final ehVisitante = authProvider.modoVisitante;
            final ehIsolado = authProvider.perfilIsolado;
            final lojasVisiveisAdmin = ehVisitante
                ? pdvProvider.lojas
                    .where((l) => l.id != PdvProvider.idLojaColetivaNous)
                    .toList()
                : pdvProvider.lojasQueAdministro;

            final larguraDaTela = MediaQuery.sizeOf(context).width;
            final expandido =
                pdvProvider.layoutDesktopGlobal && larguraDaTela > 850;

            final blocoAdministro = _blocoComTitulo(
              theme: theme,
              titulo: ehVisitante
                  ? 'Lojas na Rede (Modo Visitante)'
                  : 'Meus Perfis Profissionais',
              conteudo: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (lojasVisiveisAdmin.isEmpty)
                    EstadoVazioContainer(
                      theme: theme,
                      mensagem: ehVisitante
                          ? 'Nenhuma loja disponível na rede local ainda.'
                          : 'Nenhum perfil profissional ainda.',
                    )
                  else
                    _wrapDeLojas(
                      context: context,
                      theme: theme,
                      lojas: lojasVisiveisAdmin,
                    ),
                  const SizedBox(height: 16),
                  Center(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: theme.textColor,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 10,
                        ),
                        side: BorderSide(color: theme.borderColor),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: () => GuardaAcaoUi.executarUnico(
                        'criar_perfil_dialog',
                        () => _aoTentarCriarPerfil(context, theme),
                      ),
                      icon: Icon(
                        Icons.add,
                        color: theme.textColor,
                        size: 18,
                      ),
                      label: Text(
                        'Criar Perfil',
                        style: theme.getTextStyle(
                          fontSize: 14,
                          color: theme.textColor,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );

            final blocoParticipo = _blocoComTitulo(
              theme: theme,
              titulo: 'Perfis que eu participo',
              conteudo: pdvProvider.lojasQueParticipo.isEmpty
                  ? EstadoVazioContainer(
                      theme: theme,
                      mensagem:
                          'Você não participa de nenhum perfil ainda.',
                    )
                  : _wrapDeLojas(
                      context: context,
                      theme: theme,
                      lojas: pdvProvider.lojasQueParticipo,
                    ),
            );

            final bannerAvisoModo = (ehVisitante || ehIsolado)
                ? Container(
                    margin: const EdgeInsets.only(bottom: 16),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: theme.cardBackgroundColor,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: theme.borderColor.withValues(alpha: 0.7),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          ehVisitante
                              ? Icons.visibility_outlined
                              : Icons.shield_outlined,
                          size: 20,
                          color: theme.secondaryTextColor,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            ehVisitante
                                ? 'Você está no Modo Visitante: pode explorar as lojas da rede, mas as identidades dos usuários ficam ocultas.'
                                : 'Perfil em Modo Isolado: você pode criar e configurar sua loja normalmente. A interação com outros usuários será liberada após a primeira verificação.',
                            style: theme.getTextStyle(
                              fontSize: 12,
                              color: theme.secondaryTextColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                : const SizedBox.shrink();

            return Scaffold(
              backgroundColor: theme.backgroundColor,
              appBar: CustomAppBar(
                title: ehVisitante ? 'Explorar (Visitante)' : 'Meus Perfis',
                showBackButton: false,
                onLogout: () => _handleLogout(context),
              ),
              body: SafeArea(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: Center(
                              child: ConstrainedBox(
                                constraints: BoxConstraints(
                                  maxWidth: expandido
                                      ? 1200
                                      : _larguraMaximaConteudo,
                                ),
                                child: SingleChildScrollView(
                                  padding: const EdgeInsets.only(
                                    bottom: FloatingBottomNavBar
                                            .espacoReservadoInferior +
                                        12,
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      bannerAvisoModo,
                                      expandido && !ehVisitante
                                          ? Row(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Expanded(
                                                  flex: 5,
                                                  child: blocoAdministro,
                                                ),
                                                const SizedBox(width: 16),
                                                Expanded(
                                                  flex: 5,
                                                  child: blocoParticipo,
                                                ),
                                              ],
                                            )
                                          : Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.stretch,
                                              children: [
                                                blocoAdministro,
                                                if (!ehVisitante) ...[
                                                  const SizedBox(height: 16),
                                                  blocoParticipo,
                                                ],
                                              ],
                                            ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (!DentroDaCascaUniversalScope.de(context))
                      const Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: FloatingBottomNavBar(
                          maxWidth: FloatingBottomNavBar.larguraPadrao,
                          slotSelecionado: 0,
                          subIndiceSelecionado: 1,
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _PerfilCard extends StatefulWidget {
  final AppTheme theme;
  final IconData icon;
  final Widget? iconePersonalizado;
  final String label;
  final String categoria;
  final String statusInfo;
  final bool destaqueStatus;
  final String logoUrl;
  final VoidCallback onTap;

  const _PerfilCard({
    required this.theme,
    required this.icon,
    this.iconePersonalizado,
    required this.label,
    this.categoria = '',
    this.statusInfo = '',
    this.destaqueStatus = false,
    this.logoUrl = '',
    required this.onTap,
  });

  @override
  State<_PerfilCard> createState() => _PerfilCardState();
}

class _PerfilCardState extends State<_PerfilCard> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final temLogo = ImagemService.existe(widget.logoUrl);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovering = true),
      onExit: (_) => setState(() => _hovering = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          curve: Curves.easeOut,
          width: 158,
          constraints: const BoxConstraints(minHeight: 148),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          decoration: BoxDecoration(
            color: _hovering
                ? Color.alphaBlend(
                    theme.borderColor.withValues(alpha: 0.18),
                    theme.cardBackgroundColor,
                  )
                : theme.cardBackgroundColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: _hovering
                  ? theme.textColor
                  : theme.borderColor.withValues(alpha: 0.6),
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (temLogo)
                ImagemService.construirImagem(
                  widget.logoUrl,
                  width: 36,
                  height: 36,
                  fit: BoxFit.cover,
                  borderRadius: BorderRadius.circular(8),
                  fallback: widget.iconePersonalizado ??
                      Icon(
                        widget.icon,
                        size: 32,
                        color: _hovering
                            ? theme.textColor
                            : theme.secondaryTextColor,
                      ),
                )
              else
                widget.iconePersonalizado ??
                    Icon(
                      widget.icon,
                      size: 32,
                      color:
                          _hovering ? theme.textColor : theme.secondaryTextColor,
                    ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: TextoRolante(
                  texto: widget.label,
                  textAlign: TextAlign.center,
                  style: theme.getTextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: theme.textColor,
                  ),
                ),
              ),
              if (widget.categoria.isNotEmpty) ...[
                const SizedBox(height: 3),
                SizedBox(
                  width: double.infinity,
                  child: TextoRolante(
                    texto: widget.categoria,
                    textAlign: TextAlign.center,
                    style: theme.getTextStyle(
                      fontSize: 11,
                      color: theme.secondaryTextColor,
                    ),
                  ),
                ),
              ],
              if (widget.statusInfo.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  widget.statusInfo,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: theme.getTextStyle(
                    fontSize: 10.5,
                    fontWeight: widget.destaqueStatus
                        ? FontWeight.w600
                        : FontWeight.normal,
                    color: widget.destaqueStatus
                        ? theme.textColor
                        : theme.secondaryTextColor,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}