import 'dart:convert';

import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/features/delivery/models/corrida_frete.dart';

/// Repositório SQLite para corridas e entregas do módulo Fretes e Viagens.
/// Segue o padrão sem Big Blob, com carimbo temporal, exclusão lógica e paginação.
class CorridasRepositorio {
  CorridasRepositorio._();

  static String _limparCpf(String cpf) => cpf.replaceAll(RegExp(r'\D'), '');

  static Future<void> salvar(CorridaFrete corrida) async {
    final db = await BancoDadosService.db;
    await db.insert(
      'corridas_frete',
      {
        'id': corrida.id,
        'solicitante_cpf': _limparCpf(corrida.solicitanteCpf),
        'motorista_cpf': _limparCpf(corrida.motoristaCpf),
        'loja_solicitante_id': corrida.lojaSolicitanteId,
        'status': corrida.status.name,
        'atualizada_em': corrida.atualizadaEm.toUtc().toIso8601String(),
        'excluido': corrida.excluido ? 1 : 0,
        'dados_json': jsonEncode(corrida.toJson()),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  static Future<CorridaFrete?> buscarPorId(String id) async {
    if (id.trim().isEmpty) return null;
    final db = await BancoDadosService.db;
    final rows = await db.query(
      'corridas_frete',
      where: 'id = ? AND excluido = 0',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _decodificarRow(rows.first);
  }

  static Future<List<CorridaFrete>> listarPaginado({
    String? motoristaCpf,
    String? solicitanteCpf,
    String? lojaSolicitanteId,
    List<StatusCorridaFrete>? statusIn,
    DateTime? dataInicio,
    int limit = 30,
    int offset = 0,
  }) async {
    final db = await BancoDadosService.db;
    final whereClauses = <String>['excluido = 0'];
    final whereArgs = <Object?>[];

    if (motoristaCpf != null && motoristaCpf.trim().isNotEmpty) {
      whereClauses.add('motorista_cpf = ?');
      whereArgs.add(_limparCpf(motoristaCpf));
    }
    if (solicitanteCpf != null && solicitanteCpf.trim().isNotEmpty) {
      whereClauses.add('solicitante_cpf = ?');
      whereArgs.add(_limparCpf(solicitanteCpf));
    }
    if (lojaSolicitanteId != null && lojaSolicitanteId.trim().isNotEmpty) {
      whereClauses.add('loja_solicitante_id = ?');
      whereArgs.add(lojaSolicitanteId);
    }
    if (statusIn != null && statusIn.isNotEmpty) {
      final placeholders = List.filled(statusIn.length, '?').join(', ');
      whereClauses.add('status IN ($placeholders)');
      whereArgs.addAll(statusIn.map((s) => s.name));
    }
    if (dataInicio != null) {
      whereClauses.add('atualizada_em >= ?');
      whereArgs.add(dataInicio.toUtc().toIso8601String());
    }

    final rows = await db.query(
      'corridas_frete',
      where: whereClauses.join(' AND '),
      whereArgs: whereArgs,
      orderBy: 'atualizada_em DESC',
      limit: limit,
      offset: offset,
    );

    return rows.map(_decodificarRow).whereType<CorridaFrete>().toList();
  }

  /// Lista corridas (incluindo exclusões lógicas para tombstone) para sincronização na rede local.
  /// Quando [filtrarParaDestinatario] for `true`, retorna apenas corridas do próprio
  /// usuário/loja e corridas abertas disponíveis sem motorista designado.
  static Future<List<CorridaFrete>> listarParaSync({
    DateTime? desde,
    int limit = 150,
    String? cpfDestinatario,
    String? lojaId,
    bool filtrarParaDestinatario = false,
  }) async {
    final db = await BancoDadosService.db;
    final rows = await db.query(
      'corridas_frete',
      where: desde != null ? 'atualizada_em >= ?' : null,
      whereArgs: desde != null ? [desde.toUtc().toIso8601String()] : null,
      orderBy: 'atualizada_em DESC',
      limit: limit,
    );
    final todas = rows.map(_decodificarRow).whereType<CorridaFrete>().toList();
    if (!filtrarParaDestinatario) return todas;
    final cpfNorm = (cpfDestinatario ?? '').replaceAll(RegExp(r'\D'), '');
    final lojaNorm = (lojaId ?? '').trim();
    return todas.where((c) {
      final solNorm = c.solicitanteCpf.replaceAll(RegExp(r'\D'), '');
      final motNorm = c.motoristaCpf.replaceAll(RegExp(r'\D'), '');
      final ehSolicitante = cpfNorm.length == 11 && solNorm == cpfNorm;
      final ehMotorista = cpfNorm.length == 11 && motNorm == cpfNorm;
      final ehLoja = lojaNorm.isNotEmpty &&
          (c.lojaSolicitanteId == lojaNorm || c.motoristaLojaId == lojaNorm);
      final abertaPublica = (c.status == StatusCorridaFrete.aguardando ||
              c.status == StatusCorridaFrete.negociando) &&
          motNorm.isEmpty;
      return ehSolicitante || ehMotorista || ehLoja || abertaPublica;
    }).toList();
  }

  static Future<List<CorridaFrete>> listarAbertas({
    int limit = 30,
    int offset = 0,
  }) async {
    final lista = await listarPaginado(
      statusIn: const [
        StatusCorridaFrete.aguardando,
        StatusCorridaFrete.negociando,
      ],
      limit: limit,
      offset: offset,
    );

    final agora = DateTime.now().toUtc();
    final validas = <CorridaFrete>[];
    for (final c in lista) {
      if (c.status == StatusCorridaFrete.aguardando &&
          agora.difference(c.criadaEm.toUtc()).inHours >= 12) {
        await salvar(
          c.copyWith(
            status: StatusCorridaFrete.cancelada,
            atualizadaEm: agora,
          ),
        );
      } else {
        validas.add(c);
      }
    }
    return validas;
  }

  static Future<void> excluirLogicamente(String id) async {
    final atual = await buscarPorId(id);
    if (atual == null) return;
    final agora = DateTime.now().toUtc();
    await salvar(
      atual.copyWith(
        excluido: true,
        atualizadaEm: agora,
      ),
    );
  }

  static CorridaFrete? _decodificarRow(Map<String, Object?> row) {
    try {
      final raw = row['dados_json'] as String? ?? '';
      if (raw.isEmpty) return null;
      return CorridaFrete.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }
}
