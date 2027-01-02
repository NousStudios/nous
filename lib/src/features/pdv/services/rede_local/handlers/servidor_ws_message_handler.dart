import 'dart:convert';
import 'dart:io';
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
import 'package:nous/src/features/delivery/services/corridas_repositorio.dart';
import 'package:nous/src/features/delivery/services/delivery_service.dart';
import 'package:nous/src/features/busca/services/projetos_comunitarios_service.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/terminal_conectado_info.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/services/rede_local/handlers/helpers/servidor_ws_chat_social_helper.dart';
import 'package:nous/src/features/autogestao/educacao/models/curso_autogerido.dart';
import 'package:nous/src/features/autogestao/saude/models/consulta_saude.dart';
import 'package:nous/src/features/pdv/services/rede_local/handlers/helpers/servidor_ws_autogestao_servicos_helper.dart';
import 'package:nous/src/features/pdv/services/rede_local/handlers/helpers/servidor_ws_identificacao_usuarios_helper.dart';
import 'package:nous/src/features/pdv/services/rede_local/handlers/helpers/servidor_ws_pdv_convites_helper.dart';

/// Contexto de execução para processamento de mensagens WebSocket no Servidor de Rede Local.
class ServidorWsContext {
  final Map<WebSocket, TerminalConectadoInfo> terminaisWs;
  final List<WebSocket> clientesWs;
  final PdvProvider? pdvProvider;
  final AuthProvider? authProvider;
  final Loja? Function() obterLojaAtiva;
  final VoidCallback atualizarListasTerminais;
  final VoidCallback notificarPresencas;
  final void Function(TerminalConectadoInfo) consolidarContaTerminal;
  final void Function(Map<String, dynamic>) processarSinalChamadaLocal;

  const ServidorWsContext({
    required this.terminaisWs,
    required this.clientesWs,
    required this.pdvProvider,
    required this.authProvider,
    required this.obterLojaAtiva,
    required this.atualizarListasTerminais,
    required this.notificarPresencas,
    required this.consolidarContaTerminal,
    required this.processarSinalChamadaLocal,
  });

