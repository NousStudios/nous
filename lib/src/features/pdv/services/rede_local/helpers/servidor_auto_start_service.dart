import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/services/rede_local/cliente_rede_local.dart';
import 'package:nous/src/features/pdv/services/rede_local/servidor_rede_local.dart';
import 'package:nous/src/features/pdv/services/rede_local/tunel_cloudflare_service.dart';

/// Persiste e restaura a intenção manual do operador no Desktop para o Servidor Local
/// e para o Túnel Cloudflare (fechar o app preserva o estado; desligar no switch zera).
class ServidorAutoStartService {
  ServidorAutoStartService._();

  static const String _chaveSrvLocalAtivo = 'nous_srv_local_ativo_desejado';
  static const String _chaveSrvLocalLojaId = 'nous_srv_local_loja_id';
  static const String _chaveCloudflareAtivo = 'nous_cloudflare_ativo_desejado';
  static const String _chaveSaiuExplicito = 'nous_desktop_saiu_explicito';

  static const String modoHostUsuario = 'host_usuario';

  static bool get ehDesktop =>
      Platform.isWindows || Platform.isLinux || Platform.isMacOS;

  /// Salva quando o usuário liga ou desliga manualmente o Servidor Local.
  static Future<void> registrarServidorLocal({
    required bool ativo,
    String? lojaId,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_chaveSrvLocalAtivo, ativo);
      if (ativo) {
        final id = (lojaId != null && lojaId.trim().isNotEmpty)
            ? lojaId.trim()
            : modoHostUsuario;
        await prefs.setString(_chaveSrvLocalLojaId, id);
      }
    } catch (_) {}
  }

  /// Salva quando o usuário liga ou desliga manualmente o Túnel Cloudflare.
  static Future<void> registrarCloudflare({required bool ativo}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_chaveCloudflareAtivo, ativo);
    } catch (_) {}
  }

  /// Marca se o usuário saiu explicitamente pelo botão Sair/Voltar.
  /// Não altera o estado desejado dos servidores.
  static Future<void> registrarLogoutExplicito(bool saiuExplicito) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_chaveSaiuExplicito, saiuExplicito);
    } catch (_) {}
  }

  static Future<bool> usuarioSaiuExplicitamente() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_chaveSaiuExplicito) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<({bool servidorAtivo, String lojaId, bool cloudflareAtivo})>
      lerPreferencias() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return (
        servidorAtivo: prefs.getBool(_chaveSrvLocalAtivo) ?? false,
        lojaId: prefs.getString(_chaveSrvLocalLojaId) ?? modoHostUsuario,
        cloudflareAtivo: prefs.getBool(_chaveCloudflareAtivo) ?? false,
      );
    } catch (_) {
      return (
        servidorAtivo: false,
        lojaId: modoHostUsuario,
        cloudflareAtivo: false,
      );
    }
  }

  static bool _restaurando = false;

  /// Religa automaticamente no Desktop o Servidor Local e o Túnel Cloudflare
  /// caso estivessem ligados quando o app foi fechado (e não desligados manualmente).
  static Future<bool> restaurarServidoresSeDesejado({
    required PdvProvider pdv,
    required AuthProvider auth,
  }) async {
    if (!ehDesktop || _restaurando) return false;
    _restaurando = true;
    try {
      final pref = await lerPreferencias();
      if (!pref.servidorAtivo) return false;

      final servidor = ServidorRedeLocal();
      if (!servidor.ativo) {
        if (ClienteRedeLocal().conectado) {
          await ClienteRedeLocal().desconectar(manual: false);
        }
        Loja? lojaAlvo;
        if (pref.lojaId.isNotEmpty && pref.lojaId != modoHostUsuario) {
          lojaAlvo = pdv.buscarPorId(pref.lojaId);
        }
        final ok = await servidor.iniciar(
          loja: lojaAlvo,
          pdv: pdv,
          auth: auth,
        );
        if (!ok) return false;
      }

      final estadoTunel = TunelCloudflareService.instancia.estado.value;
      if (pref.cloudflareAtivo &&
          TunelCloudflareService.plataformaSuportada &&
          estadoTunel != EstadoTunelCloudflare.ativo &&
          estadoTunel != EstadoTunelCloudflare.conectando &&
          estadoTunel != EstadoTunelCloudflare.baixando) {
        try {
          final lojaIdCfg = servidor.lojaAtiva?.id;
          final cfg = await TunelCloudflareService.instancia
              .carregarConfiguracao(lojaId: lojaIdCfg);
          unawaited(
            TunelCloudflareService.instancia.iniciar(
              portaLocal: servidor.porta,
              tokenFixo: cfg.token.isNotEmpty ? cfg.token : null,
              dominioFixo: cfg.dominioFixo.isNotEmpty ? cfg.dominioFixo : null,
            ),
          );
        } catch (e) {
          debugPrint('[ServidorAutoStart] Falha ao religar túnel Cloudflare: $e');
        }
      }
      return true;
    } catch (e) {
      debugPrint('[ServidorAutoStart] Falha ao religar servidor local: $e');
      return false;
    } finally {
      _restaurando = false;
    }
  }
}
