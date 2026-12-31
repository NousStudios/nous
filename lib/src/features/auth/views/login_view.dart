import 'dart:async';
import 'package:flutter/material.dart';
import 'package:nous/src/core/services/helpers/sessao_retorno_helper.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/atualizacao/botao_atualizacao_disponivel.dart';
import 'package:nous/src/features/auth/services/biometria_auth_service.dart';
import 'package:nous/src/features/auth/views/widgets/cpf_input_widget.dart';
import 'package:nous/src/features/auth/views/widgets/login_buttons_widget.dart';
import 'package:nous/src/features/auth/views/widgets/logo_widget.dart';
import 'package:nous/src/features/auth/views/terms_view.dart';

class LoginView extends StatefulWidget {
  const LoginView({super.key});

  @override
  State<LoginView> createState() => _LoginViewState();
}

class _LoginViewState extends State<LoginView> {
  static const List<String> _frases = [
    'O “Estado” na mão do povo — literalmente — em forma de software.\nConstruído para extinguir as classes políticas burguesas e a lógica do capitalismo.',
    'Negação do Arkhon, mas não do Arkhein — leia o livro Nous.',
    'Planejamento coletivo sem classe política.\nA internet de volta às mãos de quem a constrói.',
    'Uma mente coletiva em código aberto.',
    'Trabalhar todos, trabalhar menos, produzir o necessário, distribuir tudo.',
    'Viva os 100 anos da Plataforma Organizacional da União Geral dos Anarquistas 🏴‍☠️',
    'Organização sem hierarquia. Tecnologia sem dono.',
    'Organização massiva e descentralizada para a esquerda radical.',
    'Um único software para todas as coisas.',
    'Feito pelo povo para o povo!',
    'Organização massiva para a esquerda radical enfrentar coordenadamente o neonazismo emergente.',
    'Descentralização e despersonalização da política.',
    'Educação autogestionária para subversão do poder.',
    'Agricultura familiar massiva coordenada pela aplicação.',
    'Construção de movimentos políticos, não de candidatos.',
    'Princípio cósmico inteligente, eterno e ilimitado, capaz de ordenar os elementos materiais que compõem o universo — Anaxágoras.',
    'A instauração de uma ditadura invisível — como nos ensina Bakunin.',
    'Todo apoio ao EZLN (Exército Zapatista de Libertação Nacional)',
  ];

  Timer? _timerFrases;
  int _indiceFrase = 0;

  @override
  void initState() {
    super.initState();
    ThemeController.entrarTelaLogin();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final restaurou = await SessaoRetornoHelper.tentarRestaurarSessao(context);
      if (restaurou || !mounted) return;
      final autoEntrouDesktop =
          await SessaoRetornoHelper.tentarAutoLoginDesktop(context);
      if (!autoEntrouDesktop && mounted) {
        unawaited(BiometriaAuthService.tentarLoginAutomatico(context));
      }
    });
    _timerFrases = Timer.periodic(const Duration(seconds: 12), (_) {
      if (mounted) {
        setState(() {
          _indiceFrase = (_indiceFrase + 1) % _frases.length;
        });
      }
    });
  }

  @override
  void dispose() {
    _timerFrases?.cancel();
    ThemeController.sairTelaLogin();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppTheme>(
      valueListenable: ThemeController.currentTheme,
      builder: (context, theme, child) {
        return Scaffold(
          backgroundColor: theme.backgroundColor,
          body: SafeArea(
            child: Stack(
              children: [
                Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24.0),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 420),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const SizedBox(height: 20),
                          const LogoWidget(),
                          const SizedBox(height: 16),
                          Text(
                            'Nous',
                            style: theme.getTextStyle(
                              fontSize: 36,
                              color: theme.textColor,
                            ),
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            height: 52,
                            child: Center(
                              child: AnimatedSwitcher(
                                duration: const Duration(milliseconds: 600),
                                transitionBuilder: (child, animation) {
                                  return FadeTransition(
                                    opacity: animation,
                                    child: child,
                                  );
                                },
                                child: Text(
                                  _frases[_indiceFrase],
                                  key: ValueKey<int>(_indiceFrase),
                                  textAlign: TextAlign.center,
                                  style: theme.getTextStyle(
                                    fontSize: 16,
                                    color: theme.secondaryTextColor,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 36),
                          const CpfInputWidget(),
                          const SizedBox(height: 12),
                          TextButton(
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => const TermsView(),
                                ),
                              );
                            },
                            child: Text(
                              'Leia os Termos de Uso',
                              style: theme.getTextStyle(
                                fontSize: 14,
                                color: theme.secondaryTextColor,
                              ).copyWith(
                                decoration: TextDecoration.underline,
                              ),
                            ),
                          ),
                          const SizedBox(height: 24),
                          const LoginButtonsWidget(),
                          const SizedBox(height: 20),
                        ],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: 4,
                  right: 8,
                  child: BotaoAtualizacaoDisponivel(theme: theme),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}