import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:nous/src/core/services/assinatura_http_helper.dart';
import 'package:nous/src/core/services/assinatura_rede_service.dart';
import 'package:nous/src/core/services/atualizacao_service.dart';
import 'package:nous/src/core/services/changelog_service.dart';
import 'package:nous/src/core/services/gerador_id.dart';
import 'package:nous/src/features/chat/models/mensagem_chat.dart';
import 'package:nous/src/features/chat/services/chat_e2ee_service.dart';
import 'package:nous/src/features/chat/services/helpers/chat_identidade_helper.dart';
import 'package:nous/src/features/pdv/models/dispositivo_loja_info.dart';
import 'package:nous/src/features/pdv/models/mesa_loja.dart';
import 'package:nous/src/features/pdv/models/movimento_estoque.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/services/imagem_service.dart';
import 'package:nous/src/features/pdv/services/outbox_pdv_service.dart';
import 'package:nous/src/features/pdv/services/rede_local/helpers/resolvedor_url_rede.dart';
import 'package:nous/src/features/pdv/services/rede_local/servidor_rede_local.dart';

/// Responsável por despachar requisições REST pontuais do terminal móvel para o servidor balcão.
class DespachanteClienteRede {
  const DespachanteClienteRede();

  Future<Map<String, dynamic>> _prepararPayloadAssinado(
    Map<String, dynamic> payload,
    String? cpfRemetente,
  ) async {
    final cpfLimpo = (cpfRemetente ?? '').replaceAll(RegExp(r'\D'), '');
    if (cpfLimpo.length != 11) return payload;
    return AssinaturaRedeService.assinarPayload(payload, cpfLimpo);
  }

  void _aplicarHeaderRemetente(HttpClientRequest request, String? cpfRemetente) {
    final cpfLimpo = (cpfRemetente ?? '').replaceAll(RegExp(r'\D'), '');
    if (cpfLimpo.isNotEmpty) {
      request.headers.set('x-cpf-remetente', cpfLimpo);
    }
  }

