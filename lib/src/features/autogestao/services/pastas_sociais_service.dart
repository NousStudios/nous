import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/features/autogestao/models/movimento_orcamento_social.dart';
import 'package:nous/src/features/autogestao/models/pasta_social.dart';
import 'package:nous/src/features/pdv/services/rede_local/cliente_rede_local.dart';
import 'package:nous/src/features/pdv/services/rede_local/servidor_rede_local.dart';

/// Persistência soberana local e sincronização em rede das Pastas de Gestão Social.
class PastasSociaisService {
  PastasSociaisService._();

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
      await _garantirPastasPadrao(db);
    }
    return db;
  }

  static Future<void> _garantirPastasPadrao(Database db) async {
    final existentes = await db.query('pastas_sociais', columns: ['id']);
    final idsExistentes = existentes.map((r) => r['id'] as String).toSet();
    final baseData = DateTime(2026, 1, 1);

    final padroes = <PastaSocial>[
      PastaSocial(
        id: 'pasta_mundo',
        nome: 'Mundo',
        nivel: NivelPastaSocial.mundo,
        descricao:
            'Pasta global de cooperação internacional, causas ambientais e solidariedade sem fronteiras.',
        ehPadraoSistema: true,
        criadaEm: baseData,
        atualizadaEm: baseData,
      ),
      PastaSocial(
        id: 'pasta_pais',
        nome: 'País',
        nivel: NivelPastaSocial.pais,
        descricao:
            'Pasta nacional para projetos públicos, infraestrutura e iniciativas de alcance federal.',
        ehPadraoSistema: true,
        criadaEm: baseData,
        atualizadaEm: baseData,
      ),
      PastaSocial(
        id: 'pasta_estado',
        nome: 'Estado',
        nivel: NivelPastaSocial.estado,
        descricao:
            'Pasta estadual para coordenação regional de saúde, educação, transporte e projetos coletivos.',
        ehPadraoSistema: true,
        criadaEm: baseData,
        atualizadaEm: baseData,
      ),
      PastaSocial(
        id: 'pasta_municipio',
        nome: 'Município',
        nivel: NivelPastaSocial.municipio,
        descricao:
            'Pasta municipal para administrar a cidade de forma direta, transparente e colaborativa.',
        ehPadraoSistema: true,
        criadaEm: baseData,
        atualizadaEm: baseData,
      ),
      PastaSocial(
        id: 'pasta_bairro',
        nome: 'Bairro',
        nivel: NivelPastaSocial.bairro,
        descricao:
            'Pasta do bairro para resolver demandas imediatas da vizinhança e obras comunitárias.',
        ehPadraoSistema: true,
        criadaEm: baseData,
        atualizadaEm: baseData,
      ),
    ];

    for (final pasta in padroes) {
      if (!idsExistentes.contains(pasta.id)) {
        await db.insert(
          'pastas_sociais',
          {
            'id': pasta.id,
            'dados_json': jsonEncode(pasta.toJson()),
            'atualizada_em': pasta.atualizadaEm.toIso8601String(),
          },
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
    }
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
        final pasta = PastaSocial.fromJson(map);
        if (!pasta.excluida) {
          lista.add(pasta);
        }
      } catch (_) {}
    }
    lista.sort((a, b) {
      if (a.ehPadraoSistema != b.ehPadraoSistema) {
        return a.ehPadraoSistema ? -1 : 1;
      }
      if (a.ehPadraoSistema && b.ehPadraoSistema) {
        return b.nivel.index.compareTo(a.nivel.index);
      }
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

  static Future<PastaSocial> registrarDoacao({
    required PastaSocial pasta,
    required double valor,
    required String autorCpf,
    required String autorNome,
    String descricao = '',
  }) async {
    if (valor <= 0) return pasta;
    final agora = DateTime.now();
    final mov = MovimentoOrcamentoSocial(
      id: 'mov_${agora.millisecondsSinceEpoch}_${pasta.movimentos.length}',
      tipo: TipoMovimentoOrcamentoSocial.doacao,
      valor: valor,
      autorCpf: autorCpf.replaceAll(RegExp(r'\D'), ''),
      autorNome: autorNome.trim(),
      descricao: descricao.trim().isEmpty
          ? 'Contribuição pública para a pasta ${pasta.nome}'
          : descricao.trim(),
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

  static Future<PastaSocial?> aprovarRepasseParaProjeto({
    required PastaSocial pasta,
    required String projetoId,
    required String projetoTitulo,
    required double valor,
    required String autorCpf,
    required String autorNome,
  }) async {
    if (valor <= 0 || valor > pasta.saldoPublico) return null;
    final agora = DateTime.now();
    final mov = MovimentoOrcamentoSocial(
      id: 'rep_${agora.millisecondsSinceEpoch}_${pasta.movimentos.length}',
      tipo: TipoMovimentoOrcamentoSocial.repasseProjeto,
      valor: valor,
      autorCpf: autorCpf.replaceAll(RegExp(r'\D'), ''),
      autorNome: autorNome.trim(),
      descricao: 'Repasse aprovado para o projeto "$projetoTitulo"',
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

  static Future<void> mesclarRemotas(List<PastaSocial> remotas) async {
    if (remotas.isEmpty) return;
    final locais = {for (final p in await listarTodas()) p.id: p};
    var alterou = false;
    for (final r in remotas) {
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

      final saldoUnido = _recalcularSaldo(movsUnidos);
      final mudouAlgo =
          r.atualizadaEm.isAfter(local.atualizadaEm) ||
          movsUnidos.length != local.movimentos.length ||
          membrosUnidos.length != local.membrosCpfs.length;

      if (mudouAlgo) {
        await salvar(
          base.copyWith(
            membrosCpfs: membrosUnidos,
            movimentos: movsUnidos,
            saldoPublico: saldoUnido,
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
