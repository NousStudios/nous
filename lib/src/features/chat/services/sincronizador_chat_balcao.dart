import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:nous/src/core/services/assinatura_http_helper.dart';
import 'package:nous/src/core/services/preferencias_soberanas_service.dart';
import 'package:nous/src/core/services/relogio_rede_service.dart';
import 'package:nous/src/features/auth/services/contas_nous_service.dart';
import 'package:nous/src/features/chat/models/mensagem_chat.dart';
import 'package:nous/src/features/chat/services/chat_service.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/services/imagem_service.dart';
import 'package:nous/src/features/pdv/services/rede_local/cliente_rede_local.dart';
import 'package:nous/src/features/pdv/services/rede_local/helpers/resolvedor_url_rede.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Gerenciador dedicado à sincronização e reconciliação mútua
/// de conversas, mensagens e anexos de chat com o servidor balcão na rede local.
class SincronizadorChatBalcao {
  /// Sincroniza conversas e mensagens do balcão ao conectar um terminal móvel na rede local
  static Future<void> sincronizarMensagensComBalcao({
    required String ipServidor,
    required int portaServidor,
    String? cpfUsuario,
    String? lojaId,
    DateTime? desde,
  }) async {
    try {
      final client = HttpClient()
        ..connectionTimeout = const Duration(seconds: 4);
      final queryParams = <String, String>{};
      if (cpfUsuario != null && cpfUsuario.isNotEmpty) {
        queryParams['cpf'] = ChatService.normalizarCpf(cpfUsuario);
      }
      if (lojaId != null && lojaId.isNotEmpty) {
        queryParams['lojaId'] = lojaId;
      }

      final chaveCursor =
          'chat_ultima_sync_${ipServidor}_${portaServidor}_${queryParams['cpf'] ?? ''}_${lojaId ?? ''}';
      DateTime? desdeEfetivo = desde;
      if (desdeEfetivo == null) {
        try {
          final rawDesde =
              await PreferenciasSoberanasService.obterTexto(chaveCursor);
          if (rawDesde != null && rawDesde.isNotEmpty) {
            desdeEfetivo = DateTime.tryParse(rawDesde);
          }
        } catch (_) {}
      }
      if (desdeEfetivo != null) {
        queryParams['desde'] = desdeEfetivo.toIso8601String();
      }
      // Usa o relógio sincronizado com o balcão (com margem de segurança de 5s)
      // para evitar que um relógio local adiantado pule mensagens novas.
      final inicioSyncIso = RelogioRedeService.agora()
          .subtract(const Duration(seconds: 5))
          .toIso8601String();
      bool mensagensSincronizadasOk = false;

      final cpfAssinante = (cpfUsuario != null && cpfUsuario.isNotEmpty)
          ? ChatService.normalizarCpf(cpfUsuario)
          : await ChatService.obterCpfLogadoLocal();
      // 1. Baixar conversas e grupos registrados no balcão
      try {
        final uriConversas = ResolvedorUrlRede.montarUriHttp(
          hostOuIp: ipServidor,
          porta: portaServidor,
          path: '/api/chat/conversas',
          queryParameters: queryParams,
        );
        final reqConv = await client.getUrl(uriConversas);
        await AssinaturaHttpHelper.assinarRequisicao(reqConv, cpf: cpfAssinante);
        final respConv = await reqConv.close();
        if (respConv.statusCode == HttpStatus.ok) {
          final bodyConv = await utf8.decodeStream(respConv);
          final dadosConv = jsonDecode(bodyConv) as Map<String, dynamic>;

          if (dadosConv['sucesso'] == true && dadosConv['conversas'] is List) {
            final listaConv = dadosConv['conversas'] as List<dynamic>;
            final idsServidorAtivos = <String>{};
            final excluidasLocais = await ChatService.obterIdsConversasExcluidas();
            int conversasNovas = 0;
            for (final c in listaConv) {
              if (c is Map<String, dynamic>) {
                final id = c['id'] as String? ?? '';
                if (id.isNotEmpty) {
                  idsServidorAtivos.add(id);
                  if (!excluidasLocais.contains(id)) {
                    final alterou = await salvarConversaLocal(c, notificar: false);
                    if (alterou) conversasNovas++;
                    final fotoRemota = (c['foto'] as String? ?? '').trim();
                    if (fotoRemota.isNotEmpty) {
                      unawaited(
                        ClienteRedeLocal().baixarImagemRemota(fotoRemota),
                      );
                    }
                    final idContato = (c['identificador'] as String? ?? '')
                        .replaceAll(RegExp(r'\D'), '');
                    if (idContato.length == 11) {
                      unawaited(
                        ClienteRedeLocal().buscarUsuarioRemoto(idContato),
                      );
                    }
                  }
                }
              }
            }
            if (conversasNovas > 0) {
              ChatService.notificarAlteracao();
            }
          }
          if (dadosConv['excluidas'] is List) {
            for (final exId in dadosConv['excluidas'] as List<dynamic>) {
              if (exId is String && exId.isNotEmpty) {
                await ChatService.excluirConversaLocal(
                  exId,
                  originadoDaRede: true,
                );
              }
            }
          }
        }
      } catch (e) {
        debugPrint(
          '[SincronizadorChatBalcao] Erro ao sincronizar conversas do balcão: $e',
        );
      }

      // 2. Baixar mensagens registradas no balcão
      final uri = ResolvedorUrlRede.montarUriHttp(
        hostOuIp: ipServidor,
        porta: portaServidor,
        path: '/api/chat/mensagens',
        queryParameters: queryParams,
      );
      final req = await client.getUrl(uri);
      await AssinaturaHttpHelper.assinarRequisicao(req, cpf: cpfAssinante);
      final resp = await req.close();

      if (resp.statusCode == HttpStatus.ok) {
        mensagensSincronizadasOk = true;
        final body = await utf8.decodeStream(resp);
        final dados = jsonDecode(body) as Map<String, dynamic>;
        if (dados['sucesso'] == true && dados['mensagens'] is List) {
          final lista = dados['mensagens'] as List<dynamic>;
          final meuCpfNorm = (cpfUsuario != null && cpfUsuario.isNotEmpty)
              ? ChatService.normalizarCpf(cpfUsuario)
              : await ChatService.obterCpfLogadoLocal();
          int mensagensNovas = 0;
          final cacheExclusoes = <String, DateTime?>{};
          for (final item in lista) {
            if (item is Map<String, dynamic>) {
              var msg = MensagemChat.fromJson(item);
              if (!cacheExclusoes.containsKey(msg.conversaId)) {
                cacheExclusoes[msg.conversaId] =
                    await ChatService.obterDataExclusaoConversa(msg.conversaId);
              }
              final excluidaEm = cacheExclusoes[msg.conversaId];
              if (excluidaEm != null && !msg.dataHora.isAfter(excluidaEm)) {
                continue;
              }
              if (msg.excluido) {
                final db = await ChatService.obterDb();
                final atzIso =
                    (msg.atualizadaEm ?? DateTime.now()).toIso8601String();
                final alterados = await db.update(
                  'mensagens_chat',
                  {'excluido': 1, 'atualizada_em': atzIso},
                  where: 'id = ?',
                  whereArgs: [msg.id],
                );
                if (alterados > 0) {
                  mensagensNovas++;
                }
                continue;
              }
              final remCpf = ChatService.normalizarCpf(msg.remetenteId);
              final destCpf = ChatService.normalizarCpf(msg.destinatarioId);
              final souDest = meuCpfNorm.isNotEmpty &&
                  remCpf != meuCpfNorm &&
                  (destCpf == meuCpfNorm ||
                      msg.conversaId.endsWith('_usuario_$meuCpfNorm') ||
                      msg.conversaId.contains('user_$meuCpfNorm'));
              if (souDest && !msg.entregue && !msg.lida) {
                msg = msg.copyWith(entregue: true);
                ChatService.despacharConfirmacaoEntrega(msg.id, msg.conversaId);
              }
              final alterou = await ChatService.salvarMensagem(
                msg,
                originadaDaRede: true,
                notificar: false,
              );
              if (alterou) mensagensNovas++;

              if ((msg.tipo == 'imagem' ||
                      msg.tipo == 'audio' ||
                      msg.tipo == 'arquivo') &&
                  msg.caminhoAnexo.isNotEmpty) {
                final existeLocal =
                    ImagemService.resolverCaminhoExistente(msg.caminhoAnexo) !=
                        null;
                if (!existeLocal && ClienteRedeLocal().conectado) {
                  final caminhoRemoto = msg.caminhoAnexo;
                  final msgId = msg.id;
                  final ehImagem = msg.tipo == 'imagem';
                  unawaited(() async {
                    try {
                      final baixado = ehImagem
                          ? await ClienteRedeLocal().baixarImagemRemota(
                              caminhoRemoto,
                            )
                          : await ClienteRedeLocal().baixarAudioRemoto(
                              caminhoRemoto,
                            );
                      if (baixado.isNotEmpty && baixado != caminhoRemoto) {
                        final db = await ChatService.obterDb();
                        await db.update(
                          'mensagens_chat',
                          {'caminho_anexo': baixado},
                          where: 'id = ?',
                          whereArgs: [msgId],
                        );
                        ChatService.notificarAlteracao();
                      }
                    } catch (_) {}
                  }());
                }
              }
            }
          }
          if (mensagensNovas > 0) {
            ChatService.notificarAlteracao();
          }
        }
      }

      // 3. Enviar conversas, mensagens e exclusões locais para o balcão
      try {
        final conversasLocais = await obterConversasParaSincronizacao(
          cpf: cpfUsuario,
          lojaId: lojaId,
        );
        final mensagensLocais = await obterMensagensParaSincronizacao(
          cpf: cpfUsuario,
          lojaId: lojaId,
        );
        final excluidasLocais = await ChatService.obterIdsConversasExcluidas();
        if (conversasLocais.isNotEmpty ||
            mensagensLocais.isNotEmpty ||
            excluidasLocais.isNotEmpty) {
          final uriSync = ResolvedorUrlRede.montarUriHttp(
            hostOuIp: ipServidor,
            porta: portaServidor,
            path: '/api/chat/conversas/sync',
          );
          final reqSync = await client.postUrl(uriSync);
          reqSync.headers.contentType = ContentType.json;
          final bodySync = jsonEncode({
            'conversas': conversasLocais,
            'mensagens': mensagensLocais,
            'excluidas': excluidasLocais,
          });
          await AssinaturaHttpHelper.assinarRequisicao(
            reqSync,
            cpf: cpfAssinante,
            corpo: bodySync,
          );
          reqSync.write(bodySync);
          await reqSync.close();
        }
      } catch (_) {}

      if (mensagensSincronizadasOk) {
        try {
          await PreferenciasSoberanasService.salvarTexto(
            chaveCursor,
            inicioSyncIso,
          );
        } catch (_) {}
      }
    } catch (e) {
      debugPrint(
        '[SincronizadorChatBalcao] Erro ao sincronizar mensagens com balcão: $e',
      );
    }
  }

