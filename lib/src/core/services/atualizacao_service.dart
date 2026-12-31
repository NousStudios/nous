import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:nous/src/core/services/changelog_service.dart';
import 'package:nous/src/core/services/helpers/atualizador_windows_helper.dart';
import 'package:nous/src/core/services/navigator_key_service.dart';
import 'package:nous/src/core/services/sessao_retorno_service.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/services/rede_local/servidor_rede_local.dart';

class InfoAtualizacao {
  final String versao;
  final String nomeVersao;
  final String descricao;
  final String urlDownload;
  final DateTime? dataPublicacao;
  final List<String> alteracoes;

  const InfoAtualizacao({
    required this.versao,
    required this.nomeVersao,
    required this.descricao,
    required this.urlDownload,
    this.dataPublicacao,
    this.alteracoes = const [],
  });
}

class AtualizacaoService {
  static String versaoAtual = '1.2.25';
  static int buildAtual = 227;

  /// Inicializa a identificação da versão do aplicativo.
  /// No Android, consulta dinamicamente a versão real instalada no sistema operacional via MethodChannel.
  static Future<void> inicializar() async {
    try {
      await ChangelogService.inicializar();
    } catch (_) {}

    if (Platform.isAndroid) {
      try {
        final dados = await const MethodChannel('com.nous.app/instalador')
            .invokeMethod<Map<dynamic, dynamic>>('obterVersaoApp');
        if (dados != null) {
          final v = dados['versao'] as String?;
          final b = dados['build'] as int?;
          if (v != null && v.isNotEmpty) {
            versaoAtual = v.replaceAll('v', '').trim();
          }
          if (b != null && b > 0) {
            buildAtual = b;
          }
          debugPrint(
            '[AtualizacaoService] Versão nativa Android identificada: v$versaoAtual (Build $buildAtual)',
          );
        }
      } catch (e) {
        debugPrint('[AtualizacaoService] Não foi possível obter versão nativa: $e');
      }
    }
  }

  static final ValueNotifier<bool> temAtualizacao = ValueNotifier<bool>(false);
  static final ValueNotifier<bool> verificando = ValueNotifier<bool>(false);
  static final ValueNotifier<bool> baixando = ValueNotifier<bool>(false);
  static final ValueNotifier<double?> progressoDownload =
      ValueNotifier<double?>(null);
  static final ValueNotifier<InfoAtualizacao?> infoAtualizacao =
      ValueNotifier<InfoAtualizacao?>(null);
  static final ValueNotifier<DateTime?> ultimaVerificacao =
      ValueNotifier<DateTime?>(null);
  static final ValueNotifier<String?> mensagemStatus =
      ValueNotifier<String?>(null);

  static Timer? _timerMonitoramento;
  static AppLifecycleListener? _cicloVidaListener;

  /// Inicia o monitoramento ativo de atualizações:
  /// 1. Consulta periódica leve (a cada 3 minutos) enquanto o app estiver aberto.
  /// 2. Verificação imediata sempre que o usuário retornar ao app (onResume / foco).
  static void iniciarMonitoramentoContinuo({
    Duration intervalo = const Duration(minutes: 3),
  }) {
    _timerMonitoramento?.cancel();
    _timerMonitoramento = Timer.periodic(intervalo, (_) {
      verificarAtualizacao(silencioso: true);
    });

    _cicloVidaListener?.dispose();
    try {
      _cicloVidaListener = AppLifecycleListener(
        onResume: () {
          debugPrint(
            '[AtualizacaoService] App retornou a primeiro plano. Checando se há novas releases...',
          );
          verificarAtualizacao(silencioso: true);
        },
      );
    } catch (_) {}
  }

  /// Cancela o monitoramento periódico de atualizações.
  static void pararMonitoramentoContinuo() {
    _timerMonitoramento?.cancel();
    _timerMonitoramento = null;
    _cicloVidaListener?.dispose();
    _cicloVidaListener = null;
  }

