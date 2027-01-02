import 'package:flutter/foundation.dart';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:file_selector/file_selector.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/core/services/cofre_mestre_nativo_service.dart';
import 'package:nous/src/core/services/criptografia_service.dart';
import 'package:nous/src/core/services/preferencias_soberanas_service.dart';
import 'package:nous/src/features/auth/models/usuario_nous.dart';
import 'package:nous/src/features/auth/services/contas_nous_service.dart';
import 'package:nous/src/features/chat/services/helpers/chat_sqlite_schema_helper.dart';
import 'package:nous/src/features/delivery/models/corrida_frete.dart';
import 'package:nous/src/features/delivery/services/corridas_repositorio.dart';
import 'package:nous/src/features/notificacoes/models/convite_loja.dart';
import 'package:nous/src/features/notificacoes/services/convites_service.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/referencia_loja.dart';
import 'package:nous/src/features/pdv/services/backup_integridade_e_desduplicacao_helper.dart';
import 'package:nous/src/features/pdv/services/backup_merge_helper.dart';
import 'package:nous/src/features/pdv/services/imagem_service.dart';
import 'package:nous/src/features/pdv/services/loja/lojas_excluidas_service.dart';
import 'package:nous/src/features/pdv/services/lojas_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class ResultadoImportacao {
  final int contasImportadas;
  final int lojasImportadas;
  final int referenciasImportadas;
  final int convitesImportados;
  final int conversasImportadas;
  final int mensagensImportadas;
  final int midiasImportadas;

  const ResultadoImportacao({
    required this.contasImportadas,
    required this.lojasImportadas,
    required this.referenciasImportadas,
    required this.convitesImportados,
    this.conversasImportadas = 0,
    this.mensagensImportadas = 0,
    this.midiasImportadas = 0,
  });

  int get total =>
      contasImportadas +
      lojasImportadas +
      referenciasImportadas +
      convitesImportados +
      conversasImportadas +
      mensagensImportadas +
      midiasImportadas;

  bool get vazio => total == 0;
}

class BackupService {
  BackupService._();

