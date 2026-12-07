import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/widgets.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:nous/src/core/services/preferencias_soberanas_service.dart';

class ResultadoGoogleOAuth {
  final bool sucesso;
  final String? email;
  final String? nome;
  final String? fotoUrl;
  final String? erro;
  final String? codigoDiagnostico;
  final String? detalhesTecnicos;
  final bool clientIdAusente;

  const ResultadoGoogleOAuth({
    required this.sucesso,
    this.email,
    this.nome,
    this.fotoUrl,
    this.erro,
    this.codigoDiagnostico,
    this.detalhesTecnicos,
    this.clientIdAusente = false,
  });
}

class _OAuthHttpException implements Exception {
  final int statusCode;
  final String etapa;
  const _OAuthHttpException(this.statusCode, this.etapa);

  @override
  String toString() => 'HTTP $statusCode ($etapa)';
}

/// Serviço soberano de autenticação Google OAuth 2.0 (PKCE + Loopback local)
/// sem dependência de Firebase ou Google Play Services.
class GoogleOAuthService {
  GoogleOAuthService._();

  static const String chavePrefClientId = 'nous_google_oauth_client_id';
  static const String chavePrefClientSecret = 'nous_google_oauth_client_secret';
  static const String _sementeChave = 'nous_soberania_oauth2_2026_v1';

  // Credenciais padrão cifradas com AES-GCM-256 (sem texto claro no repositório).
  static const String _clientIdCifradoPadrao =
      'v1:67npM5TNstXXlgrA:b+xGTCb9J0cVCMf0wCIZP/pQoK0O0u6NFVnz3/XrF5IocBlUttUBmew7aox1PJv53W50pefKiaAXUiIME47qUl6mmaySA9Ge:KCX/teMiLl36fKgKe/ygLw==';
  static const String _clientSecretCifradoPadrao =
      'v1:wTKCBvrDgrIbPVOT:AT40A9vMyv6oeCAfJNHSHcDhBOFz6efTid7bBpghCQbtUpY=:MF4uHHQRpcKFfkQ3g/oVeg==';

  static Future<SecretKey> _obterChaveAes() async {
    final hash = await Sha256().hash(utf8.encode(_sementeChave));
    return SecretKey(hash.bytes);
  }

  static Future<String> _criptografarValor(String valorLimpo) async {
    final limpo = valorLimpo.trim();
    if (limpo.isEmpty) return '';
    final aes = AesGcm.with256bits();
    final key = await _obterChaveAes();
    final box = await aes.encrypt(utf8.encode(limpo), secretKey: key);
    return 'v1:${base64Encode(box.nonce)}:${base64Encode(box.cipherText)}:${base64Encode(box.mac.bytes)}';
  }

  static Future<String> _descriptografarValor(String payload) async {
    final bruto = payload.trim();
    if (bruto.isEmpty) return '';
    if (!bruto.startsWith('v1:')) return bruto;
    final partes = bruto.split(':');
    if (partes.length != 4) return '';
    try {
      final nonce = base64Decode(partes[1]);
      final cipherText = base64Decode(partes[2]);
      final mac = Mac(base64Decode(partes[3]));
      final aes = AesGcm.with256bits();
      final key = await _obterChaveAes();
      final bytes = await aes.decrypt(
        SecretBox(cipherText, nonce: nonce, mac: mac),
        secretKey: key,
      );
      return utf8.decode(bytes).trim();
    } catch (e) {
      debugPrint('[GoogleOAuthService] Falha ao descriptografar credencial: $e');
      return '';
    }
  }

  static Future<String> obterClientId() async {
    final salvo = await PreferenciasSoberanasService.obterTexto(chavePrefClientId);
    if (salvo != null && salvo.trim().isNotEmpty) {
      final decifrado = await _descriptografarValor(salvo);
      if (decifrado.isNotEmpty) return decifrado;
    }
    final listaLegada =
        await PreferenciasSoberanasService.obterLista(chavePrefClientId);
    if (listaLegada.isNotEmpty && listaLegada.first.trim().isNotEmpty) {
      return _descriptografarValor(listaLegada.first.trim());
    }
    return _descriptografarValor(_clientIdCifradoPadrao);
  }

