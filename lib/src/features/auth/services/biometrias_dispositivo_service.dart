import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/core/services/criptografia_service.dart';
import 'package:nous/src/features/auth/models/biometria_dispositivo.dart';
import 'package:nous/src/features/auth/services/cpf_validator.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Repositório local-first dos dispositivos biométricos confiáveis vinculados a cada CPF.
class BiometriasDispositivoService {
  BiometriasDispositivoService._();

  static const String _tabela = 'biometrias_dispositivo';

  static String _gerarId(String cpfLimpo, String idDispositivo) {
    final dispLimpo = idDispositivo.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    return 'bio_${cpfLimpo}_$dispLimpo';
  }

  /// Registra ou atualiza o vínculo biométrico de um aparelho para o CPF informado.
  static Future<BiometriaDispositivo?> registrarOuAtualizarDispositivo({
    required String cpf,
    required String idDispositivo,
    String? modeloAparelho,
    String tipoBiometria = 'strong',
    String? chavePublicaDispositivo,
  }) async {
    final cpfLimpo = CpfValidator.onlyDigits(cpf);
    final dispLimpo = idDispositivo.trim();
    if (cpfLimpo.length != 11 || dispLimpo.isEmpty) return null;

    final db = await BancoDadosService.db;
    final id = _gerarId(cpfLimpo, dispLimpo);
    final agora = DateTime.now().toUtc().toIso8601String();

    final chavePub = (chavePublicaDispositivo != null &&
            chavePublicaDispositivo.trim().isNotEmpty)
        ? chavePublicaDispositivo.trim()
        : await CriptografiaService.obterOuGerarChavePublica(cpfLimpo);

    final existente = await buscarPorId(id);
    final modelo = (modeloAparelho != null && modeloAparelho.trim().isNotEmpty)
        ? modeloAparelho.trim()
        : '${Platform.operatingSystem} (${Platform.localHostname})';

    final registro = (existente != null && !existente.excluido)
        ? existente.copyWith(
            modeloAparelho: modelo,
            tipoBiometria: tipoBiometria,
            chavePublicaDispositivo: chavePub,
            ultimoUsoEm: agora,
            revogado: false,
            revogadoEm: '',
            atualizadaEm: agora,
          )
        : BiometriaDispositivo(
            id: id,
            cpf: cpfLimpo,
            idDispositivo: dispLimpo,
            modeloAparelho: modelo,
            tipoBiometria: tipoBiometria,
            chavePublicaDispositivo: chavePub,
            vinculadoEm: agora,
            ultimoUsoEm: agora,
            atualizadaEm: agora,
          );

    await _salvar(db, registro);
    return registro;
  }

  static Future<BiometriaDispositivo?> buscarPorId(String id) async {
    if (id.trim().isEmpty) return null;
    final db = await BancoDadosService.db;
    final rows = await db.query(
      _tabela,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final bruto = rows.first['dados_json']?.toString() ?? '';
    if (bruto.isEmpty) return null;
    return BiometriaDispositivo.fromJson(
      jsonDecode(bruto) as Map<String, dynamic>,
    );
  }

  static Future<List<BiometriaDispositivo>> listarPorCpf(
    String cpf, {
    bool incluirRevogados = true,
  }) async {
    final cpfLimpo = CpfValidator.onlyDigits(cpf);
    if (cpfLimpo.length != 11) return const [];
    final db = await BancoDadosService.db;
    final rows = await db.query(
      _tabela,
      where: 'cpf = ? AND excluido = 0',
      whereArgs: [cpfLimpo],
      orderBy: 'atualizada_em DESC',
    );
    final lista = <BiometriaDispositivo>[];
    for (final row in rows) {
      try {
        final bruto = row['dados_json']?.toString() ?? '';
        if (bruto.isEmpty) continue;
        final item = BiometriaDispositivo.fromJson(
          jsonDecode(bruto) as Map<String, dynamic>,
        );
        if (item.excluido) continue;
        if (!incluirRevogados && item.revogado) continue;
        lista.add(item);
      } catch (e) {
        debugPrint('[BiometriasDispositivoService] Erro ao ler item: $e');
      }
    }
    return lista;
  }

  static Future<bool> revogarDispositivo({
    required String cpf,
    required String id,
  }) async {
    final cpfLimpo = CpfValidator.onlyDigits(cpf);
    final atual = await buscarPorId(id);
    if (atual == null || atual.cpf != cpfLimpo || atual.excluido) return false;

    final agora = DateTime.now().toUtc().toIso8601String();
    final atualizado = atual.copyWith(
      revogado: true,
      revogadoEm: agora,
      atualizadaEm: agora,
    );
    final db = await BancoDadosService.db;
    await _salvar(db, atualizado);
    return true;
  }

  static Future<bool> excluirLogicamente({
    required String cpf,
    required String id,
  }) async {
    final cpfLimpo = CpfValidator.onlyDigits(cpf);
    final atual = await buscarPorId(id);
    if (atual == null || atual.cpf != cpfLimpo) return false;

    final agora = DateTime.now().toUtc().toIso8601String();
    final atualizado = atual.copyWith(
      revogado: true,
      revogadoEm: atual.revogadoEm.isNotEmpty ? atual.revogadoEm : agora,
      excluido: true,
      atualizadaEm: agora,
    );
    final db = await BancoDadosService.db;
    await _salvar(db, atualizado);
    return true;
  }

  static Future<void> _salvar(
    Database db,
    BiometriaDispositivo item,
  ) async {
    await db.insert(
      _tabela,
      {
        'id': item.id,
        'cpf': item.cpf,
        'id_dispositivo': item.idDispositivo,
        'atualizada_em': item.atualizadaEm,
        'excluido': item.excluido ? 1 : 0,
        'dados_json': jsonEncode(item.toJson()),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
}
