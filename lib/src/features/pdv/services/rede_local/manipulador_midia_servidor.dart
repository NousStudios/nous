import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:nous/src/core/services/assinatura_http_helper.dart';
import 'package:nous/src/core/services/assinatura_rede_service.dart';
import 'package:nous/src/core/services/atualizacao_service.dart';
import 'package:nous/src/core/services/changelog_service.dart';
import 'package:nous/src/features/auth/services/contas_nous_service.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/services/imagem_service.dart';
import 'package:nous/src/features/pdv/services/rede_local/seguranca_servidor_relay.dart';

/// Manipula uploads, downloads e streaming de arquivos de mídia (imagens, áudios e APK)
/// requisitados pelos terminais móveis ao servidor da rede local.
class ManipuladorMidiaServidor {
  /// Callback opcional registrado pelo [ServidorRedeLocal] para solicitar
  /// aos clientes conectados o upload de um anexo ausente no servidor.
  static void Function(String caminho, {String subpasta})?
      aoSolicitarAnexoRemoto;

  /// Callback opcional notificado assim que um anexo é salvo no servidor.
  static final ValueNotifier<int> versaoAnexoRecebido = ValueNotifier<int>(0);
  /// Atende requisições de mídia HTTP (/api/imagem, /api/upload_imagem, /api/upload_anexo, /api/audio, /api/versao, /api/download_apk).
  /// Retorna `true` se a rota correspondia a mídia e foi atendida; `false` se não era rota de mídia.
  static Future<bool> atenderRequisicaoMidia(
    HttpRequest request, {
    PdvProvider? pdvProvider,
  }) async {
    final path = request.uri.path;
    final method = request.method;

    // 1. Servir imagens binárias salvas localmente na máquina
    if (path == '/api/imagem' && method == 'GET') {
      await _atenderImagem(request, pdvProvider);
      return true;
    }

    // 2. Receber upload de novas imagens enviadas por terminais móveis
    if (path == '/api/upload_imagem' && method == 'POST') {
      await _atenderUploadImagem(request);
      return true;
    }

    // 3. Receber upload de novos anexos/áudios enviados por terminais móveis
    if (path == '/api/upload_anexo' && method == 'POST') {
      await _atenderUploadAnexo(request);
      return true;
    }

    // 4. Servir arquivos de áudio/música pela rede local (streaming)
    if (path == '/api/audio' && method == 'GET') {
      await _atenderAudio(request);
      return true;
    }

    // 4b. Servir arquivos de vídeo pela rede local com HTTP Range (streaming)
    if (path == '/api/video' && method == 'GET') {
      await _atenderVideo(request);
      return true;
    }

    // 5. Informações de versão e atualização na rede local
    if (path == '/api/versao' && method == 'GET') {
      await _atenderVersao(request, pdvProvider: pdvProvider);
      return true;
    }

    // 6. Download direto do APK pela rede Wi-Fi local
    if (path == '/api/download_apk' && method == 'GET') {
      await _atenderDownloadApk(request);
      return true;
    }

    // 7. Download direto do instalador Windows (.exe) ou pacote silencioso (.zip) pela rede Wi-Fi local
    if (path == '/api/download_exe' && method == 'GET') {
      await _atenderDownloadExe(request);
      return true;
    }
    if (path == '/api/download_zip' && method == 'GET') {
      await _atenderDownloadZip(request);
      return true;
    }

    return false;
  }

