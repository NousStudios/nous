import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:nous/src/features/pdv/services/rede_local/helpers/resolvedor_url_rede.dart';

/// Ponte Flutter <-> Android para o `ConexaoSegundoPlanoService` nativo,
/// mantendo a conexão com o balcão/servidor Cloudflare ativa mesmo quando
/// o aplicativo é minimizado ou fechado nos recentes.
class ConexaoSegundoPlanoAndroidService {
  ConexaoSegundoPlanoAndroidService._();

  static const MethodChannel _channel =
      MethodChannel('com.nous.app/conexao_segundo_plano');
  static const String _prefHabilitado = 'nous_manter_conexao_segundo_plano';

  static final ValueNotifier<bool> habilitadoNotifier = ValueNotifier<bool>(true);
  static bool _carregado = false;

  static bool get ehAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<bool> estaHabilitado() async {
    if (!_carregado) {
      try {
        final prefs = await SharedPreferences.getInstance();
        habilitadoNotifier.value = prefs.getBool(_prefHabilitado) ?? true;
        _carregado = true;
      } catch (_) {}
    }
    return habilitadoNotifier.value;
  }

  static Future<void> definirHabilitado(bool valor) async {
    habilitadoNotifier.value = valor;
    _carregado = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefHabilitado, valor);
    } catch (_) {}
    if (!valor) {
      await parar();
    }
  }

  /// Pausa a escuta WebSocket nativa antes do Flutter abrir seu próprio socket,
  /// evitando dois sockets simultâneos para o mesmo IP no servidor.
  static Future<void> pausarEscutaNativa() async {
    if (!ehAndroid) return;
    try {
      await _channel.invokeMethod<bool>('pausarEscutaNativa');
    } catch (_) {}
  }

  /// Inicia o ForegroundService nativo em modo vigília passiva (app aberto).
  /// Caso o usuário feche o app, o serviço assume o WebSocket automaticamente.
  static Future<void> iniciarPassivo({
    required String ipServidor,
    required int portaServidor,
    required String cpf,
    required String rotulo,
  }) async {
    if (!ehAndroid) return;
    if (!await estaHabilitado()) return;
    try {
      final wsUrl = ResolvedorUrlRede.montarUrlWs(
        hostOuIp: ipServidor,
        porta: portaServidor,
        caminho: '/api/ws',
      );
      await _channel.invokeMethod<bool>('iniciarPassivo', {
        'wsUrl': wsUrl,
        'cpf': cpf,
        'rotulo': rotulo,
      });
    } catch (e) {
      debugPrint('[ConexaoSegundoPlanoAndroid] Falha ao iniciar serviço: $e');
    }
  }

  /// Atualiza o token efêmero de identificação para o serviço em 2º plano.
  static Future<void> atualizarTokenBg(String token) async {
    if (!ehAndroid || token.trim().isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('nous_bg_token', token.trim());
    } catch (_) {}
  }

  /// Encerra o ForegroundService nativo (ex.: ao desconectar manualmente do balcão).
  static Future<void> parar() async {
    if (!ehAndroid) return;
    try {
      await _channel.invokeMethod<bool>('parar');
    } catch (_) {}
  }
}
