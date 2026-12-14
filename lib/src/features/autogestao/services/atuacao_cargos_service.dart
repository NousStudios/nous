import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/core/utils/validadores_documentos_br.dart';
import 'package:nous/src/features/autogestao/models/atuacao_cargo_publico.dart';
import 'package:nous/src/features/pdv/services/rede_local/cliente_rede_local.dart';
import 'package:nous/src/features/pdv/services/rede_local/servidor_rede_local.dart';

/// Persistência SQLite e sincronização em rede local da Timeline de Cargos.
class AtuacaoCargosService {
  AtuacaoCargosService._();

  static final ValueNotifier<int> versaoAtualizacao = ValueNotifier<int>(0);
  static bool _tabelaGarantida = false;

  @visibleForTesting
  static void resetarEstadoParaTestes() {
    _tabelaGarantida = false;
  }

  static Future<Database> _db() async {
    final db = await BancoDadosService.db;
    if (!_tabelaGarantida) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS atuacoes_cargos_publicos (
          id TEXT PRIMARY KEY,
          cpf_profissional TEXT NOT NULL,
          perfil_profissional_id TEXT NOT NULL,
          dados_json TEXT NOT NULL,
          atualizada_em TEXT NOT NULL
        )
      ''');
      await db.execute('''
        CREATE INDEX IF NOT EXISTS idx_atuacoes_cargos_cpf
        ON atuacoes_cargos_publicos (cpf_profissional)
      ''');
      await db.execute('''
        CREATE INDEX IF NOT EXISTS idx_atuacoes_cargos_perfil
        ON atuacoes_cargos_publicos (perfil_profissional_id)
      ''');
      _tabelaGarantida = true;
    }
    return db;
  }

  static Future<List<AtuacaoCargoPublico>> listarTodas({
    bool incluirExcluidas = false,
  }) async {
    final db = await _db();
    final rows = await db.query(
      'atuacoes_cargos_publicos',
      orderBy: 'atualizada_em DESC',
    );
    final itens = <AtuacaoCargoPublico>[];
    for (final row in rows) {
      try {
        final item = AtuacaoCargoPublico.fromJson(
          jsonDecode(row['dados_json'] as String) as Map<String, dynamic>,
        );
        if (incluirExcluidas || !item.excluido) {
          itens.add(item);
        }
      } catch (_) {}
    }
    itens.sort((a, b) => b.criadaEm.compareTo(a.criadaEm));
    return itens;
  }

  static Future<List<AtuacaoCargoPublico>> listarPorCpf(String cpf) async {
    final cpfNorm = ValidadoresDocumentosBr.normalizarCpf(cpf);
    if (cpfNorm.isEmpty) return const [];
    final todas = await listarTodas();
    return todas
        .where(
          (a) => ValidadoresDocumentosBr.normalizarCpf(a.cpfProfissional) ==
              cpfNorm,
        )
        .toList();
  }

  static Future<List<AtuacaoCargoPublico>> listarPorPerfilProfissional(
    String perfilId,
  ) async {
    if (perfilId.trim().isEmpty) return const [];
    final todas = await listarTodas();
    return todas.where((a) => a.perfilProfissionalId == perfilId).toList();
  }

  static Future<AtuacaoCargoPublico> registrarAtuacao({
    required String cpfProfissional,
    required String nomeProfissional,
    String perfilProfissionalId = '',
    String perfilProfissionalNome = '',
    required String cargoTitulo,
    String areaServicoId = '',
    String areaServicoTitulo = '',
    TipoAtuacaoCargo tipo = TipoAtuacaoCargo.servicoPrestado,
    required String resumoPublico,
    String referenciaEntidadeId = '',
    double? notaAvaliacao,
  }) async {
    final agora = DateTime.now();
    final cpfLimpo = ValidadoresDocumentosBr.normalizarCpf(cpfProfissional);
    final atuacao = AtuacaoCargoPublico(
      id: 'cargo_${agora.microsecondsSinceEpoch}_$cpfLimpo',
      cpfProfissional: cpfLimpo,
      nomeProfissional: nomeProfissional.trim(),
      perfilProfissionalId: perfilProfissionalId.trim(),
      perfilProfissionalNome: perfilProfissionalNome.trim(),
      cargoTitulo: cargoTitulo.trim(),
      areaServicoId: areaServicoId.trim(),
      areaServicoTitulo: areaServicoTitulo.trim(),
      tipo: tipo,
      resumoPublico: resumoPublico.trim(),
      referenciaEntidadeId: referenciaEntidadeId.trim(),
      notaAvaliacao: notaAvaliacao,
      criadaEm: agora,
      atualizadaEm: agora,
    );
    await salvar(atuacao);
    return atuacao;
  }

  static Future<void> salvar(
    AtuacaoCargoPublico atuacao, {
    bool originadoDaRede = false,
  }) async {
    final db = await _db();
    await db.insert(
      'atuacoes_cargos_publicos',
      {
        'id': atuacao.id,
        'cpf_profissional':
            ValidadoresDocumentosBr.normalizarCpf(atuacao.cpfProfissional),
        'perfil_profissional_id': atuacao.perfilProfissionalId,
        'dados_json': jsonEncode(atuacao.toJson()),
        'atualizada_em': atuacao.atualizadaEm.toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    versaoAtualizacao.value++;
    if (!originadoDaRede) {
      _transmitir(atuacao);
    }
  }

  static Future<void> mesclarRemotas(List<AtuacaoCargoPublico> remotas) async {
    if (remotas.isEmpty) return;
    final locais = await listarTodas(incluirExcluidas: true);
    final mapaLocal = {for (final a in locais) a.id: a};
    bool mudou = false;

    for (final r in remotas) {
      final local = mapaLocal[r.id];
      if (local == null ||
          r.atualizadaEm.isAfter(local.atualizadaEm) ||
          (r.excluido && !local.excluido)) {
        await salvar(
          local == null
              ? r
              : r.copyWith(excluido: local.excluido || r.excluido),
          originadoDaRede: true,
        );
        mudou = true;
      }
    }
    if (mudou) {
      versaoAtualizacao.value++;
    }
  }

  static void _transmitir(AtuacaoCargoPublico atuacao) {
    final payload = {
      'tipo': 'atuacao_cargo_salva',
      'atuacao': atuacao.toJson(),
    };
    if (ServidorRedeLocal().ativo) {
      ServidorRedeLocal().notificarTodos(payload);
    } else if (ClienteRedeLocal().conectado) {
      ClienteRedeLocal().enviarEventoWs(payload);
    }
  }
}
