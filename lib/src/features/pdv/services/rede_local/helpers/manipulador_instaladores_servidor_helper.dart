import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:nous/src/core/services/assinatura_rede_service.dart';
import 'package:nous/src/core/services/atualizacao_service.dart';
import 'package:nous/src/core/services/changelog_service.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';

/// Helper para atender rotas de versão e download de instaladores (`.apk`, `.exe`, `.zip`)
/// no servidor HTTP local da rede Wi-Fi.
class ManipuladorInstaladoresServidorHelper {
  ManipuladorInstaladoresServidorHelper._();

  static Future<void> atenderVersao(
    HttpRequest request, {
    PdvProvider? pdvProvider,
  }) async {
    final arquivoApk = obterArquivoApk();
    final temApk = arquivoApk != null &&
        arquivoApk.existsSync() &&
        arquivoApk.lengthSync() > 0;
    final tamanho = temApk ? arquivoApk.lengthSync() : 0;

    final arquivoExe = obterArquivoExe();
    final temExe = arquivoExe != null &&
        arquivoExe.existsSync() &&
        arquivoExe.lengthSync() > 0;
    final tamanhoExe = temExe ? arquivoExe.lengthSync() : 0;

    final arquivoZip = obterArquivoZipWindows();
    final temZip = arquivoZip != null &&
        arquivoZip.existsSync() &&
        arquivoZip.lengthSync() > 0;
    final tamanhoZip = temZip ? arquivoZip.lengthSync() : 0;

    final novidade =
        ChangelogService.obterUltimaVersao(AtualizacaoService.versaoAtual) ??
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
      'nomeArquivoExe':
          'Nous_Instalador_v${AtualizacaoService.versaoAtual}_Versao_Teste.exe',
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

  static Future<void> atenderDownloadApk(HttpRequest request) async {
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

  static Future<void> atenderDownloadExe(HttpRequest request) async {
    final arquivoExe = obterArquivoExe();
    await _enviarArquivoInstalador(
      request,
      arquivo: arquivoExe,
      contentType: ContentType('application', 'octet-stream'),
      nomeDownload:
          'Nous_Instalador_v${AtualizacaoService.versaoAtual}_Versao_Teste.exe',
      mensagemAusente:
          'Instalador Windows (.exe) não encontrado para distribuição.',
      rotuloLog: 'EXE',
    );
  }

  static Future<void> atenderDownloadZip(HttpRequest request) async {
    final arquivoZip = obterArquivoZipWindows();
    await _enviarArquivoInstalador(
      request,
      arquivo: arquivoZip,
      contentType: ContentType('application', 'zip'),
      nomeDownload: 'Nous_Windows_v${AtualizacaoService.versaoAtual}.zip',
      mensagemAusente:
          'Pacote Windows (.zip) não encontrado para distribuição.',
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
      debugPrint(
        '[ManipuladorMidiaServidor] $rotuloLog transmitido com sucesso via Wi-Fi!',
      );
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

  /// Localiza o arquivo binário do APK Android correspondente à versão atual.
  static File? obterArquivoApk() => _obterArquivoInstalador(
        extensao: 'apk',
        prefixoNome: 'Nous_Android',
      );

  /// Localiza o instalador Windows (.exe) correspondente à versão atual.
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
            final arquivos = pasta.listSync().whereType<File>().where((f) {
              final caminhoLower = f.path.toLowerCase();
              if (!caminhoLower.endsWith('.$extensao') ||
                  f.lengthSync() <= 0) {
                return false;
              }
              if (buscarEmDownloadsAndroid &&
                  Platform.isAndroid &&
                  !caminhoLower.contains('nous')) {
                return false;
              }
              return !comVersaoExata || f.path.contains('v$versao');
            }).toList();
            if (arquivos.isNotEmpty) {
              arquivos.sort(
                (a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()),
              );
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