  /// Envia um pedido para o servidor via HTTP REST (com fallback para Outbox offline).
  Future<bool> enviarPedido({
    required String? ipServidor,
    required int? portaServidor,
    required PedidoLoja pedido,
    String? lojaId,
    String? cpfRemetente,
    bool enfileirarSeFalhar = true,
  }) async {
    final payload = await _prepararPayloadAssinado(pedido.toJson(), cpfRemetente);
    final lojaDestino =
        (lojaId != null && lojaId.isNotEmpty) ? lojaId : pedido.lojaId;
    if (ipServidor == null || portaServidor == null) {
      if (enfileirarSeFalhar) {
        await OutboxPdvService.enfileirarEvento(
          id: pedido.id.isNotEmpty ? 'pedido_${pedido.id}' : 'evt_${gerarIdUnico()}',
          entidadeTipo: 'pedido',
          entidadeId: pedido.id,
          lojaId: lojaDestino,
          tipoEvento: 'pedido_atualizado',
          payload: payload,
          cpfOrigem: cpfRemetente ?? '',
        );
      }
      return false;
    }
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 4);
    try {
      final request = await client.postUrl(
        ResolvedorUrlRede.montarUriHttp(
          hostOuIp: ipServidor,
          porta: portaServidor,
          caminho: '/api/pedido',
        ),
      );
      request.headers.contentType = ContentType.json;
      _aplicarHeaderRemetente(request, cpfRemetente);
      request.write(jsonEncode(payload));
      final response = await request.close();
      await response.drain<void>();
      final ok = response.statusCode == HttpStatus.ok;
      if (!ok && enfileirarSeFalhar) {
        await OutboxPdvService.enfileirarEvento(
          id: pedido.id.isNotEmpty ? 'pedido_${pedido.id}' : 'evt_${gerarIdUnico()}',
          entidadeTipo: 'pedido',
          entidadeId: pedido.id,
          lojaId: lojaDestino,
          tipoEvento: 'pedido_atualizado',
          payload: payload,
          cpfOrigem: cpfRemetente ?? '',
        );
      }
      return ok;
    } catch (e) {
      debugPrint('[DespachanteClienteRede] Erro ao enviar pedido ao servidor: $e');
      if (enfileirarSeFalhar) {
        await OutboxPdvService.enfileirarEvento(
          id: pedido.id.isNotEmpty ? 'pedido_${pedido.id}' : 'evt_${gerarIdUnico()}',
          entidadeTipo: 'pedido',
          entidadeId: pedido.id,
          lojaId: lojaDestino,
          tipoEvento: 'pedido_atualizado',
          payload: payload,
          cpfOrigem: cpfRemetente ?? '',
        );
      }
      return false;
    } finally {
      client.close();
    }
  }

  /// Envia uma movimentação de estoque realizada no celular para o servidor (com fallback para Outbox offline).
  Future<bool> enviarMovimentoEstoque({
    required String? ipServidor,
    required int? portaServidor,
    required MovimentoEstoque mov,
    String? lojaId,
    String? cpfRemetente,
    bool enfileirarSeFalhar = true,
  }) async {
    final bruto = mov.toJson();
    if (lojaId != null && lojaId.isNotEmpty) {
      bruto['lojaId'] = lojaId;
    }
    final payload = await _prepararPayloadAssinado(bruto, cpfRemetente);
    final lojaDestino = lojaId ?? '';
    if (ipServidor == null || portaServidor == null) {
      if (enfileirarSeFalhar) {
        await OutboxPdvService.enfileirarEvento(
          id: mov.id.isNotEmpty ? 'mov_${mov.id}' : 'evt_${gerarIdUnico()}',
          entidadeTipo: 'movimento_estoque',
          entidadeId: mov.id,
          lojaId: lojaDestino,
          tipoEvento: 'movimento_estoque',
          payload: payload,
          cpfOrigem: cpfRemetente ?? '',
        );
      }
      return false;
    }
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 4);
    try {
      final request = await client.postUrl(
        ResolvedorUrlRede.montarUriHttp(
          hostOuIp: ipServidor,
          porta: portaServidor,
          caminho: '/api/movimento_estoque',
        ),
      );
      request.headers.contentType = ContentType.json;
      _aplicarHeaderRemetente(request, cpfRemetente);
      request.write(jsonEncode(payload));
      final response = await request.close();
      await response.drain<void>();
      final ok = response.statusCode == HttpStatus.ok;
      if (!ok && enfileirarSeFalhar) {
        await OutboxPdvService.enfileirarEvento(
          id: mov.id.isNotEmpty ? 'mov_${mov.id}' : 'evt_${gerarIdUnico()}',
          entidadeTipo: 'movimento_estoque',
          entidadeId: mov.id,
          lojaId: lojaDestino,
          tipoEvento: 'movimento_estoque',
          payload: payload,
          cpfOrigem: cpfRemetente ?? '',
        );
      }
      return ok;
    } catch (e) {
      debugPrint('[DespachanteClienteRede] Erro ao enviar estoque ao servidor: $e');
      if (enfileirarSeFalhar) {
        await OutboxPdvService.enfileirarEvento(
          id: mov.id.isNotEmpty ? 'mov_${mov.id}' : 'evt_${gerarIdUnico()}',
          entidadeTipo: 'movimento_estoque',
          entidadeId: mov.id,
          lojaId: lojaDestino,
          tipoEvento: 'movimento_estoque',
          payload: payload,
          cpfOrigem: cpfRemetente ?? '',
        );
      }
      return false;
    } finally {
      client.close();
    }
  }

  /// Envia atualização de mesa para o servidor central (com fallback para Outbox offline).
  Future<bool> enviarMesa({
    required String? ipServidor,
    required int? portaServidor,
    required MesaLoja mesa,
    String? lojaId,
    String? cpfRemetente,
    bool enfileirarSeFalhar = true,
  }) async {
    final bruto = mesa.toJson();
    if (lojaId != null && lojaId.isNotEmpty) {
      bruto['lojaId'] = lojaId;
    }
    final payload = await _prepararPayloadAssinado(bruto, cpfRemetente);
    final lojaDestino = lojaId ?? '';
    if (ipServidor == null || portaServidor == null) {
      if (enfileirarSeFalhar) {
        await OutboxPdvService.enfileirarEvento(
          id: mesa.id.isNotEmpty ? 'mesa_${mesa.id}' : 'evt_${gerarIdUnico()}',
          entidadeTipo: 'mesa',
          entidadeId: mesa.id,
          lojaId: lojaDestino,
          tipoEvento: 'mesa_atualizada',
          payload: payload,
          cpfOrigem: cpfRemetente ?? '',
        );
      }
      return false;
    }
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 4);
    try {
      final request = await client.postUrl(
        ResolvedorUrlRede.montarUriHttp(
          hostOuIp: ipServidor,
          porta: portaServidor,
          caminho: '/api/mesa',
        ),
      );
      request.headers.contentType = ContentType.json;
      _aplicarHeaderRemetente(request, cpfRemetente);
      request.write(jsonEncode(payload));
      final response = await request.close();
      await response.drain<void>();
      final ok = response.statusCode == HttpStatus.ok;
      if (!ok && enfileirarSeFalhar) {
        await OutboxPdvService.enfileirarEvento(
          id: mesa.id.isNotEmpty ? 'mesa_${mesa.id}' : 'evt_${gerarIdUnico()}',
          entidadeTipo: 'mesa',
          entidadeId: mesa.id,
          lojaId: lojaDestino,
          tipoEvento: 'mesa_atualizada',
          payload: payload,
          cpfOrigem: cpfRemetente ?? '',
        );
      }
      return ok;
    } catch (e) {
      debugPrint('[DespachanteClienteRede] Erro ao enviar mesa ao servidor: $e');
      if (enfileirarSeFalhar) {
        await OutboxPdvService.enfileirarEvento(
          id: mesa.id.isNotEmpty ? 'mesa_${mesa.id}' : 'evt_${gerarIdUnico()}',
          entidadeTipo: 'mesa',
          entidadeId: mesa.id,
          lojaId: lojaDestino,
          tipoEvento: 'mesa_atualizada',
          payload: payload,
          cpfOrigem: cpfRemetente ?? '',
        );
      }
      return false;
    } finally {
      client.close();
    }
  }

  /// Despacha um evento persistido no [OutboxPdvService] para o endpoint REST correspondente.
  static Future<bool> despacharEventoOutbox({
    required String ipServidor,
    required int portaServidor,
    required Map<String, dynamic> evento,
    String? cpfRemetente,
  }) async {
    final entidadeTipo = evento['entidade_tipo']?.toString() ?? '';
    final String? caminho = switch (entidadeTipo) {
      'pedido' => '/api/pedido',
      'movimento_estoque' => '/api/movimento_estoque',
      'mesa' => '/api/mesa',
      'loja' => '/api/loja/atualizar',
      'corrida_frete' => '/api/delivery/corrida',
      _ => null,
    };
    if (caminho == null) {
      throw OutboxErroDefinitivoException(
        HttpStatus.badRequest,
        'Entidade Outbox desconhecida: $entidadeTipo',
      );
    }

    final payload = evento['payload'];
    final Map<String, dynamic> corpo;
    if (payload is Map<String, dynamic>) {
      corpo = payload;
    } else if (payload is Map) {
      corpo = Map<String, dynamic>.from(payload);
    } else {
      final raw = evento['payload_json']?.toString() ?? '';
      if (raw.isEmpty) return false;
      corpo = Map<String, dynamic>.from(jsonDecode(raw) as Map);
    }

    final ehNuvem = ResolvedorUrlRede.ehHostNuvem(ipServidor);
    final timeout = Duration(
      seconds: (entidadeTipo == 'loja' || ehNuvem) ? 15 : 6,
    );
    final client = HttpClient()..connectionTimeout = timeout;
    try {
      final request = await client
          .postUrl(
            ResolvedorUrlRede.montarUriHttp(
              hostOuIp: ipServidor,
              porta: portaServidor,
              caminho: caminho,
            ),
          )
          .timeout(timeout);
      request.headers.contentType = ContentType.json;
      final cpfLimpo = (cpfRemetente ?? '').replaceAll(RegExp(r'\D'), '');
      if (cpfLimpo.isNotEmpty) {
        request.headers.set('x-cpf-remetente', cpfLimpo);
      }
      // Re-assina com timestamp e nonce atuais para evitar expiração de nonce
      // quando o evento permaneceu na Outbox offline por mais de 30 minutos.
      final corpoSemAssinaturaAntiga = Map<String, dynamic>.from(corpo)
        ..remove('assinaturaEd25519')
        ..remove('assinanteCpf')
        ..remove('assinadoEm')
        ..remove('nonce');
      final corpoFinal = cpfLimpo.length == 11
          ? await AssinaturaRedeService.assinarPayload(
              corpoSemAssinaturaAntiga,
              cpfLimpo,
            )
          : corpoSemAssinaturaAntiga;
      final corpoJson = jsonEncode(corpoFinal);
      if (cpfLimpo.length == 11) {
        await AssinaturaHttpHelper.assinarRequisicao(
          request,
          cpf: cpfLimpo,
          corpo: corpoJson,
        );
      }
      request.write(corpoJson);
      final response = await request.close().timeout(timeout);
      await response.drain<void>().timeout(const Duration(seconds: 5));
      if (response.statusCode == HttpStatus.badRequest ||
          response.statusCode == HttpStatus.unauthorized ||
          response.statusCode == HttpStatus.forbidden ||
          response.statusCode == HttpStatus.unprocessableEntity) {
        throw OutboxErroDefinitivoException(
          response.statusCode,
          'Rejeição definitiva em $caminho',
        );
      }
      return response.statusCode == HttpStatus.ok;
    } finally {
      client.close(force: true);
    }
  }

  /// Verifica se o balcão possui atualizações do sistema ou APK disponível para download
  Future<void> verificarAtualizacaoLocal({
    required String? ipServidor,
    required int? portaServidor,
  }) async {
    if (ipServidor == null || portaServidor == null) return;

    final client = HttpClient()..connectionTimeout = const Duration(seconds: 4);
    try {
      final uri = ResolvedorUrlRede.montarUriHttp(
        hostOuIp: ipServidor,
        porta: portaServidor,
        caminho: '/api/versao',
      );
      final req = await client.getUrl(uri);
      final resp = await req.close();

      if (resp.statusCode == HttpStatus.ok) {
        final body = await utf8.decodeStream(resp);
        final dados = jsonDecode(body) as Map<String, dynamic>;

        if (dados['sucesso'] == true) {
          final versaoRemota = dados['versao'] as String? ?? AtualizacaoService.versaoAtual;
          final buildRemota = dados['build'] as int? ?? AtualizacaoService.buildAtual;
          final alteracoesRemotas = (dados['alteracoes'] as List<dynamic>?)
                  ?.map((e) => e.toString())
                  .toList() ??
              <String>[];

          var alteracoesFinais = alteracoesRemotas;
          if (alteracoesFinais.isEmpty) {
            final nov = ChangelogService.obterPorVersaoExata(versaoRemota);
            if (nov != null && nov.alteracoes.isNotEmpty) {
              alteracoesFinais = nov.alteracoes;
            }
          }

          final temNovaVersao = buildRemota > AtualizacaoService.buildAtual ||
              (buildRemota == AtualizacaoService.buildAtual &&
                  AtualizacaoService.versaoMaior(versaoRemota, AtualizacaoService.versaoAtual));

          final ehWindows = Platform.isWindows;
          final temBinarioLocal = ehWindows
              ? (dados['temZip'] == true || dados['temExe'] == true)
              : (dados['temApk'] == true);

          if (temNovaVersao && temBinarioLocal) {
            final temAssinaturaVersao =
                (dados['assinaturaEd25519'] as String? ?? '').trim().isNotEmpty;
            if (temAssinaturaVersao &&
                !(await AssinaturaRedeService.verificarPayload(dados))) {
              debugPrint(
                '[DespachanteClienteRede] Atualização LAN bloqueada: assinatura Ed25519 inválida.',
              );
              return;
            }
            final infoAtual = AtualizacaoService.infoAtualizacao.value;
            final jaTemGithubIgualOuMaior = AtualizacaoService.temAtualizacao.value &&
                infoAtual != null &&
                !infoAtual.urlDownload.contains('/api/download_') &&
                !AtualizacaoService.versaoMaior(versaoRemota, infoAtual.versao);
            if (jaTemGithubIgualOuMaior) {
              return;
            }
            final String caminhoDownload;
            if (ehWindows) {
              caminhoDownload = dados['temZip'] == true
                  ? '/api/download_zip'
                  : '/api/download_exe';
            } else {
              caminhoDownload = '/api/download_apk';
            }
            AtualizacaoService.infoAtualizacao.value = InfoAtualizacao(
              versao: versaoRemota,
              nomeVersao: 'Atualização do Servidor Wi-Fi (v$versaoRemota • Build $buildRemota)',
              descricao:
                  'Instalação da versão estável mais recente transmitida diretamente pela rede Wi-Fi local.',
              urlDownload: ResolvedorUrlRede.montarUrlHttp(
                hostOuIp: ipServidor,
                porta: portaServidor,
                caminho: caminhoDownload,
              ),
              dataPublicacao: DateTime.now(),
              alteracoes: alteracoesFinais,
            );
            AtualizacaoService.temAtualizacao.value = true;
            AtualizacaoService.ultimaVerificacao.value = DateTime.now();
            AtualizacaoService.mensagemStatus.value =
                'Nova versão v$versaoRemota disponível para download na rede local!';
            debugPrint('[DespachanteClienteRede] Atualização disponível na rede via Wi-Fi ($caminhoDownload)!');
          } else if (temNovaVersao && !temBinarioLocal) {
            // Servidor local está mais atualizado, mas não possui o instalador desta plataforma em disco:
            // tenta buscar automaticamente o instalador na Release do GitHub caso haja internet.
            unawaited(AtualizacaoService.verificarAtualizacao(silencioso: true));
          } else {
            final urlAtual = AtualizacaoService.infoAtualizacao.value?.urlDownload ?? '';
            final temGithubAtivo = AtualizacaoService.temAtualizacao.value &&
                !urlAtual.contains('/api/download_');
            if (!temGithubAtivo) {
              AtualizacaoService.infoAtualizacao.value = null;
              AtualizacaoService.temAtualizacao.value = false;
              AtualizacaoService.ultimaVerificacao.value = DateTime.now();
              AtualizacaoService.mensagemStatus.value =
                  'O Nous já está na versão mais recente (v${AtualizacaoService.versaoAtual}).';
            }
            debugPrint('[DespachanteClienteRede] O aplicativo já está na mesma versão ou mais recente que o servidor.');
          }
        } else {
          final urlAtual = AtualizacaoService.infoAtualizacao.value?.urlDownload ?? '';
          final temGithubAtivo = AtualizacaoService.temAtualizacao.value &&
              !urlAtual.contains('/api/download_');
          if (!temGithubAtivo) {
            AtualizacaoService.infoAtualizacao.value = null;
            AtualizacaoService.temAtualizacao.value = false;
          }
        }
      }
    } catch (e) {
      debugPrint('[DespachanteClienteRede] Erro ao checar atualização local: $e');
    } finally {
      client.close();
    }
  }

  /// Notifica o servidor balcão que o membro saiu da loja para desvinculação imediata
  Future<void> notificarSaidaLoja({
    required String? ipServidor,
    required int? portaServidor,
    required String lojaId,
    required String cpf,
  }) async {
    if (ipServidor == null || portaServidor == null) return;
    final ehNuvem = ResolvedorUrlRede.ehHostNuvem(ipServidor);
    final client = HttpClient()
      ..connectionTimeout = Duration(seconds: ehNuvem ? 12 : 5);
    try {
      final uri = ResolvedorUrlRede.montarUriHttp(
        hostOuIp: ipServidor,
        porta: portaServidor,
        caminho: '/api/loja/sair',
      );
      final req = await client.postUrl(uri);
      req.headers.contentType = ContentType.json;
      _aplicarHeaderRemetente(req, cpf);
      final payload = await _prepararPayloadAssinado(
        {'cpf': cpf, 'lojaId': lojaId},
        cpf,
      );
      req.write(jsonEncode(payload));
      final resp = await req.close().timeout(Duration(seconds: ehNuvem ? 12 : 5));
      await resp.drain();
      debugPrint('[DespachanteClienteRede] Saída da loja $lojaId notificada ao balcão com sucesso.');
    } catch (e) {
      debugPrint('[DespachanteClienteRede] Erro ao notificar saída da loja ao balcão: $e');
    } finally {
      client.close();
    }
  }

  /// Envia mensagem de chat em tempo real via WebSocket para o servidor (com fallback REST)
  Future<bool> enviarMensagemChat({
    required WebSocket? ws,
    required bool estaConectado,
    required String? ipServidor,
    required int? portaServidor,
    required List<DispositivoLojaInfo> lojasEncontradas,
    required MensagemChat msg,
    Map<String, dynamic>? payloadCustomizado,
    required Future<String> Function(String) uploadImagem,
    required Future<String> Function(String caminhoLocal, String subpasta) uploadAnexo,
  }) async {
    MensagemChat msgParaEnvio = msg;

    if (msg.caminhoAnexo.isNotEmpty) {
      final resolvida = ImagemService.resolverCaminhoExistente(msg.caminhoAnexo);
      if (resolvida != null) {
        String arquivoParaUpload = resolvida;
        if (ChatE2eeService.ehConversaElegivelE2ee(msg.conversaId)) {
          final arqEnc = File('$resolvida.enc');
          if (arqEnc.existsSync()) {
            arquivoParaUpload = arqEnc.path;
          }
        }

        final jaTemBase64 =
            payloadCustomizado != null && payloadCustomizado['anexoBytesBase64'] != null;
        if (!jaTemBase64) {
          final String anexoNoServidor;
          if (msg.tipo == 'imagem') {
            anexoNoServidor = await uploadImagem(arquivoParaUpload);
          } else {
            anexoNoServidor = await uploadAnexo(
              arquivoParaUpload,
              msg.tipo == 'audio' ? 'audios' : 'anexos',
            );
          }
          if (anexoNoServidor.isNotEmpty) {
            msgParaEnvio = msgParaEnvio.copyWith(caminhoAnexo: anexoNoServidor);
          }
        } else {
          final nomeBase = arquivoParaUpload.split(RegExp(r'[/\\]')).last;
          final pasta = msg.tipo == 'imagem'
              ? 'imagens'
              : (msg.tipo == 'audio' ? 'audios' : 'anexos');
          msgParaEnvio = msgParaEnvio.copyWith(caminhoAnexo: '$pasta/$nomeBase');
          if (msg.tipo == 'imagem') {
            unawaited(uploadImagem(arquivoParaUpload));
          } else {
            unawaited(uploadAnexo(
              arquivoParaUpload,
              msg.tipo == 'audio' ? 'audios' : 'anexos',
            ));
          }
        }
      }
    }

    final dadosEnvio = payloadCustomizado != null
        ? Map<String, dynamic>.from(payloadCustomizado)
        : msgParaEnvio.toJson();
    if (msgParaEnvio.caminhoAnexo != msg.caminhoAnexo) {
      dadosEnvio['caminhoAnexo'] = msgParaEnvio.caminhoAnexo;
    }

    if (ws != null && estaConectado) {
      try {
        ws.add(
          jsonEncode({
            'tipo': 'mensagem_chat',
            'mensagem': dadosEnvio,
          }),
        );
        return true;
      } catch (e) {
        debugPrint('[DespachanteClienteRede] Erro ao enviar mensagem via WS, tentando REST: $e');
      }
    }

    String? ip = ipServidor;
    int porta = portaServidor ?? ServidorRedeLocal.portaPadraoHttp;
    if (ip == null && lojasEncontradas.isNotEmpty) {
      ip = lojasEncontradas.first.ip;
      porta = lojasEncontradas.first.porta;
    }
    if (ip == null) {
      try {
        final prefs = await SharedPreferences.getInstance();
        ip = prefs.getString('nous_ultimo_ip_balcao');
        porta = prefs.getInt('nous_ultima_porta_balcao') ?? ServidorRedeLocal.portaPadraoHttp;
      } catch (_) {}
    }

    if (ip != null) {
      final client = HttpClient()..connectionTimeout = const Duration(seconds: 4);
      try {
        final uri = ResolvedorUrlRede.montarUriHttp(
          hostOuIp: ip,
          porta: porta,
          caminho: '/api/chat/mensagem',
        );
        final req = await client.postUrl(uri);
        req.headers.contentType = ContentType.json;
        final corpoChat = jsonEncode(dadosEnvio);
        final cpfChat = await ChatIdentidadeHelper.obterCpfLogadoLocal();
        await AssinaturaHttpHelper.assinarRequisicao(
          req,
          cpf: cpfChat,
          corpo: corpoChat,
        );
        req.write(corpoChat);
        final resp = await req.close();
        await resp.drain<void>();
        if (resp.statusCode == HttpStatus.ok) {
          return true;
        }
      } catch (e) {
        debugPrint('[DespachanteClienteRede] Erro ao enviar mensagem de chat via REST: $e');
      } finally {
        client.close();
      }
    }
    return false;
  }
}
