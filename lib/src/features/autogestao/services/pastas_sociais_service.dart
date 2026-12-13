import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/features/autogestao/models/movimento_orcamento_social.dart';
import 'package:nous/src/features/autogestao/models/pasta_social.dart';
import 'package:nous/src/features/autogestao/models/voto_projeto.dart';
import 'package:nous/src/features/busca/models/projeto_comunitario.dart';
import 'package:nous/src/features/busca/services/projetos_comunitarios_service.dart';
import 'package:nous/src/features/pdv/services/rede_local/cliente_rede_local.dart';
import 'package:nous/src/features/pdv/services/rede_local/servidor_rede_local.dart';

enum ResultadoSolicitacaoExclusaoPasta {
  excluidaImediatamente,
  aguardandoConsensoTerceiros,
  naoPermitidaPastaSistema,
}

/// Persistência soberana local e sincronização em rede das Pastas de Gestão Social.
class PastasSociaisService {
  PastasSociaisService._();

  static const String idPastaNous = 'pasta_nous';
  static const List<String> _idsLegadosRemover = [
    'pasta_mundo',
    'pasta_pais',
    'pasta_estado',
    'pasta_municipio',
    'pasta_bairro',
  ];

  static bool _tabelaGarantida = false;
  static bool _seedGarantido = false;
  static final ValueNotifier<int> versaoAtualizacao = ValueNotifier<int>(0);

