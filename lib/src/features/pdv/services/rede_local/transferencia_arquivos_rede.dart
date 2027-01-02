import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:nous/src/core/services/assinatura_http_helper.dart';
import 'package:nous/src/features/chat/services/chat_service.dart';
import 'package:nous/src/features/chat/services/helpers/chat_identidade_helper.dart';
import 'package:nous/src/features/chat/services/resolvedor_foto_chat.dart';
import 'package:nous/src/features/pdv/services/imagem_service.dart';
import 'package:nous/src/features/pdv/services/rede_local/helpers/resolvedor_url_rede.dart';
import 'package:nous/src/features/pdv/services/rede_local/servidor_rede_local.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

/// Gerenciador de transferência de arquivos (imagens, fotos, áudios e anexos)
/// via HTTP multipart/binário entre o terminal cliente e o servidor do balcão na rede local.
class TransferenciaArquivosRede {
  static final TransferenciaArquivosRede _instancia =
      TransferenciaArquivosRede._interno();
  factory TransferenciaArquivosRede() => _instancia;
  TransferenciaArquivosRede._interno();

  final Map<String, String> _mapaUploadsRealizados = {};
  final Map<String, DateTime> _cacheNegativo404 = {};

  bool _estaEmCooldown404(String chave) {
    final ate = _cacheNegativo404[chave];
    if (ate == null) return false;
    if (DateTime.now().isAfter(ate)) {
      _cacheNegativo404.remove(chave);
      return false;
    }
    return true;
  }

  void _registrarCooldown404(String chave) {
    _cacheNegativo404[chave] = DateTime.now().add(const Duration(seconds: 60));
  }

  Future<void> _gravarBytesAtomico(File destino, List<int> bytes) async {
    final tmp = File('${destino.path}.tmp_${DateTime.now().microsecondsSinceEpoch}');
    await tmp.writeAsBytes(bytes, flush: true);
    if (await destino.exists()) {
      await destino.delete();
    }
    await tmp.rename(destino.path);
  }

  /// Registra ou recupera caminho de upload já efetuado
  Map<String, String> get mapaUploadsRealizados => _mapaUploadsRealizados;

  /// Faz o upload de um arquivo de imagem local para o servidor balcão e retorna o caminho registrado no servidor
  Future<String> enviarUploadImagemParaServidor({
    required String? ipServidor,
    required int? portaServidor,
    required String caminhoLocal,
  }) async {
    if (ipServidor == null || portaServidor == null) return caminhoLocal;
    final limpo = caminhoLocal.trim();
    if (limpo.isEmpty) return '';

    for (final entry in _mapaUploadsRealizados.entries) {
      if (entry.value == limpo) {
        return entry.key;
      }
    }
    if (p.basename(limpo).startsWith('remota_')) {
      return limpo;
    }

    final resolvido =
        ImagemService.resolverCaminhoExistente(limpo) ?? limpo;
    final arquivo = File(resolvido);
    if (!arquivo.existsSync() || arquivo.lengthSync() == 0) return limpo;

    HttpClient? client;
    try {
      final nome = p.basename(limpo);
      client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
      final req = await client
          .postUrl(
            ResolvedorUrlRede.montarUriHttp(
              hostOuIp: ipServidor,
              porta: portaServidor,
              caminho: '/api/upload_imagem',
              parametros: {'nome': nome},
            ),
          )
          .timeout(const Duration(seconds: 10));
      req.headers.contentType = ContentType.binary;
      await AssinaturaHttpHelper.assinarRequisicao(
        req,
        cpf: await ChatIdentidadeHelper.obterCpfLogadoLocal(),
      );
      await req.addStream(arquivo.openRead()).timeout(const Duration(seconds: 20));
      final resp = await req.close().timeout(const Duration(seconds: 15));
      if (resp.statusCode == HttpStatus.ok) {
        final body = await utf8.decoder
            .bind(resp)
            .join()
            .timeout(const Duration(seconds: 10));
        final json = jsonDecode(body) as Map<String, dynamic>;
        final caminhoServidor = json['caminho'] as String?;
        if (caminhoServidor != null && caminhoServidor.isNotEmpty) {
          _mapaUploadsRealizados[caminhoServidor] = limpo;
          debugPrint(
            '[TransferenciaArquivosRede] Imagem enviada com sucesso ao servidor: $caminhoServidor',
          );
          return caminhoServidor;
        }
      }
    } catch (e) {
      debugPrint(
        '[TransferenciaArquivosRede] Erro ao enviar imagem "$limpo" para o servidor: $e',
      );
    } finally {
      client?.close(force: true);
    }
    return limpo;
  }