  static Future<void> _atenderImagem(
    HttpRequest request,
    PdvProvider? pdvProvider,
  ) async {
    final caminho = request.uri.queryParameters['caminho'];
    final cpf = request.uri.queryParameters['cpf'];
    final itemId = request.uri.queryParameters['item_id'];
    final categoriaId = request.uri.queryParameters['categoria_id'];
    final lojaId = request.uri.queryParameters['loja_id'];

    String? caminhoResolvido;
    if (caminho != null && caminho.trim().isNotEmpty) {
      caminhoResolvido = ImagemService.resolverCaminhoExistente(caminho.trim());
    }

    // Fallback 1: Buscar por item_id no catálogo das lojas do PDV
    if (caminhoResolvido == null && itemId != null && itemId.trim().isNotEmpty && pdvProvider != null) {
      final idBusca = itemId.trim();
      for (final loja in pdvProvider.lojas) {
        final item = loja.itensLoja.where((i) => i.id == idBusca).firstOrNull;
        if (item != null && item.imagens.isNotEmpty) {
          for (final img in item.imagens) {
            final res = ImagemService.resolverCaminhoExistente(img);
            if (res != null) {
              caminhoResolvido = res;
              break;
            }
          }
        }
        if (caminhoResolvido != null) break;
      }
    }

    // Fallback 2: Buscar por categoria_id no catálogo das lojas do PDV
    if (caminhoResolvido == null && categoriaId != null && categoriaId.trim().isNotEmpty && pdvProvider != null) {
      final idBusca = categoriaId.trim();
      for (final loja in pdvProvider.lojas) {
        final cat = loja.categoriasLoja.where((c) => c.id == idBusca).firstOrNull;
        if (cat != null && cat.foto.isNotEmpty) {
          caminhoResolvido = ImagemService.resolverCaminhoExistente(cat.foto);
          if (caminhoResolvido != null) break;
        }
      }
    }

    // Fallback 2b: Buscar logo da loja por loja_id
    if (caminhoResolvido == null && lojaId != null && lojaId.trim().isNotEmpty && pdvProvider != null) {
      final idBusca = lojaId.trim();
      final loja = pdvProvider.lojas.where((l) => l.id == idBusca).firstOrNull;
      if (loja != null && loja.logo.trim().isNotEmpty) {
        caminhoResolvido = ImagemService.resolverCaminhoExistente(loja.logo.trim());
      }
    }

    // Fallback 3: Buscar por CPF de cliente/conta (privacidade fail-closed)
    if (caminhoResolvido == null && cpf != null && cpf.trim().isNotEmpty) {
      final cpfLimpo = cpf.replaceAll(RegExp(r'\D'), '');
      final ehLocal = AssinaturaHttpHelper.ehLoopbackDireto(request);
      final viaTunel = AssinaturaHttpHelper.veioViaTunel(request);
      final authHttp = await AssinaturaHttpHelper.verificarRequisicao(
        request,
        exigirAssinatura: false,
        exigirChavePublica: viaTunel,
      );
      final autorizadoPrivado = ehLocal ||
          (authHttp.autorizado &&
              authHttp.autenticadoComChave &&
              authHttp.cpfRemetente == cpfLimpo);
      try {
        final conta = await ContasNousService.buscarPorCpf(cpfLimpo);
        if (conta != null) {
          final fotoAlvo =
              autorizadoPrivado ? conta.fotoExibicao : conta.fotoPublica;
          if (fotoAlvo.isNotEmpty) {
            caminhoResolvido = ImagemService.resolverCaminhoExistente(fotoAlvo);
          }
        }
      } catch (_) {}
      if (caminhoResolvido == null &&
          autorizadoPrivado &&
          pdvProvider != null) {
        final fotoCli = pdvProvider.buscarFotoClientePorCpf(cpfLimpo);
        if (fotoCli != null && fotoCli.isNotEmpty) {
          caminhoResolvido = ImagemService.resolverCaminhoExistente(fotoCli);
        }
      }
    }

    // Fallback 4: Resolução por nome puro de arquivo (independente de separadores de caminho ou SO)
    if (caminhoResolvido == null && caminho != null && caminho.trim().isNotEmpty) {
      final apenasNome = caminho.trim().replaceAll('\\', '/').split('/').last;
      if (apenasNome.isNotEmpty && apenasNome != caminho.trim()) {
        caminhoResolvido = ImagemService.resolverCaminhoExistente(apenasNome);
      }
    }

    if (caminhoResolvido == null) {
      final caminhoLimpo = caminho?.trim() ?? '';
      if (caminhoLimpo.isNotEmpty) {
        final ext = caminhoLimpo.split('.').last.toLowerCase();
        if (ext == 'pdf' || ext == 'mp4' || ext == 'mp3' || ext == 'm4a') {
          aoSolicitarAnexoRemoto?.call(caminhoLimpo);
        }
      }
      request.response.statusCode = HttpStatus.notFound;
      await request.response.close();
      return;
    }

    // Validação estrita de Sandbox e proteção contra Path Traversal
    final pastaBase = await _obterPastaBaseMidia();
    if (pastaBase == null ||
        !SegurancaServidorRelay.validarCaminhoLeituraPermitido(
          caminhoResolvido,
          pastaBasePermitida: pastaBase,
        )) {
      debugPrint('[ManipuladorMidiaServidor] Acesso bloqueado por segurança (Path Traversal/Fora do Sandbox): $caminhoResolvido');
      request.response.statusCode = HttpStatus.forbidden;
      await request.response.close();
      return;
    }

    final arquivo = File(caminhoResolvido);
    if (!arquivo.existsSync() || arquivo.lengthSync() == 0) {
      request.response.statusCode = HttpStatus.notFound;
      await request.response.close();
      return;
    }

    try {
      final ext = caminhoResolvido.split('.').last.toLowerCase();
      ContentType tipoConteudo;
      switch (ext) {
        case 'png':
          tipoConteudo = ContentType('image', 'png');
          break;
        case 'webp':
          tipoConteudo = ContentType('image', 'webp');
          break;
        case 'gif':
          tipoConteudo = ContentType('image', 'gif');
          break;
        case 'pdf':
          tipoConteudo = ContentType('application', 'pdf');
          break;
        case 'jpg':
        case 'jpeg':
        default:
          tipoConteudo = ContentType('image', 'jpeg');
          break;
      }

      request.response.headers.contentType = tipoConteudo;
      await request.response.addStream(arquivo.openRead());
      await request.response.close();
    } catch (e) {
      debugPrint('[ManipuladorMidiaServidor] Erro ao servir imagem: $e');
      request.response.statusCode = HttpStatus.internalServerError;
      await request.response.close();
    }
  }

