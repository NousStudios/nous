import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/core/services/preferencias_soberanas_service.dart';
import 'package:nous/src/features/auth/services/cpf_validator.dart';
import 'package:nous/src/features/notificacoes/models/convite_loja.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/services/rede_local/cliente_rede_local.dart';
import 'package:nous/src/features/pdv/services/rede_local/servidor_rede_local.dart';

class ConvitesService {
  ConvitesService._();

  static const String _chaveTombstones = 'convites_excluidos_tombstones';

  static Future<Map<String, DateTime>> _carregarTombstones() async {
    try {
      final raw = await PreferenciasSoberanasService.obterTexto(_chaveTombstones);
      if (raw == null || raw.isEmpty) return <String, DateTime>{};
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return <String, DateTime>{};
      final resultado = <String, DateTime>{};
      for (final entry in decoded.entries) {
        final id = entry.key.toString();
        final dt = DateTime.tryParse(entry.value?.toString() ?? '');
        if (id.isNotEmpty && dt != null) {
          resultado[id] = dt;
        }
      }
      return resultado;
    } catch (_) {
      return <String, DateTime>{};
    }
  }

  static Future<void> _salvarTombstones(Map<String, DateTime> tombstones) async {
    try {
      final map = <String, String>{
        for (final entry in tombstones.entries)
          entry.key: entry.value.toIso8601String(),
      };
      await PreferenciasSoberanasService.salvarTexto(
        _chaveTombstones,
        jsonEncode(map),
      );
    } catch (_) {}
  }

  static Future<void> _registrarTombstone(
    String conviteId, {
    DateTime? data,
  }) async {
    if (conviteId.isEmpty) return;
    final tombstones = await _carregarTombstones();
    final alvo = data ?? DateTime.now();
    final anterior = tombstones[conviteId];
    if (anterior == null || alvo.isAfter(anterior)) {
      tombstones[conviteId] = alvo;
      await _salvarTombstones(tombstones);
    }
  }

  static bool _deveIgnorarPorTombstone(
    ConviteLoja convite,
    Map<String, DateTime> tombstones,
  ) {
    if (convite.excluido) return true;
    final tombstoneEm = tombstones[convite.id];
    if (tombstoneEm == null) return false;
    final referenciaTemporal = convite.atualizadaEm ?? convite.dataHora;
    if (referenciaTemporal.isAfter(tombstoneEm)) {
      return false;
    }
    return true;
  }

  static Future<List<ConviteLoja>> carregar(String cpf) async {
    final db = await BancoDadosService.db;
    final cpfLimpo = CpfValidator.onlyDigits(cpf);
    final rows = await db.query(
      'convites',
      where: 'cpf_destinatario = ? OR cpf_destinatario = ?',
      whereArgs: [cpfLimpo, cpf],
    );
    final tombstones = await _carregarTombstones();
    final resultado = <ConviteLoja>[];
    for (final r in rows) {
      final convite = ConviteLoja.fromJson(
        jsonDecode(r['dados_json'] as String) as Map<String, dynamic>,
      );
      if (!_deveIgnorarPorTombstone(convite, tombstones)) {
        resultado.add(convite);
      }
    }
    return resultado;
  }

