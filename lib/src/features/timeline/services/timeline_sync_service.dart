import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:nous/src/core/services/assinatura_http_helper.dart';
import 'package:nous/src/core/services/assinatura_rede_service.dart';
import 'package:nous/src/core/services/preferencias_soberanas_service.dart';
import 'package:nous/src/features/chat/services/helpers/chat_identidade_helper.dart';
import 'package:nous/src/features/pdv/services/imagem_service.dart';
import 'package:nous/src/features/pdv/services/rede_local/cliente_rede_local.dart';
import 'package:nous/src/features/pdv/services/rede_local/helpers/resolvedor_url_rede.dart';
import 'package:nous/src/features/pdv/services/rede_local/servidor_rede_local.dart';
import 'package:nous/src/features/pdv/services/rede_local/transferencia_arquivos_rede.dart';
import 'package:nous/src/features/timeline/models/interacao_social.dart';
import 'package:nous/src/features/timeline/models/notificacao_social.dart';
import 'package:nous/src/features/timeline/models/publicacao_social.dart';
import 'package:nous/src/features/timeline/models/salvos_denuncia_social.dart';
import 'package:nous/src/features/timeline/models/story_social.dart';
import 'package:nous/src/features/timeline/services/outbox_midia_service.dart';
import 'package:nous/src/features/timeline/services/timeline_midia_service.dart';
import 'package:nous/src/features/timeline/services/timeline_repositorio_sqlite.dart';
import 'package:nous/src/features/timeline/services/timeline_sync_repositorio.dart';

/// Serviço de sincronização em rede local (WebSocket + Delta Sync HTTP) da Timeline.
class TimelineSyncService {
  TimelineSyncService._();

  static Future<Map<String, dynamic>> exportarSnapshotSocial({
    DateTime? desde,
    int offset = 0,
    String? cpfDestinatario,
    Iterable<String> seguindoCpfs = const [],
    bool filtrarPrivacidadeParaDestinatario = false,
  }) {
    return TimelineSyncRepositorio.exportarSnapshotSocial(
      desde: desde,
      offset: offset,
      cpfDestinatario: cpfDestinatario,
      seguindoCpfs: seguindoCpfs,
      filtrarPrivacidadeParaDestinatario: filtrarPrivacidadeParaDestinatario,
    );
  }

  static Future<void> mesclarSnapshotSocial(
    Map<String, dynamic> snapshot, {
    String? cpfLogado,
    VoidCallback? aoConcluir,
  }) async {
    await TimelineSyncRepositorio.mesclarSnapshotSocial(
      snapshot,
      cpfLogado: cpfLogado,
    );
    aoConcluir?.call();
  }

