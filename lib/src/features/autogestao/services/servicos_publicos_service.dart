import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/core/utils/validadores_documentos_br.dart';
import 'package:nous/src/features/autogestao/models/atuacao_cargo_publico.dart';
import 'package:nous/src/features/autogestao/models/demanda_servico_publico.dart';
import 'package:nous/src/features/autogestao/models/prestador_servico_publico.dart';
import 'package:nous/src/features/autogestao/models/problema_servico_publico.dart';
import 'package:nous/src/features/autogestao/models/servico_publico_item.dart';
import 'package:nous/src/features/autogestao/services/atuacao_cargos_service.dart';
import 'package:nous/src/features/pdv/services/rede_local/cliente_rede_local.dart';
import 'package:nous/src/features/pdv/services/rede_local/servidor_rede_local.dart';

/// Repositório local-first e sincronizador WS do Motor Comum de Serviços Públicos
/// (Prestadores habilitados, Problemas humanos/técnicos da Gerência e Demandas).
class ServicosPublicosService {
  ServicosPublicosService._();

  static final ValueNotifier<int> versaoAtualizacao = ValueNotifier<int>(0);
  static bool _tabelasGarantidas = false;

  @visibleForTesting
  static void resetarEstadoParaTestes() {
    _tabelasGarantidas = false;
  }

