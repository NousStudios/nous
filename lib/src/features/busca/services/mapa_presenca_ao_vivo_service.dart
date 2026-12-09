import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';
import 'package:nous/src/features/pdv/services/rede_local/cliente_rede_local.dart';
import 'package:nous/src/features/pdv/services/rede_local/helpers/gerenciador_dispositivo_local.dart';
import 'package:nous/src/features/pdv/services/rede_local/servidor_rede_local.dart';

/// Registro de presença ao vivo de um usuário em um dispositivo específico no mapa.
class PresencaMapaAoVivo {
  final String cpf;
  final String nome;
  final String dispositivoId;
  final String nomeDispositivo;
  final LatLng coord;
  final DateTime atualizadaEm;

  const PresencaMapaAoVivo({
    required this.cpf,
    required this.nome,
    required this.dispositivoId,
    required this.nomeDispositivo,
    required this.coord,
    required this.atualizadaEm,
  });

  String get chave => '$cpf::$dispositivoId';

  Map<String, dynamic> toPayload({bool ativo = true}) => {
        'cpf': cpf,
        'nome': nome,
        'dispositivoId': dispositivoId,
        'nomeDispositivo': nomeDispositivo,
        'latitude': coord.latitude,
        'longitude': coord.longitude,
        'ativo': ativo,
        'atualizadaEm': atualizadaEm.toUtc().toIso8601String(),
      };
}

/// Serviço em tempo real para compartilhamento de localização "Ao vivo"
/// no mapa entre usuários da mesma rede local, suportando múltiplos
/// dispositivos por conta (CPF).
class MapaPresencaAoVivoService extends ChangeNotifier {
  MapaPresencaAoVivoService._();
  static final MapaPresencaAoVivoService instancia =
      MapaPresencaAoVivoService._();

  final Map<String, PresencaMapaAoVivo> _presencas = {};
  final String dispositivoIdLocal =
      '${Platform.operatingSystem}_${Platform.localHostname}';

  List<PresencaMapaAoVivo> get presencasAtivas =>
      _presencas.values.toList(growable: false);

  List<PresencaMapaAoVivo> presencasDoCpf(String cpf) {
    final norm = cpf.replaceAll(RegExp(r'\D'), '');
    if (norm.isEmpty) return const [];
    return _presencas.values
        .where((p) => p.cpf == norm)
        .toList(growable: false);
  }

  Future<String> obterNomeDispositivoLegivel() async {
    try {
      final salvo =
          (await GerenciadorDispositivoLocal().obterNomeDispositivo()).trim();
      final host = Platform.localHostname.trim();
      if (salvo.isNotEmpty &&
          salvo.toLowerCase() != 'celular' &&
          salvo.toLowerCase() != 'terminal móvel') {
        return salvo;
      }
      if (Platform.isWindows) {
        return host.isNotEmpty ? 'Computador ($host)' : 'Computador Windows';
      }
      if (Platform.isAndroid) {
        return host.isNotEmpty && host.toLowerCase() != 'localhost'
            ? 'Celular ($host)'
            : 'Celular Android';
      }
      return host.isNotEmpty ? host : 'Dispositivo Nous';
    } catch (_) {
      return Platform.isWindows ? 'Computador Windows' : 'Celular Android';
    }
  }

  /// Publica ou remove a presença ao vivo deste dispositivo para toda a rede local.
  Future<void> publicarLocalizacaoAoVivo({
    required String cpf,
    required String nome,
    required bool ativo,
    LatLng? coord,
  }) async {
    final cpfNorm = cpf.replaceAll(RegExp(r'\D'), '');
    if (cpfNorm.isEmpty) return;

    final nomeDisp = await obterNomeDispositivoLegivel();
    final chaveLocal = '$cpfNorm::$dispositivoIdLocal';

    final Map<String, dynamic> dados;
    if (!ativo || coord == null) {
      _presencas.remove(chaveLocal);
      dados = {
        'cpf': cpfNorm,
        'nome': nome,
        'dispositivoId': dispositivoIdLocal,
        'nomeDispositivo': nomeDisp,
        'ativo': false,
        'atualizadaEm': DateTime.now().toUtc().toIso8601String(),
      };
    } else {
      final presenca = PresencaMapaAoVivo(
        cpf: cpfNorm,
        nome: nome,
        dispositivoId: dispositivoIdLocal,
        nomeDispositivo: nomeDisp,
        coord: coord,
        atualizadaEm: DateTime.now().toUtc(),
      );
      _presencas[chaveLocal] = presenca;
      dados = presenca.toPayload(ativo: true);
    }

    notifyListeners();
    _despacharEventoRede(dados);
  }

  void receberEventoRede(Map<String, dynamic> dados) {
    final cpfNorm =
        (dados['cpf'] as String? ?? '').replaceAll(RegExp(r'\D'), '');
    if (cpfNorm.isEmpty) return;
    final dispId = (dados['dispositivoId'] as String? ?? '').trim();
    final ativo = dados['ativo'] as bool? ?? false;

    if (!ativo) {
      if (dispId.isEmpty) {
        _presencas.removeWhere((_, v) => v.cpf == cpfNorm);
      } else {
        _presencas.remove('$cpfNorm::$dispId');
      }
      notifyListeners();
      return;
    }

    final lat = (dados['latitude'] as num?)?.toDouble();
    final lng = (dados['longitude'] as num?)?.toDouble();
    if (lat == null || lng == null) return;

    final idEfetivo = dispId.isNotEmpty ? dispId : 'remoto_$cpfNorm';
    final nomeDisp = (dados['nomeDispositivo'] as String? ?? '').trim();
    final presenca = PresencaMapaAoVivo(
      cpf: cpfNorm,
      nome: (dados['nome'] as String? ?? '').trim(),
      dispositivoId: idEfetivo,
      nomeDispositivo: nomeDisp.isNotEmpty ? nomeDisp : 'Dispositivo Nous',
      coord: LatLng(lat, lng),
      atualizadaEm:
          DateTime.tryParse(dados['atualizadaEm'] as String? ?? '') ??
              DateTime.now().toUtc(),
    );
    _presencas[presenca.chave] = presenca;
    notifyListeners();
  }

  List<Map<String, dynamic>> exportarSnapshotParaRede() {
    return _presencas.values
        .map((p) => p.toPayload(ativo: true))
        .toList(growable: false);
  }

  void limparLocalAoSair(String cpf) {
    final cpfNorm = cpf.replaceAll(RegExp(r'\D'), '');
    if (cpfNorm.isEmpty) return;
    final chaveLocal = '$cpfNorm::$dispositivoIdLocal';
    if (_presencas.remove(chaveLocal) != null) {
      notifyListeners();
    }
    _despacharEventoRede({
      'cpf': cpfNorm,
      'dispositivoId': dispositivoIdLocal,
      'ativo': false,
      'atualizadaEm': DateTime.now().toUtc().toIso8601String(),
    });
  }

  void _despacharEventoRede(Map<String, dynamic> dados) {
    final pacote = {
      'tipo': 'usuario_localizacao_ao_vivo',
      'dados': dados,
    };
    try {
      final servidor = ServidorRedeLocal();
      if (servidor.ativo) {
        servidor.notificarTodos(pacote);
      }
    } catch (_) {}
    try {
      final cliente = ClienteRedeLocal();
      if (cliente.estaConectado.value) {
        cliente.enviarEventoWs(pacote);
      }
    } catch (_) {}
  }
}