  static Future<void> salvarClientId(String clientId) async {
    final cifrado = await _criptografarValor(clientId);
    await PreferenciasSoberanasService.salvarTexto(chavePrefClientId, cifrado);
  }

  static Future<String> obterClientSecret() async {
    final salvo =
        await PreferenciasSoberanasService.obterTexto(chavePrefClientSecret);
    if (salvo != null && salvo.trim().isNotEmpty) {
      final decifrado = await _descriptografarValor(salvo);
      if (decifrado.isNotEmpty) return decifrado;
    }
    return _descriptografarValor(_clientSecretCifradoPadrao);
  }

  static Future<void> salvarClientSecret(String clientSecret) async {
    final cifrado = await _criptografarValor(clientSecret);
    await PreferenciasSoberanasService.salvarTexto(
      chavePrefClientSecret,
      cifrado,
    );
  }

  static String _gerarStringAleatoria(int tamanho) {
    const chars =
        'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~';
    final rand = Random.secure();
    return List.generate(tamanho, (_) => chars[rand.nextInt(chars.length)])
        .join();
  }

  static Future<String> _gerarCodeChallenge(String verifier) async {
    final bytes = utf8.encode(verifier);
    final hash = await Sha256().hash(bytes);
    return base64UrlEncode(hash.bytes).replaceAll('=', '');
  }