  /// Sincroniza bidirecionalmente com o servidor usando Delta Sync por timestamp (`desde`),
  /// com reconciliação automática de IDs faltantes para imunidade a desvios de relógio.
  static Future<bool> sincronizarComServidorHttp({
    required String ip,
    required int porta,
    String? cpfLogado,
    VoidCallback? aoConcluir,
  }) async {
    if (ip.trim().isEmpty || porta <= 0) return false;
    final cpfNorm = TimelineRepositorioSqlite.normalizarCpf(
      cpfLogado ?? await ChatIdentidadeHelper.obterCpfLogadoLocal(),
    );
    final chaveUltimaSync = cpfNorm.length == 11
        ? 'timeline_ultima_sync_${ip}_${porta}_$cpfNorm'
        : 'timeline_ultima_sync_${ip}_${porta}_anon';
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 5);
    try {
      DateTime? desde;
      try {
        final rawDesde =
            await PreferenciasSoberanasService.obterTexto(chaveUltimaSync);
        if (rawDesde != null && rawDesde.isNotEmpty) {
          desde = DateTime.tryParse(rawDesde);
        }
      } catch (_) {}

      int offset = 0;
      bool temMais = true;
      final inicioSyncIso = DateTime.now().toIso8601String();
      bool recebeuSnapshotValido = false;
      int paginas = 0;
      bool jaFezFullFallback = false;
      final publicacoesExtrasParaEnviar = <Map<String, dynamic>>[];

      while (temMais && paginas < 25) {
        paginas++;
        if (paginas == 1) {
          await OutboxMidiaService.drenarFila(
            ip: ip,
            porta: porta,
            cpfLogado: cpfNorm,
          );
          await _enviarMidiasLocaisPendentesParaServidor(ip: ip, porta: porta);
        }
        final snapshotLocal = offset == 0
            ? await exportarSnapshotSocial(
                desde: desde,
                offset: 0,
                cpfDestinatario: cpfNorm,
                filtrarPrivacidadeParaDestinatario: cpfNorm.length == 11,
              )
            : <String, dynamic>{};
        if (offset == 0 && publicacoesExtrasParaEnviar.isNotEmpty) {
          final atuais = List<Map<String, dynamic>>.from(
            (snapshotLocal['publicacoes'] as List<dynamic>? ?? const [])
                .whereType<Map>()
                .map((m) => Map<String, dynamic>.from(m)),
          );
          final idsAtuais = atuais.map((p) => p['id']?.toString() ?? '').toSet();
          for (final extra in publicacoesExtrasParaEnviar) {
            final id = extra['id']?.toString() ?? '';
            if (id.isNotEmpty && !idsAtuais.contains(id)) {
              atuais.add(extra);
              idsAtuais.add(id);
            }
          }
          snapshotLocal['publicacoes'] = atuais;
          publicacoesExtrasParaEnviar.clear();
        }
        final payload = <String, dynamic>{
          ...snapshotLocal,
          if (desde != null) 'desde': desde.toIso8601String(),
          'offset': offset,
        };

        final uri = ResolvedorUrlRede.montarUriHttp(
          hostOuIp: ip,
          porta: porta,
          path: '/api/timeline/sincronizar',
        );
        final payloadStr = jsonEncode(payload);
        final req = await client
            .postUrl(uri)
            .timeout(const Duration(seconds: 6));
        req.headers.contentType = ContentType.json;
        if (cpfNorm.length == 11) {
          await AssinaturaHttpHelper.assinarRequisicao(
            req,
            cpf: cpfNorm,
            corpo: payloadStr,
          );
        }
        req.write(payloadStr);
        final resp = await req.close().timeout(const Duration(seconds: 8));
        final corpo = await utf8.decodeStream(resp);
        if (resp.statusCode != HttpStatus.ok || corpo.isEmpty) {
          return paginas > 1;
        }
        final json = jsonDecode(corpo);
        if (json is Map<String, dynamic> && json['snapshot'] is Map) {
          final snapRemoto = Map<String, dynamic>.from(json['snapshot'] as Map);
          await mesclarSnapshotSocial(
            snapRemoto,
            cpfLogado: cpfNorm,
          );
          _preAquecerMidiasSnapshotRemoto(snapRemoto);
          recebeuSnapshotValido = true;

          if (offset == 0 && !jaFezFullFallback) {
            final ativasRemotas =
                snapRemoto['idsPublicacoesAtivas'] as List<dynamic>? ?? const [];
            final excluidasRemotas =
                snapRemoto['idsPublicacoesExcluidas'] as List<dynamic>? ?? const [];
            final div =
                await TimelineSyncRepositorio.verificarDivergenciasPublicacoes(
              idsAtivasRemotasBrutas: ativasRemotas,
              idsExcluidasRemotasBrutas: excluidasRemotas,
            );
            if ((desde != null && div.faltamLocais) ||
                div.faltamNoServidor.isNotEmpty) {
              jaFezFullFallback = true;
              if (desde != null && div.faltamLocais) {
                desde = null;
              }
              if (div.faltamNoServidor.isNotEmpty) {
                publicacoesExtrasParaEnviar.addAll(div.faltamNoServidor);
              }
              offset = 0;
              temMais = true;
              continue;
            }
          }

          temMais = snapRemoto['temMais'] == true;
          offset = (snapRemoto['proximoOffset'] as num?)?.toInt() ??
              (offset + 400);
        } else {
          break;
        }
      }

      if (recebeuSnapshotValido) {
        // Só avança o cursor quando toda a paginação terminou sem truncation;
        // usa o timestamp capturado antes da página 1 para não pular escritas concorrentes.
        if (!temMais) {
          await PreferenciasSoberanasService.salvarTexto(
            chaveUltimaSync,
            inicioSyncIso,
          );
        }
        aoConcluir?.call();
        unawaited(_curarMidiasAusentesEmDisco());
        return true;
      }
    } catch (e) {
      debugPrint(
        '[TimelineSyncService] Erro ao sincronizar com servidor HTTP: $e',
      );
    } finally {
      client.close(force: true);
    }
    return false;
  }

  static void despacharEventoRede(
    String tipo,
    Map<String, dynamic> payload,
  ) {
    final evento = <String, dynamic>{'tipo': tipo, ...payload};
    unawaited(() async {
      String cpfAssinante = '';
      if (payload['publicacao'] is Map) {
        cpfAssinante = (payload['publicacao'] as Map)['autorCpf']?.toString() ?? '';
      } else if (payload['comentario'] is Map) {
        cpfAssinante = (payload['comentario'] as Map)['autorCpf']?.toString() ?? '';
      } else if (payload['story'] is Map) {
        cpfAssinante = (payload['story'] as Map)['autorCpf']?.toString() ?? '';
      } else if (payload['reacao'] is Map) {
        cpfAssinante = (payload['reacao'] as Map)['usuarioCpf']?.toString() ?? '';
      } else if (payload['lista'] is Map) {
        cpfAssinante = (payload['lista'] as Map)['donoCpf']?.toString() ?? '';
      } else if (payload['item'] is Map) {
        cpfAssinante = (payload['item'] as Map)['usuarioCpf']?.toString() ?? '';
      } else if (payload['denuncia'] is Map) {
        cpfAssinante = (payload['denuncia'] as Map)['denuncianteCpf']?.toString() ?? '';
      } else if (payload['feed'] is Map) {
        cpfAssinante = (payload['feed'] as Map)['donoCpf']?.toString() ?? '';
      } else if (payload['cpf'] != null) {
        cpfAssinante = payload['cpf'].toString();
      } else if (payload['usuarioCpf'] != null) {
        cpfAssinante = payload['usuarioCpf'].toString();
      }
      final eventoAssinado = cpfAssinante.isNotEmpty
          ? await AssinaturaRedeService.assinarPayload(evento, cpfAssinante)
          : evento;

      final servidor = ServidorRedeLocal();
      if (servidor.ativo) {
        servidor.notificarTodos(eventoAssinado);
        return;
      }
      final cliente = ClienteRedeLocal();
      if (cliente.conectado) {
        cliente.enviarMensagemRaw(eventoAssinado);
      }
    }());
  }

  static Future<void> processarEventoRemoto(
    Map<String, dynamic> dados, {
    String? cpfLogado,
    VoidCallback? aoConcluir,
  }) async {
    final tipo = dados['tipo'] as String? ?? '';
    final cpfLogadoNorm =
        TimelineRepositorioSqlite.normalizarCpf(cpfLogado ?? '');
    final filtrarPrivados = cpfLogadoNorm.length == 11;
    try {
      if (tipo == 'timeline_publicacao' && dados['publicacao'] is Map) {
        final pub = PublicacaoSocial.fromJson(
          Map<String, dynamic>.from(dados['publicacao'] as Map),
        );
        final autorNorm = TimelineRepositorioSqlite.normalizarCpf(pub.autorCpf);
        if (filtrarPrivados && pub.ehPrivada && autorNorm != cpfLogadoNorm) {
          return;
        }
        if (pub.id.isNotEmpty) {
          final locais =
              await TimelineRepositorioSqlite.buscarPublicacoesPorIds(
            [pub.id],
            incluirExcluidas: true,
          );
          final local = locais[pub.id];
          bool deveSalvar = false;
          if (local == null) {
            deveSalvar = true;
          } else {
            final maisNova = pub.atualizadaEm.isAfter(local.atualizadaEm);
            final empateComExclusao =
                !pub.atualizadaEm.isBefore(local.atualizadaEm) &&
                    pub.excluida &&
                    !local.excluida;
            deveSalvar = maisNova || empateComExclusao;
          }
          if (deveSalvar) {
            final pubFinal = (local != null &&
                    !pub.excluida &&
                    pub.midias.isEmpty &&
                    local.midias.isNotEmpty)
                ? pub.copyWith(midias: local.midias)
                : pub;
            await TimelineRepositorioSqlite.salvarPublicacao(pubFinal);
            _preAquecerMidiasPublicacao(pubFinal);
            aoConcluir?.call();
          }
        }
      } else if (tipo == 'timeline_reacao' && dados['reacao'] is Map) {
        final reacao = ReacaoSocial.fromJson(
          Map<String, dynamic>.from(dados['reacao'] as Map),
        );
        if (reacao.id.isNotEmpty) {
          await TimelineRepositorioSqlite.salvarReacao(reacao);
          aoConcluir?.call();
        }
      } else if (tipo == 'timeline_reacao_removida') {
        final pubId = dados['publicacaoId'] as String? ?? '';
        final cpf = dados['usuarioCpf'] as String? ?? '';
        if (pubId.isNotEmpty && cpf.isNotEmpty) {
          await TimelineRepositorioSqlite.removerReacao(
            publicacaoId: pubId,
            usuarioCpf: cpf,
          );
          aoConcluir?.call();
        }
      } else if (tipo == 'timeline_comentario' && dados['comentario'] is Map) {
        final com = ComentarioSocial.fromJson(
          Map<String, dynamic>.from(dados['comentario'] as Map),
        );
        if (com.id.isNotEmpty) {
          final db = await TimelineRepositorioSqlite.obterDb();
          final rows = await db.query(
            'comentarios_sociais',
            where: 'id = ?',
            whereArgs: [com.id],
            limit: 1,
          );
          bool deveSalvar = rows.isEmpty;
          if (rows.isNotEmpty) {
            final local = ComentarioSocial.fromJson(
              jsonDecode(rows.first['dados_json'] as String? ?? '{}')
                  as Map<String, dynamic>,
            );
            final maisNovo = com.atualizadaEfetiva.isAfter(
              local.atualizadaEfetiva,
            );
            final empateExcl =
                !com.atualizadaEfetiva.isBefore(local.atualizadaEfetiva) &&
                    com.excluido &&
                    !local.excluido;
            deveSalvar = maisNovo || empateExcl;
          }
          if (deveSalvar) {
            await TimelineRepositorioSqlite.salvarComentario(com);
            aoConcluir?.call();
          }
        }
      } else if (tipo == 'timeline_story' && dados['story'] is Map) {
        final story = StorySocial.fromJson(
          Map<String, dynamic>.from(dados['story'] as Map),
        );
        final autorNorm =
            TimelineRepositorioSqlite.normalizarCpf(story.autorCpf);
        if (filtrarPrivados && story.ehPrivado && autorNorm != cpfLogadoNorm) {
          return;
        }
        if (story.id.isNotEmpty) {
          final local = await TimelineRepositorioSqlite.buscarStoryPorId(
            story.id,
          );
          StorySocial storyFinal = story;
          bool deveSalvar = local == null;
          if (local != null) {
            final maisNovo = story.atualizadoEfetivo.isAfter(
              local.atualizadoEfetivo,
            );
            final empateExcl =
                !story.atualizadoEfetivo.isBefore(local.atualizadoEfetivo) &&
                    story.excluido &&
                    !local.excluido;
            deveSalvar = maisNovo || empateExcl;
            if (deveSalvar) {
              storyFinal = story.copyWith(
                visualizadoPorCpfs: {
                  ...local.visualizadoPorCpfs,
                  ...story.visualizadoPorCpfs,
                }.toList(),
                votosEnquete: {
                  ...local.votosEnquete,
                  ...story.votosEnquete,
                },
              );
            }
          }
          if (deveSalvar) {
            await TimelineRepositorioSqlite.salvarStory(storyFinal);
            if (storyFinal.caminhoMidia.isNotEmpty) {
              unawaited(
                TimelineMidiaService.resolverCaminhoMidia(
                  storyFinal.caminhoMidia,
                ),
              );
            }
            if (storyFinal.autorFoto.isNotEmpty) {
              unawaited(
                TimelineMidiaService.resolverCaminhoMidia(storyFinal.autorFoto),
              );
            }
            aoConcluir?.call();
          }
        }
      } else if (tipo == 'timeline_lista_salvos' && dados['lista'] is Map) {
        final lista = ListaSalvosSocial.fromJson(
          Map<String, dynamic>.from(dados['lista'] as Map),
        );
        if (lista.id.isNotEmpty) {
          if (filtrarPrivados) {
            final donoNorm =
                TimelineRepositorioSqlite.normalizarCpf(lista.donoCpf);
            final ehColab = lista.colaboradoresCpfs.any(
              (c) => TimelineRepositorioSqlite.normalizarCpf(c) == cpfLogadoNorm,
            );
            final visivel =
                lista.visibilidade == VisibilidadeListaSalvos.publicaFeed ||
                    donoNorm == cpfLogadoNorm ||
                    (lista.visibilidade == VisibilidadeListaSalvos.colaboradores &&
                        ehColab);
            if (!visivel) return;
          }
          await TimelineRepositorioSqlite.salvarListaSalvos(lista);
          aoConcluir?.call();
        }
      } else if (tipo == 'timeline_item_salvo' && dados['item'] is Map) {
        final item = ItemSalvoSocial.fromJson(
          Map<String, dynamic>.from(dados['item'] as Map),
        );
        if (item.id.isNotEmpty) {
          if (filtrarPrivados) {
            final usuarioNorm =
                TimelineRepositorioSqlite.normalizarCpf(item.usuarioCpf);
            if (usuarioNorm != cpfLogadoNorm) {
              final db = await TimelineRepositorioSqlite.obterDb();
              final rows = await db.query(
                'listas_salvos_sociais',
                where: 'id = ?',
                whereArgs: [item.listaId],
                limit: 1,
              );
              if (rows.isEmpty) return;
              final lista = ListaSalvosSocial.fromJson(
                jsonDecode(rows.first['dados_json'] as String? ?? '{}')
                    as Map<String, dynamic>,
              );
              final ehColab = lista.colaboradoresCpfs.any(
                (c) =>
                    TimelineRepositorioSqlite.normalizarCpf(c) == cpfLogadoNorm,
              );
              final visivel =
                  lista.visibilidade == VisibilidadeListaSalvos.publicaFeed ||
                      (lista.visibilidade ==
                              VisibilidadeListaSalvos.colaboradores &&
                          ehColab);
              if (!visivel) return;
            }
          }
          await TimelineRepositorioSqlite.salvarItemSalvo(item);
          aoConcluir?.call();
        }
      } else if (tipo == 'timeline_denuncia' && dados['denuncia'] is Map) {
        final den = DenunciaSocial.fromJson(
          Map<String, dynamic>.from(dados['denuncia'] as Map),
        );
        if (den.id.isNotEmpty) {
          if (filtrarPrivados) {
            final denNorm =
                TimelineRepositorioSqlite.normalizarCpf(den.denuncianteCpf);
            final alvoNorm =
                TimelineRepositorioSqlite.normalizarCpf(den.alvoCpf);
            if (cpfLogadoNorm != denNorm && cpfLogadoNorm != alvoNorm) return;
          }
          await TimelineRepositorioSqlite.salvarDenuncia(den);
          aoConcluir?.call();
        }
      } else if (tipo == 'timeline_notificacao' && dados['notificacao'] is Map) {
        final notif = NotificacaoSocial.fromJson(
          Map<String, dynamic>.from(dados['notificacao'] as Map),
        );
        if (notif.id.isNotEmpty) {
          if (filtrarPrivados) {
            final destNorm =
                TimelineRepositorioSqlite.normalizarCpf(notif.destinatarioCpf);
            if (destNorm != cpfLogadoNorm) return;
          }
          await TimelineRepositorioSqlite.salvarNotificacaoSocial(notif);
          aoConcluir?.call();
        }
      } else if (tipo == 'timeline_config') {
        final cpf = dados['cpf'] as String? ?? '';
        final tipos = (dados['tipos'] as List<dynamic>? ?? const [])
            .map((e) => e.toString())
            .toList();
        if (cpf.isNotEmpty) {
          if (filtrarPrivados &&
              TimelineRepositorioSqlite.normalizarCpf(cpf) != cpfLogadoNorm) {
            return;
          }
          await TimelineRepositorioSqlite.salvarTimelinesVisiveis(cpf, tipos);
          aoConcluir?.call();
        }
      } else if (tipo == 'timeline_snapshot_atualizado' &&
          dados['snapshot'] is Map) {
        final snap = Map<String, dynamic>.from(dados['snapshot'] as Map);
        await TimelineSyncRepositorio.mesclarSnapshotSocial(
          snap,
          cpfLogado: cpfLogado,
        );
        _preAquecerMidiasSnapshotRemoto(snap);
        aoConcluir?.call();
      } else if (tipo == 'timeline_feed_personalizado' &&
          dados['feed'] is Map) {
        final feed = FeedPersonalizado.fromJson(
          Map<String, dynamic>.from(dados['feed'] as Map),
        );
        if (feed.id.isNotEmpty) {
          if (filtrarPrivados &&
              TimelineRepositorioSqlite.normalizarCpf(feed.donoCpf) !=
                  cpfLogadoNorm) {
            return;
          }
          await TimelineRepositorioSqlite.salvarFeedPersonalizado(feed);
          aoConcluir?.call();
        }
      } else if (tipo == 'timeline_descoberta_tags') {
        final cpf = dados['cpf'] as String? ?? '';
        final abas = (dados['abas'] as List<dynamic>? ?? const [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        if (cpf.isNotEmpty) {
          if (filtrarPrivados &&
              TimelineRepositorioSqlite.normalizarCpf(cpf) != cpfLogadoNorm) {
            return;
          }
          await TimelineRepositorioSqlite.salvarAbasDescoberta(cpf, abas);
          aoConcluir?.call();
        }
      } else if (tipo == 'timeline_notificacao_lida') {
        final id = dados['id'] as String? ?? '';
        if (id.isNotEmpty) {
          await TimelineRepositorioSqlite.marcarNotificacaoSocialLida(
            id,
            originadaDaRede: true,
          );
          aoConcluir?.call();
        }
      }
    } catch (e) {
      debugPrint(
        '[TimelineSyncService] Erro ao processar evento remoto $tipo: $e',
      );
    }
  }

  /// Faz upload para o servidor balcão de mídias de publicações e stories
  /// criados offline no dispositivo antes de enviar o snapshot JSON.
  static Future<void> _enviarMidiasLocaisPendentesParaServidor({
    required String ip,
    required int porta,
  }) async {
    try {
      final transfer = TransferenciaArquivosRede();
      final pubs = await TimelineRepositorioSqlite.listarPublicacoesDescoberta(
        limit: 200,
      );
      for (final pub in pubs) {
        bool alterou = false;
        final novasMidias = <MidiaPublicacao>[];
        for (final m in pub.midias) {
          if (m.caminhoRelativo.isEmpty) {
            novasMidias.add(m);
            continue;
          }
          final local = TimelineMidiaService.resolverCaminhoMidiaSync(
            m.caminhoRelativo,
          );
          if (local != null && File(local).existsSync()) {
            final ext = m.mimeTipo.toLowerCase();
            final ehImg = ext == 'jpg' ||
                ext == 'jpeg' ||
                ext == 'png' ||
                ext == 'webp' ||
                ext == 'gif';
            final remoto = ehImg
                ? await transfer.enviarUploadImagemParaServidor(
                    ipServidor: ip,
                    portaServidor: porta,
                    caminhoLocal: local,
                  )
                : await transfer.enviarUploadAnexoParaServidor(
                    ipServidor: ip,
                    portaServidor: porta,
                    caminhoLocal: local,
                    subpasta: 'timeline_midias',
                  );
            final remotoCanonico = remoto.isNotEmpty
                ? ImagemService.paraCaminhoRelativoCanonico(remoto)
                : '';
            if (remotoCanonico.isNotEmpty &&
                remotoCanonico != m.caminhoRelativo) {
              novasMidias.add(m.copyWith(caminhoRelativo: remotoCanonico));
              alterou = true;
              continue;
            }
          }
          novasMidias.add(m);
        }

        var novaFotoAutor = pub.autorFoto;
        if (novaFotoAutor.isNotEmpty && !ImagemService.ehAsset(novaFotoAutor)) {
          final localFoto = ImagemService.resolverCaminhoExistente(novaFotoAutor);
          if (localFoto != null && File(localFoto).existsSync()) {
            final remotoFoto = await transfer.enviarUploadImagemParaServidor(
              ipServidor: ip,
              portaServidor: porta,
              caminhoLocal: localFoto,
            );
            final remotoFotoCanonico = remotoFoto.isNotEmpty
                ? ImagemService.paraCaminhoRelativoCanonico(remotoFoto)
                : '';
            if (remotoFotoCanonico.isNotEmpty &&
                remotoFotoCanonico != novaFotoAutor) {
              novaFotoAutor = remotoFotoCanonico;
              alterou = true;
            }
          }
        }

        var novaCapa = pub.capaCaminho;
        if (novaCapa.isNotEmpty && !ImagemService.ehAsset(novaCapa)) {
          final localCapa = ImagemService.resolverCaminhoExistente(novaCapa);
          if (localCapa != null && File(localCapa).existsSync()) {
            final remotoCapa = await transfer.enviarUploadImagemParaServidor(
              ipServidor: ip,
              portaServidor: porta,
              caminhoLocal: localCapa,
            );
            final remotoCapaCanonico = remotoCapa.isNotEmpty
                ? ImagemService.paraCaminhoRelativoCanonico(remotoCapa)
                : '';
            if (remotoCapaCanonico.isNotEmpty &&
                remotoCapaCanonico != novaCapa) {
              novaCapa = remotoCapaCanonico;
              alterou = true;
            }
          }
        }

        if (alterou) {
          await TimelineRepositorioSqlite.salvarPublicacao(
            pub.copyWith(
              midias: novasMidias,
              autorFoto: novaFotoAutor,
              capaCaminho: novaCapa,
              atualizadaEm: DateTime.now(),
            ),
          );
        }
      }

      final stories = await TimelineRepositorioSqlite.listarStoriesAtivosDaRede();
      for (final st in stories) {
        bool alterou = false;
        var novoCaminho = st.caminhoMidia;
        if (novoCaminho.isNotEmpty && !ImagemService.ehAsset(novoCaminho)) {
          final local = TimelineMidiaService.resolverCaminhoMidiaSync(novoCaminho);
          if (local != null && File(local).existsSync()) {
            final ehImg = st.tipoMidia == 'imagem';
            final remoto = ehImg
                ? await transfer.enviarUploadImagemParaServidor(
                    ipServidor: ip,
                    portaServidor: porta,
                    caminhoLocal: local,
                  )
                : await transfer.enviarUploadAnexoParaServidor(
                    ipServidor: ip,
                    portaServidor: porta,
                    caminhoLocal: local,
                    subpasta: 'timeline_midias',
                  );
            if (remoto.isNotEmpty && remoto != novoCaminho) {
              novoCaminho = remoto;
              alterou = true;
            }
          }
        }

        var novaFotoAutor = st.autorFoto;
        if (novaFotoAutor.isNotEmpty && !ImagemService.ehAsset(novaFotoAutor)) {
          final localFoto = ImagemService.resolverCaminhoExistente(novaFotoAutor);
          if (localFoto != null && File(localFoto).existsSync()) {
            final remotoFoto = await transfer.enviarUploadImagemParaServidor(
              ipServidor: ip,
              portaServidor: porta,
              caminhoLocal: localFoto,
            );
            final remotoFotoCanonico = remotoFoto.isNotEmpty
                ? ImagemService.paraCaminhoRelativoCanonico(remotoFoto)
                : '';
            if (remotoFotoCanonico.isNotEmpty &&
                remotoFotoCanonico != novaFotoAutor) {
              novaFotoAutor = remotoFotoCanonico;
              alterou = true;
            }
          }
        }

        if (alterou) {
          await TimelineRepositorioSqlite.salvarStory(
            st.copyWith(
              caminhoMidia: novoCaminho,
              autorFoto: novaFotoAutor,
              atualizadoEm: DateTime.now(),
            ),
          );
        }
      }
    } catch (e) {
      debugPrint(
        '[TimelineSyncService] Erro ao enviar mídias pendentes para servidor: $e',
      );
    }
  }

  static void _preAquecerMidiasPublicacao(PublicacaoSocial pub) {
    if (!ClienteRedeLocal().conectado) return;
    for (final m in pub.midias) {
      if (m.caminhoRelativo.isNotEmpty) {
        unawaited(TimelineMidiaService.resolverCaminhoMidia(m.caminhoRelativo));
      }
    }
    if (pub.autorFoto.isNotEmpty) {
      unawaited(TimelineMidiaService.resolverCaminhoMidia(pub.autorFoto));
    }
    if (pub.capaCaminho.isNotEmpty) {
      unawaited(TimelineMidiaService.resolverCaminhoMidia(pub.capaCaminho));
    }
  }

  static Future<void> _curarMidiasAusentesEmDisco() async {
    if (!ClienteRedeLocal().conectado) return;
    try {
      final pubs = await TimelineRepositorioSqlite.listarPublicacoesDescoberta(
        limit: 120,
      );
      int baixadas = 0;
      for (final pub in pubs) {
        if (!ClienteRedeLocal().conectado || baixadas >= 60) break;
        for (final m in pub.midias) {
          if (m.caminhoRelativo.isEmpty) continue;
          if (TimelineMidiaService.resolverCaminhoMidiaSync(m.caminhoRelativo) ==
              null) {
            await TimelineMidiaService.resolverCaminhoMidia(m.caminhoRelativo);
            baixadas++;
          }
        }
        if (pub.capaCaminho.isNotEmpty &&
            TimelineMidiaService.resolverCaminhoMidiaSync(pub.capaCaminho) ==
                null) {
          await TimelineMidiaService.resolverCaminhoMidia(pub.capaCaminho);
          baixadas++;
        }
      }
    } catch (_) {}
  }

  static void _preAquecerMidiasSnapshotRemoto(Map<String, dynamic> snap) {
    if (!ClienteRedeLocal().conectado) return;
    final pubsRaw = snap['publicacoes'] as List<dynamic>? ?? const [];
    for (final raw in pubsRaw.take(30)) {
      if (raw is Map<String, dynamic>) {
        final pub = PublicacaoSocial.fromJson(raw);
        _preAquecerMidiasPublicacao(pub);
      }
    }
    final storiesRaw = snap['stories'] as List<dynamic>? ?? const [];
    for (final raw in storiesRaw.take(20)) {
      if (raw is Map<String, dynamic>) {
        final st = StorySocial.fromJson(raw);
        if (st.caminhoMidia.isNotEmpty) {
          unawaited(TimelineMidiaService.resolverCaminhoMidia(st.caminhoMidia));
        }
        if (st.autorFoto.isNotEmpty) {
          unawaited(TimelineMidiaService.resolverCaminhoMidia(st.autorFoto));
        }
      }
    }
  }
}