  static Future<void> _atenderUploadImagem(HttpRequest request) async {
    try {
      final viaTunel = AssinaturaHttpHelper.veioViaTunel(request);
      final authHttp = await AssinaturaHttpHelper.verificarRequisicao(
        request,
        exigirAssinatura: viaTunel,
        exigirChavePublica: viaTunel,
      );
      if (!authHttp.autorizado) {
        request.response.statusCode = authHttp.statusErro;
        await request.response.close();
        return;
      }
      final nomeBruto = request.uri.queryParameters['nome'];
      final nomeOriginal = SegurancaServidorRelay.sanitizarNomeArquivo(nomeBruto);
      final bytes = await SegurancaServidorRelay.lerBytesComLimite(
        request,
        150 * 1024 * 1024,
      );
      if (bytes == null) {
        request.response.statusCode = HttpStatus.requestEntityTooLarge;
        await request.response.close();
        return;
      }
      if (bytes.isEmpty || !_ehImagemValidaPorMagicBytes(bytes)) {
        request.response.statusCode = HttpStatus.badRequest;
        await request.response.close();
        return;
      }

      final ext = nomeOriginal.split('.').last.toLowerCase();
      final salvo = await ImagemService.salvarBytesImagemLocal(
        bytes,
        extensaoOriginal: ext.isNotEmpty ? ext : 'jpg',
        nomeSugerido: nomeOriginal,
      );

      if (salvo != null) {
        versaoAnexoRecebido.value++;
        request.response.statusCode = HttpStatus.ok;
        request.response.headers.contentType = ContentType.json;
        request.response.write(jsonEncode({'caminho': salvo}));
        await request.response.close();
      } else {
        request.response.statusCode = HttpStatus.internalServerError;
        await request.response.close();
      }
    } catch (e) {
      debugPrint('[ManipuladorMidiaServidor] Erro ao receber upload de imagem: $e');
      request.response.statusCode = HttpStatus.internalServerError;
      await request.response.close();
    }
  }

  static bool _ehImagemValidaPorMagicBytes(List<int> b) {
    if (b.length < 4) return false;
    // JPEG: FF D8 FF
    if (b[0] == 0xFF && b[1] == 0xD8 && b[2] == 0xFF) return true;
    // PNG: 89 50 4E 47
    if (b[0] == 0x89 && b[1] == 0x50 && b[2] == 0x4E && b[3] == 0x47) return true;
    // GIF: 47 49 46
    if (b[0] == 0x47 && b[1] == 0x49 && b[2] == 0x46) return true;
    // BMP: 42 4D
    if (b[0] == 0x42 && b[1] == 0x4D) return true;
    // WEBP: RIFF....WEBP
    if (b.length >= 12 &&
        b[0] == 0x52 &&
        b[1] == 0x49 &&
        b[2] == 0x46 &&
        b[3] == 0x46 &&
        b[8] == 0x57 &&
        b[9] == 0x45 &&
        b[10] == 0x42 &&
        b[11] == 0x50) {
      return true;
    }
    return false;
  }

