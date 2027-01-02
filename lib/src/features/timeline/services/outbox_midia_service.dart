import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:nous/src/core/services/gerador_id.dart';
import 'package:nous/src/features/auth/services/contas_nous_service.dart';
import 'package:nous/src/features/pdv/services/imagem_service.dart';
import 'package:nous/src/features/pdv/services/rede_local/transferencia_arquivos_rede.dart';
import 'package:nous/src/features/timeline/models/publicacao_social.dart';
import 'package:nous/src/features/timeline/services/timeline_midia_service.dart';
import 'package:nous/src/features/timeline/services/timeline_repositorio_sqlite.dart';

/// Fila Outbox persistida em SQLite para garantir entrega confiável de mídias
/// (posts, stories e avatares) criadas offline até o servidor balcão.
class OutboxMidiaService {
  OutboxMidiaService._();

  static final ValueNotifier<int> pendenciasNotifier = ValueNotifier<int>(0);
  static bool _tabelaGarantida = false;
  static bool _drenando = false;

  static Future<Database> _obterDb() async {
    final db = await TimelineRepositorioSqlite.obterDb();
    if (!_tabelaGarantida) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS outbox_midias (
          id TEXT PRIMARY KEY,
          entidade_tipo TEXT NOT NULL,
          entidade_id TEXT NOT NULL,
          caminho_local TEXT NOT NULL,
          eh_imagem INTEGER NOT NULL DEFAULT 1,
          tentativas INTEGER NOT NULL DEFAULT 0,
          criado_em TEXT NOT NULL,
          ultimo_erro TEXT NOT NULL DEFAULT '',
          autor_cpf TEXT NOT NULL DEFAULT ''
        );
      ''');
      try {
        await db.execute(
          "ALTER TABLE outbox_midias ADD COLUMN autor_cpf TEXT NOT NULL DEFAULT '';",
        );
      } catch (_) {}
      await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_outbox_midias_entidade ON outbox_midias (entidade_tipo, entidade_id);',
      );
      await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_outbox_midias_autor_criado ON outbox_midias (autor_cpf, criado_em);',
      );
      _tabelaGarantida = true;
    }
    return db;
  }

  static Future<void> atualizarContagemPendencias({String? cpfLogado}) async {
    try {
      final db = await _obterDb();
      final cpfLimpo = (cpfLogado ?? '').replaceAll(RegExp(r'\D'), '');
      final res = cpfLimpo.length == 11
          ? await db.rawQuery(
              'SELECT COUNT(*) as total FROM outbox_midias WHERE autor_cpf = ? AND tentativas < ?',
              [cpfLimpo, 10],
            )
          : await db.rawQuery(
              'SELECT COUNT(*) as total FROM outbox_midias WHERE tentativas < ?',
              [10],
            );
      final total = (res.firstOrNull?['total'] as num?)?.toInt() ?? 0;
      if (pendenciasNotifier.value != total) {
        pendenciasNotifier.value = total;
      }
    } catch (_) {}
  }

  /// Enfileira uma mídia local para upload posterior quando houver conexão.
  static Future<void> enfileirar({
    required String entidadeTipo,
    required String entidadeId,
    required String caminhoLocal,
    bool ehImagem = true,
    String autorCpf = '',
  }) async {
    final limpo = caminhoLocal.trim();
    if (limpo.isEmpty || ImagemService.ehAsset(limpo)) return;
    final cpfLimpo = autorCpf.replaceAll(RegExp(r'\D'), '');

    try {
      final db = await _obterDb();
      final existentes = await db.query(
        'outbox_midias',
        columns: ['id'],
        where: 'entidade_tipo = ? AND entidade_id = ? AND caminho_local = ?',
        whereArgs: [entidadeTipo, entidadeId, limpo],
        limit: 1,
      );
      if (existentes.isNotEmpty) return;

      await db.insert('outbox_midias', {
        'id': gerarIdUnico(),
        'entidade_tipo': entidadeTipo,
        'entidade_id': entidadeId,
        'caminho_local': limpo,
        'eh_imagem': ehImagem ? 1 : 0,
        'tentativas': 0,
        'criado_em': DateTime.now().toIso8601String(),
        'ultimo_erro': '',
        'autor_cpf': cpfLimpo,
      });
      await atualizarContagemPendencias();
    } catch (e) {
      debugPrint('[OutboxMidiaService] Erro ao enfileirar mídia: $e');
    }
  }

  static Future<void> _tentarBackfillAutorCpfLegado(Database db) async {
    try {
      final orfaos = await db.query(
        'outbox_midias',
        columns: ['id', 'entidade_tipo', 'entidade_id'],
        where: "autor_cpf = ''",
        limit: 50,
      );
      for (final row in orfaos) {
        final id = row['id'] as String;
        final tipo = row['entidade_tipo'] as String? ?? '';
        final entId = row['entidade_id'] as String? ?? '';
        var autor = '';
        if (tipo == 'publicacao') {
          final pub = await TimelineRepositorioSqlite.buscarPublicacaoPorId(entId);
          autor = (pub?.autorCpf ?? '').replaceAll(RegExp(r'\D'), '');
        } else if (tipo == 'story') {
          final rows = await db.query(
            'stories_sociais',
            columns: ['autor_cpf'],
            where: 'id = ?',
            whereArgs: [entId],
            limit: 1,
          );
          autor = (rows.firstOrNull?['autor_cpf']?.toString() ?? '')
              .replaceAll(RegExp(r'\D'), '');
        } else if (tipo == 'avatar_usuario') {
          autor = entId.replaceAll(RegExp(r'\D'), '');
        }
        if (autor.length == 11) {
          await db.update(
            'outbox_midias',
            {'autor_cpf': autor},
            where: 'id = ?',
            whereArgs: [id],
          );
        }
      }
    } catch (_) {}
  }

  /// Drena a fila enviando apenas as mídias pertencentes ao [cpfLogado]
  /// (quando informado), evitando que outra conta envie mídias offline alheias.
  static Future<int> drenarFila({
    required String ip,
    required int porta,
    String? cpfLogado,
    bool Function()? sessaoAindaValida,
    int maxTentativas = 10,
  }) async {
    if (_drenando || ip.trim().isEmpty || porta <= 0) return 0;
    _drenando = true;
    int enviadas = 0;

    try {
      final db = await _obterDb();
      await _tentarBackfillAutorCpfLegado(db);
      final cpfLimpo = (cpfLogado ?? '').replaceAll(RegExp(r'\D'), '');
      final rows = cpfLimpo.length == 11
          ? await db.query(
              'outbox_midias',
              where: 'autor_cpf = ? AND tentativas < ?',
              whereArgs: [cpfLimpo, maxTentativas],
              orderBy: 'criado_em ASC',
              limit: 50,
            )
          : await db.query(
              'outbox_midias',
              where: 'tentativas < ?',
              whereArgs: [maxTentativas],
              orderBy: 'criado_em ASC',
              limit: 50,
            );
      if (rows.isEmpty) {
        await atualizarContagemPendencias(cpfLogado: cpfLimpo);
        return 0;
      }

      final transfer = TransferenciaArquivosRede();
      for (final row in rows) {
        if (sessaoAindaValida != null && !sessaoAindaValida()) {
          break;
        }
        final id = row['id'] as String;
        final tipo = row['entidade_tipo'] as String;
        final entidadeId = row['entidade_id'] as String;
        final caminhoOriginal = row['caminho_local'] as String;
        final ehImagem = (row['eh_imagem'] as int? ?? 1) == 1;
        final tentativas = row['tentativas'] as int? ?? 0;

        final local = TimelineMidiaService.resolverCaminhoMidiaSync(
              caminhoOriginal,
            ) ??
            ImagemService.resolverCaminhoExistente(caminhoOriginal);

        if (local == null || !File(local).existsSync()) {
          await db.delete('outbox_midias', where: 'id = ?', whereArgs: [id]);
          continue;
        }

        try {
          final remoto = ehImagem
              ? await transfer.enviarUploadImagemParaServidor(
                  ipServidor: ip,
                  portaServidor: porta,
                  caminhoLocal: local,
                )
              : await transfer.enviarUploadAnexoParaServidor(
                  ipServidor: ip,
                  portaServidor: porta,
                  caminhoLocal: local,
                  subpasta: 'timeline_midias',
                );

          final uploadConfirmado =
              remoto.isNotEmpty && remoto != local && remoto != caminhoOriginal;
          final remotoCanonico = uploadConfirmado
              ? ImagemService.paraCaminhoRelativoCanonico(remoto)
              : '';
          if (uploadConfirmado && remotoCanonico.isNotEmpty) {
            await _atualizarEntidadeComCaminhoRemoto(
              tipo: tipo,
              entidadeId: entidadeId,
              caminhoAntigo: caminhoOriginal,
              caminhoRemoto: remotoCanonico,
            );
            await db.delete('outbox_midias', where: 'id = ?', whereArgs: [id]);
            enviadas++;
          } else {
            await db.update(
              'outbox_midias',
              {
                'tentativas': tentativas + 1,
                'ultimo_erro': 'Servidor não retornou caminho válido',
              },
              where: 'id = ?',
              whereArgs: [id],
            );
          }
        } catch (e) {
          await db.update(
            'outbox_midias',
            {
              'tentativas': tentativas + 1,
              'ultimo_erro': e.toString(),
            },
            where: 'id = ?',
            whereArgs: [id],
          );
        }
      }

      await atualizarContagemPendencias();
    } catch (e) {
      debugPrint('[OutboxMidiaService] Erro ao drenar fila: $e');
    } finally {
      _drenando = false;
    }

    return enviadas;
  }

  static Future<void> _atualizarEntidadeComCaminhoRemoto({
    required String tipo,
    required String entidadeId,
    required String caminhoAntigo,
    required String caminhoRemoto,
  }) async {
    if (caminhoAntigo == caminhoRemoto) return;
    if (tipo == 'publicacao') {
      final pub = await TimelineRepositorioSqlite.buscarPublicacaoPorId(
        entidadeId,
      );
      if (pub != null) {
        var alterou = false;
        final novasMidias = <MidiaPublicacao>[];
        for (final m in pub.midias) {
          if (m.caminhoRelativo == caminhoAntigo) {
            novasMidias.add(m.copyWith(caminhoRelativo: caminhoRemoto));
            alterou = true;
          } else {
            novasMidias.add(m);
          }
        }
        final novaFotoAutor =
            pub.autorFoto == caminhoAntigo ? caminhoRemoto : pub.autorFoto;
        if (novaFotoAutor != pub.autorFoto) alterou = true;
        final novaCapa =
            pub.capaCaminho == caminhoAntigo ? caminhoRemoto : pub.capaCaminho;
        if (novaCapa != pub.capaCaminho) alterou = true;
        if (alterou) {
          await TimelineRepositorioSqlite.salvarPublicacao(
            pub.copyWith(
              midias: novasMidias,
              autorFoto: novaFotoAutor,
              capaCaminho: novaCapa,
              atualizadaEm: DateTime.now(),
            ),
          );
        }
      }
    } else if (tipo == 'story') {
      final st = await TimelineRepositorioSqlite.buscarStoryPorId(entidadeId);
      if (st != null) {
        final novoMidia =
            st.caminhoMidia == caminhoAntigo ? caminhoRemoto : st.caminhoMidia;
        final novoAutorFoto =
            st.autorFoto == caminhoAntigo ? caminhoRemoto : st.autorFoto;
        if (novoMidia != st.caminhoMidia || novoAutorFoto != st.autorFoto) {
          await TimelineRepositorioSqlite.salvarStory(
            st.copyWith(
              caminhoMidia: novoMidia,
              autorFoto: novoAutorFoto,
              atualizadoEm: DateTime.now(),
            ),
          );
        }
      }
    } else if (tipo == 'usuario') {
      final conta = await ContasNousService.buscarPorCpf(entidadeId);
      if (conta != null) {
        final novaFoto =
            conta.foto == caminhoAntigo ? caminhoRemoto : conta.foto;
        final novaFotoPub = conta.fotoPublica == caminhoAntigo
            ? caminhoRemoto
            : conta.fotoPublica;
        if (novaFoto != conta.foto || novaFotoPub != conta.fotoPublica) {
          await ContasNousService.salvar(
            conta.copyWith(foto: novaFoto, fotoPublica: novaFotoPub),
          );
        }
      }
    }
  }
}
