import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:nous/src/core/utils/json_isolate_utils.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/autogestao/models/pasta_social.dart';
import 'package:nous/src/features/autogestao/services/pastas_sociais_service.dart';
import 'package:nous/src/features/busca/models/avaliacao_produto.dart';
import 'package:nous/src/features/busca/models/projeto_comunitario.dart';
import 'package:nous/src/features/busca/services/avaliacoes_produto_service.dart';
import 'package:nous/src/features/busca/services/mapa_espelhamento_service.dart';
import 'package:nous/src/features/busca/services/mapa_presenca_ao_vivo_service.dart';
import 'package:nous/src/features/delivery/services/delivery_service.dart';
import 'package:nous/src/features/busca/services/projetos_comunitarios_service.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/models/terminal_conectado_info.dart';
import 'package:nous/src/features/pdv/providers/helpers/pdv_lojas_cofre_helper.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/services/imagem_service.dart';
import 'package:nous/src/features/pdv/services/rede_local/cliente_rede_local.dart';
import 'package:nous/src/features/pdv/services/rede_local/handlers/helpers/cliente_ws_autogestao_servicos_helper.dart';
import 'package:nous/src/features/pdv/services/rede_local/helpers/conexao_segundo_plano_android_service.dart';
import 'package:nous/src/features/pdv/services/rede_local/handlers/helpers/cliente_ws_chamada_webrtc_helper.dart';
import 'package:nous/src/features/pdv/services/rede_local/handlers/helpers/cliente_ws_chat_social_helper.dart';
import 'package:nous/src/features/pdv/services/rede_local/handlers/helpers/cliente_ws_loja_sync_helper.dart';
import 'package:nous/src/features/pdv/services/rede_local/handlers/helpers/cliente_ws_usuarios_convites_helper.dart';

/// Contexto de execução para processamento de mensagens WebSocket no Cliente de Rede Local.
class ClienteWsContext {
  final PdvProvider? pdvProvider;
  final AuthProvider? authProvider;
  final ValueNotifier<List<TerminalConectadoInfo>> presencasAtivas;
  final Loja? Function() obterLojaSincronizada;
  final void Function(Loja) definirLojaSincronizada;
  final void Function(bool) definirAplicandoAtualizacaoRemota;
  final Future<Loja> Function(Loja) sincronizarImagensRemotas;
  final Future<void> Function(Loja) vincularLojaSeNecessario;
  final Future<void> Function(Loja) enviarLojaCuradaParaServidor;
  final void Function(List<String>) curarFotosUsuariosAusentesNoServidor;
  final Future<void> Function() sincronizarPerfisLojasComServidor;
  final void Function(Map<String, dynamic>) processarSinalChamada;
  final Future<String> Function(String) baixarImagemRemota;
  final Future<List<PedidoLoja>> Function(
    String lojaId,
    List<String> ids, {
    List<PedidoLoja> pedidos,
  }) reconciliarPedidosNoServidor;

  const ClienteWsContext({
    required this.pdvProvider,
    required this.authProvider,
    required this.presencasAtivas,
    required this.obterLojaSincronizada,
    required this.definirLojaSincronizada,
    required this.definirAplicandoAtualizacaoRemota,
    required this.sincronizarImagensRemotas,
    required this.vincularLojaSeNecessario,
    required this.enviarLojaCuradaParaServidor,
    required this.curarFotosUsuariosAusentesNoServidor,
    required this.sincronizarPerfisLojasComServidor,
    required this.processarSinalChamada,
    required this.baixarImagemRemota,
    required this.reconciliarPedidosNoServidor,
  });
}