  static Future<String?> _obterPastaBaseMidia() async {
    try {
      final dir = await getApplicationSupportDirectory();
      return dir.path;
    } catch (_) {
      return null;
    }
  }

  static Future<void> _atenderUploadAnexo(HttpRequest request) async {
    try {
      final viaTunel = AssinaturaHttpHelper.veioViaTunel(request);
      final authHttp = await AssinaturaHttpHelper.verificarRequisicao(
        request,
        exigirAssinatura: viaTunel,
        exigirChavePublica: viaTunel,
      );
      if (!authHttp.autorizado) {
        request.response.statusCode = authHttp.statusErro;
        await request.response.close();
        return;
      }
      final nomeBruto = request.uri.queryParameters['nome'];
      final pastaBruta = request.uri.queryParameters['pasta'] ?? 'musicas';
      final nomeOriginal = SegurancaServidorRelay.sanitizarNomeArquivo(nomeBruto);
      final subpasta = SegurancaServidorRelay.sanitizarSubpasta(pastaBruta);
      final bytes = await SegurancaServidorRelay.lerBytesComLimite(
        request,
        150 * 1024 * 1024,
      );
      if (bytes == null) {
        request.response.statusCode = HttpStatus.requestEntityTooLarge;
        await request.response.close();
        return;
      }
      final extAnexo = nomeOriginal.split('.').last.toLowerCase();
      const extsBloqueadas = {
        'exe', 'bat', 'cmd', 'ps1', 'sh', 'msi', 'vbs', 'js', 'com', 'scr', 'pif', 'dll'
      };
      if (bytes.isEmpty || extsBloqueadas.contains(extAnexo)) {
        request.response.statusCode = HttpStatus.badRequest;
        await request.response.close();
        return;
      }

      final salvo = await ImagemService.salvarBytesAnexoLocal(
        bytes,
        categoria: subpasta,
        nomeSugerido: nomeOriginal,
      );

      if (salvo != null) {
        versaoAnexoRecebido.value++;
        request.response.statusCode = HttpStatus.ok;
        request.response.headers.contentType = ContentType.json;
        request.response.write(jsonEncode({'caminho': salvo}));
        await request.response.close();
      } else {
        request.response.statusCode = HttpStatus.internalServerError;
        await request.response.close();
      }
    } catch (e) {
      debugPrint('[ManipuladorMidiaServidor] Erro ao receber upload de anexo: $e');
      request.response.statusCode = HttpStatus.internalServerError;
      await request.response.close();
    }
  }

  static Future<void> _atenderAudio(HttpRequest request) async {
    final caminho = request.uri.queryParameters['caminho'];
    if (caminho == null || caminho.trim().isEmpty) {
      request.response.statusCode = HttpStatus.badRequest;
      await request.response.close();
      return;
    }

    final caminhoResolvido = ImagemService.resolverCaminhoExistente(caminho.trim());
    if (caminhoResolvido == null) {
      aoSolicitarAnexoRemoto?.call(caminho.trim(), subpasta: 'musicas');
      request.response.statusCode = HttpStatus.notFound;
      await request.response.close();
      return;
    }

    // Validação estrita de Sandbox e proteção contra Path Traversal
    final pastaBaseAudio = await _obterPastaBaseMidia();
    if (pastaBaseAudio == null ||
        !SegurancaServidorRelay.validarCaminhoLeituraPermitido(
          caminhoResolvido,
          pastaBasePermitida: pastaBaseAudio,
        )) {
      debugPrint('[ManipuladorMidiaServidor] Acesso bloqueado por segurança (Path Traversal/Fora do Sandbox): $caminhoResolvido');
      request.response.statusCode = HttpStatus.forbidden;
      await request.response.close();
      return;
    }

    final arquivo = File(caminhoResolvido);

    try {
      final ext = caminhoResolvido.split('.').last.toLowerCase();
      ContentType tipoConteudo;
      switch (ext) {
        case 'mp3':
          tipoConteudo = ContentType('audio', 'mpeg');
          break;
        case 'wav':
          tipoConteudo = ContentType('audio', 'wav');
          break;
        case 'ogg':
          tipoConteudo = ContentType('audio', 'ogg');
          break;
        case 'aac':
        case 'm4a':
          tipoConteudo = ContentType('audio', 'aac');
          break;
        case 'flac':
          tipoConteudo = ContentType('audio', 'flac');
          break;
        default:
          tipoConteudo = ContentType('audio', 'mpeg');
          break;
      }

      request.response.headers.contentType = tipoConteudo;
      request.response.headers.set('Accept-Ranges', 'bytes');
      request.response.headers.contentLength = await arquivo.length();
      await request.response.addStream(arquivo.openRead());
      await request.response.close();
    } catch (e) {
      debugPrint('[ManipuladorMidiaServidor] Erro ao servir áudio: $e');
      request.response.statusCode = HttpStatus.internalServerError;
      await request.response.close();
    }
  }

