import 'dart:io';

import 'package:flutter/services.dart';

/// Utilitário para verificar e solicitar isenção de economia de bateria no Android,
/// evitando que o sistema derrube a rede local Wi-Fi em segundo plano.
class BateriaAndroidService {
  BateriaAndroidService._();

  static const MethodChannel _canal = MethodChannel('com.nous.app/instalador');

  static Future<bool> estaIgnorandoOtimizacao() async {
    if (!Platform.isAndroid) return true;
    try {
      final res = await _canal.invokeMethod<bool>('estaIgnorandoOtimizacaoBateria');
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> solicitarIgnorarOtimizacao() async {
    if (!Platform.isAndroid) return true;
    try {
      final res = await _canal.invokeMethod<bool>('solicitarIgnorarOtimizacaoBateria');
      return res ?? false;
    } catch (_) {
      return false;
    }
  }
}