  /// Abre a tela oficial de escolha de conta do Google no navegador e aguarda
  /// o retorno via servidor loopback local (RFC 8252).
  static Future<ResultadoGoogleOAuth> autenticarComGoogle({
    String? clientIdOverride,
    String? clientSecretOverride,
    String? loginHint,
  }) async {
    final clientId = (clientIdOverride?.trim().isNotEmpty == true)
        ? clientIdOverride!.trim()
        : await obterClientId();
    final clientSecret = (clientSecretOverride?.trim().isNotEmpty == true)
        ? clientSecretOverride!.trim()
        : await obterClientSecret();

    if (clientId.isEmpty) {
      return const ResultadoGoogleOAuth(
        sucesso: false,
        clientIdAusente: true,
        erro:
            'Google OAuth Client ID ainda não configurado. Cole o Client ID nas configurações ou informe seu e-mail manualmente.',
      );
    }

    HttpServer? server;
    var etapa = 'inicializacao';
    try {
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final redirectUri = 'http://127.0.0.1:${server.port}/callback';

      final codeVerifier = _gerarStringAleatoria(64);
      final codeChallenge = await _gerarCodeChallenge(codeVerifier);
      final state = _gerarStringAleatoria(32);

      final hint = loginHint?.trim() ?? '';
      final authUri = Uri.https('accounts.google.com', '/o/oauth2/v2/auth', {
        'client_id': clientId,
        'redirect_uri': redirectUri,
        'response_type': 'code',
        'scope': 'openid email profile',
        'code_challenge': codeChallenge,
        'code_challenge_method': 'S256',
        'state': state,
        'prompt': 'select_account',
        if (hint.isNotEmpty) 'login_hint': hint,
      });

      etapa = 'abertura_navegador';
      final modoAbertura = Platform.isAndroid
          ? LaunchMode.inAppBrowserView
          : LaunchMode.externalApplication;
      final abriu = await launchUrl(
        authUri,
        mode: modoAbertura,
      );
      if (!abriu) {
        await server.close(force: true);
        const codigo = 'OAUTH_NAVEGADOR_INDISPONIVEL';
        return ResultadoGoogleOAuth(
          sucesso: false,
          codigoDiagnostico: codigo,
          erro:
              'Não foi possível abrir o navegador para autenticar com o Google. Verifique se há um navegador padrão (como Chrome) instalado e ativado no aparelho.\n[Código: $codigo]',
          detalhesTecnicos: _montarDetalhesTecnicos(
            etapa: etapa,
            codigo: codigo,
            resumoErro: 'launchUrl retornou false ($modoAbertura)',
          ),
        );
      }

      etapa = 'aguardando_retorno';
      String? code;
      String? erroOAuth;

      await for (final request in server.timeout(const Duration(minutes: 3))) {
        if (request.uri.path != '/callback') {
          request.response.statusCode = HttpStatus.notFound;
          await request.response.close();
          continue;
        }

        final params = request.uri.queryParameters;
        final stateRecebido = params['state'];
        erroOAuth = params['error'];
        code = params['code'];

        final ok = erroOAuth == null && code != null && stateRecebido == state;
        request.response.statusCode = HttpStatus.ok;
        request.response.headers.contentType = ContentType.html;
        request.response.write(
          _paginaRetornoHtml(
            sucesso: ok,
            incluirRetornoAndroid: Platform.isAndroid,
          ),
        );
        await request.response.close();

        if (!ok && erroOAuth == null) {
          erroOAuth = 'Validação de segurança (state) falhou.';
        }
        break;
      }

      await server.close(force: true);
      server = null;

      if (Platform.isAndroid) {
        try {
          await closeInAppWebView();
        } catch (_) {}
      }

      if (erroOAuth != null || code == null) {
        final cancelado = erroOAuth == 'access_denied';
        final codigo = cancelado ? 'OAUTH_CANCELADO' : 'OAUTH_RETORNO_INVALIDO';
        return ResultadoGoogleOAuth(
          sucesso: false,
          codigoDiagnostico: codigo,
          erro: cancelado
              ? 'Autenticação cancelada pelo usuário.'
              : 'Falha na autenticação Google: ${erroOAuth ?? "código ausente"}\n[Código: $codigo]',
          detalhesTecnicos: cancelado
              ? null
              : _montarDetalhesTecnicos(
                  etapa: etapa,
                  codigo: codigo,
                  resumoErro: erroOAuth ?? 'code == null',
                ),
        );
      }

      await aguardarRetornoPrimeiroPlano();

      etapa = 'troca_token';
      final accessToken = await _trocarCodePorToken(
        clientId: clientId,
        clientSecret: clientSecret,
        code: code,
        codeVerifier: codeVerifier,
        redirectUri: redirectUri,
      );

      if (accessToken == null || accessToken.isEmpty) {
        const codigo = 'OAUTH_TOKEN_AUSENTE';
        return ResultadoGoogleOAuth(
          sucesso: false,
          codigoDiagnostico: codigo,
          erro:
              'Não foi possível validar o token retornado pelo Google.\n[Código: $codigo]',
          detalhesTecnicos: _montarDetalhesTecnicos(
            etapa: etapa,
            codigo: codigo,
            resumoErro: 'access_token vazio na resposta',
          ),
        );
      }

      etapa = 'busca_perfil';
      final userInfo = await _buscarUserInfo(accessToken);
      final email = userInfo?['email']?.toString().trim() ?? '';
      if (email.isEmpty) {
        const codigo = 'OAUTH_EMAIL_AUSENTE';
        return ResultadoGoogleOAuth(
          sucesso: false,
          codigoDiagnostico: codigo,
          erro:
              'O Google não retornou um endereço de e-mail válido para esta conta.\n[Código: $codigo]',
          detalhesTecnicos: _montarDetalhesTecnicos(
            etapa: etapa,
            codigo: codigo,
            resumoErro: 'campo email vazio em userinfo',
          ),
        );
      }

      return ResultadoGoogleOAuth(
        sucesso: true,
        email: email,
        nome: userInfo?['name']?.toString(),
        fotoUrl: userInfo?['picture']?.toString(),
      );
    } on TimeoutException catch (e) {
      if (etapa == 'aguardando_retorno') {
        const codigo = 'OAUTH_TIMEOUT_RETORNO';
        return ResultadoGoogleOAuth(
          sucesso: false,
          codigoDiagnostico: codigo,
          erro:
              'Tempo esgotado aguardando o retorno do navegador. Se você fechou a aba antes de concluir ou o celular pausou o Nous em segundo plano por economia de bateria, tente novamente.\n[Código: $codigo]',
          detalhesTecnicos: _montarDetalhesTecnicos(
            etapa: etapa,
            codigo: codigo,
            resumoErro: e.toString(),
          ),
        );
      }
      final codigo = 'OAUTH_TIMEOUT_${etapa.toUpperCase()}';
      return ResultadoGoogleOAuth(
        sucesso: false,
        codigoDiagnostico: codigo,
        erro: '${formatarErroAutenticacao(e)}\n[Código: $codigo]',
        detalhesTecnicos: _montarDetalhesTecnicos(
          etapa: etapa,
          codigo: codigo,
          resumoErro: e.toString(),
        ),
      );
    } catch (e) {
      debugPrint('[GoogleOAuthService] Erro ($etapa): $e');
      String? diagnosticoRede;
      if (e is SocketException) {
        diagnosticoRede = await _diagnosticarConectividadeRede();
      }
      final codigo = extrairCodigoDiagnostico(e, etapa: etapa);
      final mensagem = formatarErroAutenticacao(
        e,
        etapa: etapa,
        diagnosticoRede: diagnosticoRede,
      );
      return ResultadoGoogleOAuth(
        sucesso: false,
        codigoDiagnostico: codigo,
        erro: '$mensagem\n[Código: $codigo]',
        detalhesTecnicos: _montarDetalhesTecnicos(
          etapa: etapa,
          codigo: codigo,
          resumoErro: e.toString(),
          diagnosticoRede: diagnosticoRede,
        ),
      );
    } finally {
      try {
        await server?.close(force: true);
      } catch (_) {}
    }
  }