  /// Faz o upload de um anexo (música, documento, mídia) local para o servidor balcão
  Future<String> enviarUploadAnexoParaServidor({
    required String? ipServidor,
    required int? portaServidor,
    required String caminhoLocal,
    String subpasta = 'musicas',
  }) async {
    if (ipServidor == null || portaServidor == null) return caminhoLocal;
    final limpo = caminhoLocal.trim();
    if (limpo.isEmpty) return '';

    for (final entry in _mapaUploadsRealizados.entries) {
      if (entry.value == limpo) {
        return entry.key;
      }
    }
    if (p.basename(limpo).startsWith('remota_')) {
      return limpo;
    }

    final resolvido = ImagemService.resolverCaminhoExistente(limpo) ?? limpo;
    final arquivo = File(resolvido);
    if (!arquivo.existsSync() || arquivo.lengthSync() == 0) return limpo;

    HttpClient? client;
    try {
      final nome = p.basename(limpo);
      client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
      final req = await client
          .postUrl(
            ResolvedorUrlRede.montarUriHttp(
              hostOuIp: ipServidor,
              porta: portaServidor,
              caminho: '/api/upload_anexo',
              parametros: {'nome': nome, 'pasta': subpasta},
            ),
          )
          .timeout(const Duration(seconds: 15));
      req.headers.contentType = ContentType.binary;
      await AssinaturaHttpHelper.assinarRequisicao(
        req,
        cpf: await ChatIdentidadeHelper.obterCpfLogadoLocal(),
      );
      await req.addStream(arquivo.openRead()).timeout(const Duration(seconds: 120));
      final resp = await req.close().timeout(const Duration(seconds: 30));
      if (resp.statusCode == HttpStatus.ok) {
        final body = await utf8.decoder
            .bind(resp)
            .join()
            .timeout(const Duration(seconds: 10));
        final json = jsonDecode(body) as Map<String, dynamic>;
        final caminhoServidor = json['caminho'] as String?;
        if (caminhoServidor != null && caminhoServidor.isNotEmpty) {
          _mapaUploadsRealizados[caminhoServidor] = limpo;
          debugPrint(
            '[TransferenciaArquivosRede] Anexo ($subpasta) enviado com sucesso ao servidor: $caminhoServidor',
          );
          return caminhoServidor;
        }
      }
    } catch (e) {
      debugPrint(
        '[TransferenciaArquivosRede] Erro ao enviar anexo "$limpo" para o servidor: $e',
      );
    } finally {
      client?.close(force: true);
    }
    return limpo;
  }

