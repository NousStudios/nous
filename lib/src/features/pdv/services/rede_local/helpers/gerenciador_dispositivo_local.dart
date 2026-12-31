import 'dart:convert';
import 'dart:io';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:nous/src/core/services/assinatura_rede_service.dart';
import 'package:nous/src/core/services/atualizacao_service.dart';
import 'package:nous/src/core/services/criptografia_service.dart';
import 'package:nous/src/core/services/preferencias_soberanas_service.dart';
import 'package:nous/src/features/auth/services/contas_nous_service.dart';

/// Helper desacoplado para gerenciar nome do terminal móvel e cache do último IP/Porta do balcão.
class GerenciadorDispositivoLocal {
  String _nomeDispositivo = 'Celular';
  bool _nomeCarregado = false;

  String get nomeDispositivo => _nomeDispositivo;
  bool get nomeCarregado => _nomeCarregado;

  Future<String> obterNomeDispositivo() async {
    if (_nomeCarregado) return _nomeDispositivo;
    try {
      final prefs = await SharedPreferences.getInstance();
      final salvo = prefs.getString('terminal_nome_dispositivo');
      if (salvo != null && salvo.trim().isNotEmpty) {
        _nomeDispositivo = salvo.trim();
      } else {
        _nomeDispositivo = Platform.isAndroid ? 'Celular' : 'Terminal Móvel';
      }
      _nomeCarregado = true;
    } catch (_) {}
    return _nomeDispositivo;
  }

  Future<void> salvarNomeDispositivo(
    String novoNome, {
    WebSocket? ws,
    bool estaConectado = false,
    String? cpfLogado,
  }) async {
    final nomeLimpo = novoNome.trim();
    if (nomeLimpo.isEmpty) return;
    _nomeDispositivo = nomeLimpo;
    _nomeCarregado = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('terminal_nome_dispositivo', _nomeDispositivo);
    } catch (_) {}

    if (ws != null && estaConectado) {
      try {
        String? nomeUsuario;
        String? chavePub;
        final cpfLimpo = (cpfLogado ?? '').replaceAll(RegExp(r'\D'), '');
        if (cpfLimpo.isNotEmpty) {
          final conta = await ContasNousService.buscarPorCpf(cpfLimpo);
          nomeUsuario = conta?.nome;
          chavePub = conta?.chavePublica.isNotEmpty == true
              ? conta!.chavePublica
              : await CriptografiaService.obterOuGerarChavePublica(cpfLimpo);
        }
        final base = <String, dynamic>{
          'tipo': 'identificacao',
          'nomeDispositivo': _nomeDispositivo,
          'cpf': cpfLogado,
          'nomeUsuario': nomeUsuario,
          if (chavePub != null && chavePub.isNotEmpty) 'chavePublica': chavePub,
          'versaoApp': AtualizacaoService.versaoAtual,
          'buildApp': AtualizacaoService.buildAtual,
        };
        final payload = cpfLimpo.length == 11
            ? await AssinaturaRedeService.assinarPayload(base, cpfLimpo)
            : base;
        ws.add(jsonEncode(payload));
      } catch (_) {}
    }
  }

  static const String _chaveServidoresConhecidos =
      'nous_servidores_conhecidos';

  static Future<void> salvarUltimoBalcao(String ip, int porta) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('nous_ultimo_ip_balcao', ip);
      await prefs.setInt('nous_ultima_porta_balcao', porta);
      await registrarServidorConhecido(ip: ip, porta: porta);
    } catch (_) {}
  }

  /// Registra um servidor (por lojaId e/ou ip:porta) como já conectado neste aparelho.
  static Future<void> registrarServidorConhecido({
    String? lojaId,
    required String ip,
    required int porta,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final atuais =
          prefs.getStringList(_chaveServidoresConhecidos)?.toSet() ?? <String>{};
      final ipLimpo = ip.trim();
      if (ipLimpo.isNotEmpty) {
        atuais.add('addr:$ipLimpo:$porta');
      }
      final lojaLimpa = lojaId?.trim() ?? '';
      if (lojaLimpa.isNotEmpty) {
        atuais.add('loja:$lojaLimpa');
      }
      await prefs.setStringList(_chaveServidoresConhecidos, atuais.toList());
    } catch (_) {}
  }

  /// Indica se este aparelho já se conectou anteriormente a este servidor.
  static Future<bool> ehServidorConhecido({
    String? lojaId,
    required String ip,
    required int porta,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final conhecidos =
          prefs.getStringList(_chaveServidoresConhecidos) ?? const [];
      final ipLimpo = ip.trim();
      final lojaLimpa = lojaId?.trim() ?? '';
      if (lojaLimpa.isNotEmpty && conhecidos.contains('loja:$lojaLimpa')) {
        return true;
      }
      if (ipLimpo.isNotEmpty && conhecidos.contains('addr:$ipLimpo:$porta')) {
        return true;
      }
      final ultimoIp = prefs.getString('nous_ultimo_ip_balcao')?.trim() ?? '';
      final ultimaPorta = prefs.getInt('nous_ultima_porta_balcao');
      if (ultimoIp.isNotEmpty &&
          ultimoIp == ipLimpo &&
          (ultimaPorta == null || ultimaPorta == porta)) {
        return true;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  static Future<({String? ip, int? porta})> obterUltimoBalcao() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final ip = prefs.getString('nous_ultimo_ip_balcao');
      final porta = prefs.getInt('nous_ultima_porta_balcao');
      return (ip: ip, porta: porta);
    } catch (_) {
      return (ip: null, porta: null);
    }
  }

  static Future<void> salvarServidorExterno(String urlOuDominio) async {
    final limpo = urlOuDominio.trim();
    await PreferenciasSoberanasService.salvarLista(
      'nous_servidor_externo_nuvem',
      limpo.isEmpty ? const [] : [limpo],
    );
  }

  static Future<String?> obterServidorExterno() async {
    final lista = await PreferenciasSoberanasService.obterLista(
      'nous_servidor_externo_nuvem',
    );
    if (lista.isNotEmpty && lista.first.trim().isNotEmpty) {
      return lista.first.trim();
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final val = prefs.getString('nous_servidor_externo_nuvem');
      if (val != null && val.trim().isNotEmpty) {
        final limpo = val.trim();
        await salvarServidorExterno(limpo);
        return limpo;
      }
    } catch (_) {}
    return null;
  }
}
