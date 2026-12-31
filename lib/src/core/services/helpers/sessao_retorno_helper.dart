import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:nous/src/core/controllers/navegacao_universal_controller.dart';
import 'package:nous/src/core/services/sessao_retorno_service.dart';
import 'package:nous/src/core/views/casca_navegacao_universal_view.dart';
import 'package:nous/src/core/widgets/floating_bottom_nav_bar.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/auth/views/contas_usuario_view.dart';
import 'package:nous/src/features/notificacoes/providers/notificacoes_provider.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/services/rede_local/cliente_rede_local.dart';
import 'package:nous/src/features/pdv/services/rede_local/helpers/servidor_auto_start_service.dart';
import 'package:nous/src/features/pdv/views/dados_perfil_view.dart';

class SessaoRetornoHelper {
  SessaoRetornoHelper._();

  /// Tenta restaurar a sessão do usuário caso o app tenha sido reiniciado após uma atualização.
  /// Retorna true se uma sessão prévia foi restaurada com sucesso.
  static Future<bool> tentarRestaurarSessao(BuildContext context) async {
    try {
      final sessao = await SessaoRetornoService.recuperarSessao();
      if (sessao == null) return false;

      // Limpa imediatamente o arquivo para evitar loops caso ocorra algum erro na navegação
      await SessaoRetornoService.limparSessao();

      if (!context.mounted) return false;

      final auth = context.read<AuthProvider>();
      final pdv = context.read<PdvProvider>();
      final notif = context.read<NotificacoesProvider>();

      if (sessao.modoVisitante) {
        auth.entrarComoVisitante();
        await pdv.entrarComoVisitante();
        notif.limpar();

        if (!context.mounted) return true;
        NavegacaoUniversalController.instancia.resetarParaPadrao();
        CascaNavegacaoUniversalView.abrir(
          context: context,
          slot: 0,
          subIndice: 1,
        );
        return true;
      }

      final cpf = sessao.cpf.trim();
      if (cpf.isEmpty) return false;

      // Restaura o usuário e sincroniza com o banco local
      auth.updateCpf(cpf);
      await auth.buscarConta();
      await auth.salvarUltimoCpf(cpf);
      await notif.carregarParaCpf(cpf);
      await pdv.entrarComCpf(cpf);

      if (!context.mounted) return true;

      unawaited(
        ServidorAutoStartService.restaurarServidoresSeDesejado(
          pdv: pdv,
          auth: auth,
        ),
      );

      // Se o operador estava gerenciando uma loja específica, monta a base
      // (PerfisPdvView) e abre a loja por cima para o botão Voltar nunca esvaziar a pilha.
      if (sessao.lojaId != null && sessao.lojaId!.isNotEmpty) {
        final navigator = Navigator.of(context);
        NavegacaoUniversalController.instancia.resetarParaPadrao();
        CascaNavegacaoUniversalView.abrir(
          context: context,
          slot: 0,
          subIndice: 1,
        );
        navigator.push(
          MaterialPageRoute(
            builder: (_) => DadosPerfilView(
              lojaId: sessao.lojaId!,
              abaInicial: AbaLoja.gestao,
            ),
          ),
        );
      } else {
        // Caso contrário, abre a central de perfis/lojas
        NavegacaoUniversalController.instancia.resetarParaPadrao();
        CascaNavegacaoUniversalView.abrir(
          context: context,
          slot: 0,
          subIndice: 1,
        );
      }

      debugPrint(
        '[SessaoRetornoHelper] Sessão restaurada com sucesso para o CPF: $cpf (Loja: ${sessao.lojaId})',
      );
      return true;
    } catch (e) {
      debugPrint('[SessaoRetornoHelper] Erro ao tentar restaurar sessão: $e');
      return false;
    }
  }

  /// No Desktop, entra automaticamente com o último CPF utilizado (quando o usuário
  /// apenas fechou o Nous sem clicar em Sair), religa em segundo plano o Servidor Local
  /// e o Túnel Cloudflare caso não tenham sido desligados manualmente, e pula direto
  /// para a última tela usada se houver apenas 1 e-mail já verificado.
  static Future<bool> tentarAutoLoginDesktop(BuildContext context) async {
    if (!ServidorAutoStartService.ehDesktop) return false;
    try {
      if (await ServidorAutoStartService.usuarioSaiuExplicitamente()) {
        return false;
      }
      if (!context.mounted) return false;

      final auth = context.read<AuthProvider>();
      final pdv = context.read<PdvProvider>();
      final notif = context.read<NotificacoesProvider>();

      final ultimoCpf = (await auth.obterUltimoCpf())?.trim() ?? '';
      if (ultimoCpf.isEmpty || !context.mounted) return false;

      auth.updateCpf(ultimoCpf);
      final encontrou = await auth.buscarConta();
      if (!encontrou || !context.mounted) return false;

      await notif.carregarParaCpf(ultimoCpf);
      await pdv.entrarComCpf(ultimoCpf, autoConectarRede: false);
      if (!context.mounted) return false;
      if (ModalRoute.of(context)?.isCurrent == false) return false;

      final prefSrv = await ServidorAutoStartService.lerPreferencias();
      if (!context.mounted) return false;
      if (ModalRoute.of(context)?.isCurrent == false) return false;
      if (prefSrv.servidorAtivo) {
        unawaited(
          ServidorAutoStartService.restaurarServidoresSeDesejado(
            pdv: pdv,
            auth: auth,
          ),
        );
      } else {
        Future<void>.delayed(const Duration(milliseconds: 600), () {
          unawaited(
            ClienteRedeLocal().tentarAutoConectarSeDisponivel(pdv, auth),
          );
        });
      }

      final conta = auth.contaAtual;
      if (conta != null &&
          conta.emails.length == 1 &&
          conta.emailEstaVerificado(conta.emails.first)) {
        auth.definirEmailAtivo(conta.emails.first);
        unawaited(ClienteRedeLocal().verificarAtualizacaoLocal());
        final coord =
            await FloatingBottomNavBar.obterCoordenadasIniciaisPorCpf(ultimoCpf);
        if (!context.mounted) return false;
        if (ModalRoute.of(context)?.isCurrent == false) return false;
        NavegacaoUniversalController.instancia.resetarParaPadrao();
        CascaNavegacaoUniversalView.abrir(
          context: context,
          slot: coord.slot,
          subIndice: coord.subIndice,
        );
        return true;
      }

      if (!context.mounted) return false;
      if (ModalRoute.of(context)?.isCurrent == false) return false;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const ContasUsuarioView()),
        (route) => false,
      );
      return true;
    } catch (e) {
      debugPrint('[SessaoRetornoHelper] Erro no auto-login desktop: $e');
      return false;
    }
  }
}