  static Future<void> _atenderVideo(HttpRequest request) async {
    final caminho = request.uri.queryParameters['caminho'];
    if (caminho == null || caminho.trim().isEmpty) {
      request.response.statusCode = HttpStatus.badRequest;
      await request.response.close();
      return;
    }

    var caminhoResolvido =
        ImagemService.resolverCaminhoExistente(caminho.trim());
    if (caminhoResolvido == null) {
      final apenasNome = caminho.trim().replaceAll('\\', '/').split('/').last;
      if (apenasNome.isNotEmpty) {
        caminhoResolvido = ImagemService.resolverCaminhoExistente(apenasNome);
      }
    }

    final pastaBaseVideo = await _obterPastaBaseMidia();
    if (caminhoResolvido == null ||
        pastaBaseVideo == null ||
        !SegurancaServidorRelay.validarCaminhoLeituraPermitido(
          caminhoResolvido,
          pastaBasePermitida: pastaBaseVideo,
        )) {
      request.response.statusCode = HttpStatus.notFound;
      await request.response.close();
      return;
    }

    final arquivo = File(caminhoResolvido);
    if (!arquivo.existsSync()) {
      request.response.statusCode = HttpStatus.notFound;
      await request.response.close();
      return;
    }

    try {
      final total = await arquivo.length();
      final ext = caminhoResolvido.split('.').last.toLowerCase();
      final ContentType tipoConteudo;
      switch (ext) {
        case 'webm':
          tipoConteudo = ContentType('video', 'webm');
          break;
        case 'mov':
          tipoConteudo = ContentType('video', 'quicktime');
          break;
        case 'mkv':
          tipoConteudo = ContentType('video', 'x-matroska');
          break;
        case 'avi':
          tipoConteudo = ContentType('video', 'x-msvideo');
          break;
        case 'mp4':
        default:
          tipoConteudo = ContentType('video', 'mp4');
          break;
      }

      request.response.headers.contentType = tipoConteudo;
      request.response.headers.set('Accept-Ranges', 'bytes');

      final rangeHeader = request.headers.value(HttpHeaders.rangeHeader);
      if (rangeHeader != null && rangeHeader.startsWith('bytes=')) {
        final spec = rangeHeader.substring('bytes='.length).split('-');
        final inicio = int.tryParse(spec.first.trim()) ?? 0;
        if (total <= 0 || inicio < 0 || inicio >= total) {
          request.response.statusCode = HttpStatus.requestedRangeNotSatisfiable;
          request.response.headers.set(HttpHeaders.contentRangeHeader, 'bytes */$total');
          await request.response.close();
          return;
        }
        final fimReq = spec.length > 1 && spec[1].trim().isNotEmpty
            ? int.tryParse(spec[1].trim())
            : null;
        final fim = (fimReq ?? (total - 1)).clamp(inicio, total - 1);
        final tamanhoChunk = fim - inicio + 1;

        request.response.statusCode = HttpStatus.partialContent;
        request.response.headers.set(
          HttpHeaders.contentRangeHeader,
          'bytes $inicio-$fim/$total',
        );
        request.response.headers.contentLength = tamanhoChunk;
        await request.response.addStream(arquivo.openRead(inicio, fim + 1));
      } else {
        request.response.statusCode = HttpStatus.ok;
        request.response.headers.contentLength = total;
        await request.response.addStream(arquivo.openRead());
      }
      await request.response.close();
    } catch (e) {
      debugPrint('[ManipuladorMidiaServidor] Erro ao servir vídeo: $e');
      try {
        request.response.statusCode = HttpStatus.internalServerError;
        await request.response.close();
      } catch (_) {}
    }
  }