/// Manipulador desacoplado de eventos e mensagens WebSocket recebidas pelo servidor balcão.
class ClienteWsMessageHandler {
  static Future<void> processarMensagem(dynamic msg, ClienteWsContext ctx) async {
    try {
      final dados = await decodificarJsonMapaSeguro(msg as String);
      final tipo = dados['tipo'] as String?;

      if (tipo == 'pong') {
        return;
      }

      if (tipo == 'solicitar_upload_anexo') {
        final caminho = (dados['caminho'] as String? ?? '').trim();
        final nomeArquivo = (dados['nomeArquivo'] as String? ?? '').trim();
        final subpasta = (dados['subpasta'] as String? ?? 'bibliografia').trim();
        final resolvido = (caminho.isNotEmpty
                ? ImagemService.resolverCaminhoExistente(caminho)
                : null) ??
            (nomeArquivo.isNotEmpty
                ? ImagemService.resolverCaminhoExistente(nomeArquivo)
                : null);
        if (resolvido != null && resolvido.isNotEmpty) {
          unawaited(
            ClienteRedeLocal().enviarAnexoRemoto(
              resolvido,
              subpasta: subpasta.isNotEmpty ? subpasta : 'bibliografia',
            ),
          );
        }
        return;
      }

      if (tipo == 'bg_token') {
        final token = dados['token']?.toString().trim() ?? '';
        if (token.isNotEmpty) {
          unawaited(ConexaoSegundoPlanoAndroidService.atualizarTokenBg(token));
        }
        return;
      }

      if (tipo == 'mapa_navegacao_sync' || tipo == 'mapa_posicao_gps') {
        MapaEspelhamentoService.instancia.receberEventoRede(
          dados,
          ctx.authProvider?.cpf,
        );
        return;
      }

      if (tipo == 'usuario_localizacao_ao_vivo') {
        final locMap = dados['dados'];
        if (locMap is Map<String, dynamic>) {
          MapaPresencaAoVivoService.instancia.receberEventoRede(locMap);
        }
        return;
      }

      if (tipo == 'motorista_gps_ao_vivo') {
        final gpsMap = dados['dados'];
        if (gpsMap is Map<String, dynamic>) {
          DeliveryService.receberPosicaoMotoristaRede(gpsMap);
        }
        return;
      }

      if (tipo == 'corrida_frete_atualizada') {
        final corridaMap = dados['dados'];
        if (corridaMap is Map<String, dynamic>) {
          await DeliveryService.processarRecepcaoRede(corridaMap);
        }
        return;
      }

      if (tipo == 'avaliacao_produto_salva') {
        final avalMap = dados['avaliacao'];
        if (avalMap is Map<String, dynamic>) {
          await AvaliacoesProdutoService.salvarAvaliacaoRemota(
            AvaliacaoProduto.fromJson(avalMap),
          );
        }
        return;
      }

      if (tipo == 'avaliacao_produto_reacao') {
        final avaliacaoId = dados['avaliacaoId'] as String? ?? '';
        final curtir = dados['curtir'] == true;
        final cpf = dados['cpf'] as String? ?? '';
        if (avaliacaoId.isNotEmpty) {
          await AvaliacoesProdutoService.aplicarReacaoRemota(
            avaliacaoId: avaliacaoId,
            curtir: curtir,
            cpf: cpf,
          );
        }
        return;
      }

      if (tipo == 'avaliacoes_sync_lote') {
        final listaRaw = dados['avaliacoes'] as List<dynamic>? ?? const [];
        final lista = listaRaw
            .whereType<Map>()
            .map((e) => AvaliacaoProduto.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        await AvaliacoesProdutoService.mesclarAvaliacoesRemotas(lista);
        return;
      }

      if (tipo == 'projeto_comunitario_salvo') {
        final projMap = dados['projeto'];
        if (projMap is Map<String, dynamic>) {
          await ProjetosComunitariosService.mesclarRemotos([
            ProjetoComunitario.fromJson(projMap),
          ]);
        }
        return;
      }

      if (tipo == 'projetos_sync_lote') {
        final listaRaw = dados['projetos'] as List<dynamic>? ?? const [];
        final lista = listaRaw
            .whereType<Map>()
            .map((e) => ProjetoComunitario.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        await ProjetosComunitariosService.mesclarRemotos(lista);
        return;
      }

      if (tipo == 'pasta_social_salva') {
        final pastaMap = dados['pasta'];
        if (pastaMap is Map<String, dynamic>) {
          await PastasSociaisService.mesclarRemotas([
            PastaSocial.fromJson(pastaMap),
          ]);
        }
        return;
      }

      if (tipo == 'pastas_sync_lote') {
        final listaRaw = dados['pastas'] as List<dynamic>? ?? const [];
        final lista = listaRaw
            .whereType<Map>()
            .map((e) => PastaSocial.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        await PastasSociaisService.mesclarRemotas(lista);
        return;
      }

      if (tipo != null &&
          await ClienteWsAutogestaoServicosHelper.tentarProcessar(
            tipo,
            dados,
          )) {
        return;
      }

      if (tipo == 'presencas_atualizadas') {
        final lista = dados['presencas'] as List<dynamic>? ?? [];
        ctx.presencasAtivas.value = lista
            .map((e) => TerminalConectadoInfo.fromJson(e as Map<String, dynamic>))
            .toList();
        return;
      }

      if (tipo == 'loja_excluida') {
        final lojaId = (dados['lojaId'] as String? ?? '').trim();
        if (lojaId.isNotEmpty) {
          if (ctx.pdvProvider != null) {
            await ctx.pdvProvider!.excluirLoja(lojaId, originadaDaRede: true);
          } else {
            await PdvLojasCofreHelper.excluirLoja(
              loja: null,
              id: lojaId,
              cpfAtual: null,
              originadaDaRede: true,
              cpfDonoFallback: dados['cpfDono']?.toString(),
              nomeFallback: dados['nome']?.toString(),
            );
          }
        }
        return;
      }

      if (await ClienteWsLojaSyncHelper.tentarProcessar(tipo, dados, ctx)) {
        return;
      }

      if (await ClienteWsUsuariosConvitesHelper.tentarProcessar(tipo, dados, ctx)) {
        return;
      }

      if (await ClienteWsChatSocialHelper.tentarProcessar(tipo, dados, ctx)) {
        return;
      }

      if (tipo != null && tipo.startsWith('chamada_')) {
        ctx.processarSinalChamada(dados);
        return;
      }
    } catch (e) {
      debugPrint('[ClienteRedeLocal] Erro ao processar mensagem WebSocket: $e');
    }
  }

  /// Processa e roteia pacotes WebRTC de áudio e vídeo recebidos via WebSocket
  static void processarSinalChamada({
    required Map<String, dynamic> dados,
    required String meuCpf,
    required List<Loja>? lojasLocal,
  }) {
    ClienteWsChamadaWebRtcHelper.processarSinalChamada(
      dados: dados,
      meuCpf: meuCpf,
      lojasLocal: lojasLocal,
    );
  }
}
