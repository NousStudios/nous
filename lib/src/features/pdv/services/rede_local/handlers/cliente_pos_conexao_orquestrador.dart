import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:nous/src/core/services/preferencias_soberanas_service.dart';
import 'package:nous/src/core/services/relogio_rede_service.dart';
import 'package:nous/src/features/autogestao/educacao/services/educacao_service.dart';
import 'package:nous/src/features/autogestao/saude/services/saude_service.dart';
import 'package:nous/src/features/autogestao/services/atuacao_cargos_service.dart';
import 'package:nous/src/features/autogestao/services/pastas_sociais_service.dart';
import 'package:nous/src/features/autogestao/services/servicos_publicos_service.dart';
import 'package:nous/src/features/busca/services/avaliacoes_produto_service.dart';
import 'package:nous/src/features/busca/services/mapa_espelhamento_service.dart';
import 'package:nous/src/features/delivery/services/delivery_service.dart';
import 'package:nous/src/features/busca/services/projetos_comunitarios_service.dart';
import 'package:nous/src/features/notificacoes/providers/notificacoes_provider.dart';
import 'package:nous/src/features/notificacoes/services/convites_service.dart';
import 'package:nous/src/features/chat/services/chat_service.dart';
import 'package:nous/src/features/chat/services/helpers/chat_identidade_helper.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/referencia_loja.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/services/lojas_service.dart';
import 'package:nous/src/features/pdv/services/outbox_pdv_service.dart';
import 'package:nous/src/features/pdv/services/rede_local/cliente_rede_local.dart';
import 'package:nous/src/features/pdv/services/rede_local/despachante_cliente_rede.dart';
import 'package:nous/src/features/timeline/services/timeline_service.dart';

/// Orquestrador de tarefas assíncronas executadas logo após a conexão do cliente ao balcão.
class ClientePosConexaoOrquestrador {
  /// Vincula a loja sincronizada aos perfis locais do usuário se ele for membro ou dono
  static Future<void> vincularLojaSeNecessario({
    required Loja loja,
    required String? cpfLogado,
    required PdvProvider? pdvProvider,
  }) async {
    if (LojasService.ehLojaHostFalsa(loja.id, loja.tags, loja.nome)) return;
    if (cpfLogado != null && cpfLogado.isNotEmpty && pdvProvider != null) {
      final cpfLimpo = cpfLogado.replaceAll(RegExp(r'\D'), '');
      final ehDono =
          loja.cpfDonoOriginal.replaceAll(RegExp(r'\D'), '') == cpfLimpo;
      final ehMembro = loja.membros.any(
        (m) => m.cpf.replaceAll(RegExp(r'\D'), '') == cpfLimpo,
      );

      if (ehDono) {
        await LojasService.removerReferencia(cpfLogado, loja.id);
        return;
      }

      if (!ehMembro) {
        final refs = await LojasService.carregarReferencias(cpfLogado);
        if (refs.any((r) => r.lojaId == loja.id)) {
          await LojasService.removerReferencia(cpfLogado, loja.id);
          await pdvProvider.entrarComCpf(cpfLogado);
          debugPrint(
            '[ClientePosConexaoOrquestrador] Usuário $cpfLimpo não é mais membro da loja "${loja.nome}". Referência removida.',
          );
        }
        return;
      }

      await LojasService.salvarLojaIndividual(loja);

      final refs = await LojasService.carregarReferencias(cpfLogado);
      final jaTem = refs.any((r) => r.lojaId == loja.id);
      if (!jaTem) {
        await LojasService.adicionarReferencia(
          cpfLogado,
          ReferenciaLoja(
            lojaId: loja.id,
            cpfDonoOriginal: loja.cpfDonoOriginal,
          ),
        );
        await pdvProvider.entrarComCpf(cpfLogado);
      }
    }
  }