  /// Envia payload serializado para todos os clientes conectados, exceto o emissor original se fornecido.
  /// Aplica filtragem de privacidade soberana: clientes externos recebem apenas eventos pertinentes
  /// a eles e visões públicas/cardápios, bloqueando o vazamento de dados internos de gestão.
  void retransmitirParaOutros(String payload, {WebSocket? exceto}) {
    Map<String, dynamic>? dados;
    try {
      final dec = jsonDecode(payload);
      if (dec is Map<String, dynamic>) {
        dados = dec;
      }
    } catch (_) {}

    final tipo = dados?['tipo'] as String?;

    for (final cliente in List<WebSocket>.from(clientesWs)) {
      if (cliente == exceto) continue;

      final terminal = terminaisWs[cliente];

      if (tipo == 'preferencias_cpf_sync' && dados != null) {
        final cpfPacote =
            (dados['cpf']?.toString() ?? '').replaceAll(RegExp(r'\D'), '');
        final cpfTerminal = (terminal?.cpf ?? '').replaceAll(RegExp(r'\D'), '');
        if (terminal == null ||
            cpfPacote.isEmpty ||
            cpfTerminal != cpfPacote ||
            terminal.tipoConexao == 'desconhecido') {
          continue;
        }
      }

      if (tipo != null && tipo.startsWith('timeline_')) {
        // Não envia eventos sociais para sockets não autenticados/desconhecidos
        final cpfTerminal = (terminal?.cpf ?? '').replaceAll(RegExp(r'\D'), '');
        if (terminal == null ||
            cpfTerminal.isEmpty ||
            terminal.tipoConexao == 'desconhecido') {
          continue;
        }
        String normCpf(dynamic v) =>
            (v?.toString() ?? '').replaceAll(RegExp(r'\D'), '');
        if (dados != null) {
          if (tipo == 'timeline_notificacao') {
            final notif = dados['notificacao'] as Map?;
            if (normCpf(notif?['destinatarioCpf']) != cpfTerminal) continue;
          } else if (tipo == 'timeline_config' ||
              tipo == 'timeline_descoberta_tags') {
            if (normCpf(dados['cpf']) != cpfTerminal) continue;
          } else if (tipo == 'timeline_feed_personalizado') {
            final feed = dados['feed'] as Map?;
            if (normCpf(feed?['donoCpf']) != cpfTerminal) continue;
          } else if (tipo == 'timeline_denuncia') {
            final den = dados['denuncia'] as Map?;
            if (cpfTerminal != normCpf(den?['denuncianteCpf']) &&
                cpfTerminal != normCpf(den?['alvoCpf'])) {
              continue;
            }
          } else if (tipo == 'timeline_lista_salvos') {
            final lista = dados['lista'] as Map?;
            final vis = lista?['visibilidade']?.toString() ?? '';
            final ehDono = normCpf(lista?['donoCpf']) == cpfTerminal;
            final ehColab = (lista?['colaboradoresCpfs'] as List? ?? const [])
                .any((c) => normCpf(c) == cpfTerminal);
            final podeVer = vis == 'publicaFeed' ||
                ehDono ||
                (vis == 'colaboradores' && ehColab);
            if (!podeVer) continue;
          } else if (tipo == 'timeline_item_salvo') {
            final item = dados['item'] as Map?;
            if (normCpf(item?['usuarioCpf']) != cpfTerminal) continue;
          } else if (tipo == 'timeline_publicacao') {
            final pub = dados['publicacao'] as Map?;
            final vis = (pub?['visibilidade'] ?? '').toString();
            final autorNorm = normCpf(pub?['autorCpf']);
            final ehAutor = autorNorm.isNotEmpty && autorNorm == cpfTerminal;
            if (vis == 'privada') {
              if (!ehAutor) continue;
            } else if (vis == 'somenteSeguidores' ||
                pub?['somenteSeguidores'] == true) {
              final ehCoautor = (pub?['coautoresCpfs'] as List? ?? const [])
                  .any((c) => normCpf(c) == cpfTerminal);
              final contaDest = authProvider?.buscarContaPorCpf(cpfTerminal);
              final segueAutor = contaDest?.seguindo
                      .any((c) => normCpf(c) == autorNorm) ??
                  false;
              if (!ehAutor && !ehCoautor && !segueAutor) continue;
            }
          } else if (tipo == 'timeline_story') {
            final story = dados['story'] as Map?;
            final vis = (story?['visibilidade'] ?? '').toString();
            final autorNorm = normCpf(story?['autorCpf']);
            final ehAutor = autorNorm.isNotEmpty && autorNorm == cpfTerminal;
            if (vis == 'privada') {
              if (!ehAutor) continue;
            } else if (vis == 'somenteSeguidores') {
              final contaDest = authProvider?.buscarContaPorCpf(cpfTerminal);
              final segueAutor = contaDest?.seguindo
                      .any((c) => normCpf(c) == autorNorm) ??
                  false;
              if (!ehAutor && !segueAutor) continue;
            }
          }
        }
      }

      // Proteção permanente de sigilo clínico e notas individuais por CPF (fail-closed)
      if (dados != null && tipo == 'consulta_saude_salva') {
        try {
          final raw = dados['consulta'] as Map<String, dynamic>?;
          if (raw != null) {
            final sanitizada = ConsultaSaude.fromJson(raw)
                .sanitizarParaVisualizador(terminal?.cpf);
            cliente.add(jsonEncode({
              ...dados,
              'consulta': sanitizada.toJson(),
            }));
          }
        } catch (_) {}
        continue;
      }

      if (dados != null && tipo == 'curso_autogerido_salvo') {
        try {
          final raw = dados['curso'] as Map<String, dynamic>?;
          if (raw != null) {
            final sanitizado = CursoAutogerido.fromJson(raw)
                .sanitizarParaVisualizador(terminal?.cpf);
            cliente.add(jsonEncode({
              ...dados,
              'curso': sanitizado.toJson(),
            }));
          }
        } catch (_) {}
        continue;
      }

      final naoEhMembro = terminal == null || terminal.tipoConexao != 'membro';

      if (naoEhMembro && dados != null) {
        // Clientes externos e terminais não autenticados não recebem dados internos de loja
        if (tipo == 'cliente_atualizado' ||
            tipo == 'movimento_estoque' ||
            tipo == 'estoque_atualizado' ||
            tipo == 'mesa_atualizada' ||
            tipo == 'caixa_atualizado') {
          continue;
        }

        if (tipo == 'novo_convite_loja') {
          final convMap = dados['convite'] as Map<String, dynamic>?;
          final cpfConv =
              convMap?['cpfConvidado']?.toString().replaceAll(RegExp(r'\D'), '') ?? '';
          final cpfTerm =
              terminal?.cpf?.replaceAll(RegExp(r'\D'), '') ?? '';
          if (cpfTerm.isEmpty || cpfTerm != cpfConv) {
            continue;
          }
        }

        // Em atualização de loja, não-membro recebe apenas visão pública (fail-closed)
        if (tipo == 'loja_atualizada') {
          try {
            final lojaMap = dados['loja'] as Map<String, dynamic>?;
            if (lojaMap != null) {
              final lojaObj = Loja.fromJson(lojaMap);
              final payloadSanitizado = jsonEncode({
                ...dados,
                'loja': lojaObj.toVisaoPublica().toJson(),
              });
              cliente.add(payloadSanitizado);
            }
          } catch (_) {}
          continue;
        }

        // Em pedido adicionado/atualizado, só recebe se pertencer a ele (fail-closed)
        if (tipo == 'pedido_atualizado' || tipo == 'pedido_adicionado') {
          try {
            final pedMap = dados['pedido'] as Map<String, dynamic>?;
            if (pedMap != null) {
              final pedCpf =
                  pedMap['cpfCliente']?.toString().replaceAll(RegExp(r'\D'), '');
              final pedClienteId = pedMap['clienteId']?.toString();
              final termCpf = terminal?.cpf?.replaceAll(RegExp(r'\D'), '');
              final termId = terminal?.id;

              final ehMeuPedido =
                  (termCpf != null && termCpf.isNotEmpty && termCpf == pedCpf) ||
                      (termId != null &&
                          termId.isNotEmpty &&
                          termId == pedClienteId);

              if (ehMeuPedido) {
                cliente.add(payload);
              }
            }
          } catch (_) {}
          continue;
        }
      }

      // Isolamento multi-loja: membro da Loja A não recebe eventos internos da Loja B
      if (!naoEhMembro &&
          dados != null &&
          (tipo == 'loja_atualizada' ||
              tipo == 'pedido_atualizado' ||
              tipo == 'pedido_adicionado' ||
              tipo == 'cliente_atualizado' ||
              tipo == 'movimento_estoque' ||
              tipo == 'estoque_atualizado' ||
              tipo == 'mesa_atualizada' ||
              tipo == 'caixa_atualizado')) {
        final lojaIdEvento = (dados['lojaId'] as String?)?.trim() ??
            (dados['loja'] is Map ? (dados['loja']['id']?.toString().trim() ?? '') : '');
        final cpfTerm = (terminal.cpf ?? '').replaceAll(RegExp(r'\D'), '');
        if (lojaIdEvento.isNotEmpty && cpfTerm.isNotEmpty && pdvProvider != null) {
          final lojaObj = pdvProvider!.buscarPorId(lojaIdEvento);
          if (lojaObj != null) {
            final ehDono =
                lojaObj.cpfDonoOriginal.replaceAll(RegExp(r'\D'), '') == cpfTerm;
            final ehMembroDaLoja = lojaObj.membros.any(
              (m) => m.cpf.replaceAll(RegExp(r'\D'), '') == cpfTerm,
            );
            if (!ehDono && !ehMembroDaLoja) {
              continue;
            }
          }
        }
      }

      // Roteamento direcionado para mensagens privadas P2P (user_A_user_B)
      if (dados != null && tipo == 'mensagem_chat') {
        final msgMap = dados['mensagem'] as Map<String, dynamic>?;
        final convId = msgMap?['conversaId']?.toString() ??
            msgMap?['identificador']?.toString() ??
            '';
        if (convId.startsWith('user_') && convId.contains('_user_')) {
          final cpfsParticipantes = RegExp(r'user_(\d{11})')
              .allMatches(convId)
              .map((m) => m.group(1)!)
              .toSet();
          final cpfTerm = (terminal?.cpf ?? '').replaceAll(RegExp(r'\D'), '');
          if (cpfsParticipantes.isNotEmpty &&
              (cpfTerm.isEmpty || !cpfsParticipantes.contains(cpfTerm))) {
            continue;
          }
        }
      }

      try {
        cliente.add(payload);
      } catch (_) {}
    }
  }
}

