import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Estados possíveis do túnel público Cloudflare gerenciado pelo Nous.
enum EstadoTunelCloudflare {
  desligado,
  baixando,
  conectando,
  ativo,
  erro,
}

/// Gerencia o processo `cloudflared.exe` no Windows para expor o servidor
/// local do balcão na internet sem exigir instalação manual.
class TunelCloudflareService {
  TunelCloudflareService._();

  static final TunelCloudflareService instancia = TunelCloudflareService._();

  static const String urlDownloadWindows =
      'https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-windows-amd64.exe';
  static const String _prefTokenKey = 'nous_cloudflare_tunnel_token';
  static const String _prefDominioFixoKey = 'nous_cloudflare_dominio_fixo';

  static final RegExp _regexTryCloudflare = RegExp(
    r'https://[a-zA-Z0-9-]+\.trycloudflare\.com',
  );

  final ValueNotifier<EstadoTunelCloudflare> estado = ValueNotifier(
    EstadoTunelCloudflare.desligado,
  );
  final ValueNotifier<String?> urlPublica = ValueNotifier(null);
  final ValueNotifier<String?> erroMensagem = ValueNotifier(null);
  final ValueNotifier<double?> progressoDownload = ValueNotifier(null);
  final ValueNotifier<bool> dnsPronto = ValueNotifier(false);

  Process? _processo;
  StreamSubscription<String>? _subStdout;
  StreamSubscription<String>? _subStderr;
  Completer<String?>? _aguardandoUrl;
  String? _urlDetectada;
  bool _conexaoRegistrada = false;
  bool _encerrandoIntencionalmente = false;
  bool _iniciando = false;

  /// Indica se a plataforma atual suporta hospedar o binário `cloudflared`.
  static bool get plataformaSuportada => Platform.isWindows;

  /// Extrai uma URL `trycloudflare.com` de uma linha de log do `cloudflared`.
  static String? extrairUrlTryCloudflare(String linha) {
    final match = _regexTryCloudflare.firstMatch(linha);
    return match?.group(0);
  }

  /// Normaliza um domínio fixo informado pelo usuário para uso em links HTTPS,
  /// removendo `/catalogo` ou `/cardapio` finais para evitar duplicação.
  static String normalizarDominioFixo(String raw) {
    var texto = raw.trim();
    if (texto.isEmpty) return '';
    if (!texto.startsWith('http://') && !texto.startsWith('https://')) {
      texto = 'https://$texto';
    }
    while (texto.endsWith('/')) {
      texto = texto.substring(0, texto.length - 1);
    }
    for (final sufixo in ['/catalogo', '/cardapio']) {
      if (texto.toLowerCase().endsWith(sufixo)) {
        texto = texto.substring(0, texto.length - sufixo.length);
      }
    }
    return texto;
  }

  /// Extrai o token `eyJ...` mesmo se o usuário colar o comando completo
  /// copiado do painel da Cloudflare (ex.: `cloudflared.exe service install eyJ...`).
  static String extrairTokenCloudflare(String raw) {
    final limpo = raw.trim();
    if (limpo.isEmpty) return '';
    final partes = limpo.split(RegExp(r'\s+'));
    for (final parte in partes.reversed) {
      if (parte.startsWith('eyJ') && parte.length > 20) {
        return parte;
      }
    }
    return limpo;
  }

  /// Valida formato básico de token Cloudflare (sem espaços ou quebras de linha).
  static bool validarTokenCloudflare(String token) {
    final limpo = extrairTokenCloudflare(token);
    if (limpo.isEmpty) return false;
    return !RegExp(r'\s').hasMatch(limpo);
  }

  static String _chaveToken(String? lojaId) {
    final id = (lojaId ?? '').trim();
    return id.isEmpty ? _prefTokenKey : '${_prefTokenKey}_$id';
  }

  static String _chaveDominio(String? lojaId) {
    final id = (lojaId ?? '').trim();
    return id.isEmpty ? _prefDominioFixoKey : '${_prefDominioFixoKey}_$id';
  }