  /// Executa a rotina resiliente pós-conexão
  static Future<void> executar({
    required String ipServidor,
    required int portaServidor,
    required String cpfLogado,
    required Loja? lojaBrutaParaReconciliar,
    required List<String> imagensAusentesParaReconciliar,
    required List<String> fotosUsuariosAusentesParaReconciliar,
    required PdvProvider? pdvProvider,
    required Future<Loja> Function(Loja, List<String>) reconciliarLojaMutua,
    required void Function(Loja) onLojaSincronizada,
    required void Function(List<String>) curarFotosUsuariosAusentesNoServidor,
    required Future<void> Function() verificarAtualizacaoLocal,
    required Future<void> Function() sincronizarIdentidadeUsuario,
    required Future<void> Function() reconciliarContasComServidor,
    required Future<void> Function() sincronizarPerfisLojasComServidor,
    required String? idLojaSincronizada,
  }) async {
    try {
      unawaited(verificarAtualizacaoLocal());

      // Executa sincronizações independentes em paralelo com timeout global
      // para evitar que uma requisição presa trave a drenagem de Outbox/Chat.
      await Future.wait([
        RelogioRedeService.instancia
            .sincronizarComServidor(
              ip: ipServidor,
              porta: portaServidor,
            )
            .catchError((_) => false),
        if (lojaBrutaParaReconciliar != null)
          () async {
            try {
              final lojaReconciliada = await reconciliarLojaMutua(
                lojaBrutaParaReconciliar,
                imagensAusentesParaReconciliar,
              );
              onLojaSincronizada(lojaReconciliada);
              await ClienteRedeLocal().executarComAtualizacaoRemota(
                () => pdvProvider?.adicionarOuAtualizarLoja(lojaReconciliada) ??
                    Future<void>.value(),
              );
              if (fotosUsuariosAusentesParaReconciliar.isNotEmpty) {
                curarFotosUsuariosAusentesNoServidor(
                  fotosUsuariosAusentesParaReconciliar,
                );
              }
            } catch (e) {
              debugPrint('[ClientePosConexaoOrquestrador] Reconciliação mútua assíncrona de mídia: $e');
            }
          }(),
        () async {
          await sincronizarIdentidadeUsuario();
          await reconciliarContasComServidor();
          // Garante que as chaves públicas (chaveTrocaPublica) dos contatos já foram
          // sincronizadas antes de baixar e decifrar mensagens E2EE do balcão.
          await ChatService.sincronizarMensagensComBalcao(
            ipServidor: ipServidor,
            portaServidor: portaServidor,
            cpfUsuario: cpfLogado,
            lojaId: idLojaSincronizada,
          );
          if (idLojaSincronizada != PdvProvider.idLojaColetivaNous) {
            await ChatService.sincronizarMensagensComBalcao(
              ipServidor: ipServidor,
              portaServidor: portaServidor,
              lojaId: PdvProvider.idLojaColetivaNous,
            );
          }
        }()
            .catchError((_) {}),
        ClienteRedeLocal()
            .executarComAtualizacaoRemota(sincronizarPerfisLojasComServidor)
            .catchError((_) {}),
        TimelineService.sincronizarComServidorHttp(
          ip: ipServidor,
          porta: portaServidor,
          cpfLogado: cpfLogado,
        ).catchError((_) => false),
      ]).timeout(
        const Duration(seconds: 25),
        onTimeout: () {
          debugPrint('[ClientePosConexaoOrquestrador] Timeout no sync paralelo; seguindo drenagem offline.');
          return const [];
        },
      );
      String cpfAtivoPosSync() => ChatIdentidadeHelper.obterCpfLogadoLocalSync()
          .replaceAll(RegExp(r'\D'), '');
      bool sessaoContinuaValida() =>
          cpfLogado.isEmpty || cpfAtivoPosSync() == cpfLogado;

      if (!sessaoContinuaValida()) return;
      await ChatService.drenarFilaDeSaida(
        cpfLogado: cpfLogado,
        sessaoAindaValida: sessaoContinuaValida,
      );
      if (!sessaoContinuaValida()) return;
      await ConvitesService.drenarPendenciasOffline(cpfLogado: cpfLogado);
      await NotificacoesProvider.instanciaAtiva?.drenarDispensasOffline();
      await OutboxPdvService.reativarEsgotados();
      unawaited(
        OutboxPdvService.drenarPendentes(
          cpfOrigem: cpfLogado,
          sessaoAindaValida: sessaoContinuaValida,
          despachante: (evento) => DespachanteClienteRede.despacharEventoOutbox(
            ipServidor: ipServidor,
            portaServidor: portaServidor,
            evento: evento,
            cpfRemetente: cpfLogado,
          ),
        ),
      );
      ClienteRedeLocal().enviarEventoWs({'tipo': 'solicitar_avaliacoes_sync'});
      final avalLocais = await AvaliacoesProdutoService.exportarTodasParaSync();
      if (avalLocais.isNotEmpty) {
        ClienteRedeLocal().enviarEventoWs({
          'tipo': 'avaliacoes_sync_enviar',
          'avaliacoes': avalLocais.map((e) => e.toJson()).toList(),
        });
      }
      ClienteRedeLocal().enviarEventoWs({'tipo': 'solicitar_projetos_sync'});
      final projLocais = await ProjetosComunitariosService.listarTodos(
        incluirExcluidos: true,
      );
      if (projLocais.isNotEmpty) {
        ClienteRedeLocal().enviarEventoWs({
          'tipo': 'projetos_sync_enviar',
          'projetos': projLocais.map((e) => e.toJson()).toList(),
        });
      }
      ClienteRedeLocal().enviarEventoWs({'tipo': 'solicitar_pastas_sync'});
      final pastasLocais = await PastasSociaisService.listarTodas();
      if (pastasLocais.isNotEmpty) {
        ClienteRedeLocal().enviarEventoWs({
          'tipo': 'pastas_sync_enviar',
          'pastas': pastasLocais.map((e) => e.toJson()).toList(),
        });
      }
      ClienteRedeLocal().enviarEventoWs({'tipo': 'solicitar_atuacoes_cargo_sync'});
      final atuacoesLocais = await AtuacaoCargosService.listarTodas();
      if (atuacoesLocais.isNotEmpty) {
        ClienteRedeLocal().enviarEventoWs({
          'tipo': 'atuacoes_cargo_sync_enviar',
          'atuacoes': atuacoesLocais.map((e) => e.toJson()).toList(),
        });
      }
      ClienteRedeLocal().enviarEventoWs({
        'tipo': 'solicitar_servicos_publicos_sync',
      });
      final prestLocais = await ServicosPublicosService.listarPrestadores();
      final probsLocais = await ServicosPublicosService.listarProblemas();
      final demsLocais = await ServicosPublicosService.listarDemandas();
      if (prestLocais.isNotEmpty ||
          probsLocais.isNotEmpty ||
          demsLocais.isNotEmpty) {
        ClienteRedeLocal().enviarEventoWs({
          'tipo': 'servicos_publicos_sync_enviar',
          'prestadores': prestLocais.map((e) => e.toJson()).toList(),
          'problemas': probsLocais.map((e) => e.toJson()).toList(),
          'demandas': demsLocais.map((e) => e.toJson()).toList(),
        });
      }
      ClienteRedeLocal().enviarEventoWs({'tipo': 'solicitar_cursos_sync'});
      final cursosLocais = await EducacaoService.listarCursos(
        incluirExcluidos: true,
      );
      if (cursosLocais.isNotEmpty) {
        ClienteRedeLocal().enviarEventoWs({
          'tipo': 'cursos_sync_enviar',
          'cursos': cursosLocais
              .map((e) => e.sanitizarParaVisualizador(cpfLogado).toJson())
              .toList(),
        });
      }
      ClienteRedeLocal().enviarEventoWs({'tipo': 'solicitar_saude_sync'});
      final agendasLocais = await SaudeService.listarAgendas();
      // Preserva ciphertext E2EE intacto ao sincronizar (nunca envia prontuário decifrado).
      final consultasLocais = await SaudeService.listarConsultasBrutasDoUsuario(
        cpfLogado,
      );
      if (agendasLocais.isNotEmpty || consultasLocais.isNotEmpty) {
        ClienteRedeLocal().enviarEventoWs({
          'tipo': 'saude_sync_enviar',
          'agendas': agendasLocais.map((e) => e.toJson()).toList(),
          'consultas': consultasLocais.map((e) => e.toJson()).toList(),
        });
      }
      if (cpfLogado.isNotEmpty) {
        final prefsCpf = await PreferenciasSoberanasService.exportarDoCpf(cpfLogado);
        if (prefsCpf.isNotEmpty) {
          ClienteRedeLocal().enviarEventoWs({
            'tipo': 'preferencias_cpf_sync',
            'cpf': cpfLogado,
            'itens': prefsCpf,
          });
        }
      }
      unawaited(MapaEspelhamentoService.instancia.enviarPosicaoAtualSeMobile(cpfLogado));
      unawaited(DeliveryService.sincronizarCorridasViaRest());
      unawaited(
        Future.delayed(
          const Duration(seconds: 3),
          () => verificarAtualizacaoLocal(),
        ),
      );
    } catch (e) {
      debugPrint('[ClientePosConexaoOrquestrador] Erro na sincronização pós-conexão: $e');
    }
  }
}