  static Future<Database> _db() async {
    final db = await BancoDadosService.db;
    if (!_tabelasGarantidas) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS prestadores_servico_publico (
          id TEXT PRIMARY KEY,
          servico_id TEXT NOT NULL,
          cpf TEXT NOT NULL,
          dados_json TEXT NOT NULL,
          atualizada_em TEXT NOT NULL
        )
      ''');
      await db.execute('''
        CREATE TABLE IF NOT EXISTS problemas_servico_publico (
          id TEXT PRIMARY KEY,
          servico_id TEXT NOT NULL,
          dados_json TEXT NOT NULL,
          atualizada_em TEXT NOT NULL
        )
      ''');
      await db.execute('''
        CREATE TABLE IF NOT EXISTS demandas_servico_publico (
          id TEXT PRIMARY KEY,
          servico_id TEXT NOT NULL,
          dados_json TEXT NOT NULL,
          atualizada_em TEXT NOT NULL
        )
      ''');
      await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_prestadores_servico_id ON prestadores_servico_publico (servico_id, atualizada_em DESC);',
      );
      await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_problemas_servico_id ON problemas_servico_publico (servico_id, atualizada_em DESC);',
      );
      await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_demandas_servico_id ON demandas_servico_publico (servico_id, atualizada_em DESC);',
      );
      await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_prestadores_atualizada ON prestadores_servico_publico (atualizada_em DESC);',
      );
      await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_problemas_atualizada ON problemas_servico_publico (atualizada_em DESC);',
      );
      await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_demandas_atualizada ON demandas_servico_publico (atualizada_em DESC);',
      );
      _tabelasGarantidas = true;
    }
    return db;
  }

  static void _despacharWs(Map<String, dynamic> payload) {
    if (ServidorRedeLocal().ativo) {
      ServidorRedeLocal().notificarTodos(payload);
    } else if (ClienteRedeLocal().conectado) {
      ClienteRedeLocal().enviarEventoWs(payload);
    }
  }

  // ===================== PRESTADORES =====================

  static Future<List<PrestadorServicoPublico>> listarPrestadores({
    String? servicoPublicoId,
    bool incluirExcluidos = false,
  }) async {
    final db = await _db();
    final rows = servicoPublicoId == null
        ? await db.query(
            'prestadores_servico_publico',
            orderBy: 'atualizada_em DESC',
          )
        : await db.query(
            'prestadores_servico_publico',
            where: 'servico_id = ?',
            whereArgs: [servicoPublicoId],
            orderBy: 'atualizada_em DESC',
          );
    final res = <PrestadorServicoPublico>[];
    for (final r in rows) {
      try {
        final item = PrestadorServicoPublico.fromJson(
          jsonDecode(r['dados_json'] as String) as Map<String, dynamic>,
        );
        if (incluirExcluidos || !item.excluido) res.add(item);
      } catch (_) {}
    }
    return res;
  }

  static Future<PrestadorServicoPublico?> obterPrestadorDoUsuario({
    required String servicoPublicoId,
    required String cpf,
  }) async {
    final norm = ValidadoresDocumentosBr.normalizarCpf(cpf);
    if (norm.isEmpty) return null;
    final lista = await listarPrestadores(servicoPublicoId: servicoPublicoId);
    return lista
        .where(
          (p) => ValidadoresDocumentosBr.normalizarCpf(p.cpf) == norm,
        )
        .firstOrNull;
  }

  static Future<void> salvarPrestador(
    PrestadorServicoPublico prestador, {
    bool originadoDaRede = false,
    bool registrarCargoTimeline = false,
  }) async {
    final db = await _db();
    await db.insert(
      'prestadores_servico_publico',
      {
        'id': prestador.id,
        'servico_id': prestador.servicoPublicoId,
        'cpf': ValidadoresDocumentosBr.normalizarCpf(prestador.cpf),
        'dados_json': jsonEncode(prestador.toJson()),
        'atualizada_em': prestador.atualizadaEm.toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    versaoAtualizacao.value++;
    if (!originadoDaRede) {
      _despacharWs({
        'tipo': 'prestador_servico_salvo',
        'prestador': prestador.toJson(),
      });
    }
    if (registrarCargoTimeline) {
      final area = ServicoPublicoItem.porId(prestador.servicoPublicoId);
      await AtuacaoCargosService.registrarAtuacao(
        cpfProfissional: prestador.cpf,
        nomeProfissional: prestador.nome,
        perfilProfissionalId: prestador.perfilProfissionalId,
        perfilProfissionalNome: prestador.perfilProfissionalNome,
        cargoTitulo: prestador.cargo,
        areaServicoId: prestador.servicoPublicoId,
        areaServicoTitulo: area?.titulo ?? prestador.servicoPublicoId,
        tipo: TipoAtuacaoCargo.cargoAssumido,
        resumoPublico:
            'Habilitado como ${prestador.cargo}${prestador.especialidade.isNotEmpty ? ' (${prestador.especialidade})' : ''} — vínculo ${prestador.rotuloVinculo}.',
        referenciaEntidadeId: prestador.id,
      );
    }
  }

  static Future<PrestadorServicoPublico?> avaliarPrestador({
    required String prestadorId,
    required String autorCpf,
    required String autorNome,
    required int nota,
    String comentario = '',
  }) async {
    final todos = await listarPrestadores();
    final atual = todos.where((p) => p.id == prestadorId).firstOrNull;
    if (atual == null) return null;
    final cpfLimpo = ValidadoresDocumentosBr.normalizarCpf(autorCpf);
    final novas = [
      ...atual.avaliacoes.where(
        (a) => ValidadoresDocumentosBr.normalizarCpf(a.autorCpf) != cpfLimpo,
      ),
      AvaliacaoServicoPublico(
        id: 'av_${DateTime.now().microsecondsSinceEpoch}_$cpfLimpo',
        autorCpf: cpfLimpo,
        autorNome: autorNome,
        nota: nota.clamp(1, 5),
        comentario: comentario.trim(),
        data: DateTime.now(),
      ),
    ];
    final atualizado = atual.copyWith(
      avaliacoes: novas,
      atualizadaEm: DateTime.now(),
    );
    await salvarPrestador(atualizado);
    return atualizado;
  }

  static Future<void> mesclarPrestadoresRemotos(
    List<PrestadorServicoPublico> remotas,
  ) async {
    if (remotas.isEmpty) return;
    final locais = await listarPrestadores(incluirExcluidos: true);
    final mapa = {for (final p in locais) p.id: p};
    for (final r in remotas) {
      final local = mapa[r.id];
      if (local == null) {
        await salvarPrestador(r, originadoDaRede: true);
        continue;
      }
      final base = r.atualizadaEm.isAfter(local.atualizadaEm) ? r : local;
      final avMapa = <String, AvaliacaoServicoPublico>{
        for (final a in local.avaliacoes) a.id: a,
        for (final a in r.avaliacoes) a.id: a,
      };
      await salvarPrestador(
        base.copyWith(
          avaliacoes: avMapa.values.toList(),
          excluido: local.excluido || r.excluido,
        ),
        originadoDaRede: true,
      );
    }
  }

  // ===================== PROBLEMAS (GERÊNCIA) =====================

  static Future<List<ProblemaServicoPublico>> listarProblemas({
    String? servicoPublicoId,
    bool incluirExcluidos = false,
  }) async {
    final db = await _db();
    final rows = servicoPublicoId == null
        ? await db.query(
            'problemas_servico_publico',
            orderBy: 'atualizada_em DESC',
          )
        : await db.query(
            'problemas_servico_publico',
            where: 'servico_id = ?',
            whereArgs: [servicoPublicoId],
            orderBy: 'atualizada_em DESC',
          );
    final res = <ProblemaServicoPublico>[];
    for (final r in rows) {
      try {
        final item = ProblemaServicoPublico.fromJson(
          jsonDecode(r['dados_json'] as String) as Map<String, dynamic>,
        );
        if (incluirExcluidos || !item.excluido) res.add(item);
      } catch (_) {}
    }
    return res;
  }

  static Future<ProblemaServicoPublico> relatarProblema({
    required String servicoPublicoId,
    required CategoriaProblemaServico categoria,
    required String titulo,
    required String descricao,
    required String autorCpf,
    required String autorNome,
    required String papelAutor,
  }) async {
    final agora = DateTime.now();
    final problema = ProblemaServicoPublico(
      id: 'prob_${agora.microsecondsSinceEpoch}',
      servicoPublicoId: servicoPublicoId,
      categoria: categoria,
      titulo: titulo.trim(),
      descricao: descricao.trim(),
      autorCpf: ValidadoresDocumentosBr.normalizarCpf(autorCpf),
      autorNome: autorNome.trim(),
      papelAutor: papelAutor.trim(),
      apoiadoresCpfs: [ValidadoresDocumentosBr.normalizarCpf(autorCpf)],
      criadoEm: agora,
      atualizadaEm: agora,
    );
    await salvarProblema(problema);
    return problema;
  }

  static Future<void> salvarProblema(
    ProblemaServicoPublico problema, {
    bool originadoDaRede = false,
  }) async {
    final db = await _db();
    await db.insert(
      'problemas_servico_publico',
      {
        'id': problema.id,
        'servico_id': problema.servicoPublicoId,
        'dados_json': jsonEncode(problema.toJson()),
        'atualizada_em': problema.atualizadaEm.toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    versaoAtualizacao.value++;
    if (!originadoDaRede) {
      _despacharWs({
        'tipo': 'problema_servico_salvo',
        'problema': problema.toJson(),
      });
    }
  }

  static Future<ProblemaServicoPublico?> adicionarRespostaProblema({
    required String problemaId,
    required String autorCpf,
    required String autorNome,
    required String papelAutor,
    required String texto,
  }) async {
    final todos = await listarProblemas();
    final atual = todos.where((p) => p.id == problemaId).firstOrNull;
    if (atual == null) return null;
    final nova = RespostaProblemaServico(
      id: 'resp_${DateTime.now().microsecondsSinceEpoch}',
      autorCpf: ValidadoresDocumentosBr.normalizarCpf(autorCpf),
      autorNome: autorNome.trim(),
      papelAutor: papelAutor.trim(),
      texto: texto.trim(),
      data: DateTime.now(),
    );
    final atualizado = atual.copyWith(
      respostas: [...atual.respostas, nova],
      status: atual.status == StatusProblemaServico.aberto
          ? StatusProblemaServico.emAnalise
          : atual.status,
      atualizadaEm: DateTime.now(),
    );
    await salvarProblema(atualizado);
    return atualizado;
  }

  static Future<ProblemaServicoPublico?> vincularProjetoAgora({
    required String problemaId,
    required String projetoAgoraId,
  }) async {
    final todos = await listarProblemas();
    final atual = todos.where((p) => p.id == problemaId).firstOrNull;
    if (atual == null) return null;
    final atualizado = atual.copyWith(
      projetoAgoraId: projetoAgoraId,
      status: StatusProblemaServico.encaminhadoAgora,
      atualizadaEm: DateTime.now(),
    );
    await salvarProblema(atualizado);
    return atualizado;
  }

  static Future<ProblemaServicoPublico?> marcarProblemaResolvido({
    required String problemaId,
    required String autorCpf,
    required String autorNome,
    String perfilProfissionalId = '',
    String perfilProfissionalNome = '',
  }) async {
    final todos = await listarProblemas();
    final atual = todos.where((p) => p.id == problemaId).firstOrNull;
    if (atual == null) return null;
    final atualizado = atual.copyWith(
      status: StatusProblemaServico.resolvido,
      atualizadaEm: DateTime.now(),
    );
    await salvarProblema(atualizado);
    final area = ServicoPublicoItem.porId(atual.servicoPublicoId);
    await AtuacaoCargosService.registrarAtuacao(
      cpfProfissional: autorCpf,
      nomeProfissional: autorNome,
      perfilProfissionalId: perfilProfissionalId,
      perfilProfissionalNome: perfilProfissionalNome,
      cargoTitulo: 'Gerência Comunitária',
      areaServicoId: atual.servicoPublicoId,
      areaServicoTitulo: area?.titulo ?? atual.servicoPublicoId,
      tipo: TipoAtuacaoCargo.problemaResolvido,
      resumoPublico: 'Problema resolvido na Gerência: "${atual.titulo}".',
      referenciaEntidadeId: atual.id,
    );
    return atualizado;
  }

  static Future<void> mesclarProblemasRemotos(
    List<ProblemaServicoPublico> remotas,
  ) async {
    if (remotas.isEmpty) return;
    final locais = await listarProblemas(incluirExcluidos: true);
    final mapa = {for (final p in locais) p.id: p};
    for (final r in remotas) {
      final local = mapa[r.id];
      if (local == null) {
        await salvarProblema(r, originadoDaRede: true);
        continue;
      }
      final base = r.atualizadaEm.isAfter(local.atualizadaEm) ? r : local;
      final respMapa = {
        for (final x in local.respostas) x.id: x,
        for (final x in r.respostas) x.id: x,
      };
      final apoiadores = {...local.apoiadoresCpfs, ...r.apoiadoresCpfs}.toList();
      await salvarProblema(
        base.copyWith(
          respostas: respMapa.values.toList(),
          apoiadoresCpfs: apoiadores,
          projetoAgoraId: base.projetoAgoraId.isNotEmpty
              ? base.projetoAgoraId
              : (local.projetoAgoraId.isNotEmpty
                  ? local.projetoAgoraId
                  : r.projetoAgoraId),
          excluido: local.excluido || r.excluido,
        ),
        originadoDaRede: true,
      );
    }
  }

  // ===================== DEMANDAS GENÉRICAS =====================

  static Future<List<DemandaServicoPublico>> listarDemandas({
    String? servicoPublicoId,
    bool incluirExcluidos = false,
  }) async {
    final db = await _db();
    final rows = servicoPublicoId == null
        ? await db.query(
            'demandas_servico_publico',
            orderBy: 'atualizada_em DESC',
          )
        : await db.query(
            'demandas_servico_publico',
            where: 'servico_id = ?',
            whereArgs: [servicoPublicoId],
            orderBy: 'atualizada_em DESC',
          );
    final res = <DemandaServicoPublico>[];
    for (final r in rows) {
      try {
        final item = DemandaServicoPublico.fromJson(
          jsonDecode(r['dados_json'] as String) as Map<String, dynamic>,
        );
        if (incluirExcluidos || !item.excluido) res.add(item);
      } catch (_) {}
    }
    return res;
  }

  static Future<void> salvarDemanda(
    DemandaServicoPublico demanda, {
    bool originadoDaRede = false,
  }) async {
    final db = await _db();
    await db.insert(
      'demandas_servico_publico',
      {
        'id': demanda.id,
        'servico_id': demanda.servicoPublicoId,
        'dados_json': jsonEncode(demanda.toJson()),
        'atualizada_em': demanda.atualizadaEm.toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    versaoAtualizacao.value++;
    if (!originadoDaRede) {
      _despacharWs({
        'tipo': 'demanda_servico_salva',
        'demanda': demanda.toJson(),
      });
    }
  }

  static Future<void> mesclarDemandasRemotas(
    List<DemandaServicoPublico> remotas,
  ) async {
    if (remotas.isEmpty) return;
    final locais = await listarDemandas(incluirExcluidos: true);
    final mapa = {for (final d in locais) d.id: d};
    for (final r in remotas) {
      final local = mapa[r.id];
      if (local == null ||
          r.atualizadaEm.isAfter(local.atualizadaEm) ||
          (r.excluido && !local.excluido)) {
        await salvarDemanda(
          local == null
              ? r
              : r.copyWith(excluido: local.excluido || r.excluido),
          originadoDaRede: true,
        );
      }
    }
  }
}