  /// Baixa uma imagem remota do balcão e salva no armazenamento local
  Future<String> baixarImagemRemota({
    required String caminhoRemoto,
    String? ipServidor,
    int? portaServidor,
    String? cpf,
    Future<void> Function(String cpf, String caminho)? onFotoUsuarioBaixada,
  }) async {
    String? ip = ipServidor;
    int? porta = portaServidor;

    if (ip == null) {
      try {
        final prefs = await SharedPreferences.getInstance();
        ip = prefs.getString('nous_ultimo_ip_balcao');
        porta = prefs.getInt('nous_ultima_porta_balcao') ??
            ServidorRedeLocal.portaPadraoHttp;
      } catch (e) {
      debugPrint('[TransferenciaArquivosRede] Erro não fatal: $e');
    }
    }

    if (ip == null || porta == null) return caminhoRemoto;
    final caminhoLimpo = caminhoRemoto.trim();
    if (caminhoLimpo.isEmpty && (cpf == null || cpf.trim().isEmpty)) return '';

    final resolvido = ImagemService.resolverCaminhoExistente(caminhoLimpo);
    if (resolvido != null && File(resolvido).existsSync()) {
      _mapaUploadsRealizados.putIfAbsent(caminhoLimpo, () => resolvido);
      return resolvido;
    }

    try {
      final dirBase = await ImagemService.obterDiretorioBase();
      final pastaImagens = Directory('${dirBase.path}/imagens');
      if (!await pastaImagens.exists()) {
        await pastaImagens.create(recursive: true);
      }

      final caminhoNormalizado = caminhoLimpo.replaceAll('\\', '/');
      final ext =
          p.extension(caminhoNormalizado).replaceAll('.', '').toLowerCase();
      final extensaoFinal =
          ImagemService.extensoesImagem.contains(ext) ? ext : 'jpg';
      final nomeBase = p.basename(caminhoNormalizado);
      final nomeHash = ImagemService.gerarNomeRemotoDeterministico(
        caminhoLimpo.isNotEmpty ? caminhoLimpo : (cpf ?? ''),
        extensaoFinal,
      );

      final arquivoHash = File('${pastaImagens.path}/$nomeHash');
      if (arquivoHash.existsSync() && arquivoHash.lengthSync() > 0) {
        if (cpf != null && cpf.trim().isNotEmpty) {
          ResolvedorFotoChat.instancia
              .registrarFoto(cpf.trim(), arquivoHash.path);
        }
        return arquivoHash.path;
      }
      if (nomeBase.isNotEmpty &&
          !nomeBase.contains('/') &&
          !nomeBase.contains('\\')) {
        final arquivoNome = File('${pastaImagens.path}/$nomeBase');
        if (arquivoNome.existsSync() && arquivoNome.lengthSync() > 0) {
          if (cpf != null && cpf.trim().isNotEmpty) {
            ResolvedorFotoChat.instancia
                .registrarFoto(cpf.trim(), arquivoNome.path);
          }
          return arquivoNome.path;
        }
      }

      final chaveCooldown = '$caminhoLimpo|${cpf ?? ''}';
      if (_estaEmCooldown404(chaveCooldown)) {
        return caminhoLimpo;
      }

      HttpClient? clienteHttp;
      try {
        clienteHttp =
            HttpClient()..connectionTimeout = const Duration(seconds: 6);
        final queryParams = <String, String>{};
        if (caminhoLimpo.isNotEmpty) queryParams['caminho'] = caminhoLimpo;
        if (cpf != null && cpf.trim().isNotEmpty) queryParams['cpf'] = cpf.trim();

        final uri = ResolvedorUrlRede.montarUriHttp(
          hostOuIp: ip,
          porta: porta,
          path: '/api/imagem',
          queryParameters: queryParams,
        );
        final req = await clienteHttp.getUrl(uri).timeout(const Duration(seconds: 6));
        await AssinaturaHttpHelper.assinarRequisicao(
          req,
          cpf: await ChatIdentidadeHelper.obterCpfLogadoLocal(),
        );
        final resp = await req.close().timeout(const Duration(seconds: 10));

        if (resp.statusCode == HttpStatus.notFound) {
          _registrarCooldown404(chaveCooldown);
        } else if (resp.statusCode == HttpStatus.ok) {
          final bytes = await resp
              .fold<List<int>>([], (acc, chunk) => acc..addAll(chunk))
              .timeout(const Duration(seconds: 15));
          await _gravarBytesAtomico(arquivoHash, bytes);
          if (nomeBase.isNotEmpty &&
              nomeBase != nomeHash &&
              !nomeBase.contains('/') &&
              !nomeBase.contains('\\')) {
            final arquivoNome = File('${pastaImagens.path}/$nomeBase');
            try {
              await _gravarBytesAtomico(arquivoNome, bytes);
            } catch (e) {
      debugPrint('[TransferenciaArquivosRede] Erro não fatal: $e');
    }
          }

          if (await arquivoHash.exists() && arquivoHash.lengthSync() > 0) {
            final pathFinal = arquivoHash.path;
            ResolvedorFotoChat.instancia.registrarFoto(caminhoLimpo, pathFinal);
            if (cpf != null && cpf.trim().isNotEmpty) {
              final cpfLimpo = cpf.replaceAll(RegExp(r'\D'), '');
              ResolvedorFotoChat.instancia.registrarFoto(cpfLimpo, pathFinal);
              if (onFotoUsuarioBaixada != null) {
                try {
                  await onFotoUsuarioBaixada(cpfLimpo, pathFinal);
                } catch (e) {
      debugPrint('[TransferenciaArquivosRede] Erro não fatal: $e');
    }
              }
            }
            ChatService.notificarAlteracao();
            return pathFinal;
          }
        }
      } finally {
        clienteHttp?.close(force: true);
      }
    } catch (e) {
      debugPrint('[TransferenciaArquivosRede] Erro ao baixar imagem remota: $e');
    }

    return caminhoLimpo;
  }