  /// Carrega token e domínio fixo salvos localmente (isolados por [lojaId]).
  Future<({String token, String dominioFixo})> carregarConfiguracao({
    String? lojaId,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    return (
      token: prefs.getString(_chaveToken(lojaId)) ?? '',
      dominioFixo: prefs.getString(_chaveDominio(lojaId)) ?? '',
    );
  }

  /// Salva token e domínio fixo opcionais para túneis permanentes (por [lojaId]).
  Future<void> salvarConfiguracao({
    String? lojaId,
    required String token,
    required String dominioFixo,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final tokenLimpo = extrairTokenCloudflare(token);
    final dominioLimpo = normalizarDominioFixo(dominioFixo);
    final chaveT = _chaveToken(lojaId);
    final chaveD = _chaveDominio(lojaId);
    if (tokenLimpo.isEmpty) {
      await prefs.remove(chaveT);
    } else {
      await prefs.setString(chaveT, tokenLimpo);
    }
    if (dominioLimpo.isEmpty) {
      await prefs.remove(chaveD);
    } else {
      await prefs.setString(chaveD, dominioLimpo);
    }
  }

  /// Resolve o caminho do executável `cloudflared.exe` fora do repositório Git.
  Future<File> obterArquivoBinario() async {
    final appData = Platform.environment['APPDATA'];
    Directory baseDir;
    if (appData != null && appData.trim().isNotEmpty) {
      baseDir = Directory('${appData.trim()}${Platform.pathSeparator}Nous');
    } else {
      baseDir = await getApplicationSupportDirectory();
    }
    final binDir = Directory('${baseDir.path}${Platform.pathSeparator}bin');
    if (!await binDir.exists()) {
      await binDir.create(recursive: true);
    }
    return File('${binDir.path}${Platform.pathSeparator}cloudflared.exe');
  }

  /// Inicia o túnel Cloudflare apontando para `http://127.0.0.1:<porta>`.
  ///
  /// Se [tokenFixo] estiver preenchido, usa túnel nomeado permanente; caso
  /// contrário, abre um Quick Tunnel gratuito (`trycloudflare.com`).
  Future<bool> iniciar({
    required int portaLocal,
    String? tokenFixo,
    String? dominioFixo,
  }) async {
    if (!plataformaSuportada) {
      erroMensagem.value =
          'O túnel Cloudflare automático funciona apenas no computador Windows.';
      estado.value = EstadoTunelCloudflare.erro;
      return false;
    }
    if (_iniciando) return false;
    _iniciando = true;

    try {
      await parar();
      _encerrandoIntencionalmente = false;
      _urlDetectada = null;
      _conexaoRegistrada = false;
      erroMensagem.value = null;
      urlPublica.value = null;
      dnsPronto.value = false;

      final token = extrairTokenCloudflare(tokenFixo ?? '');
      final dominio = normalizarDominioFixo(dominioFixo ?? '');
      final usarTokenFixo = token.isNotEmpty;

      if (usarTokenFixo && !validarTokenCloudflare(token)) {
        erroMensagem.value =
            'Token Cloudflare inválido. Verifique se não há espaços extras.';
        estado.value = EstadoTunelCloudflare.erro;
        return false;
      }

      final binario = await _garantirBinarioInstalado();
      if (binario == null || _encerrandoIntencionalmente) {
        return false;
      }

      await _encerrarOrfaos(binario.path);
      if (_encerrandoIntencionalmente) return false;

      estado.value = EstadoTunelCloudflare.conectando;
      final args = usarTokenFixo
          ? ['tunnel', '--no-autoupdate', 'run', '--token', token]
          : [
              'tunnel',
              '--no-autoupdate',
              '--url',
              'http://127.0.0.1:$portaLocal',
            ];

      _aguardandoUrl = Completer<String?>();
      _processo = await Process.start(
        binario.path,
        args,
        runInShell: false,
      );

      _escutarSaida(
        _processo!,
        usarTokenFixo: usarTokenFixo,
        dominioFixo: dominio,
      );

      final resultado = await _aguardandoUrl!.future.timeout(
        const Duration(seconds: 25),
        onTimeout: () => null,
      );

      if (estado.value == EstadoTunelCloudflare.erro) {
        return false;
      }

      if (usarTokenFixo) {
        urlPublica.value = dominio.isNotEmpty ? dominio : null;
        dnsPronto.value = true;
        estado.value = EstadoTunelCloudflare.ativo;
        return true;
      }

      if (resultado != null && resultado.isNotEmpty) {
        final propagou = await _aguardarDnsPropagar(resultado);
        if (_encerrandoIntencionalmente ||
            estado.value == EstadoTunelCloudflare.erro) {
          return false;
        }
        urlPublica.value = resultado;
        dnsPronto.value = propagou;
        estado.value = EstadoTunelCloudflare.ativo;
        return true;
      }

      erroMensagem.value =
          'O túnel demorou para responder. Verifique sua conexão com a internet.';
      await parar(preservarErro: true);
      estado.value = EstadoTunelCloudflare.erro;
      return false;
    } catch (e) {
      debugPrint('[TunelCloudflareService] Erro ao iniciar túnel: $e');
      erroMensagem.value = 'Não foi possível iniciar o túnel Cloudflare.';
      await parar(preservarErro: true);
      estado.value = EstadoTunelCloudflare.erro;
      return false;
    } finally {
      _iniciando = false;
    }
  }

  /// Encerra o processo `cloudflared.exe` com segurança.
  Future<void> parar({bool preservarErro = false}) async {
    _encerrandoIntencionalmente = true;
    final proc = _processo;
    _processo = null;
    if (proc != null) {
      try {
        proc.kill();
      } catch (_) {}
    }

    final subOut = _subStdout;
    final subErr = _subStderr;
    _subStdout = null;
    _subStderr = null;
    if (subOut != null) {
      unawaited(subOut.cancel().timeout(const Duration(seconds: 1)).catchError((_) {}));
    }
    if (subErr != null) {
      unawaited(subErr.cancel().timeout(const Duration(seconds: 1)).catchError((_) {}));
    }

    if (_aguardandoUrl != null && !_aguardandoUrl!.isCompleted) {
      _aguardandoUrl!.complete(null);
    }
    _aguardandoUrl = null;

    urlPublica.value = null;
    progressoDownload.value = null;
    dnsPronto.value = false;
    if (!preservarErro) {
      erroMensagem.value = null;
      estado.value = EstadoTunelCloudflare.desligado;
    }
  }

  /// Encerra instâncias órfãs de `cloudflared.exe` do Nous que tenham ficado
  /// abertas após fechamento abrupto do aplicativo, evitando conflito de túnel.
  Future<void> _encerrarOrfaos(String caminhoBinario) async {
    if (!Platform.isWindows) return;
    try {
      final caminhoEscapado = caminhoBinario.replaceAll("'", "''");
      await Process.run(
        'powershell',
        [
          '-NoProfile',
          '-NonInteractive',
          '-Command',
          "Get-Process -Name cloudflared -ErrorAction SilentlyContinue | "
              "Where-Object { \$_.Path -eq '$caminhoEscapado' } | "
              "Stop-Process -Force -ErrorAction SilentlyContinue",
        ],
        runInShell: false,
      ).timeout(const Duration(seconds: 4));
    } catch (_) {
      // Falha silenciosa: não deve impedir a tentativa de iniciar o túnel.
    }
  }

  Future<File?> _garantirBinarioInstalado() async {
    final destino = await obterArquivoBinario();
    if (await destino.exists() && await destino.length() > 1024 * 1024) {
      return destino;
    }

    estado.value = EstadoTunelCloudflare.baixando;
    progressoDownload.value = 0.0;

    final arquivoTemp = File('${destino.path}.tmp');
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 20);

    try {
      final request = await client
          .getUrl(Uri.parse(urlDownloadWindows))
          .timeout(const Duration(seconds: 15));
      final response =
          await request.close().timeout(const Duration(seconds: 20));
      if (response.statusCode != HttpStatus.ok) {
        erroMensagem.value =
            'Falha ao baixar Cloudflare (HTTP ${response.statusCode}).';
        estado.value = EstadoTunelCloudflare.erro;
        return null;
      }

      final totalBytes = response.contentLength;
      var recebidos = 0;
      final sink = arquivoTemp.openWrite();
      try {
        await for (final chunk
            in response.timeout(const Duration(seconds: 20))) {
          if (_encerrandoIntencionalmente) {
            return null;
          }
          sink.add(chunk);
          recebidos += chunk.length;
          if (totalBytes > 0) {
            progressoDownload.value = (recebidos / totalBytes).clamp(0.0, 1.0);
          }
        }
        await sink.flush();
      } finally {
        await sink.close();
      }

      if (await arquivoTemp.length() < 1024 * 1024) {
        erroMensagem.value = 'Arquivo baixado da Cloudflare está incompleto.';
        estado.value = EstadoTunelCloudflare.erro;
        return null;
      }

      if (await destino.exists()) {
        await destino.delete();
      }
      await arquivoTemp.rename(destino.path);
      progressoDownload.value = null;
      return destino;
    } catch (e) {
      debugPrint('[TunelCloudflareService] Erro no download: $e');
      if (await arquivoTemp.exists()) {
        try {
          await arquivoTemp.delete();
        } catch (_) {}
      }
      erroMensagem.value =
          'Erro ao baixar componente da Cloudflare. Verifique a internet.';
      estado.value = EstadoTunelCloudflare.erro;
      return null;
    } finally {
      client.close(force: true);
    }
  }

  Future<bool> _aguardarDnsPropagar(String url) async {
    final host = Uri.tryParse(url)?.host ?? '';
    if (host.isEmpty) return false;
    // Aguarda 6s antes da 1ª consulta para não envenenar o cache negativo do Windows
    await Future.delayed(const Duration(seconds: 6));
    for (var i = 0; i < 13; i++) {
      if (_encerrandoIntencionalmente) return false;
      try {
        final res = await InternetAddress.lookup(host)
            .timeout(const Duration(seconds: 2));
        if (res.isNotEmpty) return true;
      } catch (_) {}
      await Future.delayed(const Duration(seconds: 3));
    }
    return false;
  }

  void _escutarSaida(
    Process proc, {
    required bool usarTokenFixo,
    required String dominioFixo,
  }) {
    void processarLinha(String linha) {
      if (linha.trim().isEmpty) return;
      debugPrint('[cloudflared] $linha');

      if (!usarTokenFixo) {
        final url = extrairUrlTryCloudflare(linha);
        if (url != null) {
          _urlDetectada = url;
        }
        if (linha.contains('Registered tunnel connection')) {
          _conexaoRegistrada = true;
        }
        if (_conexaoRegistrada &&
            _urlDetectada != null &&
            _aguardandoUrl != null &&
            !_aguardandoUrl!.isCompleted) {
          _aguardandoUrl!.complete(_urlDetectada);
        }
      } else if (linha.contains('Registered tunnel connection')) {
        if (dominioFixo.isNotEmpty) {
          urlPublica.value = dominioFixo;
        }
        estado.value = EstadoTunelCloudflare.ativo;
        if (_aguardandoUrl != null && !_aguardandoUrl!.isCompleted) {
          _aguardandoUrl!.complete(dominioFixo.isNotEmpty ? dominioFixo : 'ok');
        }
      }
    }

    _subStdout = proc.stdout
        .transform(const Utf8Decoder(allowMalformed: true))
        .transform(const LineSplitter())
        .listen(processarLinha, onError: (_) {});
    _subStderr = proc.stderr
        .transform(const Utf8Decoder(allowMalformed: true))
        .transform(const LineSplitter())
        .listen(processarLinha, onError: (_) {});

    proc.exitCode.then((codigo) {
      if (_encerrandoIntencionalmente || _processo != proc) return;
      if (_aguardandoUrl != null && !_aguardandoUrl!.isCompleted) {
        _aguardandoUrl!.complete(null);
      }
      _processo = null;
      urlPublica.value = null;
      dnsPronto.value = false;
      erroMensagem.value =
          'O túnel Cloudflare foi encerrado (código $codigo).';
      estado.value = EstadoTunelCloudflare.erro;
    });
  }
}