  /// Extrai o número do build a partir do nome da release (ex: "Nous v1.1.63 (Build 165)")
  /// ou do corpo da release. Retorna null se não encontrar.
  static int? extrairBuildRelease(String nome, String corpo) {
    final regBuild = RegExp(r'build\s*(\d+)', caseSensitive: false);
    final matchNome = regBuild.firstMatch(nome);
    if (matchNome != null) {
      return int.tryParse(matchNome.group(1) ?? '');
    }
    final matchCorpo = regBuild.firstMatch(corpo);
    if (matchCorpo != null) {
      return int.tryParse(matchCorpo.group(1) ?? '');
    }
    return null;
  }

  /// Verifica se uma versão ou build remota é estritamente mais recente que a local.
  static bool ehMaisRecente({
    required String versaoRemota,
    required String versaoLocal,
    int? buildRemoto,
    int? buildLocal,
  }) {
    final vMaior = versaoMaior(versaoRemota, versaoLocal);
    if (vMaior) return true;

    // Se as versões semver forem iguais (ou a remota não for menor), confere o build
    final vMenor = versaoMaior(versaoLocal, versaoRemota);
    if (!vMenor && buildRemoto != null && buildLocal != null) {
      return buildRemoto > buildLocal;
    }

    return false;
  }

  /// Verifica se há atualizações disponíveis no repositório oficial do Nous.
  /// Operação segura, assíncrona e tolerante a falta de conexão com a internet.
  static Future<bool> verificarAtualizacao({bool silencioso = false}) async {
    if (verificando.value) return temAtualizacao.value;

    verificando.value = true;
    mensagemStatus.value = 'Verificando atualizações...';

    HttpClient? client;
    try {
      client = HttpClient()
        ..connectionTimeout = const Duration(seconds: 10);

      final uri = Uri.parse(
        'https://api.github.com/repos/NousStudios/nous/releases/latest',
      );
      final request = await client.getUrl(uri).timeout(const Duration(seconds: 10));
      request.headers.set('User-Agent', 'Nous-App');
      request.headers.set('Accept', 'application/vnd.github.v3+json');

      final response = await request.close().timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final corpo = await response
            .transform(utf8.decoder)
            .join()
            .timeout(const Duration(seconds: 10));
        final json = jsonDecode(corpo) as Map<String, dynamic>;

        final tagName =
            (json['tag_name'] as String? ?? '').replaceAll('v', '').trim();
        final nome = json['name'] as String? ?? 'Nova versão disponível';
        final corpoDesc = json['body'] as String? ?? '';
        final htmlUrl = json['html_url'] as String? ??
            'https://github.com/NousStudios/nous/releases';
        final urlDownload = _extrairUrlDownloadRelease(json, htmlUrl);
        final dataStr = json['published_at'] as String?;
        final dataPub = dataStr != null ? DateTime.tryParse(dataStr) : null;
        final buildRemoto = extrairBuildRelease(nome, corpoDesc);

        return _processarResultadoVersao(
          tagName: tagName,
          nome: nome,
          corpoDesc: corpoDesc,
          urlDownload: urlDownload,
          dataPub: dataPub,
          buildRemoto: buildRemoto,
        );
      } else {
        // Fallback sem limite de API (60 req/h): consulta o redirect web público
        // de releases/latest quando a API REST retornar 403/429 ou indisponibilidade.
        final fallback = await _verificarViaWebRedirect(client);
        if (fallback != null) {
          return fallback;
        }
        if (!_temAtualizacaoLocal) {
          temAtualizacao.value = false;
          mensagemStatus.value =
              'Não foi possível consultar atualizações no GitHub (HTTP ${response.statusCode}).';
        }
        ultimaVerificacao.value = DateTime.now();
        verificando.value = false;
        return false;
      }
    } catch (_) {
      // Tenta fallback web antes de concluir que está offline
      HttpClient? clientFallback;
      try {
        clientFallback = HttpClient()
          ..connectionTimeout = const Duration(seconds: 10);
        final fallback = await _verificarViaWebRedirect(clientFallback);
        if (fallback != null) {
          return fallback;
        }
      } catch (_) {
      } finally {
        clientFallback?.close(force: true);
      }

      if (!_temAtualizacaoLocal && !silencioso) {
        mensagemStatus.value =
            'Não foi possível conectar ao servidor de atualizações. Você pode continuar trabalhando normalmente offline.';
      }
      verificando.value = false;
      return false;
    } finally {
      client?.close(force: true);
    }
  }

  static bool _processarResultadoVersao({
    required String tagName,
    required String nome,
    required String corpoDesc,
    required String urlDownload,
    DateTime? dataPub,
    int? buildRemoto,
  }) {
    final novaVersaoDisponivel = ehMaisRecente(
      versaoRemota: tagName,
      versaoLocal: versaoAtual,
      buildRemoto: buildRemoto,
      buildLocal: buildAtual,
    );

    if (tagName.isNotEmpty && novaVersaoDisponivel) {
      final novidadeExata = ChangelogService.obterPorVersaoExata(tagName);
      final alteracoes =
          (novidadeExata != null && novidadeExata.alteracoes.isNotEmpty)
              ? novidadeExata.alteracoes
              : ChangelogService.sanitizarMarkdownParaUsuario(corpoDesc);

      infoAtualizacao.value = InfoAtualizacao(
        versao: tagName,
        nomeVersao: nome,
        descricao: corpoDesc,
        urlDownload: urlDownload,
        dataPublicacao: dataPub,
        alteracoes: alteracoes,
      );
      temAtualizacao.value = true;
      mensagemStatus.value = 'Nova versão v$tagName disponível para download!';
      ultimaVerificacao.value = DateTime.now();
      verificando.value = false;
      return true;
    }

    if (!_temAtualizacaoLocal) {
      infoAtualizacao.value = null;
      temAtualizacao.value = false;
      mensagemStatus.value =
          'O Nous já está na versão mais recente (v$versaoAtual).';
    }
    ultimaVerificacao.value = DateTime.now();
    verificando.value = false;
    return false;
  }

  /// Extrai a tag semver (sem prefixo 'v') de uma URL de release do GitHub.
  static String? extrairTagDeUrlRelease(String? location) {
    if (location == null || location.trim().isEmpty) return null;
    final match = RegExp(r'/releases/tag/v?([0-9]+\.[0-9]+\.[0-9]+)')
        .firstMatch(location.trim());
    return match?.group(1);
  }

  /// Monta a URL direta do binário oficial na release do GitHub para a [tag].
  static String montarUrlDownloadDiretoPorTag(
    String tag, {
    bool? isWindows,
    bool? pastaProtegida,
  }) {
    final limpa = tag.replaceAll('v', '').trim();
    final win = isWindows ?? Platform.isWindows;
    if (win) {
      final protegida = pastaProtegida ??
          AtualizadorWindowsHelper.estaEmPastaProtegida(
            File(Platform.resolvedExecutable).parent.path,
          );
      if (protegida) {
        return 'https://github.com/NousStudios/nous/releases/download/v$limpa/Nous_Instalador_v${limpa}_Versao_Teste.exe';
      }
      return 'https://github.com/NousStudios/nous/releases/download/v$limpa/Nous_Windows_v$limpa.zip';
    }
    return 'https://github.com/NousStudios/nous/releases/download/v$limpa/Nous_Android_v${limpa}_Versao_Teste.apk';
  }

  static Future<bool?> _verificarViaWebRedirect(HttpClient client) async {
    try {
      final uriWeb = Uri.parse(
        'https://github.com/NousStudios/nous/releases/latest',
      );
      final req = await client.openUrl('HEAD', uriWeb);
      req.followRedirects = false;
      req.headers.set('User-Agent', 'Nous-App');
      final res = await req.close();
      await res.drain<void>();

      final location = res.headers.value('location');
      final tagName = extrairTagDeUrlRelease(location);
      if (tagName == null || tagName.isEmpty) return null;

      return _processarResultadoVersao(
        tagName: tagName,
        nome: 'Nous v$tagName',
        corpoDesc: '',
        urlDownload: montarUrlDownloadDiretoPorTag(tagName),
      );
    } catch (_) {
      return null;
    }
  }

  static bool get _temAtualizacaoLocal {
    final url = infoAtualizacao.value?.urlDownload ?? '';
    return url.contains('/api/download_apk') ||
        url.contains('/api/download_exe') ||
        url.contains('/api/download_zip');
  }

  /// Seleciona o pacote ideal (.zip transparente ou .exe/.apk tradicional) na release do GitHub.
  static String _extrairUrlDownloadRelease(
    Map<String, dynamic> json,
    String fallbackUrl,
  ) {
    final assets = json['assets'];
    if (assets is! List) return fallbackUrl;

    if (Platform.isWindows) {
      // Verifica se o aplicativo está instalado em diretório protegido (ex: C:\Program Files)
      // Se estiver em diretório protegido, prioriza o instalador oficial .exe com elevação nativa (UAC)
      // Se estiver em pasta gravável (ex: AppData, Desktop ou portátil), prioriza o .zip transparente
      final exeAtual = Platform.resolvedExecutable;
      final dirApp = File(exeAtual).parent.path;
      final estaEmPastaProtegida = AtualizadorWindowsHelper.estaEmPastaProtegida(dirApp);

      if (estaEmPastaProtegida) {
        // Prioridade 1 para Program Files: Instalador .exe (UAC nativo garantido)
        for (final item in assets) {
          if (item is! Map) continue;
          final nome = (item['name'] as String? ?? '').toLowerCase();
          final downloadUrl = item['browser_download_url'] as String? ?? '';
          if (nome.endsWith('.exe') && downloadUrl.isNotEmpty) {
            return downloadUrl;
          }
        }
        for (final item in assets) {
          if (item is! Map) continue;
          final nome = (item['name'] as String? ?? '').toLowerCase();
          final downloadUrl = item['browser_download_url'] as String? ?? '';
          if (nome.endsWith('.zip') && downloadUrl.isNotEmpty) {
            return downloadUrl;
          }
        }
      } else {
        // Prioridade 1 para pastas livres: pacote .zip transparente
        for (final item in assets) {
          if (item is! Map) continue;
          final nome = (item['name'] as String? ?? '').toLowerCase();
          final downloadUrl = item['browser_download_url'] as String? ?? '';
          if (nome.endsWith('.zip') && downloadUrl.isNotEmpty) {
            return downloadUrl;
          }
        }
        for (final item in assets) {
          if (item is! Map) continue;
          final nome = (item['name'] as String? ?? '').toLowerCase();
          final downloadUrl = item['browser_download_url'] as String? ?? '';
          if (nome.endsWith('.exe') && downloadUrl.isNotEmpty) {
            return downloadUrl;
          }
        }
      }
    } else {
      // Android: busca arquivo .apk
      for (final item in assets) {
        if (item is! Map) continue;
        final nome = (item['name'] as String? ?? '').toLowerCase();
        final downloadUrl = item['browser_download_url'] as String? ?? '';
        if (nome.endsWith('.apk') && downloadUrl.isNotEmpty) {
          return downloadUrl;
        }
      }
    }
    return fallbackUrl;
  }

  /// Tenta salvar o estado e tela do operador antes de reiniciar o aplicativo para atualização
  static Future<void> _salvarEstadoSessaoAtualSePossivel() async {
    try {
      final context = NavigatorKeyService.navigatorKey.currentContext;
      if (context != null) {
        final auth = Provider.of<AuthProvider>(context, listen: false);
        final pdv = Provider.of<PdvProvider>(context, listen: false);
        final lojaId = ServidorRedeLocal().lojaAtiva?.id ??
            (pdv.lojas.length == 1 ? pdv.lojas.first.id : null);
        final sessao = SessaoRetorno(
          cpf: auth.cpf,
          modoVisitante: auth.modoVisitante,
          lojaId: lojaId,
        );
        await SessaoRetornoService.salvarSessao(sessao);
      }
    } catch (e) {
      debugPrint('[AtualizacaoService] Não foi possível salvar sessão transitória: $e');
    }
  }

  /// Compara duas versões em formato semver (ex: 1.0.1 > 1.0.0)
  static bool versaoMaior(String remota, String local) {
    try {
      final partesRemota = remota.split('.').map((e) => int.tryParse(e) ?? 0).toList();
      final partesLocal = local.split('.').map((e) => int.tryParse(e) ?? 0).toList();

      for (var i = 0; i < 3; i++) {
        final r = i < partesRemota.length ? partesRemota[i] : 0;
        final l = i < partesLocal.length ? partesLocal[i] : 0;
        if (r > l) return true;
        if (r < l) return false;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  /// Baixa o pacote de atualização in-app com cálculo de progresso
  /// e aciona a instalação nativa do sistema sem precisar sair do aplicativo.
  static Future<void> baixarEInstalarAtualizacao(String url) async {
    if (baixando.value) return;

    final urlLower = url.toLowerCase();
    final ehDownloadDireto = urlLower.contains('/api/download_') ||
        urlLower.endsWith('.apk') ||
        urlLower.endsWith('.exe') ||
        urlLower.endsWith('.zip');
    if (!ehDownloadDireto) {
      abrirPaginaDownload(url);
      return;
    }

    baixando.value = true;
    progressoDownload.value = 0.0;
    mensagemStatus.value = 'Iniciando download da atualização...';

    try {
      final dirTemp = await getTemporaryDirectory();
      final String extensao;
      if (urlLower.endsWith('.zip') || urlLower.contains('/api/download_zip')) {
        extensao = 'zip';
      } else if (Platform.isWindows) {
        extensao = 'exe';
      } else {
        extensao = 'apk';
      }

      final arquivoDestino = File('${dirTemp.path}/nous_atualizacao.$extensao');
      final arquivoParcial = File('${arquivoDestino.path}.part');

      Object? ultimoErro;
      bool downloadConcluido = false;
      const maxTentativas = 3;

      for (var tentativa = 1; tentativa <= maxTentativas; tentativa++) {
        HttpClient? client;
        IOSink? sink;
        try {
          if (tentativa > 1) {
            progressoDownload.value = 0.0;
            mensagemStatus.value =
                'Reconectando para concluir download ($tentativa/$maxTentativas)...';
            await Future<void>.delayed(Duration(milliseconds: 600 * tentativa));
          }

          client = HttpClient()
            ..connectionTimeout = const Duration(seconds: 12)
            ..idleTimeout = const Duration(seconds: 30);
          final req = await client.getUrl(Uri.parse(url));
          req.headers.set(
            HttpHeaders.userAgentHeader,
            'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36 NousApp/$versaoAtual',
          );
          req.headers.set(HttpHeaders.acceptHeader, '*/*');
          req.headers.set(HttpHeaders.acceptEncodingHeader, 'identity');

          final resp = await req.close();

          if (resp.statusCode == HttpStatus.tooManyRequests) {
            final retryHeader = resp.headers.value('retry-after');
            final esperaSegundos =
                int.tryParse(retryHeader ?? '') ?? (tentativa * 2 + 1);

            if (tentativa < maxTentativas) {
              mensagemStatus.value =
                  'Servidor com alto tráfego (HTTP 429). Aguardando ${esperaSegundos}s para tentar novamente...';
              await Future<void>.delayed(Duration(seconds: esperaSegundos));
              continue;
            } else {
              if (!url.contains('/api/download_apk') &&
                  !url.contains('/api/download_exe')) {
                mensagemStatus.value =
                    'Limite de requisições atingido (HTTP 429). Abrindo download no navegador...';
                abrirPaginaDownload(url);
                return;
              } else {
                throw Exception(
                  'O balcão local está ocupado com muitas requisições no momento. Aguarde alguns instantes e tente novamente.',
                );
              }
            }
          }

          if (resp.statusCode != HttpStatus.ok) {
            if (resp.statusCode == HttpStatus.notFound) {
              throw Exception(
                'Instalador não encontrado no servidor de atualização (HTTP 404).',
              );
            } else if (resp.statusCode == HttpStatus.forbidden) {
              throw Exception(
                'Acesso ao arquivo de atualização restrito pelo servidor (HTTP 403).',
              );
            } else {
              throw Exception('Servidor retornou status HTTP ${resp.statusCode}');
            }
          }

          final contentLength = resp.contentLength;
          if (arquivoParcial.existsSync()) {
            try {
              arquivoParcial.deleteSync();
            } catch (_) {}
          }

          sink = arquivoParcial.openWrite();
          int baixados = 0;

          await for (final chunk in resp) {
            sink.add(chunk);
            baixados += chunk.length;
            if (contentLength > 0) {
              progressoDownload.value =
                  (baixados / contentLength).clamp(0.0, 1.0);
            }
          }

          await sink.flush();
          await sink.close();
          sink = null;

          if (baixados <= 0 ||
              (contentLength > 0 && baixados != contentLength)) {
            throw Exception(
              'Download incompleto ($baixados de $contentLength bytes).',
            );
          }

          if (arquivoDestino.existsSync()) {
            try {
              arquivoDestino.deleteSync();
            } catch (_) {}
          }
          await arquivoParcial.rename(arquivoDestino.path);
          downloadConcluido = true;
          break;
        } catch (e) {
          ultimoErro = e;
          try {
            await sink?.close();
          } catch (_) {}
          if (arquivoParcial.existsSync()) {
            try {
              arquivoParcial.deleteSync();
            } catch (_) {}
          }
        } finally {
          client?.close(force: true);
        }
      }

      if (!downloadConcluido) {
        throw ultimoErro ?? Exception('Falha ao baixar arquivo de atualização.');
      }

      progressoDownload.value = 1.0;

      if (Platform.isAndroid) {
        mensagemStatus.value = 'Download concluído! Iniciando instalador...';
        await const MethodChannel('com.nous.app/instalador').invokeMethod(
          'instalarApk',
          {'caminho': arquivoDestino.path},
        );
      } else if (Platform.isWindows) {
        if (extensao == 'zip') {
          mensagemStatus.value = 'Instalando atualização e reiniciando o Nous...';
          await _salvarEstadoSessaoAtualSePossivel();
          final dirStaging = '${dirTemp.path}/nous_update_staging';
          final extraiu = await AtualizadorWindowsHelper.extrairPacoteZip(
            caminhoZip: arquivoDestino.path,
            pastaDestino: dirStaging,
          );
          if (!extraiu) {
            throw Exception('Não foi possível descompactar o pacote de atualização.');
          }
          await AtualizadorWindowsHelper.aplicarAtualizacaoEReiniciar(
            pastaStaging: dirStaging,
            caminhoZip: arquivoDestino.path,
          );
        } else {
          // Executa o instalador executável .exe salvando a sessão e fechando para aplicar
          mensagemStatus.value = 'Iniciando instalador da atualização...';
          await _salvarEstadoSessaoAtualSePossivel();
          await AtualizadorWindowsHelper.executarInstaladorExe(arquivoDestino.path);
        }
      }
    } on PlatformException catch (e) {
      final detalhe = e.message ?? 'Código ${e.code}';
      mensagemStatus.value = 'Erro ao iniciar instalador no aparelho ($detalhe).';
      debugPrint('[AtualizacaoService] Erro nativo ao instalar: ${e.message}');
    } catch (e) {
      final msgLimpa = e.toString().replaceFirst('Exception: ', '').trim();
      mensagemStatus.value = 'Erro ao baixar atualização: $msgLimpa';
      debugPrint('[AtualizacaoService] Erro ao baixar e instalar: $msgLimpa');
    } finally {
      baixando.value = false;
      progressoDownload.value = null;
    }
  }

  /// Abre a página de download no navegador padrão caso necessário como fallback
  static void abrirPaginaDownload(String url) {
    try {
      if (Platform.isWindows) {
        Process.run('cmd', ['/c', 'start', '', url]);
      } else if (Platform.isAndroid) {
        const MethodChannel('com.nous.app/instalador')
            .invokeMethod('abrirUrl', {'url': url});
      } else if (Platform.isLinux) {
        Process.run('xdg-open', [url]);
      } else if (Platform.isMacOS) {
        Process.run('open', [url]);
      }
    } catch (_) {}
  }
}