  static Future<Map<String, dynamic>> gerarJson({
    bool incluirMidias = true,
    bool incluirChavesPrivadas = true,
    String? cpfAssinante,
  }) async {
    final contas = await ContasNousService.carregarTodas();
    final db = await BancoDadosService.db;

    final cpfs = <String>{};
    for (final c in contas) {
      if (c.cpf.isNotEmpty) cpfs.add(c.cpf);
    }

    final rowsLojas = await db.rawQuery('SELECT DISTINCT cpf_dono FROM lojas');
    for (final r in rowsLojas) {
      final cpf = r['cpf_dono']?.toString() ?? '';
      if (cpf.isNotEmpty) cpfs.add(cpf);
    }

    final rowsRefs = await db.rawQuery('SELECT DISTINCT cpf FROM referencias_loja');
    for (final r in rowsRefs) {
      final cpf = r['cpf']?.toString() ?? '';
      if (cpf.isNotEmpty) cpfs.add(cpf);
    }

    final cofres = <Map<String, dynamic>>[];
    for (final cpf in cpfs) {
      final lojas = await LojasService.carregar(cpf, completo: true);
      final refs = await LojasService.carregarReferencias(cpf);
      if (lojas.isNotEmpty || refs.isNotEmpty) {
        cofres.add({
          'cpf': cpf,
          'lojas': lojas.map((l) => l.toJson()).toList(),
          'referencias': refs.map((r) => r.toJson()).toList(),
        });
      }
    }

    final rowsConvites =
        await db.rawQuery('SELECT DISTINCT cpf_destinatario FROM convites');
    final convites = <Map<String, dynamic>>[];
    for (final r in rowsConvites) {
      final cpf = r['cpf_destinatario']?.toString() ?? '';
      if (cpf.isEmpty) continue;
      final lista = await ConvitesService.carregar(cpf);
      if (lista.isNotEmpty) {
        convites.add({
          'cpf': cpf,
          'convites': lista.map((c) => c.toJson()).toList(),
        });
      }
    }

    // Exportação do Chat (Conversas e Mensagens) e Chaves/Validações Soberanas
    List<Map<String, dynamic>> conversasChat = [];
    List<Map<String, dynamic>> mensagensChat = [];
    List<Map<String, dynamic>> chavesSeguras = [];
    List<Map<String, dynamic>> chavesTroca = [];
    List<Map<String, dynamic>> validacoesIdentidade = [];
    try {
      conversasChat = await db.query('conversas_chat');
      mensagensChat = await db.query('mensagens_chat');
    } catch (e) {
      debugPrint('[BackupService] Erro não fatal: $e');
    }
    if (incluirChavesPrivadas) {
      try {
        final rawSeguras = await db.query('cofre_chaves_seguras');
        chavesSeguras = [
          for (final r in rawSeguras)
            {
              ...r,
              if ((r['chave_privada_hex']?.toString() ?? '').isNotEmpty)
                'chave_privada_hex':
                    await CofreMestreNativoService.decifrarChavePrivada(
                  r['chave_privada_hex'].toString(),
                ),
            },
        ];
      } catch (e) {
        debugPrint('[BackupService] Erro não fatal: $e');
      }
      try {
        final rawTroca = await db.query('cofre_chaves_troca');
        chavesTroca = [
          for (final r in rawTroca)
            {
              ...r,
              if ((r['chave_privada_hex']?.toString() ?? '').isNotEmpty)
                'chave_privada_hex':
                    await CofreMestreNativoService.decifrarChavePrivada(
                  r['chave_privada_hex'].toString(),
                ),
            },
        ];
      } catch (e) {
        debugPrint('[BackupService] Erro não fatal: $e');
      }
    }
    List<Map<String, dynamic>> corridasFrete = [];
    try {
      validacoesIdentidade = await db.query('validacoes_identidade');
    } catch (e) {
      debugPrint('[BackupService] Erro não fatal: $e');
    }
    try {
      corridasFrete = await db.query('corridas_frete');
    } catch (e) {
      debugPrint('[BackupService] Erro não fatal: $e');
    }
    Future<List<Map<String, dynamic>>> lerTabelaOpcional(String tabela) async {
      try {
        return await db.query(tabela);
      } catch (_) {
        return const [];
      }
    }
    final consultasSaude = await lerTabelaOpcional('consultas_saude');
    final agendasSaude = await lerTabelaOpcional('agendas_saude');
    final cursosAutogeridos = await lerTabelaOpcional('cursos_autogeridos');
    final publicacoesSociais = await lerTabelaOpcional('publicacoes_sociais');
    final storiesSociais = await lerTabelaOpcional('stories_sociais');
    final pastasSociais = await lerTabelaOpcional('pastas_sociais');
    final projetosComunitarios = await lerTabelaOpcional('projetos_comunitarios');
    final atuacoesCargosPublicos = await lerTabelaOpcional('atuacoes_cargos_publicos');
    final carteiraLancamentos = await lerTabelaOpcional('carteira_lancamentos');
    final transacoesPagamento = await lerTabelaOpcional('transacoes_pagamento');

    // Exportação de Mídias Físicas (Fotos, Logos, Áudios) em Base64
    final midias = <String, String>{};
    if (incluirMidias) {
      try {
        const limiteTotalMidiasBytes = 150 * 1024 * 1024;
        var bytesAcumulados = 0;
        final baseDir = await ImagemService.obterDiretorioBase();
        final subPastas = [
          Directory('${baseDir.path}/imagens'),
          Directory('${baseDir.path}/audios'),
          Directory('${baseDir.path}/anexos'),
        ];
        for (final dir in subPastas) {
          if (!await dir.exists()) continue;
          await for (final item
              in dir.list(recursive: true, followLinks: false)) {
            if (bytesAcumulados >= limiteTotalMidiasBytes) break;
            if (item is File && await item.exists()) {
              final tamanho = await item.length();
              if (tamanho > 0 &&
                  tamanho <= 8 * 1024 * 1024 &&
                  bytesAcumulados + tamanho <= limiteTotalMidiasBytes) {
                final rel = p
                    .relative(item.path, from: baseDir.path)
                    .replaceAll('\\', '/');
                if (!midias.containsKey(rel)) {
                  try {
                    final bytes = await item.readAsBytes();
                    midias[rel] = base64Encode(bytes);
                    bytesAcumulados += tamanho;
                  } catch (e) {
      debugPrint('[BackupService] Erro não fatal: $e');
    }
                }
              }
            }
          }
          if (bytesAcumulados >= limiteTotalMidiasBytes) break;
        }
      } catch (e) {
      debugPrint('[BackupService] Erro não fatal: $e');
    }
    }

    final preferenciasUsuario = await PreferenciasSoberanasService.exportarTodas();
    final lojasExcluidas = await LojasExcluidasService.carregarTodas();

    final mapa = <String, dynamic>{
      'versao': 2,
      'exportadoEm': DateTime.now().toIso8601String(),
      'contas': contas.map((c) => c.toJson()).toList(),
      'cofres': cofres,
      'lojasExcluidas': lojasExcluidas.map((e) => e.toJson()).toList(),
      'convites': convites,
      'conversas': conversasChat,
      'mensagens': mensagensChat,
      'chavesSeguras': chavesSeguras,
      'chavesTroca': chavesTroca,
      'validacoesIdentidade': validacoesIdentidade,
      'corridasFrete': corridasFrete,
      'consultasSaude': consultasSaude,
      'agendasSaude': agendasSaude,
      'cursosAutogeridos': cursosAutogeridos,
      'publicacoesSociais': publicacoesSociais,
      'storiesSociais': storiesSociais,
      'pastasSociais': pastasSociais,
      'projetosComunitarios': projetosComunitarios,
      'atuacoesCargosPublicos': atuacoesCargosPublicos,
      'carteiraLancamentos': carteiraLancamentos,
      'transacoesPagamento': transacoesPagamento,
      'preferenciasUsuario': preferenciasUsuario,
      'midias': midias,
    };
    final sha = calcularIntegridadeSha256(mapa);
    mapa['integridadeSha256'] = sha;
    final cpfLimpo = (cpfAssinante ?? '').replaceAll(RegExp(r'\D'), '');
    if (cpfLimpo.length == 11) {
      try {
        final pub = await CriptografiaService.obterOuGerarChavePublica(cpfLimpo);
        final sig = await CriptografiaService.assinarDados(
          cpf: cpfLimpo,
          mensagem: sha,
        );
        if (sig != null && sig.isNotEmpty) {
          mapa['assinanteCpfBackup'] = cpfLimpo;
          mapa['assinanteChavePubBackup'] = pub;
          mapa['assinaturaBackupEd25519'] = sig;
        }
      } catch (e) {
      debugPrint('[BackupService] Erro não fatal: $e');
    }
    }
    return mapa;
  }