  static Future<String> _diagnosticarConectividadeRede() async {
    Future<bool> resolve(String host) async {
      try {
        final lista = await InternetAddress.lookup(host)
            .timeout(const Duration(seconds: 3));
        return lista.isNotEmpty;
      } catch (_) {
        return false;
      }
    }

    final googleOk = await resolve('google.com');
    final oauthOk = await resolve('oauth2.googleapis.com');
    if (!googleOk && !oauthOk) return 'sem_internet_geral';
    if (googleOk && !oauthOk) return 'apenas_oauth_bloqueado';
    return 'dns_instavel';
  }

  static String _montarDetalhesTecnicos({
    required String etapa,
    required String codigo,
    required String resumoErro,
    String? diagnosticoRede,
  }) {
    final agora = DateTime.now().toIso8601String();
    final plataforma = Platform.operatingSystem;
    final linhas = <String>[
      'Data/Hora: $agora',
      'Plataforma: $plataforma',
      'Etapa: $etapa',
      'Codigo: $codigo',
      if (diagnosticoRede != null) 'Diagnostico de rede: $diagnosticoRede',
      'Detalhe: $resumoErro',
    ];
    return linhas.join('\n');
  }

  /// Gera um código curto de diagnóstico para facilitar suporte por print.
  @visibleForTesting
  static String extrairCodigoDiagnostico(
    Object erro, {
    String etapa = 'geral',
  }) {
    final sufixoEtapa = etapa.toUpperCase();
    if (erro is SocketException) {
      final osCode = erro.osError?.errorCode;
      final ehDns = erro.message.toLowerCase().contains('failed host lookup') ||
          (erro.osError?.message
                  .toLowerCase()
                  .contains('no address associated with hostname') ??
              false) ||
          osCode == 7;
      final tipo = ehDns ? 'DNS' : 'REDE';
      return osCode != null
          ? 'OAUTH_${tipo}_${sufixoEtapa}_ERRNO_$osCode'
          : 'OAUTH_${tipo}_$sufixoEtapa';
    }
    if (erro is TimeoutException) return 'OAUTH_TIMEOUT_$sufixoEtapa';
    if (erro is HandshakeException || erro is TlsException) {
      return 'OAUTH_TLS_$sufixoEtapa';
    }
    if (erro is _OAuthHttpException) {
      return 'OAUTH_HTTP_${erro.statusCode}_${erro.etapa.toUpperCase()}';
    }
    return 'OAUTH_ERRO_$sufixoEtapa';
  }