  static Future<void> salvar(String cpf, List<ConviteLoja> convites) async {
    final db = await BancoDadosService.db;
    final cpfLimpo = CpfValidator.onlyDigits(cpf);
    final tombstones = await _carregarTombstones();
    var tombstonesAlterados = false;
    final validos = <ConviteLoja>[];

    for (final c in convites) {
      if (c.excluido) {
        final alvo = c.atualizadaEm ?? DateTime.now();
        final anterior = tombstones[c.id];
        if (anterior == null || alvo.isAfter(anterior)) {
          tombstones[c.id] = alvo;
          tombstonesAlterados = true;
        }
        continue;
      }
      if (_deveIgnorarPorTombstone(c, tombstones)) {
        continue;
      }
      if (tombstones.remove(c.id) != null) {
        tombstonesAlterados = true;
      }
      validos.add(c);
    }

    if (tombstonesAlterados) {
      await _salvarTombstones(tombstones);
    }

    await db.transaction((txn) async {
      await txn.delete(
        'convites',
        where: 'cpf_destinatario = ? OR cpf_destinatario = ?',
        whereArgs: [cpfLimpo, cpf],
      );
      for (final c in validos) {
        await txn.insert(
          'convites',
          {
            'id': c.id,
            'cpf_destinatario': cpfLimpo,
            'dados_json': jsonEncode(c.toJson()),
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }

  static Future<void> adicionar(
    String cpf,
    ConviteLoja convite, {
    bool originadoDaRede = false,
    Loja? loja,
  }) async {
    final db = await BancoDadosService.db;
    final cpfLimpo = CpfValidator.onlyDigits(cpf);
    final tombstones = await _carregarTombstones();

    if (convite.excluido) {
      await _registrarTombstone(
        convite.id,
        data: convite.atualizadaEm,
      );
      await db.delete(
        'convites',
        where: '(cpf_destinatario = ? OR cpf_destinatario = ?) AND id = ?',
        whereArgs: [cpfLimpo, cpf, convite.id],
      );
      return;
    }

    if (_deveIgnorarPorTombstone(convite, tombstones)) {
      return;
    }

    if (tombstones.remove(convite.id) != null) {
      await _salvarTombstones(tombstones);
    }

    await db.insert(
      'convites',
      {
        'id': convite.id,
        'cpf_destinatario': cpfLimpo,
        'dados_json': jsonEncode(convite.toJson()),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    if (!originadoDaRede) {
      await despacharConvitePelaRede(convite, loja: loja);
    }
  }

  static Future<void> remover(
    String cpf,
    String conviteId, {
    bool originadoDaRede = false,
  }) async {
    final db = await BancoDadosService.db;
    final cpfLimpo = CpfValidator.onlyDigits(cpf);
    await _registrarTombstone(conviteId);
    await db.delete(
      'convites',
      where: '(cpf_destinatario = ? OR cpf_destinatario = ?) AND id = ?',
      whereArgs: [cpfLimpo, cpf, conviteId],
    );
    if (!originadoDaRede) {
      await despacharRemocaoConvitePelaRede(cpfLimpo, conviteId);
    }
  }

  /// Despacha o convite via rede local (WebSocket) tanto do Servidor quanto do Cliente
  static Future<void> despacharConvitePelaRede(
    ConviteLoja convite, {
    Loja? loja,
  }) async {
    try {
      final payload = <String, dynamic>{
        'tipo': 'novo_convite_loja',
        'convite': convite.toJson(),
      };
      if (loja != null) {
        payload['loja'] = loja.toJson();
      }

      if (ServidorRedeLocal().ativo) {
        ServidorRedeLocal().notificarTodos(payload);
        debugPrint(
          '[ConvitesService] Convite para ${convite.cpfConvidado} transmitido pelo servidor para todos os terminais.',
        );
      } else if (ClienteRedeLocal().conectado) {
        ClienteRedeLocal().enviarMensagemRaw(payload);
        debugPrint(
          '[ConvitesService] Convite para ${convite.cpfConvidado} transmitido pelo cliente ao balcão.',
        );
      } else {
        final pend = await PreferenciasSoberanasService.obterLista(
          'convites_pendentes_envio',
        );
        final jsonStr = jsonEncode(payload);
        if (!pend.contains(jsonStr)) {
          await PreferenciasSoberanasService.salvarLista(
            'convites_pendentes_envio',
            [...pend, jsonStr],
          );
        }
      }
    } catch (e) {
      debugPrint('[ConvitesService] Erro ao despachar convite pela rede: $e');
    }
  }

  /// Despacha a remoção/resposta do convite pela rede local
  static Future<void> despacharRemocaoConvitePelaRede(
    String cpf,
    String conviteId,
  ) async {
    try {
      final payload = <String, dynamic>{
        'tipo': 'convite_loja_removido',
        'cpf': cpf,
        'conviteId': conviteId,
      };

      if (ServidorRedeLocal().ativo) {
        ServidorRedeLocal().notificarTodos(payload);
      } else if (ClienteRedeLocal().conectado) {
        ClienteRedeLocal().enviarMensagemRaw(payload);
      } else {
        final pend = await PreferenciasSoberanasService.obterLista(
          'convites_pendentes_remocao',
        );
        final chave = '$cpf|$conviteId';
        if (!pend.contains(chave)) {
          await PreferenciasSoberanasService.salvarLista(
            'convites_pendentes_remocao',
            [...pend, chave],
          );
        }
      }
    } catch (e) {
      debugPrint('[ConvitesService] Erro ao despachar remoção de convite pela rede: $e');
    }
  }

  /// Drena convites e remoções de convites realizados offline pertencentes ao [cpfLogado].
  static Future<void> drenarPendenciasOffline({String? cpfLogado}) async {
    if (!ClienteRedeLocal().conectado) return;
    final cpfNorm = (cpfLogado ?? '').replaceAll(RegExp(r'\D'), '');
    try {
      final envios = await PreferenciasSoberanasService.obterLista(
        'convites_pendentes_envio',
      );
      if (envios.isNotEmpty) {
        final restantes = <String>[];
        for (final raw in envios) {
          try {
            final payload = jsonDecode(raw) as Map<String, dynamic>;
            final autorNorm = (payload['assinanteCpf']?.toString() ?? '')
                .replaceAll(RegExp(r'\D'), '');
            final convMap = payload['convite'] as Map?;
            final convRemNorm = (convMap?['cpfRemetente']?.toString() ?? '')
                .replaceAll(RegExp(r'\D'), '');
            final donoNorm = autorNorm.isNotEmpty ? autorNorm : convRemNorm;
            if (cpfNorm.length == 11 &&
                donoNorm.length == 11 &&
                donoNorm != cpfNorm) {
              restantes.add(raw);
              continue;
            }
            ClienteRedeLocal().enviarMensagemRaw(payload);
          } catch (_) {}
        }
        await PreferenciasSoberanasService.salvarLista(
          'convites_pendentes_envio',
          restantes,
          notificarRede: false,
        );
      }

      final remocoes = await PreferenciasSoberanasService.obterLista(
        'convites_pendentes_remocao',
      );
      if (remocoes.isNotEmpty) {
        final restantesRem = <String>[];
        for (final item in remocoes) {
          final partes = item.split('|');
          if (partes.length == 2) {
            final itemCpfNorm = partes[0].replaceAll(RegExp(r'\D'), '');
            if (cpfNorm.length == 11 &&
                itemCpfNorm.length == 11 &&
                itemCpfNorm != cpfNorm) {
              restantesRem.add(item);
              continue;
            }
            ClienteRedeLocal().enviarMensagemRaw({
              'tipo': 'convite_loja_removido',
              'cpf': partes[0],
              'conviteId': partes[1],
            });
          }
        }
        await PreferenciasSoberanasService.salvarLista(
          'convites_pendentes_remocao',
          restantesRem,
          notificarRede: false,
        );
      }
    } catch (_) {}
  }
}