  /// Calcula o checksum SHA-256 canônico do conteúdo do backup, ignorando os campos de lacre/assinatura.
  static String calcularIntegridadeSha256(Map<String, dynamic> dados) =>
      BackupIntegridadeEDesduplicacaoHelper.calcularIntegridadeSha256(dados);

  /// Verifica se o checksum SHA-256 presente no backup confere com o conteúdo.
  /// Backups legados sem o campo `integridadeSha256` retornam `true`.
  static bool verificarIntegridadeBackup(Map<String, dynamic> dados) =>
      BackupIntegridadeEDesduplicacaoHelper.verificarIntegridadeBackup(dados);

  /// Verifica tanto o SHA-256 quanto eventual assinatura Ed25519 do backup.
  static Future<bool> verificarIntegridadeCompletaBackup(
    Map<String, dynamic> dados,
  ) =>
      BackupIntegridadeEDesduplicacaoHelper.verificarIntegridadeCompletaBackup(
        dados,
      );

  static Future<void> realizarBackupAutomaticoSeNecessario() async {
    try {
      await BancoDadosService.db;
      final dir = await getApplicationSupportDirectory();
      final pastaBackups = Directory(p.join(dir.path, 'Nous', 'backups'));
      if (!pastaBackups.existsSync()) {
        await pastaBackups.create(recursive: true);
      }

      final agora = DateTime.now();
      String dois(int n) => n.toString().padLeft(2, '0');
      final nomeHoje =
          'nous_backup_${agora.year}_${dois(agora.month)}_${dois(agora.day)}.json';
      final arquivoHoje = File(p.join(pastaBackups.path, nomeHoje));

      if (arquivoHoje.existsSync() && arquivoHoje.lengthSync() > 0) return;

      final dados = await gerarJson(incluirMidias: false);
      final jsonStr = await Isolate.run(() => jsonEncode(dados));
      final sink = arquivoHoje.openWrite();
      try {
        sink.write(jsonStr);
        await sink.flush();
      } finally {
        await sink.close();
      }

      final arquivos = pastaBackups
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.json'))
          .toList();
      if (arquivos.length > 15) {
        arquivos.sort(
            (a, b) => a.lastModifiedSync().compareTo(b.lastModifiedSync()));
        final excedentes = arquivos.length - 15;
        for (var i = 0; i < excedentes; i++) {
          try {
            arquivos[i].deleteSync();
          } catch (e) {
      debugPrint('[BackupService] Erro não fatal: $e');
    }
        }
      }
    } catch (e) {
      debugPrint('[BackupService] Erro não fatal: $e');
    }
  }