  /// Traduz falhas técnicas de rede/OAuth em orientações claras em português.
  @visibleForTesting
  static String formatarErroAutenticacao(
    Object erro, {
    String etapa = 'geral',
    String? diagnosticoRede,
  }) {
    if (erro is SocketException) {
      if (diagnosticoRede == 'sem_internet_geral') {
        return 'O aplicativo Nous está sem acesso à internet no momento. '
            'No celular, isso acontece quando não há sinal/Wi-Fi ativo ou quando o sistema bloqueou dados móveis e internet em segundo plano para o Nous. '
            'Libere o acesso à internet para o Nous nas configurações do aparelho, desative VPN/DNS Privado ou tente no Wi-Fi.';
      }
      if (diagnosticoRede == 'apenas_oauth_bloqueado') {
        return 'A internet está funcionando, mas o acesso ao servidor de login do Google (oauth2.googleapis.com) foi bloqueado ou falhou no DNS. '
            'Desative VPN, bloqueadores de anúncios ou DNS Privado nas configurações do aparelho e tente novamente.';
      }
      final msg = erro.message.toLowerCase();
      final osMsg = erro.osError?.message.toLowerCase() ?? '';
      final ehFalhaDns = msg.contains('failed host lookup') ||
          osMsg.contains('no address associated with hostname') ||
          erro.osError?.errorCode == 7;
      if (ehFalhaDns) {
        return 'O aplicativo Nous não conseguiu acessar o servidor do Google (falha de DNS/rede bloqueada). '
            'No celular, isso costuma acontecer quando o sistema bloqueia dados móveis ou internet em segundo plano para o app, '
            'há VPN ou DNS Privado ativo, ou a conexão oscilou ao voltar do navegador. '
            'Libere o acesso à internet para o Nous nas configurações do aparelho, desative VPN/DNS Privado ou tente no Wi-Fi.';
      }
      return 'Não foi possível conectar ao servidor do Google para concluir o login. '
          'Verifique sua conexão (Wi-Fi ou dados móveis), desative VPN/bloqueadores e confirme nas configurações do aparelho se o Nous tem permissão para usar a internet.';
    }
    if (erro is TimeoutException) {
      return 'Tempo esgotado ao se comunicar com o Google. Verifique sua conexão com a internet e tente novamente.';
    }
    if (erro is HandshakeException || erro is TlsException) {
      return 'Falha de segurança ao conectar com o Google. Verifique se a data e a hora do aparelho estão corretas ou se há alguma VPN/proxy interferindo na rede.';
    }
    if (erro is _OAuthHttpException) {
      return 'O servidor do Google recusou a validação do login (HTTP ${erro.statusCode}). Tente novamente; se persistir, verifique as credenciais OAuth configuradas.';
    }
    return 'Erro ao autenticar com o Google ($etapa): $erro';
  }

  /// Aguarda o app voltar ao primeiro plano (`AppLifecycleState.resumed`) após
  /// fechar a aba do navegador no Android, evitando falhas de DNS/socket em
  /// segundo plano.
  @visibleForTesting
  static Future<bool> aguardarRetornoPrimeiroPlano({
    Duration timeout = const Duration(seconds: 30),
    Duration atrasoEstabilizacao = const Duration(milliseconds: 350),
  }) async {
    final binding = WidgetsBinding.instance;
    final estadoAtual = binding.lifecycleState;
    if (estadoAtual == null || estadoAtual == AppLifecycleState.resumed) {
      return true;
    }

    final completer = Completer<bool>();
    final observador = _ObservadorPrimeiroPlano(() {
      if (!completer.isCompleted) {
        completer.complete(true);
      }
    });

    binding.addObserver(observador);
    try {
      final voltou = await completer.future.timeout(
        timeout,
        onTimeout: () => false,
      );
      if (voltou && atrasoEstabilizacao > Duration.zero) {
        await Future<void>.delayed(atrasoEstabilizacao);
      }
      return voltou;
    } finally {
      binding.removeObserver(observador);
    }
  }

  /// Executa chamadas HTTP pós-navegador com novas tentativas curtas para
  /// absorver o atraso de reativação de rede do Android ao voltar do Custom Tab.
  @visibleForTesting
  static Future<T> executarComRetryRede<T>(
    Future<T> Function() operacao, {
    int maxTentativas = 4,
    Duration esperaInicial = const Duration(milliseconds: 500),
  }) async {
    Object? ultimoErro;
    for (var tentativa = 1; tentativa <= maxTentativas; tentativa++) {
      try {
        return await operacao();
      } on SocketException catch (e) {
        ultimoErro = e;
      } on TimeoutException catch (e) {
        ultimoErro = e;
      }
      if (tentativa < maxTentativas) {
        await Future<void>.delayed(esperaInicial * tentativa);
      }
    }
    throw ultimoErro!;
  }