  /// Baixa um arquivo de áudio/música remoto do balcão e salva no armazenamento local
  Future<String> baixarAudioRemoto({
    required String caminhoRemoto,
    required String? ipServidor,
    required int? portaServidor,
  }) async {
    if (ipServidor == null || portaServidor == null) return caminhoRemoto;
    final caminhoLimpo = caminhoRemoto.trim();
    if (caminhoLimpo.isEmpty) return '';

    final caminhoExistente =
        ImagemService.resolverCaminhoExistente(caminhoLimpo);
    if (caminhoExistente != null) {
      return caminhoExistente;
    }

    try {
      final dirBase = await ImagemService.obterDiretorioBase();
      final pastaAudios = Directory('${dirBase.path}/audios');
      if (!await pastaAudios.exists()) {
        await pastaAudios.create(recursive: true);
      }

      final caminhoNormalizado = caminhoLimpo.replaceAll('\\', '/');
      final ext =
          p.extension(caminhoNormalizado).replaceAll('.', '').toLowerCase();
      final extensaoFinal = (ext.isNotEmpty && ext.length <= 5) ? ext : 'mp3';
      final nomeArquivoLocal = ImagemService.gerarNomeRemotoDeterministico(
        'audio_$caminhoNormalizado',
        extensaoFinal,
      );
      final arquivoLocal = File('${pastaAudios.path}/$nomeArquivoLocal');

      if (arquivoLocal.existsSync() && arquivoLocal.lengthSync() > 0) {
        return arquivoLocal.path;
      }
      if (_estaEmCooldown404('audio|$caminhoNormalizado')) {
        return caminhoLimpo;
      }

      HttpClient? clienteHttp;
      try {
        clienteHttp =
            HttpClient()..connectionTimeout = const Duration(seconds: 15);
        final uri = ResolvedorUrlRede.montarUriHttp(
          hostOuIp: ipServidor,
          porta: portaServidor,
          caminho: '/api/audio',
          parametros: {'caminho': caminhoLimpo},
        );
        final req = await clienteHttp.getUrl(uri).timeout(const Duration(seconds: 15));
        final resp = await req.close().timeout(const Duration(seconds: 15));

        if (resp.statusCode == HttpStatus.notFound) {
          _registrarCooldown404('audio|$caminhoNormalizado');
        } else if (resp.statusCode == HttpStatus.ok) {
          final arquivoTmp = File(
            '${arquivoLocal.path}.tmp_${DateTime.now().microsecondsSinceEpoch}',
          );
          final sink = arquivoTmp.openWrite();
          try {
            await resp.pipe(sink).timeout(const Duration(seconds: 30));
          } catch (_) {
            try {
              await sink.close();
            } catch (e) {
      debugPrint('[TransferenciaArquivosRede] Erro não fatal: $e');
    }
            try {
              if (await arquivoTmp.exists()) await arquivoTmp.delete();
            } catch (e) {
      debugPrint('[TransferenciaArquivosRede] Erro não fatal: $e');
    }
            rethrow;
          }

          if (await arquivoTmp.exists() && arquivoTmp.lengthSync() > 0) {
            if (await arquivoLocal.exists()) {
              await arquivoLocal.delete();
            }
            await arquivoTmp.rename(arquivoLocal.path);
            return arquivoLocal.path;
          } else {
            try {
              if (await arquivoTmp.exists()) await arquivoTmp.delete();
            } catch (e) {
      debugPrint('[TransferenciaArquivosRede] Erro não fatal: $e');
    }
          }
        }
      } finally {
        clienteHttp?.close(force: true);
      }
    } catch (e) {
      debugPrint('[TransferenciaArquivosRede] Erro ao baixar áudio remoto: $e');
    }

    return caminhoLimpo;
  }

