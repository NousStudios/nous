import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:media_kit/media_kit.dart';
import 'package:provider/provider.dart';
import 'package:nous/src/core/services/atualizacao_service.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/core/services/janela_windows_service.dart';
import 'package:nous/src/core/services/log_diagnostico_service.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/theme/contrast_helper.dart';
import 'package:nous/src/core/services/navigator_key_service.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/auth/views/login_view.dart';
import 'package:nous/src/features/notificacoes/providers/notificacoes_provider.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/services/backup_service.dart';
import 'package:nous/src/features/pdv/services/imagem_service.dart';
import 'package:nous/src/features/pdv/services/lojas_service.dart';
import 'package:nous/src/features/pdv/services/rede_local/cliente_rede_local.dart';
import 'package:nous/src/features/chat/services/notificacao_android_service.dart';
import 'package:nous/src/features/chat/views/widgets/barra_chamada_minimizada.dart';

class AppScrollBehavior extends MaterialScrollBehavior {
  @override
  Set<PointerDeviceKind> get dragDevices => {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
      };

  @override
  Widget buildScrollbar(
      BuildContext context, Widget child, ScrollableDetails details) {
    return child;
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LogDiagnosticoService.instalarCapturaGlobal();
  try {
    MediaKit.ensureInitialized();
  } catch (_) {}
  await AtualizacaoService.inicializar();
  // Consulta GitHub Releases em segundo plano e monitora periodicamente a cada 3 minutos
  AtualizacaoService.verificarAtualizacao(silencioso: true);
  AtualizacaoService.iniciarMonitoramentoContinuo();
  await BancoDadosService.inicializar();
  await ImagemService.inicializar();
  await ThemeController.init();

  // Manutenção leve e snapshots pesados ficam adiados em alguns segundos
  // para não disputar CPU e lock do SQLite durante o login / entrada inicial.
  Future<void>.delayed(const Duration(seconds: 6), () {
    ImagemService.unificarDiretoriosImagens();
    LojasService.autocuraImagensDeLojas().then((_) {
      ImagemService.limparMidiasRemotasOrfas();
    });
    BackupService.realizarBackupAutomaticoSeNecessario();
  });

  // Inicializa o serviço de notificações nativas no Android
  NotificacaoAndroidService.inicializar();

  // Inicializa a escuta de ciclo de vida para auto-reconexão imediata na retomada do app
  ClienteRedeLocal().inicializarMonitoramentoCicloVida();

  // Manipulador global de hardware para F11 (Tela Cheia nativa do Windows)
  // Funciona universalmente: modo compacto, modo desktop, popups ou qualquer widget focado
  HardwareKeyboard.instance.addHandler((KeyEvent event) {
    if (event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.f11) {
      JanelaWindowsService.alternarTelaCheia();
      return true;
    }
    return false;
  });

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => PdvProvider()),
        ChangeNotifierProvider(create: (_) => NotificacoesProvider()),
      ],
      child: ValueListenableBuilder<AppTheme>(
        valueListenable: ThemeController.currentTheme,
        builder: (context, theme, child) {
          return MaterialApp(
            navigatorKey: NavigatorKeyService.navigatorKey,
            debugShowCheckedModeBanner: false,
            title: 'Nous',
            scrollBehavior: AppScrollBehavior(),
            theme: ThemeData(
              scaffoldBackgroundColor: theme.backgroundColor,
              scrollbarTheme: const ScrollbarThemeData(
                thumbVisibility: WidgetStatePropertyAll(false),
                trackVisibility: WidgetStatePropertyAll(false),
                thickness: WidgetStatePropertyAll(0),
              ),
              appBarTheme: AppBarTheme(
                backgroundColor: theme.backgroundColor,
                foregroundColor: theme.textColor,
                elevation: 0,
              ),
              dialogTheme: DialogThemeData(
                backgroundColor: theme.cardBackgroundColor,
              ),
              snackBarTheme: SnackBarThemeData(
                backgroundColor: theme.cardBackgroundColor,
                contentTextStyle: theme.getTextStyle(
                  fontSize: 13,
                  color: theme.textColor,
                ),
                actionTextColor: theme.textColor,
                disabledActionTextColor:
                    theme.secondaryTextColor.withValues(alpha: 0.5),
                closeIconColor: theme.secondaryTextColor,
                elevation: 0,
                behavior: SnackBarBehavior.floating,
                insetPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(
                    color: theme.borderColor.withValues(alpha: 0.6),
                  ),
                ),
              ),
              colorScheme: ColorScheme.fromSeed(
                seedColor: theme.textColor,
                brightness: getBrightnessFor(theme.backgroundColor),
              ),
            ),
            home: const LoginView(),
            builder: (context, child) {
              return TooltipVisibility(
                visible: false,
                child: Stack(
                  children: [
                    child ?? const SizedBox.shrink(),
                    const BarraChamadaMinimizada(),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}