/// Manipulador desacoplado de eventos e mensagens WebSocket recebidas pelos clientes conectados.
class ServidorWsMessageHandler {
  static Future<void> processarMensagem(
    WebSocket ws,
    dynamic msg,
    ServidorWsContext ctx,
  ) async {
    try {
      final dados = await decodificarJsonMapaSeguro(msg as String);
      final tipo = dados['tipo'] as String?;

      if (tipo == 'ping') {
        ws.add(jsonEncode({
          'tipo': 'pong',
          'timestamp': DateTime.now().millisecondsSinceEpoch,
        }));
        return;
      }

      // Identificação, desidentificação e restauração BG sempre passam antes da trava fail-closed.
      if (tipo == 'identificacao' ||
          tipo == 'identificacao_bg' ||
          tipo == 'logout' ||
          tipo == 'desidentificacao') {
        await ServidorWsIdentificacaoUsuariosHelper.tentarProcessar(
          tipo,
          ws,
          dados,
          ctx,
        );
        return;
      }

      final terminalAtual = ctx.terminaisWs[ws];
      if (terminalAtual == null || terminalAtual.tipoConexao == 'desconhecido') {
        return;
      }

      if (tipo == 'mapa_navegacao_sync' || tipo == 'mapa_posicao_gps') {
        MapaEspelhamentoService.instancia.receberEventoRede(
          dados,
          ctx.authProvider?.cpf,
        );
        ctx.retransmitirParaOutros(msg, exceto: ws);
        return;
      }

      if (tipo == 'usuario_localizacao_ao_vivo') {
        final locMap = dados['dados'];
        if (locMap is Map<String, dynamic>) {
          MapaPresencaAoVivoService.instancia.receberEventoRede(locMap);
          ctx.retransmitirParaOutros(msg, exceto: ws);
        }
        return;
      }

      if (tipo == 'solicitar_corridas_abertas') {
        final abertas = await CorridasRepositorio.listarAbertas(limit: 30);
        for (final c in abertas) {
          ws.add(jsonEncode({
            'tipo': 'corrida_frete_atualizada',
            'dados': c.toJson(),
          }));
        }
        for (final loc in MapaPresencaAoVivoService.instancia
            .exportarSnapshotParaRede()) {
          ws.add(jsonEncode({
            'tipo': 'usuario_localizacao_ao_vivo',
            'dados': loc,
          }));
        }
        for (final entry in DeliveryService.motoristasOnlineGpsNotifier.value.entries) {
          final m = entry.value;
          ws.add(jsonEncode({
            'tipo': 'motorista_gps_ao_vivo',
            'dados': {
              'cpf': entry.key,
              'nome': m.nome,
              'lojaId': m.lojaId,
              'tipoVeiculo': m.tipoVeiculo.name,
              'veiculoResumo': m.veiculoResumo,
              'valorPorKm': m.valorPorKm,
              'valorMinimoCorrida': m.valorMinimoCorrida,
              'temBag': m.temBag,
              'temCapaceteExtra': m.temCapaceteExtra,
              'online': m.online,
              if (m.coord != null) 'latitude': m.coord!.latitude,
              if (m.coord != null) 'longitude': m.coord!.longitude,
            },
          }));
        }
        return;
      }

      if (tipo == 'motorista_gps_ao_vivo') {
        final gpsMap = dados['dados'];
        if (gpsMap is Map<String, dynamic>) {
          DeliveryService.receberPosicaoMotoristaRede(gpsMap);
          ctx.retransmitirParaOutros(msg, exceto: ws);
        }
        return;
      }

      if (tipo == 'corrida_frete_atualizada') {
        final corridaMap = dados['dados'];
        if (corridaMap is Map<String, dynamic>) {
          await DeliveryService.processarRecepcaoRede(corridaMap);
          ctx.retransmitirParaOutros(msg, exceto: ws);
        }
        return;
      }

      if (tipo == 'avaliacao_produto_salva') {
        final avalMap = dados['avaliacao'];
        if (avalMap is Map<String, dynamic>) {
          await AvaliacoesProdutoService.salvarAvaliacaoRemota(
            AvaliacaoProduto.fromJson(avalMap),
          );
          ctx.retransmitirParaOutros(msg, exceto: ws);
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
          ctx.retransmitirParaOutros(msg, exceto: ws);
        }
        return;
      }

      if (tipo == 'solicitar_avaliacoes_sync') {
        final lista = await AvaliacoesProdutoService.exportarTodasParaSync();
        ws.add(jsonEncode({
          'tipo': 'avaliacoes_sync_lote',
          'avaliacoes': lista.map((e) => e.toJson()).toList(),
        }));
        return;
      }

      if (tipo == 'avaliacoes_sync_enviar') {
        final listaRaw = dados['avaliacoes'] as List<dynamic>? ?? const [];
        final lista = listaRaw
            .whereType<Map>()
            .map((e) => AvaliacaoProduto.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        if (lista.isNotEmpty) {
          await AvaliacoesProdutoService.mesclarAvaliacoesRemotas(lista);
          ctx.retransmitirParaOutros(
            jsonEncode({'tipo': 'avaliacoes_sync_lote', 'avaliacoes': listaRaw}),
            exceto: ws,
          );
        }
        return;
      }

      if (tipo == 'projeto_comunitario_salvo') {
        final projMap = dados['projeto'];
        if (projMap is Map<String, dynamic>) {
          await ProjetosComunitariosService.mesclarRemotos([
            ProjetoComunitario.fromJson(projMap),
          ]);
          ctx.retransmitirParaOutros(msg, exceto: ws);
        }
        return;
      }

      if (tipo == 'solicitar_projetos_sync') {
        final lista = await ProjetosComunitariosService.listarTodos(
          incluirExcluidos: true,
        );
        ws.add(jsonEncode({
          'tipo': 'projetos_sync_lote',
          'projetos': lista.map((e) => e.toJson()).toList(),
        }));
        return;
      }

      if (tipo == 'projetos_sync_enviar') {
        final listaRaw = dados['projetos'] as List<dynamic>? ?? const [];
        final lista = listaRaw
            .whereType<Map>()
            .map((e) => ProjetoComunitario.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        if (lista.isNotEmpty) {
          await ProjetosComunitariosService.mesclarRemotos(lista);
          ctx.retransmitirParaOutros(
            jsonEncode({'tipo': 'projetos_sync_lote', 'projetos': listaRaw}),
            exceto: ws,
          );
        }
        return;
      }

      if (tipo == 'pasta_social_salva') {
        final pastaMap = dados['pasta'];
        if (pastaMap is Map<String, dynamic>) {
          await PastasSociaisService.mesclarRemotas([
            PastaSocial.fromJson(pastaMap),
          ]);
          ctx.retransmitirParaOutros(msg, exceto: ws);
        }
        return;
      }

      if (tipo == 'solicitar_pastas_sync') {
        final lista = await PastasSociaisService.listarTodas();
        ws.add(jsonEncode({
          'tipo': 'pastas_sync_lote',
          'pastas': lista.map((e) => e.toJson()).toList(),
        }));
        return;
      }

      if (tipo == 'pastas_sync_enviar') {
        final listaRaw = dados['pastas'] as List<dynamic>? ?? const [];
        final lista = listaRaw
            .whereType<Map>()
            .map((e) => PastaSocial.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        if (lista.isNotEmpty) {
          await PastasSociaisService.mesclarRemotas(lista);
          ctx.retransmitirParaOutros(
            jsonEncode({'tipo': 'pastas_sync_lote', 'pastas': listaRaw}),
            exceto: ws,
          );
        }
        return;
      }

      if (tipo != null &&
          await ServidorWsAutogestaoServicosHelper.tentarProcessar(
            tipo,
            ws,
            dados,
            msg,
            ctx,
          )) {
        return;
      }

      if (await ServidorWsIdentificacaoUsuariosHelper.tentarProcessar(
        tipo,
        ws,
        dados,
        ctx,
      )) {
        return;
      }

      if (await ServidorWsChatSocialHelper.tentarProcessar(
        tipo,
        ws,
        dados,
        ctx,
      )) {
        return;
      }

      await ServidorWsPdvConvitesHelper.tentarProcessar(
        tipo,
        ws,
        dados,
        ctx,
      );
    } catch (_) {}
  }
}