  /// Retorna as conversas persistidas no banco para envio em bloco pela rede Wi-Fi
  static Future<List<Map<String, dynamic>>> obterConversasParaSincronizacao({
    String? cpf,
    String? lojaId,
  }) async {
    final db = await ChatService.obterDb();
    final excluidas = await ChatService.obterIdsConversasExcluidas();
    List<Map<String, dynamic>> lista;
    if (cpf != null && cpf.isNotEmpty && lojaId != null && lojaId.isNotEmpty) {
      final cpfNorm = ChatService.normalizarCpf(cpf);
      lista = await db.query(
        'conversas_chat',
        where:
            'loja_id = ? OR participantes_json LIKE ? OR id LIKE ? OR id LIKE ? OR identificador = ? OR identificador = ? OR loja_id = ? OR id LIKE ?',
        whereArgs: [
          lojaId,
          '%$cpfNorm%',
          '%$cpfNorm%',
          '%$cpf%',
          cpfNorm,
          cpf,
          PdvProvider.idLojaColetivaNous,
          'loja_nous_coletiva_%',
        ],
      );
    } else if (lojaId != null && lojaId.isNotEmpty) {
      lista = await db.query(
        'conversas_chat',
        where: 'loja_id = ?',
        whereArgs: [lojaId],
      );
    } else if (cpf != null && cpf.isNotEmpty) {
      final cpfNorm = ChatService.normalizarCpf(cpf);
      lista = await db.query(
        'conversas_chat',
        where:
            'participantes_json LIKE ? OR id LIKE ? OR id LIKE ? OR identificador = ? OR identificador = ? OR loja_id = ? OR id LIKE ?',
        whereArgs: [
          '%$cpfNorm%',
          '%$cpfNorm%',
          '%$cpf%',
          cpfNorm,
          cpf,
          PdvProvider.idLojaColetivaNous,
          'loja_nous_coletiva_%',
        ],
      );
    } else {
      lista = await db.query('conversas_chat');
    }

    final ativas = excluidas.isNotEmpty
        ? lista.where((c) => !excluidas.contains(c['id'])).toList()
        : lista;

    final resultado = <Map<String, dynamic>>[];
    for (final raw in ativas) {
      final c = Map<String, dynamic>.from(raw);
      var foto = (c['foto'] as String? ?? '').trim();
      final id = c['identificador'] as String? ?? '';
      final cpfLimpo = ChatService.normalizarCpf(id);
      if (foto.isEmpty && cpfLimpo.length == 11) {
        final conta = await ContasNousService.buscarPorCpf(cpfLimpo);
        if (conta != null && conta.foto.isNotEmpty) {
          foto = conta.foto;
          c['foto'] = foto;
        }
      }
      resultado.add(c);
    }
    return resultado;
  }