  static Future<void> _atenderVersao(
    HttpRequest request, {
    PdvProvider? pdvProvider,
  }) async {
    final arquivoApk = obterArquivoApk();
    final temApk = arquivoApk != null && arquivoApk.existsSync() && arquivoApk.lengthSync() > 0;
    final tamanho = temApk ? arquivoApk.lengthSync() : 0;

    final arquivoExe = obterArquivoExe();
    final temExe = arquivoExe != null && arquivoExe.existsSync() && arquivoExe.lengthSync() > 0;
    final tamanhoExe = temExe ? arquivoExe.lengthSync() : 0;

    final arquivoZip = obterArquivoZipWindows();
    final temZip = arquivoZip != null && arquivoZip.existsSync() && arquivoZip.lengthSync() > 0;
    final tamanhoZip = temZip ? arquivoZip.lengthSync() : 0;

    final novidade = ChangelogService.obterUltimaVersao(AtualizacaoService.versaoAtual) ??
        ChangelogService.obterUltimaVersao();

    final basePayload = <String, dynamic>{
      'sucesso': true,
      'versao': AtualizacaoService.versaoAtual,
      'build': AtualizacaoService.buildAtual,
      'temApk': temApk,
      'tamanhoBytes': tamanho,
      'nomeArquivo': 'Nous_Android_v${AtualizacaoService.versaoAtual}.apk',
      'temExe': temExe,
      'tamanhoExeBytes': tamanhoExe,
      'nomeArquivoExe': 'Nous_Instalador_v${AtualizacaoService.versaoAtual}_Versao_Teste.exe',
      'temZip': temZip,
      'tamanhoZipBytes': tamanhoZip,
      'nomeArquivoZip': 'Nous_Windows_v${AtualizacaoService.versaoAtual}.zip',
      'alteracoes': novidade?.alteracoes ?? <String>[],
    };
    final cpfBalcao = (pdvProvider?.cpfAtual ?? '').replaceAll(RegExp(r'\D'), '');
    final payloadFinal = cpfBalcao.length == 11
        ? await AssinaturaRedeService.assinarPayload(basePayload, cpfBalcao)
        : basePayload;

    request.response
      ..statusCode = HttpStatus.ok
      ..headers.contentType = ContentType.json
      ..write(jsonEncode(payloadFinal));
    await request.response.close();
  }

  static Future<void> _atenderDownloadApk(HttpRequest request) async {
    final arquivoApk = obterArquivoApk();
    await _enviarArquivoInstalador(
      request,
      arquivo: arquivoApk,
      contentType: ContentType('application', 'vnd.android.package-archive'),
      nomeDownload: 'Nous_Android_v${AtualizacaoService.versaoAtual}.apk',
      mensagemAusente: 'Arquivo APK não encontrado em dist/',
      rotuloLog: 'APK',
    );
  }

  static Future<void> _atenderDownloadExe(HttpRequest request) async {
    final arquivoExe = obterArquivoExe();
    await _enviarArquivoInstalador(
      request,
      arquivo: arquivoExe,
      contentType: ContentType('application', 'octet-stream'),
      nomeDownload: 'Nous_Instalador_v${AtualizacaoService.versaoAtual}_Versao_Teste.exe',
      mensagemAusente: 'Instalador Windows (.exe) não encontrado para distribuição.',
      rotuloLog: 'EXE',
    );
  }

  static Future<void> _atenderDownloadZip(HttpRequest request) async {
    final arquivoZip = obterArquivoZipWindows();
    await _enviarArquivoInstalador(
      request,
      arquivo: arquivoZip,
      contentType: ContentType('application', 'zip'),
      nomeDownload: 'Nous_Windows_v${AtualizacaoService.versaoAtual}.zip',
      mensagemAusente: 'Pacote Windows (.zip) não encontrado para distribuição.',
      rotuloLog: 'ZIP',
    );
  }

  static Future<void> _enviarArquivoInstalador(
    HttpRequest request, {
    required File? arquivo,
    required ContentType contentType,
    required String nomeDownload,
    required String mensagemAusente,
    required String rotuloLog,
  }) async {
    if (arquivo == null || !arquivo.existsSync()) {
      request.response
        ..statusCode = HttpStatus.notFound
        ..headers.contentType = ContentType.json
        ..write(jsonEncode({
          'sucesso': false,
          'mensagem': mensagemAusente,
        }));
      await request.response.close();
      return;
    }

    try {
      request.response.headers.contentType = contentType;
      request.response.headers.set(
        'Content-Disposition',
        'attachment; filename="$nomeDownload"',
      );
      request.response.headers.contentLength = arquivo.lengthSync();
      await request.response.addStream(arquivo.openRead());
      await request.response.close();
      debugPrint('[ManipuladorMidiaServidor] $rotuloLog transmitido com sucesso via Wi-Fi!');
    } catch (e) {
      debugPrint('[ManipuladorMidiaServidor] Erro ao servir $rotuloLog: $e');
      try {
        request.response.statusCode = HttpStatus.internalServerError;
      } catch (_) {}
      try {
        await request.response.close();
      } catch (_) {}
    }
  }