  /// Baixa um anexo/documento remoto (ex.: PDF de bibliografia) do servidor da rede local,
  /// preservando o nome e extensão originais em `anexos/<subpasta>/`.
  Future<String> baixarAnexoRemoto({
    required String caminhoRemoto,
    String subpasta = 'bibliografia',
    String? ipServidor,
    int? portaServidor,
  }) async {
    String? ip = ipServidor;
    int? porta = portaServidor;

    if (ip == null) {
      try {
        final prefs = await SharedPreferences.getInstance();
        ip = prefs.getString('nous_ultimo_ip_balcao');
        porta = prefs.getInt('nous_ultima_porta_balcao') ??
            ServidorRedeLocal.portaPadraoHttp;
      } catch (e) {
      debugPrint('[TransferenciaArquivosRede] Erro não fatal: $e');
    }
    }

    if (ip == null || porta == null) return '';
    final caminhoLimpo = caminhoRemoto.trim();
    if (caminhoLimpo.isEmpty) return '';

    final resolvido = ImagemService.resolverCaminhoExistente(caminhoLimpo);
    if (resolvido != null && File(resolvido).existsSync()) {
      return resolvido;
    }

    try {
      final dirBase = await ImagemService.obterDiretorioBase();
      final pasta = Directory('${dirBase.path}/anexos/$subpasta');
      if (!await pasta.exists()) {
        await pasta.create(recursive: true);
      }

      final caminhoNormalizado = caminhoLimpo.replaceAll('\\', '/');
      final nomeArquivo = p.basename(caminhoNormalizado);
      if (nomeArquivo.isEmpty) return '';

      final arquivoLocal = File('${pasta.path}/$nomeArquivo');
      if (arquivoLocal.existsSync() && arquivoLocal.lengthSync() > 0) {
        return arquivoLocal.path;
      }

      final chaveCooldown = 'anexo|$subpasta|$caminhoNormalizado';
      if (_estaEmCooldown404(chaveCooldown)) {
        return '';
      }

      HttpClient? clienteHttp;
      try {
        clienteHttp =
            HttpClient()..connectionTimeout = const Duration(seconds: 12);
        final uri = ResolvedorUrlRede.montarUriHttp(
          hostOuIp: ip,
          porta: porta,
          path: '/api/imagem',
          queryParameters: {'caminho': caminhoLimpo},
        );
        final req = await clienteHttp
            .getUrl(uri)
            .timeout(const Duration(seconds: 12));
        final resp = await req.close().timeout(const Duration(seconds: 20));

        if (resp.statusCode == HttpStatus.notFound) {
          _registrarCooldown404(chaveCooldown);
        } else if (resp.statusCode == HttpStatus.ok) {
          final arquivoTmp = File(
            '${arquivoLocal.path}.tmp_${DateTime.now().microsecondsSinceEpoch}',
          );
          final sink = arquivoTmp.openWrite();
          try {
            await resp.pipe(sink).timeout(const Duration(seconds: 60));
          } catch (_) {
            try {
              await sink.close();
            } catch (e) {
      debugPrint('[TransferenciaArquivosRede] Erro não fatal: $e');
    }
            try {
              if (await arquivoTmp.exists()) await arquivoTmp.delete();
            } catch (e) {
      debugPrint('[TransferenciaArquivosRede] Erro não fatal: $e');
    }
            rethrow;
          }

          if (await arquivoTmp.exists() && arquivoTmp.lengthSync() > 0) {
            if (await arquivoLocal.exists()) {
              await arquivoLocal.delete();
            }
            await arquivoTmp.rename(arquivoLocal.path);
            return arquivoLocal.path;
          } else {
            try {
              if (await arquivoTmp.exists()) await arquivoTmp.delete();
            } catch (e) {
      debugPrint('[TransferenciaArquivosRede] Erro não fatal: $e');
    }
          }
        }
      } finally {
        clienteHttp?.close(force: true);
      }
    } catch (e) {
      debugPrint('[TransferenciaArquivosRede] Erro ao baixar anexo remoto: $e');
    }

    return '';
  }
}