  /// Salva ou mescla uma conversa recebida da rede local
  static Future<bool> salvarConversaLocal(
    Map<String, dynamic> c, {
    bool notificar = true,
  }) async {
    final db = await ChatService.obterDb();
    final id = c['id'] as String? ?? '';
    if (id.isEmpty) return false;

    if (await ChatService.isConversaExcluida(id)) return false;

    final ultMsg = c['ultima_mensagem'] ?? c['ultimaMensagem'] ?? '';
    final ultData =
        c['data_hora_ultima_mensagem'] ??
        c['dataHoraUltimaMensagem'] ??
        DateTime.now().toIso8601String();
    final remotoAtzRaw =
        (c['atualizado_em'] ?? c['atualizadaEm'] ?? '').toString().trim();
    final remotoAtzDt =
        remotoAtzRaw.isNotEmpty ? DateTime.tryParse(remotoAtzRaw) : null;
    final atzEm =
        remotoAtzRaw.isNotEmpty ? remotoAtzRaw : DateTime.now().toIso8601String();

    String participantesJson = '[]';
    if (c['participantes_json'] is String &&
        (c['participantes_json'] as String).isNotEmpty) {
      participantesJson = c['participantes_json'] as String;
    } else if (c['participantesIds'] is List) {
      participantesJson = jsonEncode(c['participantesIds']);
    }

    final fotoOriginal = (c['foto'] as String? ?? '').trim();
    var fotoSalvar = fotoOriginal;

    if (fotoOriginal.isNotEmpty &&
        ImagemService.resolverCaminhoExistente(fotoOriginal) == null) {
      if (ClienteRedeLocal().conectado) {
        unawaited(() async {
          try {
            final baixada = await ClienteRedeLocal().baixarImagemRemota(
              fotoOriginal,
            );
            if (baixada.isNotEmpty && baixada != fotoOriginal) {
              final d = await ChatService.obterDb();
              await d.update(
                'conversas_chat',
                {'foto': baixada},
                where: 'id = ?',
                whereArgs: [id],
              );
              ChatService.notificarAlteracao();
            }
          } catch (_) {}
        }());
      }
    }

    final ehG = (c['eh_grupo'] as int?) ?? ((c['ehGrupo'] == true) ? 1 : 0);
    var nGrupo = (c['nome_grupo'] ?? c['nomeGrupo'] ?? '').toString();
    final tit = (c['titulo'] ?? 'Conversa').toString();
    if (nGrupo.isEmpty &&
        ehG == 1 &&
        tit.isNotEmpty &&
        tit != 'Conversa' &&
        tit != 'Nova Conversa') {
      nGrupo = tit;
    }

    final existentes = await db.query(
      'conversas_chat',
      columns: [
        'id',
        'titulo',
        'ultima_mensagem',
        'data_hora_ultima_mensagem',
        'atualizado_em',
        'foto',
        'fixada',
        'arquivada',
        'silenciada',
        'favorita',
        'participantes_json',
      ],
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    final fixadaEsperada =
        (c['fixada'] as int?) ?? ((c['fixada'] == true) ? 1 : 0);
    final arquivadaEsperada =
        (c['arquivada'] as int?) ?? ((c['arquivada'] == true) ? 1 : 0);
    final silenciadaEsperada =
        (c['silenciada'] as int?) ?? ((c['silenciada'] == true) ? 1 : 0);
    final favoritaEsperada =
        (c['favorita'] as int?) ?? ((c['favorita'] == true) ? 1 : 0);
    if (existentes.isNotEmpty) {
      final ex = existentes.first;
      // LWW: não sobrescreve conversa local mais recente que a recebida
      final localAtzRaw = (ex['atualizado_em'] as String? ?? '').trim();
      final localAtzDt =
          localAtzRaw.isNotEmpty ? DateTime.tryParse(localAtzRaw) : null;
      if (localAtzDt != null &&
          remotoAtzDt != null &&
          localAtzDt.toUtc().isAfter(remotoAtzDt.toUtc())) {
        return false;
      }
      if (ex['titulo'] == tit &&
          ex['ultima_mensagem'] == ultMsg &&
          ex['data_hora_ultima_mensagem'] == ultData &&
          ex['foto'] == fotoSalvar &&
          ex['fixada'] == fixadaEsperada &&
          ex['arquivada'] == arquivadaEsperada &&
          (!c.containsKey('silenciada') || ex['silenciada'] == silenciadaEsperada) &&
          (!c.containsKey('favorita') || ex['favorita'] == favoritaEsperada) &&
          ex['participantes_json'] == participantesJson) {
        return false;
      }
    }

    final ehConvLojaUsuario =
        id.startsWith('loja_') && id.contains('_usuario_');
    final ehLojaFinal = ehConvLojaUsuario
        ? 1
        : ((c['eh_loja'] as int?) ?? ((c['ehLoja'] == true) ? 1 : 0));
    var lojaIdFinal = (c['loja_id'] ?? c['lojaId'] ?? '').toString().trim();
    if (ehConvLojaUsuario && lojaIdFinal.isEmpty) {
      lojaIdFinal = id.substring(5, id.indexOf('_usuario_'));
    }

    final localPref = await db.query(
      'conversas_chat',
      columns: ['titulo_conversa', 'silenciada', 'favorita'],
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    final tituloConversaFinal =
        (c['titulo_conversa'] ?? c['tituloConversa'] ?? '').toString().trim().isNotEmpty
            ? (c['titulo_conversa'] ?? c['tituloConversa']).toString().trim()
            : (localPref.isNotEmpty
                ? (localPref.first['titulo_conversa'] as String? ?? '')
                : '');
    final silenciadaFinal = c.containsKey('silenciada')
        ? ((c['silenciada'] == 1 || c['silenciada'] == true) ? 1 : 0)
        : (localPref.isNotEmpty
            ? (localPref.first['silenciada'] as int? ?? 0)
            : 0);
    final favoritaFinal = c.containsKey('favorita')
        ? ((c['favorita'] == 1 || c['favorita'] == true) ? 1 : 0)
        : (localPref.isNotEmpty
            ? (localPref.first['favorita'] as int? ?? 0)
            : 0);

    await db.insert('conversas_chat', {
      'id': id,
      'titulo': tit,
      'nome_grupo': nGrupo,
      'titulo_conversa': tituloConversaFinal,
      'subtitulo': c['subtitulo'] ?? '',
      'foto': fotoSalvar,
      'identificador': c['identificador'] ?? id,
      'eh_loja': ehLojaFinal,
      'eh_grupo': ehG,
      'loja_id': lojaIdFinal,
      'participantes_json': participantesJson,
      'criado_em': c['criado_em'] ?? DateTime.now().toIso8601String(),
      'atualizado_em': atzEm,
      'ultima_mensagem': ultMsg,
      'data_hora_ultima_mensagem': ultData,
      'arquivada': arquivadaEsperada,
      'fixada': fixadaEsperada,
      'silenciada': silenciadaFinal,
      'favorita': favoritaFinal,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    if (notificar) {
      ChatService.notificarAlteracao();
    }
    return true;
  }

  /// Retorna as mensagens persistidas no banco para envio em bloco pela rede Wi-Fi
  static Future<List<Map<String, dynamic>>> obterMensagensParaSincronizacao({
    String? cpf,
    String? lojaId,
  }) async {
    final db = await ChatService.obterDb();
    if (cpf != null && cpf.isNotEmpty && lojaId != null && lojaId.isNotEmpty) {
      final cpfNorm = ChatService.normalizarCpf(cpf);
      return await db.query(
        'mensagens_chat',
        where:
            'remetente_id = ? OR destinatario_id = ? OR remetente_id = ? OR destinatario_id = ? OR conversa_id LIKE ? OR conversa_id LIKE ? OR conversa_id LIKE ? OR remetente_id = ? OR destinatario_id = ? OR conversa_id LIKE ?',
        whereArgs: [
          cpf,
          cpf,
          cpfNorm,
          cpfNorm,
          '%$cpfNorm%',
          '%$cpf%',
          'loja_nous_coletiva_%',
          lojaId,
          lojaId,
          '%$lojaId%',
        ],
        orderBy: 'data_hora ASC',
      );
    } else if (cpf != null && cpf.isNotEmpty) {
      final cpfNorm = ChatService.normalizarCpf(cpf);
      return await db.query(
        'mensagens_chat',
        where:
            "remetente_id = ? OR destinatario_id = ? OR remetente_id = ? OR destinatario_id = ? OR conversa_id LIKE ? OR conversa_id LIKE ? OR conversa_id LIKE ? OR conversa_id IN (SELECT id FROM conversas_chat WHERE eh_grupo = 1 AND participantes_json LIKE ?)",
        whereArgs: [
          cpf,
          cpf,
          cpfNorm,
          cpfNorm,
          '%$cpfNorm%',
          '%$cpf%',
          'loja_nous_coletiva_%',
          '%$cpfNorm%',
        ],
        orderBy: 'data_hora ASC',
      );
    } else if (lojaId != null && lojaId.isNotEmpty) {
      return await db.query(
        'mensagens_chat',
        where: 'remetente_id = ? OR destinatario_id = ? OR conversa_id LIKE ?',
        whereArgs: [lojaId, lojaId, '%$lojaId%'],
        orderBy: 'data_hora ASC',
      );
    } else {
      return await db.query('mensagens_chat', orderBy: 'data_hora ASC');
    }
  }
}