  /// Localiza o arquivo binário do APK Android correspondente à versão atual no armazenamento local.
  static File? obterArquivoApk() => _obterArquivoInstalador(
        extensao: 'apk',
        prefixoNome: 'Nous_Android',
      );

  /// Localiza o instalador Windows (.exe) correspondente à versão atual no armazenamento local.
  static File? obterArquivoExe() => _obterArquivoInstalador(
        extensao: 'exe',
        prefixoNome: 'Nous_Instalador',
        buscarEmDownloadsAndroid: true,
      );

  /// Localiza o pacote leve Windows (.zip) para atualização automática in-app.
  static File? obterArquivoZipWindows() {
    try {
      final pastaExe = File(Platform.resolvedExecutable).parent.path;
      final versao = AtualizacaoService.versaoAtual;
      final nomePadrao = 'Nous_Windows_v$versao.zip';

      final caminhos = [
        '$pastaExe/dist/$nomePadrao',
        '$pastaExe/$nomePadrao',
        'dist/$nomePadrao',
        '${Directory.current.path}/dist/$nomePadrao',
        'D:/Nous/nous/dist/$nomePadrao',
      ];

      for (final c in caminhos) {
        try {
          final f = File(c);
          if (f.existsSync() && f.lengthSync() > 0) {
            return f;
          }
        } catch (_) {}
      }
    } catch (_) {}
    return null;
  }

  static File? _obterArquivoInstalador({
    required String extensao,
    required String prefixoNome,
    bool buscarEmDownloadsAndroid = false,
  }) {
    try {
      final pastaExe = File(Platform.resolvedExecutable).parent.path;
      final versao = AtualizacaoService.versaoAtual;
      final nomePadrao = '${prefixoNome}_v${versao}_Versao_Teste.$extensao';

      final caminhos = [
        '$pastaExe/dist/$nomePadrao',
        '$pastaExe/$nomePadrao',
        'dist/$nomePadrao',
        '${Directory.current.path}/dist/$nomePadrao',
        'D:/Nous/nous/dist/$nomePadrao',
        if (buscarEmDownloadsAndroid && Platform.isAndroid) ...[
          '/storage/emulated/0/Download/$nomePadrao',
          '/storage/emulated/0/Download/Nous/$nomePadrao',
        ],
      ];

      for (final c in caminhos) {
        try {
          final f = File(c);
          if (f.existsSync() && f.lengthSync() > 0) {
            return f;
          }
        } catch (_) {}
      }

      final pastas = [
        Directory('$pastaExe/dist'),
        Directory(pastaExe),
        Directory('dist'),
        Directory('${Directory.current.path}/dist'),
        Directory('D:/Nous/nous/dist'),
        if (buscarEmDownloadsAndroid && Platform.isAndroid) ...[
          Directory('/storage/emulated/0/Download/Nous'),
          Directory('/storage/emulated/0/Download'),
        ],
      ];

      for (final comVersaoExata in [true, false]) {
        for (final pasta in pastas) {
          try {
            if (!pasta.existsSync()) continue;
            final arquivos = pasta
                .listSync()
                .whereType<File>()
                .where((f) {
                  final caminhoLower = f.path.toLowerCase();
                  if (!caminhoLower.endsWith('.$extensao') || f.lengthSync() <= 0) {
                    return false;
                  }
                  if (buscarEmDownloadsAndroid &&
                      Platform.isAndroid &&
                      !caminhoLower.contains('nous')) {
                    return false;
                  }
                  return !comVersaoExata || f.path.contains('v$versao');
                })
                .toList();
            if (arquivos.isNotEmpty) {
              arquivos.sort((a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()));
              return arquivos.first;
            }
          } catch (_) {}
        }
      }

      debugPrint(
        '[ManipuladorMidiaServidor] Nenhum arquivo .$extensao encontrado para distribuição.',
      );
    } catch (e) {
      debugPrint('[ManipuladorMidiaServidor] Erro ao buscar .$extensao: $e');
    }
    return null;
  }
}
