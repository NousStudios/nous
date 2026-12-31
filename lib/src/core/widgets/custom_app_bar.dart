import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/views/casca_navegacao_universal_view.dart';
import 'package:nous/src/core/widgets/app_bar/configuracoes_app_bar_dialog.dart';
import 'package:nous/src/core/widgets/atualizacao/botao_atualizacao_disponivel.dart';
import 'package:nous/src/core/widgets/botao_notificacoes_app_bar.dart';
import 'package:nous/src/core/widgets/texto_rolante.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/auth/views/login_view.dart';
import 'package:nous/src/features/auth/views/widgets/adicionar_email_dialog.dart';
import 'package:nous/src/features/notificacoes/providers/notificacoes_provider.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/services/rede_local/cliente_rede_local.dart';
import 'package:nous/src/features/pdv/services/rede_local/helpers/servidor_auto_start_service.dart';
import 'package:nous/src/features/pdv/services/rede_local/servidor_rede_local.dart';

class CustomAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final bool showBackButton;
  final VoidCallback? onLogout;
  final VoidCallback? onBackPressed;
  final List<Widget>? actions;
  final String? lojaId;

  const CustomAppBar({
    super.key,
    required this.title,
    this.showBackButton = true,
    this.onLogout,
    this.onBackPressed,
    this.actions,
    this.lojaId,
  });

  Widget _botaoNotificacoes(BuildContext context, AppTheme theme) {
    final auth = context.watch<AuthProvider>();
    final cpfUsuario = auth.contaAtual?.cpf ?? '';
    return BotaoNotificacoesAppBar(
      lojaId: lojaId,
      cpfUsuario: cpfUsuario,
      theme: theme,
    );
  }

  Widget _botaoAtualizacoes(BuildContext context, AppTheme theme) {
    return BotaoAtualizacaoDisponivel(theme: theme);
  }

  Widget _botaoEmailPendente(BuildContext context, AppTheme theme) {
    final auth = context.watch<AuthProvider>();
    final conta = auth.contaAtual;
    if (conta == null || auth.modoVisitante) {
      return const SizedBox.shrink();
    }
    final possuiEmailVerificado = conta.emails.any(conta.emailEstaVerificado);
    if (possuiEmailVerificado) {
      return const SizedBox.shrink();
    }
    return IconButton(
      tooltip: 'E-mail pendente de autenticação Google',
      icon: Icon(
        Icons.mark_email_unread_outlined,
        color: theme.dangerColor,
        size: 22,
      ),
      onPressed: () {
        AdicionarEmailDialog.mostrar(context, theme: theme);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppTheme>(
      valueListenable: ThemeController.currentTheme,
      builder: (context, theme, child) {
        return AppBar(
          backgroundColor: theme.backgroundColor,
          elevation: 0,
          automaticallyImplyLeading: false,
          title: TextoRolante(
            texto: title,
            textAlign: TextAlign.center,
            style: theme.getTextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: theme.textColor,
            ),
          ),
          centerTitle: true,
          leading: showBackButton
              ? IconButton(
                  icon: Icon(
                    Icons.arrow_back,
                    color: theme.secondaryTextColor,
                  ),
                  onPressed: () {
                    if (onBackPressed != null) {
                      onBackPressed!();
                    } else {
                      final navigator = Navigator.of(context);
                      if (navigator.canPop()) {
                        navigator.pop();
                      } else {
                        final auth = context.read<AuthProvider>();
                        if (auth.contaAtual != null || auth.modoVisitante) {
                          CascaNavegacaoUniversalView.abrir(
                            context: context,
                            slot: 0,
                            subIndice: 1,
                          );
                        } else {
                          navigator.pushReplacement(
                            MaterialPageRoute(
                              builder: (_) => const LoginView(),
                            ),
                          );
                        }
                      }
                    }
                  },
                )
              : null,
          actions: [
            ...?actions,
            _botaoEmailPendente(context, theme),
            _botaoNotificacoes(context, theme),
            _botaoAtualizacoes(context, theme),
            IconButton(
              tooltip: 'Configurações',
              icon: Image.asset(
                'assets/icons/settings_icon.png',
                width: 24,
                height: 24,
                color: theme.secondaryTextColor,
              ),
              onPressed: () => ConfiguracoesAppBarDialog.mostrar(
                context,
                lojaId: lojaId,
                onLogout: onLogout,
                onLogoutPadrao: () => _efetuarLogoutPadrao(context),
              ),
            ),
          ],
        );
      },
    );
  }

  void _efetuarLogoutPadrao(BuildContext context) {
    unawaited(ServidorAutoStartService.registrarLogoutExplicito(true));
    try {
      ClienteRedeLocal().desconectar(manual: true);
    } catch (_) {}
    try {
      ServidorRedeLocal().parar();
    } catch (_) {}

    context.read<AuthProvider>().sair();
    context.read<PdvProvider>().entrarComoVisitante();
    context.read<NotificacoesProvider>().limpar();

    Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginView()),
      (route) => false,
    );
  }

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);
}
