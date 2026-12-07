import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/core/services/criptografia_service.dart';
import 'package:nous/src/features/auth/models/registro_identidade.dart';
import 'package:nous/src/features/auth/services/cpf_validator.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Serviço soberano para os registros modulares da Identidade do Usuário
/// (Saúde, Patrimônio, Jurídico e Documentos), com assinatura Ed25519 e
/// controle de visibilidade em camadas.
class RegistrosIdentidadeService {
  RegistrosIdentidadeService._();

  static const String _tabela = 'registros_identidade';

  static String _gerarId(String cpfLimpo, CategoriaRegistroIdentidade cat) {
    final ts = DateTime.now().toUtc().microsecondsSinceEpoch;
    final rand = Random.secure().nextInt(999999).toString().padLeft(6, '0');
    return 'reg_${cat.name}_${cpfLimpo}_${ts}_$rand';
  }

  /// Cria e persiste um registro autodeclarado pelo próprio titular do CPF.
  static Future<RegistroIdentidade?> salvarRegistroAutodeclarado({
    required String cpf,
    required CategoriaRegistroIdentidade categoria,
    required String titulo,
    String descricao = '',
    Map<String, dynamic> dadosJson = const {},
    CamadaVisibilidadeIdentidade camada =
        CamadaVisibilidadeIdentidade.privadoAutorizado,
  }) async {
    final cpfLimpo = CpfValidator.onlyDigits(cpf);
    final tituloLimpo = titulo.trim();
    if (cpfLimpo.length != 11 || tituloLimpo.isEmpty) return null;

    final agora = DateTime.now().toUtc().toIso8601String();
    final id = _gerarId(cpfLimpo, categoria);
    final chavePub = await CriptografiaService.obterOuGerarChavePublica(cpfLimpo);

    final base = RegistroIdentidade(
      id: id,
      cpf: cpfLimpo,
      categoria: categoria,
      titulo: tituloLimpo,
      descricao: descricao.trim(),
      dadosJson: dadosJson,
      autodeclarado: true,
      emissorCpf: cpfLimpo,
      emissorNome: 'Titular',
      emissorChavePublica: chavePub,
      camadaVisibilidade: camada,
      criadoEm: agora,
      atualizadaEm: agora,
    );

    final assinatura = await CriptografiaService.assinarDados(
      cpf: cpfLimpo,
      mensagem: base.cargaAssinavel,
    );

    final registro = base.copyWith(assinaturaEmissor: assinatura ?? '');
    final db = await BancoDadosService.db;
    await _salvar(db, registro);
    return registro;
  }

  /// Emite um registro atestado por outro cidadão/entidade, assinado com Ed25519.
  static Future<RegistroIdentidade?> emitirAtestadoAssinado({
    required String cpfTitular,
    required String cpfEmissor,
    required String nomeEmissor,
    required CategoriaRegistroIdentidade categoria,
    required String titulo,
    String descricao = '',
    Map<String, dynamic> dadosJson = const {},
    CamadaVisibilidadeIdentidade camada =
        CamadaVisibilidadeIdentidade.privadoAutorizado,
  }) async {
    final titularLimpo = CpfValidator.onlyDigits(cpfTitular);
    final emissorLimpo = CpfValidator.onlyDigits(cpfEmissor);
    final tituloLimpo = titulo.trim();
    if (titularLimpo.length != 11 ||
        emissorLimpo.length != 11 ||
        tituloLimpo.isEmpty) {
      return null;
    }

    final agora = DateTime.now().toUtc().toIso8601String();
    final id = _gerarId(titularLimpo, categoria);
    final chavePubEmissor =
        await CriptografiaService.obterOuGerarChavePublica(emissorLimpo);

    final base = RegistroIdentidade(
      id: id,
      cpf: titularLimpo,
      categoria: categoria,
      titulo: tituloLimpo,
      descricao: descricao.trim(),
      dadosJson: dadosJson,
      autodeclarado: false,
      emissorCpf: emissorLimpo,
      emissorNome: nomeEmissor.trim().isEmpty ? emissorLimpo : nomeEmissor.trim(),
      emissorChavePublica: chavePubEmissor,
      camadaVisibilidade: camada,
      criadoEm: agora,
      atualizadaEm: agora,
    );

    final assinatura = await CriptografiaService.assinarDados(
      cpf: emissorLimpo,
      mensagem: base.cargaAssinavel,
    );
    if (assinatura == null || assinatura.isEmpty) return null;

    final registro = base.copyWith(assinaturaEmissor: assinatura);
    final db = await BancoDadosService.db;
    await _salvar(db, registro);
    return registro;
  }