  static Future<String?> exportar({String? cpfAssinante}) async {
    final agora = DateTime.now();
    String dois(int n) => n.toString().padLeft(2, '0');
    final sufixo = '${agora.year}${dois(agora.month)}${dois(agora.day)}_'
        '${dois(agora.hour)}${dois(agora.minute)}${dois(agora.second)}';

    const grupo = XTypeGroup(label: 'Backup Nous', extensions: ['json']);
    final local = await getSaveLocation(
      suggestedName: 'nous_backup_$sufixo.json',
      acceptedTypeGroups: const [grupo],
    );
    if (local == null) return null;

    final json = await gerarJson(cpfAssinante: cpfAssinante);
    final texto = await Isolate.run(
      () => const JsonEncoder.withIndent('  ').convert(json),
    );

    final arquivo = File(local.path);
    final sink = arquivo.openWrite();
    try {
      sink.write(texto);
      await sink.flush();
    } finally {
      await sink.close();
    }
    return local.path;
  }

  static Future<ResultadoImportacao?> importar({
    required bool substituir,
  }) async {
    const grupo = XTypeGroup(label: 'Backup Nous', extensions: ['json']);
    final arquivo = await openFile(acceptedTypeGroups: const [grupo]);
    if (arquivo == null) return null;

    final texto = await arquivo.readAsString();
    final json = jsonDecode(texto) as Map<String, dynamic>;
    return aplicarJson(json, substituir: substituir);
  }