  static Future<Database> _db() async {
    final db = await BancoDadosService.db;
    if (!_tabelaGarantida) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS pastas_sociais (
          id TEXT PRIMARY KEY,
          dados_json TEXT NOT NULL,
          atualizada_em TEXT NOT NULL
        );
      ''');
      _tabelaGarantida = true;
    }
    if (!_seedGarantido) {
      _seedGarantido = true;
      await _garantirPastaNous(db);
    }
    return db;
  }

  static Future<void> _garantirPastaNous(Database db) async {
    for (final legadoId in _idsLegadosRemover) {
      await db.delete('pastas_sociais', where: 'id = ?', whereArgs: [legadoId]);
    }

    final existente = await db.query(
      'pastas_sociais',
      columns: ['id'],
      where: 'id = ?',
      whereArgs: [idPastaNous],
    );
    if (existente.isNotEmpty) return;

    final baseData = DateTime(2026, 1, 1);
    final pastaNous = PastaSocial(
      id: idPastaNous,
      nome: 'Nous',
      nivel: NivelPastaSocial.comunitaria,
      descricao:
          'Pasta oficial de autossustentação e transparência financeira do SuperApp Nous.',
      ehPadraoSistema: true,
      criadaEm: baseData,
      atualizadaEm: baseData,
    );

    await db.insert(
      'pastas_sociais',
      {
        'id': pastaNous.id,
        'dados_json': jsonEncode(pastaNous.toJson()),
        'atualizada_em': pastaNous.atualizadaEm.toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  static Future<List<PastaSocial>> listarTodas() async {
    final db = await _db();
    final rows = await db.query(
      'pastas_sociais',
      orderBy: 'atualizada_em DESC',
    );
    final lista = <PastaSocial>[];
    for (final row in rows) {
      try {
        final map =
            jsonDecode(row['dados_json'] as String) as Map<String, dynamic>;
        var pasta = PastaSocial.fromJson(map);
        if (pasta.excluida) continue;

        // Regra de 30 dias: se houver exclusão pendente sem resposta há >= 30 dias,
        // aceita automaticamente e conclui a exclusão da pasta.
        if (pasta.exclusaoPendente &&
            pasta.exclusaoSolicitadaEm != null &&
            DateTime.now().difference(pasta.exclusaoSolicitadaEm!).inDays >=
                30) {
          pasta = pasta.copyWith(
            excluida: true,
            exclusaoPendente: false,
            atualizadaEm: DateTime.now(),
          );
          await salvar(pasta);
          await _desvincularProjetosDaPasta(pasta.id);
          continue;
        }

        lista.add(pasta);
      } catch (_) {}
    }

    lista.sort((a, b) {
      if (a.id == idPastaNous) return -1;
      if (b.id == idPastaNous) return 1;
      return b.atualizadaEm.compareTo(a.atualizadaEm);
    });
    return lista;
  }

  static Future<PastaSocial?> obterPorId(String id) async {
    if (id.trim().isEmpty) return null;
    final todas = await listarTodas();
    for (final p in todas) {
      if (p.id == id) return p;
    }
    return null;
  }

  static Future<void> salvar(
    PastaSocial pasta, {
    bool originadoDaRede = false,
  }) async {
    final db = await _db();
    await db.insert(
      'pastas_sociais',
      {
        'id': pasta.id,
        'dados_json': jsonEncode(pasta.toJson()),
        'atualizada_em': pasta.atualizadaEm.toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    versaoAtualizacao.value++;
    if (!originadoDaRede) {
      final evento = {
        'tipo': 'pasta_social_salva',
        'pasta': pasta.toJson(),
      };
      if (ServidorRedeLocal().ativo) {
        ServidorRedeLocal().notificarTodos(evento);
      } else if (ClienteRedeLocal().conectado) {
        ClienteRedeLocal().enviarEventoWs(evento);
      }
    }
  }

  static Future<PastaSocial> criarPasta({
    required String nome,
    required NivelPastaSocial nivel,
    required String descricao,
    required String criadorCpf,
    required String criadorNome,
    String caminhoFoto = '',
  }) async {
    final agora = DateTime.now();
    final cpfLimpo = criadorCpf.replaceAll(RegExp(r'\D'), '');
    final pasta = PastaSocial(
      id: 'pasta_${agora.millisecondsSinceEpoch}',
      nome: nome.trim(),
      nivel: nivel,
      descricao: descricao.trim(),
      caminhoFoto: caminhoFoto,
      criadorCpf: cpfLimpo,
      criadorNome: criadorNome.trim(),
      membrosCpfs: cpfLimpo.isEmpty ? const [] : [cpfLimpo],
      saldoPublico: 0.0,
      movimentos: const [],
      ehPadraoSistema: false,
      criadaEm: agora,
      atualizadaEm: agora,
    );
    await salvar(pasta);
    return pasta;
  }

  static Future<PastaSocial> atualizarDadosPasta({
    required PastaSocial pasta,
    required String nome,
    required String descricao,
    String? caminhoFoto,
  }) async {
    final atualizada = pasta.copyWith(
      nome: nome.trim().isNotEmpty ? nome.trim() : pasta.nome,
      descricao: descricao.trim(),
      caminhoFoto: caminhoFoto ?? pasta.caminhoFoto,
      atualizadaEm: DateTime.now(),
    );
    await salvar(atualizada);
    return atualizada;
  }

  static Future<PastaSocial> alternarParticipacao({
    required PastaSocial pasta,
    required String cpfUsuario,
  }) async {
    final cpfLimpo = cpfUsuario.replaceAll(RegExp(r'\D'), '');
    if (cpfLimpo.isEmpty) return pasta;
    final membros = List<String>.from(pasta.membrosCpfs);
    final jaParticipa = membros.any(
      (m) => m.replaceAll(RegExp(r'\D'), '') == cpfLimpo,
    );
    if (jaParticipa) {
      membros.removeWhere((m) => m.replaceAll(RegExp(r'\D'), '') == cpfLimpo);
    } else {
      membros.add(cpfLimpo);
    }
    final atualizada = pasta.copyWith(
      membrosCpfs: membros,
      atualizadaEm: DateTime.now(),
    );
    await salvar(atualizada);
    return atualizada;
  }

  static Future<PastaSocial> registrarMovimento({
    required PastaSocial pasta,
    required TipoMovimentoOrcamentoSocial tipo,
    required double valor,
    required String autorCpf,
    required String autorNome,
    required String motivo,
    String comentario = '',
    String projetoId = '',
  }) async {
    if (valor <= 0) return pasta;
    final agora = DateTime.now();
    final mov = MovimentoOrcamentoSocial(
      id: 'mov_${agora.millisecondsSinceEpoch}_${pasta.movimentos.length}',
      tipo: tipo,
      valor: valor,
      autorCpf: autorCpf.replaceAll(RegExp(r'\D'), ''),
      autorNome: autorNome.trim(),
      motivo: motivo.trim(),
      comentario: comentario.trim(),
      descricao: motivo.trim(),
      projetoId: projetoId,
      dataHora: agora,
    );
    final novaLista = [mov, ...pasta.movimentos];
    final atualizada = pasta.copyWith(
      saldoPublico: _recalcularSaldo(novaLista),
      movimentos: novaLista,
      atualizadaEm: agora,
    );
    await salvar(atualizada);
    return atualizada;
  }

  static Future<PastaSocial> adicionarFotoGaleria({
    required PastaSocial pasta,
    required String caminho,
  }) async {
    if (caminho.trim().isEmpty) return pasta;
    final atualizada = pasta.copyWith(
      galeria: [...pasta.galeria, caminho.trim()],
      atualizadaEm: DateTime.now(),
    );
    await salvar(atualizada);
    return atualizada;
  }

  static Future<PastaSocial> registrarComentario({
    required PastaSocial pasta,
    required String autorCpf,
    required String autorNome,
    required String texto,
  }) async {
    if (texto.trim().isEmpty) return pasta;
    final agora = DateTime.now();
    final comentario = ComentarioPastaSocial(
      id: 'com_${agora.millisecondsSinceEpoch}',
      autorCpf: autorCpf.replaceAll(RegExp(r'\D'), ''),
      autorNome: autorNome.trim(),
      texto: texto.trim(),
      dataHora: agora,
    );
    final atualizada = pasta.copyWith(
      comentarios: [comentario, ...pasta.comentarios],
      atualizadaEm: agora,
    );
    await salvar(atualizada);
    return atualizada;
  }

  static Future<PastaSocial> registrarDenuncia({
    required PastaSocial pasta,
    required String autorCpf,
    required String autorNome,
    required String motivo,
  }) async {
    if (motivo.trim().isEmpty) return pasta;
    final agora = DateTime.now();
    final denuncia = DenunciaProjeto(
      cpfAutor: autorCpf.replaceAll(RegExp(r'\D'), ''),
      nomeAutor: autorNome.trim(),
      motivo: motivo.trim(),
      dataHora: agora,
    );
    final atualizada = pasta.copyWith(
      denuncias: [denuncia, ...pasta.denuncias],
      atualizadaEm: agora,
    );
    await salvar(atualizada);
    return atualizada;
  }

  static Future<PastaSocial> registrarCompartilhamento(PastaSocial pasta) async {
    final atualizada = pasta.copyWith(
      compartilhamentos: pasta.compartilhamentos + 1,
      atualizadaEm: DateTime.now(),
    );
    await salvar(atualizada);
    return atualizada;
  }

  /// Tenta excluir uma pasta. Se houver projetos de terceiros vinculados,
  /// inicia o consenso de exclusão (notificando donos; auto-aceite em 30 dias).
  static Future<ResultadoSolicitacaoExclusaoPasta>
  solicitarOuExecutarExclusaoPasta({
    required PastaSocial pasta,
    required String solicitanteCpf,
    required List<ProjetoComunitario> projetosVinculados,
    required Future<void> Function(List<String> cpfsTerceiros)
    onNotificarTerceiros,
  }) async {
    if (pasta.ehPadraoSistema || pasta.id == idPastaNous) {
      return ResultadoSolicitacaoExclusaoPasta.naoPermitidaPastaSistema;
    }

    final criadorNorm = pasta.criadorCpf.replaceAll(RegExp(r'\D'), '');
    final cpfsTerceiros = <String>{};
    for (final proj in projetosVinculados) {
      final donoProj = proj.criadorCpf.replaceAll(RegExp(r'\D'), '');
      if (donoProj.isNotEmpty && donoProj != criadorNorm) {
        cpfsTerceiros.add(donoProj);
      }
    }

    if (cpfsTerceiros.isEmpty) {
      final excluida = pasta.copyWith(
        excluida: true,
        exclusaoPendente: false,
        atualizadaEm: DateTime.now(),
      );
      await salvar(excluida);
      await _desvincularProjetosDaPasta(pasta.id);
      return ResultadoSolicitacaoExclusaoPasta.excluidaImediatamente;
    }

    final pendente = pasta.copyWith(
      exclusaoPendente: true,
      exclusaoSolicitadaEm: DateTime.now(),
      pendentesExclusaoCpfs: cpfsTerceiros.toList(),
      aprovacoesExclusaoCpfs: const [],
      atualizadaEm: DateTime.now(),
    );
    await salvar(pendente);
    await onNotificarTerceiros(cpfsTerceiros.toList());
    return ResultadoSolicitacaoExclusaoPasta.aguardandoConsensoTerceiros;
  }

  static Future<void> registrarAceiteExclusaoPasta({
    required String pastaId,
    required String cpfAceitante,
  }) async {
    final pasta = await obterPorId(pastaId);
    if (pasta == null || !pasta.exclusaoPendente) return;
    final cpfLimpo = cpfAceitante.replaceAll(RegExp(r'\D'), '');
    if (cpfLimpo.isEmpty) return;

    final aprovacoes = <String>{
      ...pasta.aprovacoesExclusaoCpfs.map(
        (e) => e.replaceAll(RegExp(r'\D'), ''),
      ),
      cpfLimpo,
    };
    final todosAprovaram = pasta.pendentesExclusaoCpfs.every(
      (p) => aprovacoes.contains(p.replaceAll(RegExp(r'\D'), '')),
    );

    if (todosAprovaram) {
      await salvar(
        pasta.copyWith(
          aprovacoesExclusaoCpfs: aprovacoes.toList(),
          exclusaoPendente: false,
          excluida: true,
          atualizadaEm: DateTime.now(),
        ),
      );
      await _desvincularProjetosDaPasta(pasta.id);
    } else {
      await salvar(
        pasta.copyWith(
          aprovacoesExclusaoCpfs: aprovacoes.toList(),
          atualizadaEm: DateTime.now(),
        ),
      );
    }
  }

  static Future<void> _desvincularProjetosDaPasta(String pastaId) async {
    final projetos = await ProjetosComunitariosService.listarTodos();
    for (final p in projetos) {
      if (p.pastaId == pastaId) {
        await ProjetosComunitariosService.salvar(
          p.copyWith(
            pastaId: '',
            pastaNome: '',
            atualizadoEm: DateTime.now(),
          ),
        );
      }
    }
  }

  static Future<void> mesclarRemotas(List<PastaSocial> remotas) async {
    if (remotas.isEmpty) return;
    final db = await _db();
    final rows = await db.query('pastas_sociais');
    final locais = <String, PastaSocial>{};
    for (final row in rows) {
      try {
        final p = PastaSocial.fromJson(
          jsonDecode(row['dados_json'] as String) as Map<String, dynamic>,
        );
        locais[p.id] = p;
      } catch (_) {}
    }

    var alterou = false;
    for (final r in remotas) {
      if (_idsLegadosRemover.contains(r.id)) continue;
      final local = locais[r.id];
      if (local == null) {
        await salvar(r, originadoDaRede: true);
        alterou = true;
        continue;
      }
      final base = r.atualizadaEm.isAfter(local.atualizadaEm) ? r : local;
      final movsMap = <String, MovimentoOrcamentoSocial>{};
      for (final m in local.movimentos) {
        movsMap[m.id] = m;
      }
      for (final m in r.movimentos) {
        movsMap.putIfAbsent(m.id, () => m);
      }
      final movsUnidos = movsMap.values.toList()
        ..sort((a, b) => b.dataHora.compareTo(a.dataHora));

      final membrosUnidos = {
        ...local.membrosCpfs,
        ...r.membrosCpfs,
      }.toList();

      final aprovacoesUnidas = {
        ...local.aprovacoesExclusaoCpfs,
        ...r.aprovacoesExclusaoCpfs,
      }.toList();

      final galeriaUnida = {...local.galeria, ...r.galeria}.toList();

      final comentariosMap = <String, ComentarioPastaSocial>{};
      for (final c in local.comentarios) {
        comentariosMap[c.id] = c;
      }
      for (final c in r.comentarios) {
        comentariosMap.putIfAbsent(c.id, () => c);
      }
      final comentariosUnidos = comentariosMap.values.toList()
        ..sort((a, b) => a.dataHora.compareTo(b.dataHora));

      final denunciasMap = <String, DenunciaProjeto>{};
      for (final d in [...local.denuncias, ...r.denuncias]) {
        final chave = '${d.cpfAutor}|${d.motivo}|${d.dataHora.millisecondsSinceEpoch}';
        denunciasMap.putIfAbsent(chave, () => d);
      }
      final denunciasUnidas = denunciasMap.values.toList();

      final saldoUnido = _recalcularSaldo(movsUnidos);
      final mudouAlgo =
          r.atualizadaEm.isAfter(local.atualizadaEm) ||
          movsUnidos.length != local.movimentos.length ||
          membrosUnidos.length != local.membrosCpfs.length ||
          aprovacoesUnidas.length != local.aprovacoesExclusaoCpfs.length ||
          galeriaUnida.length != local.galeria.length ||
          comentariosUnidos.length != local.comentarios.length ||
          denunciasUnidas.length != local.denuncias.length;

      if (mudouAlgo) {
        await salvar(
          base.copyWith(
            membrosCpfs: membrosUnidos,
            movimentos: movsUnidos,
            saldoPublico: saldoUnido,
            aprovacoesExclusaoCpfs: aprovacoesUnidas,
            galeria: galeriaUnida,
            comentarios: comentariosUnidos,
            denuncias: denunciasUnidas,
            excluida: local.excluida || r.excluida,
          ),
          originadoDaRede: true,
        );
        alterou = true;
      }
    }
    if (alterou) {
      versaoAtualizacao.value++;
    }
  }

  static double _recalcularSaldo(List<MovimentoOrcamentoSocial> movimentos) {
    var total = 0.0;
    for (final m in movimentos) {
      if (m.ehEntrada) {
        total += m.valor;
      } else {
        total -= m.valor;
      }
    }
    return total < 0 ? 0.0 : total;
  }
}