  /// Verifica criptograficamente se a assinatura Ed25519 do emissor é autêntica.
  static Future<bool> verificarAssinaturaRegistro(
    RegistroIdentidade registro,
  ) async {
    if (!registro.possuiAssinatura) return false;
    return CriptografiaService.verificarAssinatura(
      mensagem: registro.cargaAssinavel,
      assinaturaHex: registro.assinaturaEmissor,
      chavePublicaHex: registro.emissorChavePublica,
    );
  }

  /// Lista registros ativos do CPF filtrados pela camada de visibilidade.
  static Future<List<RegistroIdentidade>> listarPorCpf(
    String cpf, {
    String? cpfVisualizador,
    List<String> cpfsAutorizados = const [],
    CategoriaRegistroIdentidade? categoria,
  }) async {
    final cpfLimpo = CpfValidator.onlyDigits(cpf);
    if (cpfLimpo.length != 11) return const [];
    final db = await BancoDadosService.db;

    final where = categoria == null
        ? 'cpf = ? AND excluido = 0'
        : 'cpf = ? AND categoria = ? AND excluido = 0';
    final args = categoria == null
        ? <Object?>[cpfLimpo]
        : <Object?>[cpfLimpo, categoria.name];

    final rows = await db.query(
      _tabela,
      where: where,
      whereArgs: args,
      orderBy: 'atualizada_em DESC',
    );

    final visCpf = cpfVisualizador ?? cpfLimpo;
    final lista = <RegistroIdentidade>[];
    for (final row in rows) {
      try {
        final bruto = row['dados_json']?.toString() ?? '';
        if (bruto.isEmpty) continue;
        final item = RegistroIdentidade.fromJson(
          jsonDecode(bruto) as Map<String, dynamic>,
        );
        if (item.podeVisualizar(
          cpfVisualizador: visCpf,
          cpfsAutorizados: cpfsAutorizados,
        )) {
          lista.add(item);
        }
      } catch (e) {
        debugPrint('[RegistrosIdentidadeService] Erro ao ler registro: $e');
      }
    }
    return lista;
  }

  /// Marca logicamente como excluído (sem DELETE físico, compatível com sync).
  static Future<bool> excluirLogicamente({
    required String cpf,
    required String id,
  }) async {
    final cpfLimpo = CpfValidator.onlyDigits(cpf);
    if (cpfLimpo.length != 11 || id.trim().isEmpty) return false;
    final db = await BancoDadosService.db;
    final rows = await db.query(
      _tabela,
      where: 'id = ? AND cpf = ?',
      whereArgs: [id, cpfLimpo],
      limit: 1,
    );
    if (rows.isEmpty) return false;
    final bruto = rows.first['dados_json']?.toString() ?? '';
    if (bruto.isEmpty) return false;
    final atual = RegistroIdentidade.fromJson(
      jsonDecode(bruto) as Map<String, dynamic>,
    );
    final agora = DateTime.now().toUtc().toIso8601String();
    final atualizado = atual.copyWith(excluido: true, atualizadaEm: agora);
    await _salvar(db, atualizado);
    return true;
  }

  static Future<void> _salvar(Database db, RegistroIdentidade item) async {
    await db.insert(
      _tabela,
      {
        'id': item.id,
        'cpf': item.cpf,
        'categoria': item.categoria.name,
        'atualizada_em': item.atualizadaEm,
        'excluido': item.excluido ? 1 : 0,
        'dados_json': jsonEncode(item.toJson()),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
}