  static Future<ResultadoImportacao> aplicarJson(
    Map<String, dynamic> json, {
    required bool substituir,
  }) async {
    if (!await verificarIntegridadeCompletaBackup(json)) {
      throw const FormatException(
        'Backup corrompido ou adulterado: lacre SHA-256/Ed25519 inválido.',
      );
    }
    final db = await BancoDadosService.db;

    if (substituir) {
      await LojasExcluidasService.garantirTabela(db);
      await db.transaction((txn) async {
        // Limpa estritamente as tabelas que o backup efetivamente exporta e restaura,
        // preservando biometrias e dados sociais/comunitários locais não presentes no JSON.
        for (final tabela in const [
          'contas_usuarios',
          'lojas',
          'pedidos',
          'movimentos_estoque',
          'pagamentos_funcionarios',
          'turnos_caixa',
          'acoes_loja',
          'gastos_diarios_loja',
          'clientes_loja',
          'registros_ponto_loja',
          'outbox_eventos',
          'referencias_loja',
          'convites',
          'lojas_excluidas_nous',
          'corridas_frete',
          'preferencias_usuario',
          'conversas_chat',
          'mensagens_chat',
          'conversas_excluidas',
          'recibos_leitura_chat',
          'cofre_chaves_seguras',
          'cofre_chaves_troca',
          'validacoes_identidade',
          'outbox_eventos_chat',
          'outbox_midias',
        ]) {
          try {
            await txn.delete(tabela);
          } catch (e) {
      debugPrint('[BackupService] Erro não fatal: $e');
    }
        }
        // Limpa tabelas extras somente quando o backup efetivamente as exportou (compatível com v1).
        for (final par in const <String, String>{
          'consultasSaude': 'consultas_saude',
          'agendasSaude': 'agendas_saude',
          'cursosAutogeridos': 'cursos_autogeridos',
          'publicacoesSociais': 'publicacoes_sociais',
          'storiesSociais': 'stories_sociais',
          'pastasSociais': 'pastas_sociais',
          'projetosComunitarios': 'projetos_comunitarios',
          'atuacoesCargosPublicos': 'atuacoes_cargos_publicos',
          'carteiraLancamentos': 'carteira_lancamentos',
          'transacoesPagamento': 'transacoes_pagamento',
        }.entries) {
          if (json.containsKey(par.key)) {
            try {
              await txn.delete(par.value);
            } catch (_) {}
          }
        }
      });
    }

    final lojasExcluidasJson =
        json['lojasExcluidas'] as List<dynamic>? ?? const [];
    if (lojasExcluidasJson.isNotEmpty) {
      final registrosExcluidos = lojasExcluidasJson
          .whereType<Map<String, dynamic>>()
          .map(LojaExcluidaNous.fromMap)
          .where((r) => r.lojaId.isNotEmpty)
          .toList();
      await LojasExcluidasService.registrarLote(registrosExcluidos);
      for (final reg in registrosExcluidos) {
        await LojasService.excluirLojaFisicamenteDoBanco(reg.lojaId);
      }
    }
    final idsLojasExcluidas = await LojasExcluidasService.carregarIds();

    int contasImportadas = 0;
    int lojasImportadas = 0;
    int referenciasImportadas = 0;
    int convitesImportados = 0;

    final contasNovas = (json['contas'] as List<dynamic>? ?? const [])
        .map((item) => UsuarioNous.fromJson(item as Map<String, dynamic>))
        .toList();

    for (final nova in contasNovas) {
      final atual = await ContasNousService.buscarPorCpf(nova.cpf);
      if (atual == null) {
        await ContasNousService.salvar(nova);
      } else {
        final emailsUnicos = {
          ...atual.emails,
          ...nova.emails,
        }.toList();
        final dtAtual = DateTime.tryParse(atual.atualizadoEm);
        final dtNova = DateTime.tryParse(nova.atualizadoEm);
        final atualMaisNovo = dtAtual != null &&
            (dtNova == null || dtAtual.isAfter(dtNova));
        final contaBase = atualMaisNovo ? atual : nova;
        await ContasNousService.salvar(contaBase.copyWith(emails: emailsUnicos));
      }
      contasImportadas++;
    }

    final cofresJson = json['cofres'] as List<dynamic>? ?? const [];
    for (final item in cofresJson) {
      final mapa = item as Map<String, dynamic>;
      final cpf = mapa['cpf'] as String;

      final lojasNovas = (mapa['lojas'] as List<dynamic>? ?? const [])
          .map((e) => Loja.fromJson(e as Map<String, dynamic>))
          .toList();
      final refsNovas = (mapa['referencias'] as List<dynamic>? ?? const [])
          .map((e) => ReferenciaLoja.fromJson(e as Map<String, dynamic>))
          .toList();

      final lojasAtuais = await LojasService.carregar(cpf, completo: true);
      final lojasMescladas = desduplicarLojas(lojasAtuais);
      final redirecionamentoIds = <String, String>{};

      for (final nova in lojasNovas) {
        if (nova.excluido || idsLojasExcluidas.contains(nova.id)) {
          continue;
        }
        final indice = lojasMescladas.indexWhere((l) {
          return BackupIntegridadeEDesduplicacaoHelper.ehMesmaLojaParaDesduplicar(l, nova);
        });

        if (indice == -1) {
          lojasMescladas.add(nova);
        } else {
          final existente = lojasMescladas[indice];
          var novaAjustada = nova;
          if (existente.id != nova.id) {
            redirecionamentoIds[nova.id] = existente.id;
            novaAjustada = nova.copyWith(
              pedidosLoja: nova.pedidosLoja
                  .map((p) => p.copyWith(lojaId: existente.id))
                  .toList(),
            );
          }
          final mesclada =
              mesclarLojas(existente: existente, importada: novaAjustada);
          lojasMescladas[indice] = mesclada;
        }
        lojasImportadas++;
      }

      final lojasFinais = desduplicarLojas(lojasMescladas);
      await LojasService.salvar(cpf, lojasFinais);

      final refsAtuais = await LojasService.carregarReferencias(cpf);
      final refsMescladas = <ReferenciaLoja>[...refsAtuais];

      for (final nova in refsNovas) {
        final lojaIdEfetivo = redirecionamentoIds[nova.lojaId] ?? nova.lojaId;
        if (idsLojasExcluidas.contains(lojaIdEfetivo)) {
          continue;
        }
        final refAjustada = ReferenciaLoja(
          lojaId: lojaIdEfetivo,
          cpfDonoOriginal: nova.cpfDonoOriginal,
        );
        if (!refsMescladas.any((r) => r.lojaId == refAjustada.lojaId)) {
          refsMescladas.add(refAjustada);
          referenciasImportadas++;
        }
      }

      await LojasService.salvarReferencias(cpf, refsMescladas);
    }

    final convitesJson = json['convites'] as List<dynamic>? ?? const [];
    for (final item in convitesJson) {
      final mapa = item as Map<String, dynamic>;
      final cpf = mapa['cpf'] as String;

      final novos = (mapa['convites'] as List<dynamic>? ?? const [])
          .map((e) => ConviteLoja.fromJson(e as Map<String, dynamic>))
          .toList();

      final atuais = await ConvitesService.carregar(cpf);
      final mesclados = <ConviteLoja>[...atuais];

      for (final novo in novos) {
        if (!mesclados.any((c) => c.id == novo.id)) {
          mesclados.add(novo);
          convitesImportados++;
        }
      }

      await ConvitesService.salvar(cpf, mesclados);
    }

    final corridasJson = json['corridasFrete'] as List<dynamic>? ?? const [];
    for (final cRow in corridasJson) {
      try {
        final map = cRow as Map<String, dynamic>;
        final rawJson = map['dados_json'] as String?;
        final corrida = rawJson != null
            ? CorridaFrete.fromJson(jsonDecode(rawJson) as Map<String, dynamic>)
            : CorridaFrete.fromJson(map);
        if (corrida.id.isNotEmpty) {
          final existente = await CorridasRepositorio.buscarPorId(corrida.id);
          if (existente == null ||
              corrida.atualizadaEm.isAfter(existente.atualizadaEm)) {
            await CorridasRepositorio.salvar(corrida);
          }
        }
      } catch (e) {
      debugPrint('[BackupService] Erro não fatal: $e');
    }
    }

    int conversasImportadas = 0;
    int mensagensImportadas = 0;
    int midiasImportadas = 0;

    // Restauração das Mídias Físicas (Fotos, Logos, Áudios)
    final midiasJson = json['midias'] as Map<String, dynamic>? ?? const {};
    if (midiasJson.isNotEmpty) {
      try {
        final pastaBase = await ImagemService.obterDiretorioBase();
        final pastaImagens = Directory(p.join(pastaBase.path, 'imagens'));
        if (!pastaImagens.existsSync()) {
          await pastaImagens.create(recursive: true);
        }
        for (final entry in midiasJson.entries) {
          final relBruto = entry.key.trim().replaceAll('\\', '/');
          final nome = p.basename(relBruto);
          final ext = p.extension(nome).replaceFirst('.', '').toLowerCase();
          const extsProibidas = {
            'exe', 'bat', 'cmd', 'ps1', 'sh', 'msi', 'vbs', 'js', 'com', 'scr', 'pif', 'dll', 'db'
          };
          final b64 = entry.value?.toString() ?? '';
          if (nome.isNotEmpty &&
              nome != '.' &&
              nome != '..' &&
              !relBruto.contains('..') &&
              !relBruto.startsWith('/') &&
              !extsProibidas.contains(ext) &&
              b64.isNotEmpty) {
            final temSubpasta = relBruto.contains('/') &&
                (relBruto.startsWith('imagens/') ||
                    relBruto.startsWith('audios/') ||
                    relBruto.startsWith('anexos/'));
            final destino = temSubpasta
                ? File(p.joinAll([pastaBase.path, ...relBruto.split('/')]))
                : File(p.join(pastaImagens.path, nome));
            if (!await destino.parent.exists()) {
              await destino.parent.create(recursive: true);
            }
            if (!destino.existsSync()) {
              try {
                final bytes = base64Decode(b64);
                await destino.writeAsBytes(bytes);
                midiasImportadas++;
              } catch (e) {
      debugPrint('[BackupService] Erro não fatal: $e');
    }
            }
          }
        }
      } catch (e) {
      debugPrint('[BackupService] Erro não fatal: $e');
    }
    }

    // Garante que as tabelas do chat existem antes da restauração (crítico em instalação limpa)
    final conversasJson = json['conversas'] as List<dynamic>? ?? const [];
    final mensagensJson = json['mensagens'] as List<dynamic>? ?? const [];
    if (conversasJson.isNotEmpty || mensagensJson.isNotEmpty) {
      try {
        await ChatSqliteSchemaHelper.garantirTabelas(db);
      } catch (e) {
      debugPrint('[BackupService] Erro não fatal: $e');
    }
    }

    // Restauração das Conversas do Chat
    for (final item in conversasJson) {
      if (item is Map<String, dynamic>) {
        final id = item['id']?.toString() ?? '';
        if (id.isNotEmpty) {
          try {
            await db.insert(
              'conversas_chat',
              Map<String, dynamic>.from(item),
              conflictAlgorithm: ConflictAlgorithm.ignore,
            );
            conversasImportadas++;
          } catch (e) {
      debugPrint('[BackupService] Erro não fatal: $e');
    }
        }
      }
    }

    // Restauração das Mensagens do Chat
    for (final item in mensagensJson) {
      if (item is Map<String, dynamic>) {
        final id = item['id']?.toString() ?? '';
        if (id.isNotEmpty) {
          try {
            await db.insert(
              'mensagens_chat',
              Map<String, dynamic>.from(item),
              conflictAlgorithm: ConflictAlgorithm.ignore,
            );
            mensagensImportadas++;
          } catch (e) {
      debugPrint('[BackupService] Erro não fatal: $e');
    }
        }
      }
    }

    // Restauração das Chaves Criptográficas (cifrando com a Chave Mestra local do SO)
    Future<void> restaurarTabela(
      String tabela,
      String chaveJson, {
      bool cifrarChavePrivada = false,
    }) async {
      final lista = json[chaveJson] as List<dynamic>? ?? const [];
      for (final item in lista) {
        if (item is Map<String, dynamic>) {
          try {
            final dados = Map<String, dynamic>.from(item);
            if (cifrarChavePrivada) {
              final raw = dados['chave_privada_hex']?.toString() ?? '';
              if (raw.isNotEmpty) {
                final claro =
                    await CofreMestreNativoService.decifrarChavePrivada(raw);
                if (claro.isNotEmpty) {
                  dados['chave_privada_hex'] =
                      await CofreMestreNativoService.cifrarChavePrivada(claro);
                }
              }
            }
            await db.insert(
              tabela,
              dados,
              conflictAlgorithm: substituir
                  ? ConflictAlgorithm.replace
                  : ConflictAlgorithm.ignore,
            );
          } catch (e) {
      debugPrint('[BackupService] Erro não fatal: $e');
    }
        }
      }
    }

    await restaurarTabela(
      'cofre_chaves_seguras',
      'chavesSeguras',
      cifrarChavePrivada: true,
    );
    await restaurarTabela(
      'cofre_chaves_troca',
      'chavesTroca',
      cifrarChavePrivada: true,
    );
    await restaurarTabela('validacoes_identidade', 'validacoesIdentidade');
    await restaurarTabela('consultas_saude', 'consultasSaude');
    await restaurarTabela('agendas_saude', 'agendasSaude');
    await restaurarTabela('cursos_autogeridos', 'cursosAutogeridos');
    await restaurarTabela('publicacoes_sociais', 'publicacoesSociais');
    await restaurarTabela('stories_sociais', 'storiesSociais');
    await restaurarTabela('pastas_sociais', 'pastasSociais');
    await restaurarTabela('projetos_comunitarios', 'projetosComunitarios');
    await restaurarTabela('atuacoes_cargos_publicos', 'atuacoesCargosPublicos');
    await restaurarTabela('carteira_lancamentos', 'carteiraLancamentos');
    await restaurarTabela('transacoes_pagamento', 'transacoesPagamento');
    await PreferenciasSoberanasService.importarTodas(
      json['preferenciasUsuario'] as List<dynamic>? ?? const [],
    );

    return ResultadoImportacao(
      contasImportadas: contasImportadas,
      lojasImportadas: lojasImportadas,
      referenciasImportadas: referenciasImportadas,
      convitesImportados: convitesImportados,
      conversasImportadas: conversasImportadas,
      mensagensImportadas: mensagensImportadas,
      midiasImportadas: midiasImportadas,
    );
  }

  static bool mesmoDocumento(String? docA, String? docB) =>
      BackupIntegridadeEDesduplicacaoHelper.mesmoDocumento(docA, docB);

  static List<Loja> desduplicarLojas(List<Loja> lista) =>
      BackupIntegridadeEDesduplicacaoHelper.desduplicarLojas(lista);

  static Loja mesclarLojas({
    required Loja existente,
    required Loja importada,
  }) =>
      BackupMergeHelper.mesclarLojas(
        existente: existente,
        importada: importada,
      );
}