import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/features/autogestao/models/movimento_orcamento_social.dart';
import 'package:nous/src/features/autogestao/models/voto_projeto.dart';
import 'package:nous/src/features/busca/models/projeto_comunitario.dart';
import 'package:nous/src/features/pdv/services/rede_local/cliente_rede_local.dart';
import 'package:nous/src/features/pdv/services/rede_local/servidor_rede_local.dart';

/// Persistência soberana local dos Projetos Comunitários (Mapa + Governança + Autogestão).
class ProjetosComunitariosService {
  ProjetosComunitariosService._();

  static bool _tabelaGarantida = false;
  static final ValueNotifier<int> versaoAtualizacao = ValueNotifier<int>(0);

  static Future<Database> _db() async {
    final db = await BancoDadosService.db;
    if (!_tabelaGarantida) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS projetos_comunitarios (
          id TEXT PRIMARY KEY,
          dados_json TEXT NOT NULL,
          atualizado_em TEXT NOT NULL
        );
      ''');
      _tabelaGarantida = true;
    }
    return db;
  }

  static Future<List<ProjetoComunitario>> listarTodos({
    bool incluirExcluidos = false,
  }) async {
    final db = await _db();
    final rows = await db.query(
      'projetos_comunitarios',
      orderBy: 'atualizado_em DESC',
    );
    final lista = <ProjetoComunitario>[];
    for (final row in rows) {
      try {
        final map =
            jsonDecode(row['dados_json'] as String) as Map<String, dynamic>;
        final proj = ProjetoComunitario.fromJson(map);
        if (incluirExcluidos || !proj.excluido) {
          lista.add(proj);
        }
      } catch (_) {}
    }
    return lista;
  }

  static Future<ProjetoComunitario?> obterPorId(String id) async {
    if (id.trim().isEmpty) return null;
    final todos = await listarTodos();
    for (final p in todos) {
      if (p.id == id) return p;
    }
    return null;
  }

  static Future<void> salvar(
    ProjetoComunitario projeto, {
    bool originadoDaRede = false,
  }) async {
    final db = await _db();
    await db.insert(
      'projetos_comunitarios',
      {
        'id': projeto.id,
        'dados_json': jsonEncode(projeto.toJson()),
        'atualizado_em': projeto.atualizadoEm.toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    versaoAtualizacao.value++;
    if (!originadoDaRede) {
      final evento = {
        'tipo': 'projeto_comunitario_salvo',
        'projeto': projeto.toJson(),
      };
      if (ServidorRedeLocal().ativo) {
        ServidorRedeLocal().notificarTodos(evento);
      } else if (ClienteRedeLocal().conectado) {
        ClienteRedeLocal().enviarEventoWs(evento);
      }
    }
  }

  static Future<void> mesclarRemotos(List<ProjetoComunitario> remotos) async {
    if (remotos.isEmpty) return;
    final locais = {
      for (final p in await listarTodos(incluirExcluidos: true)) p.id: p,
    };
    var alterou = false;
    for (final r in remotos) {
      final local = locais[r.id];
      if (local == null) {
        await salvar(r, originadoDaRede: true);
        alterou = true;
      } else {
        final base = r.atualizadoEm.isAfter(local.atualizadoEm) ? r : local;
        final apoiosUnidos = {
          ...local.apoiadoresCpfs,
          ...r.apoiadoresCpfs,
        }.toList();

        // Mescla votos por CPF mantendo o mais recente e preservando históricos
        final votosMap = <String, VotoProjeto>{};
        for (final v in local.votos) {
          votosMap[v.cpf.replaceAll(RegExp(r'\D'), '')] = v;
        }
        for (final v in r.votos) {
          final k = v.cpf.replaceAll(RegExp(r'\D'), '');
          final atual = votosMap[k];
          if (atual == null || v.atualizadoEm.isAfter(atual.atualizadoEm)) {
            votosMap[k] = v;
          }
        }
        final votosUnidos = votosMap.values.toList()
          ..sort((a, b) => b.atualizadoEm.compareTo(a.atualizadoEm));

        // Mescla movimentações financeiras de forma monotônica (por ID)
        final movsMap = <String, MovimentoOrcamentoSocial>{};
        for (final m in local.movimentosFinanceiros) {
          movsMap[m.id] = m;
        }
        for (final m in r.movimentosFinanceiros) {
          movsMap.putIfAbsent(m.id, () => m);
        }
        final movsUnidos = movsMap.values.toList()
          ..sort((a, b) => b.dataHora.compareTo(a.dataHora));
        final arrecadadoCalculado = movsUnidos.fold<double>(
          0.0,
          (acc, m) => acc + (m.ehEntrada ? m.valor : 0.0),
        );

        // Mescla denúncias
        final denunciasChave = <String, DenunciaProjeto>{};
        for (final d in [...local.denuncias, ...r.denuncias]) {
          denunciasChave['${d.cpfAutor}_${d.dataHora.toIso8601String()}'] = d;
        }

        final mudou =
            r.atualizadoEm.isAfter(local.atualizadoEm) ||
            apoiosUnidos.length != local.apoiadoresCpfs.length ||
            votosUnidos.length != local.votos.length ||
            movsUnidos.length != local.movimentosFinanceiros.length ||
            denunciasChave.length != local.denuncias.length;

        if (mudou) {
          await salvar(
            base.copyWith(
              apoiadoresCpfs: apoiosUnidos,
              votos: votosUnidos,
              movimentosFinanceiros: movsUnidos,
              valorArrecadado: arrecadadoCalculado > base.valorArrecadado
                  ? arrecadadoCalculado
                  : base.valorArrecadado,
              denuncias: denunciasChave.values.toList(),
            ),
            originadoDaRede: true,
          );
          alterou = true;
        }
      }
    }
    if (alterou) {
      versaoAtualizacao.value++;
    }
  }

  static Future<ProjetoComunitario> alternarApoio({
    required ProjetoComunitario projeto,
    required String cpfUsuario,
  }) async {
    final cpfNorm = cpfUsuario.replaceAll(RegExp(r'\D'), '');
    if (cpfNorm.isEmpty) return projeto;
    final apoiadores = List<String>.from(projeto.apoiadoresCpfs);
    if (apoiadores.contains(cpfNorm)) {
      apoiadores.remove(cpfNorm);
    } else {
      apoiadores.add(cpfNorm);
    }
    final atualizado = projeto.copyWith(
      apoiadoresCpfs: apoiadores,
      atualizadoEm: DateTime.now(),
    );
    await salvar(atualizado);
    return atualizado;
  }

  /// Registra ou edita um voto público justificado. Se já existia voto do CPF,
  /// preserva o voto anterior no histórico público imutável.
  static Future<ProjetoComunitario> registrarVotoJustificado({
    required ProjetoComunitario projeto,
    required String cpfUsuario,
    required String nomeUsuario,
    required bool favoravel,
    required String justificativa,
    bool ehPropostaAlternativa = false,
  }) async {
    final cpfNorm = cpfUsuario.replaceAll(RegExp(r'\D'), '');
    final textoLimpo = justificativa.trim();
    if (cpfNorm.isEmpty || textoLimpo.isEmpty) return projeto;

    final agora = DateTime.now();
    final votos = List<VotoProjeto>.from(projeto.votos);
    final idxExistente = votos.indexWhere(
      (v) => v.cpf.replaceAll(RegExp(r'\D'), '') == cpfNorm,
    );

    if (idxExistente >= 0) {
      final anterior = votos[idxExistente];
      final historicoAtualizado = [
        ...anterior.historico,
        HistoricoEdicaoVoto(
          favoravelAnterior: anterior.favoravel,
          justificativaAnterior: anterior.justificativa,
          eraPropostaAlternativa: anterior.ehPropostaAlternativa,
          alteradoEm: agora,
        ),
      ];
      votos[idxExistente] = anterior.copyWith(
        nome: nomeUsuario.trim().isNotEmpty ? nomeUsuario.trim() : anterior.nome,
        favoravel: favoravel,
        justificativa: textoLimpo,
        ehPropostaAlternativa: ehPropostaAlternativa,
        atualizadoEm: agora,
        historico: historicoAtualizado,
      );
    } else {
      votos.insert(
        0,
        VotoProjeto(
          cpf: cpfNorm,
          nome: nomeUsuario.trim(),
          favoravel: favoravel,
          justificativa: textoLimpo,
          ehPropostaAlternativa: ehPropostaAlternativa,
          votadoEm: agora,
          atualizadoEm: agora,
        ),
      );
    }

    final apoiadores = List<String>.from(projeto.apoiadoresCpfs);
    if (favoravel && !apoiadores.contains(cpfNorm)) {
      apoiadores.add(cpfNorm);
    } else if (!favoravel) {
      apoiadores.remove(cpfNorm);
    }

    final atualizado = projeto.copyWith(
      votos: votos,
      apoiadoresCpfs: apoiadores,
      atualizadoEm: agora,
    );
    await salvar(atualizado);
    return atualizado;
  }

  static Future<ProjetoComunitario> registrarDoacaoProjeto({
    required ProjetoComunitario projeto,
    required double valor,
    required String autorCpf,
    required String autorNome,
    String descricao = '',
  }) async {
    if (valor <= 0) return projeto;
    final agora = DateTime.now();
    final mov = MovimentoOrcamentoSocial(
      id: 'proj_mov_${agora.millisecondsSinceEpoch}_${projeto.movimentosFinanceiros.length}',
      tipo: TipoMovimentoOrcamentoSocial.doacao,
      valor: valor,
      autorCpf: autorCpf.replaceAll(RegExp(r'\D'), ''),
      autorNome: autorNome.trim(),
      descricao: descricao.trim().isEmpty
          ? 'Doação pública para o projeto "${projeto.titulo}"'
          : descricao.trim(),
      projetoId: projeto.id,
      dataHora: agora,
    );
    final novaLista = [mov, ...projeto.movimentosFinanceiros];
    final novoTotal = novaLista.fold<double>(
      0.0,
      (acc, m) => acc + (m.ehEntrada ? m.valor : 0.0),
    );
    final atualizado = projeto.copyWith(
      movimentosFinanceiros: novaLista,
      valorArrecadado: novoTotal,
      atualizadoEm: agora,
    );
    await salvar(atualizado);
    return atualizado;
  }

  static Future<ProjetoComunitario> registrarDenunciaProjeto({
    required ProjetoComunitario projeto,
    required String autorCpf,
    required String autorNome,
    required String motivo,
  }) async {
    if (motivo.trim().isEmpty) return projeto;
    final agora = DateTime.now();
    final denuncia = DenunciaProjeto(
      cpfAutor: autorCpf.replaceAll(RegExp(r'\D'), ''),
      nomeAutor: autorNome.trim(),
      motivo: motivo.trim(),
      dataHora: agora,
    );
    final atualizado = projeto.copyWith(
      denuncias: [denuncia, ...projeto.denuncias],
      atualizadoEm: agora,
    );
    await salvar(atualizado);
    return atualizado;
  }

  static Future<ProjetoComunitario> registrarCompartilhamento(
    ProjetoComunitario projeto,
  ) async {
    final atualizado = projeto.copyWith(
      compartilhamentos: projeto.compartilhamentos + 1,
      atualizadoEm: DateTime.now(),
    );
    await salvar(atualizado);
    return atualizado;
  }

  static Future<ProjetoComunitario> assumirResponsabilidade({
    required ProjetoComunitario projeto,
    required String cpfUsuario,
    required String nomeUsuario,
  }) async {
    final atualizado = projeto.copyWith(
      responsavelCpf: cpfUsuario.replaceAll(RegExp(r'\D'), ''),
      responsavelNome: nomeUsuario,
      status: StatusProjetoComunitario.emAndamento,
      atualizadoEm: DateTime.now(),
    );
    await salvar(atualizado);
    return atualizado;
  }

  static Future<ProjetoComunitario> atualizarStatus({
    required ProjetoComunitario projeto,
    required StatusProjetoComunitario status,
  }) async {
    final atualizado = projeto.copyWith(
      status: status,
      atualizadoEm: DateTime.now(),
    );
    await salvar(atualizado);
    return atualizado;
  }
}