  static Future<String?> _trocarCodePorToken({
    required String clientId,
    required String clientSecret,
    required String code,
    required String codeVerifier,
    required String redirectUri,
  }) {
    return executarComRetryRede(() async {
      final client = HttpClient()
        ..connectionTimeout = const Duration(seconds: 10);
      try {
        final req = await client.postUrl(
          Uri.parse('https://oauth2.googleapis.com/token'),
        );
        req.headers.contentType = ContentType(
          'application',
          'x-www-form-urlencoded',
          charset: 'utf-8',
        );
        final params = <String, String>{
          'client_id': clientId,
          if (clientSecret.isNotEmpty) 'client_secret': clientSecret,
          'code': code,
          'code_verifier': codeVerifier,
          'redirect_uri': redirectUri,
          'grant_type': 'authorization_code',
        };
        final body = Uri(queryParameters: params).query;
        req.write(body);

        final res = await req.close().timeout(const Duration(seconds: 15));
        final texto = await utf8.decodeStream(res);
        if (res.statusCode != HttpStatus.ok) {
          debugPrint('[GoogleOAuthService] Token HTTP ${res.statusCode}: $texto');
          throw _OAuthHttpException(res.statusCode, 'troca_token');
        }
        final json = jsonDecode(texto) as Map<String, dynamic>;
        return json['access_token']?.toString();
      } finally {
        client.close(force: true);
      }
    });
  }

  static Future<Map<String, dynamic>?> _buscarUserInfo(
    String accessToken,
  ) {
    return executarComRetryRede(() async {
      final client = HttpClient()
        ..connectionTimeout = const Duration(seconds: 10);
      try {
        final req = await client.getUrl(
          Uri.parse('https://www.googleapis.com/oauth2/v3/userinfo'),
        );
        req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $accessToken');
        final res = await req.close().timeout(const Duration(seconds: 15));
        final texto = await utf8.decodeStream(res);
        if (res.statusCode != HttpStatus.ok) {
          debugPrint('[GoogleOAuthService] UserInfo HTTP ${res.statusCode}: $texto');
          throw _OAuthHttpException(res.statusCode, 'busca_perfil');
        }
        return jsonDecode(texto) as Map<String, dynamic>;
      } finally {
        client.close(force: true);
      }
    });
  }

  static String _paginaRetornoHtml({
    required bool sucesso,
    bool incluirRetornoAndroid = false,
  }) {
    final titulo = sucesso ? 'Autenticação concluída!' : 'Falha na autenticação';
    final msg = sucesso
        ? 'Sua conta Google foi verificada com sucesso. Toque abaixo para voltar para o Nous ou feche esta aba.'
        : 'Não foi possível concluir o login. Volte ao Nous e tente novamente.';
    final botaoRetorno = incluirRetornoAndroid
        ? '<a class="btn" href="nous://oauth/retorno">Voltar para o Nous</a>'
            '<script>setTimeout(function(){ window.location.href = "nous://oauth/retorno"; }, 150);</script>'
        : '';
    return '''
<!DOCTYPE html>
<html lang="pt-BR">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <title>Nous - $titulo</title>
  <style>
    body { font-family: sans-serif; background: #121212; color: #f5f5f5; display: flex; align-items: center; justify-content: center; height: 100vh; margin: 0; padding: 16px; box-sizing: border-box; }
    .card { background: #1e1e1e; border: 1px solid #333; border-radius: 16px; padding: 28px 24px; max-width: 420px; width: 100%; text-align: center; }
    h2 { margin-top: 0; }
    p { color: #ccc; line-height: 1.5; margin-bottom: 20px; }
    .btn { display: inline-block; background: #f5f5f5; color: #121212; text-decoration: none; font-weight: 700; padding: 12px 22px; border-radius: 10px; }
  </style>
</head>
<body>
  <div class="card">
    <h2>$titulo</h2>
    <p>$msg</p>
    $botaoRetorno
  </div>
</body>
</html>
''';
  }
}

class _ObservadorPrimeiroPlano with WidgetsBindingObserver {
  _ObservadorPrimeiroPlano(this._aoRetomar);

  final VoidCallback _aoRetomar;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _aoRetomar();
    }
  }
}
