import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/core/services/relogio_rede_service.dart';
import 'package:nous/src/features/auth/services/contas_nous_service.dart';
import 'package:nous/src/features/auth/services/cpf_validator.dart';
import 'package:nous/src/features/pdv/models/gasto_diario.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/movimento_estoque.dart';
import 'package:nous/src/features/pdv/models/pagamento_funcionario.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/models/referencia_loja.dart';
import 'package:nous/src/features/pdv/models/registro_acao.dart';
import 'package:nous/src/features/pdv/models/turno_caixa.dart';
import 'package:nous/src/features/pdv/services/loja/acoes_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/loja/autocura_imagens_loja.dart';
import 'package:nous/src/features/pdv/services/loja/gastos_diarios_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/loja/lojas_excluidas_service.dart';
import 'package:nous/src/features/pdv/services/loja/sanitizador_imagens_loja.dart';
import 'package:nous/src/features/pdv/services/loja/consolidador_loja_local.dart';
import 'package:nous/src/features/pdv/services/loja/pedidos_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/loja/movimentos_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/loja/pagamentos_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/loja/referencias_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/loja/turnos_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/outbox_pdv_service.dart';

class LojasService {
  LojasService._();

  static final Map<String, Future<void>> _filasSalvamentoPorLoja = {};

  static List<String> _candidatosCpf(String cpf) {
    final limpo = CpfValidator.onlyDigits(cpf);
    return <String>{
      cpf,
      if (limpo.isNotEmpty) limpo,
      if (limpo.length == 11) CpfValidator.format(limpo),
    }.where((c) => c.isNotEmpty).toList();
  }

  static Loja sanitizarCaminhosImagens(Loja loja) =>
      SanitizadorImagensLoja.sanitizar(loja);

  /// Consolida uma loja recebida (remota ou nova) com a loja local já existente,
  /// garantindo proteção absoluta contra perda de imagens físicas válidas locais.
  static Loja consolidarLojaComImagensLocais(
    Loja lojaNova,
    Loja? lojaLocal, {
    bool manterItensAusentes = false,
    bool mesclarColecoesRemotas = true,
  }) =>
      ConsolidadorLojaLocal.consolidar(
        lojaNova,
        lojaLocal,
        manterItensAusentes: manterItensAusentes,
        mesclarColecoesRemotas: mesclarColecoesRemotas,
      );


  /// Verifica se um identificador, tag ou nome pertence a uma criação de host falso/temporário
  static bool ehLojaHostFalsa(String? id, [String? tags, String? nome]) {
    if (id != null && (id.startsWith('host_') || id.startsWith('temp_host_'))) return true;
    if (tags != null && tags.contains('host_pessoal')) return true;
    if (nome != null && (nome.startsWith('Host:') || nome.startsWith('Host '))) return true;
    return false;
  }

  /// Remove quaisquer lojas artificiais ou resquícios de host pessoal criados acidentalmente.
  static Future<void> expurgarLojasHostFalsas() async {
    try {
      final db = await BancoDadosService.db;
      final lojasFalsas = await db.query(
        'lojas',
        where: "id LIKE 'host_%' OR dados_json LIKE '%host_pessoal%' OR nome LIKE 'Host:%'",
      );
      for (final row in lojasFalsas) {
        final id = row['id'] as String;
        await db.delete('pedidos', where: 'loja_id = ?', whereArgs: [id]);
        await db.delete('movimentos_estoque', where: 'loja_id = ?', whereArgs: [id]);
        await db.delete('pagamentos_funcionarios', where: 'loja_id = ?', whereArgs: [id]);
        await db.delete('turnos_caixa', where: 'loja_id = ?', whereArgs: [id]);
        await db.delete('acoes_loja', where: 'loja_id = ?', whereArgs: [id]);
        await db.delete('gastos_diarios_loja',
            where: 'loja_id = ?', whereArgs: [id]);
        await db.delete('lojas', where: 'id = ?', whereArgs: [id]);
        await db.delete('referencias_loja', where: 'loja_id = ?', whereArgs: [id]);
      }
      await db.delete('referencias_loja', where: "loja_id LIKE 'host_%'");
    } catch (e) {
      debugPrint('[LojasService] Erro ao expurgar lojas host falsas: $e');
    }
  }

  static Future<List<Loja>> carregar(
    String cpf, {
    bool completo = false,
  }) async {
    final db = await BancoDadosService.db;
    final candidatos = _candidatosCpf(cpf);
    if (candidatos.isEmpty) return [];
    final placeholders = List.filled(candidatos.length, '?').join(',');
    final rows = await db.query(
      'lojas',
      where: 'cpf_dono IN ($placeholders)',
      whereArgs: candidatos,
    );

    if (rows.isEmpty) return [];

    final idsExcluidas = await LojasExcluidasService.carregarIds();
    final listaLojas = <Loja>[];
    for (final row in rows) {
      final lojaMap =
          jsonDecode(row['dados_json'] as String) as Map<String, dynamic>;
      final lojaId = row['id'] as String;

      if (idsExcluidas.contains(lojaId) ||
          ehLojaHostFalsa(
            lojaId,
            lojaMap['tags'] as String?,
            lojaMap['nome'] as String?,
          )) {
        continue;
      }

      final pedidos = await PedidosRepositorioLoja.carregarParaMemoria(
        lojaId,
        limiteHistorico: completo ? null : 80,
        executor: db,
      );

      final movimentos = await MovimentosRepositorioLoja.carregarParaMemoria(
        lojaId,
        limite: completo ? null : MovimentosRepositorioLoja.limitePadraoMemoria,
        executor: db,
      );

      final pagamentos = await PagamentosRepositorioLoja.carregarParaMemoria(
        lojaId,
        limite: completo ? null : PagamentosRepositorioLoja.limitePadraoMemoria,
        executor: db,
      );

      final turnos = await TurnosRepositorioLoja.carregarParaMemoria(
        lojaId,
        limite: completo ? null : TurnosRepositorioLoja.limitePadraoMemoria,
        executor: db,
      );

      final acoes = await AcoesRepositorioLoja.carregarParaMemoria(
        lojaId,
        limite: completo ? null : AcoesRepositorioLoja.limitePadraoMemoria,
        executor: db,
      );

      final gastosDiarios = await GastosDiariosRepositorioLoja.carregarParaMemoria(
        lojaId,
        limite: completo ? null : GastosDiariosRepositorioLoja.limitePadraoMemoria,
        executor: db,
      );

      final lojaDesserializada = Loja.fromJson(lojaMap);
      if (lojaDesserializada.excluido) continue;
      final lojaBruta = lojaDesserializada.copyWith(
        pedidosLoja: pedidos,
        movimentosEstoque: movimentos,
        pagamentosFuncionarios: pagamentos,
        turnosCaixa:
            turnos.isNotEmpty ? turnos : lojaDesserializada.turnosCaixa,
        acoes: acoes.isNotEmpty ? acoes : lojaDesserializada.acoes,
        gastosDiarios: gastosDiarios.isNotEmpty
            ? gastosDiarios
            : lojaDesserializada.gastosDiarios,
      );
      final loja = sanitizarCaminhosImagens(lojaBruta);
      listaLojas.add(loja);
    }

    return listaLojas;
  }

  /// Carrega apenas os dados públicos das lojas comerciais para exploração
  /// no Modo Visitante (sem pedidos privados, caixa ou pagamentos).
  static Future<List<Loja>> carregarTodasComerciaisParaVisitante() async {
    final db = await BancoDadosService.db;
    final rows = await db.query('lojas');
    if (rows.isEmpty) return [];

    final contas = await ContasNousService.carregarTodas();
    final mapaVerificadas = <String, bool>{
      for (final c in contas)
        c.cpf.replaceAll(RegExp(r'\D'), ''): c.possuiValidacao,
    };

    final idsExcluidas = await LojasExcluidasService.carregarIds();
    final listaLojas = <Loja>[];
    for (final row in rows) {
      final lojaMap =
          jsonDecode(row['dados_json'] as String) as Map<String, dynamic>;
      final lojaId = row['id'] as String;

      if (lojaId == 'loja_nous_coletiva' ||
          idsExcluidas.contains(lojaId) ||
          ehLojaHostFalsa(
            lojaId,
            lojaMap['tags'] as String?,
            lojaMap['nome'] as String?,
          )) {
        continue;
      }

      final loja = sanitizarCaminhosImagens(Loja.fromJson(lojaMap));
      if (loja.excluido) continue;
      final cpfDonoLimpo =
          loja.cpfDonoOriginal.replaceAll(RegExp(r'\D'), '');
      if (cpfDonoLimpo.isNotEmpty && mapaVerificadas[cpfDonoLimpo] == false) {
        continue;
      }
      listaLojas.add(loja.toVisaoPublica());
    }
    return listaLojas;
  }

  static Future<Loja?> carregarLojaPorId(String lojaId) async {
    if (ehLojaHostFalsa(lojaId)) return null;
    if (await LojasExcluidasService.estaExcluida(lojaId)) return null;
    final db = await BancoDadosService.db;
    final rows = await db.query(
      'lojas',
      where: 'id = ?',
      whereArgs: [lojaId],
      limit: 1,
    );

    if (rows.isEmpty) return null;

    final row = rows.first;
    final lojaMap =
        jsonDecode(row['dados_json'] as String) as Map<String, dynamic>;

    final pedidos = await PedidosRepositorioLoja.carregarParaMemoria(
      lojaId,
      executor: db,
    );

    final movimentos = await MovimentosRepositorioLoja.carregarParaMemoria(
      lojaId,
      executor: db,
    );

    final pagamentos = await PagamentosRepositorioLoja.carregarParaMemoria(
      lojaId,
      executor: db,
    );

    final turnos = await TurnosRepositorioLoja.carregarParaMemoria(
      lojaId,
      executor: db,
    );

    final acoes = await AcoesRepositorioLoja.carregarParaMemoria(
      lojaId,
      executor: db,
    );

    final gastosDiarios =
        await GastosDiariosRepositorioLoja.carregarParaMemoria(
      lojaId,
      executor: db,
    );

    final lojaDesserializada = Loja.fromJson(lojaMap);
    if (lojaDesserializada.excluido) return null;
    final lojaBruta = lojaDesserializada.copyWith(
      pedidosLoja: pedidos,
      movimentosEstoque: movimentos,
      pagamentosFuncionarios: pagamentos,
      turnosCaixa:
          turnos.isNotEmpty ? turnos : lojaDesserializada.turnosCaixa,
      acoes: acoes.isNotEmpty ? acoes : lojaDesserializada.acoes,
      gastosDiarios: gastosDiarios.isNotEmpty
          ? gastosDiarios
          : lojaDesserializada.gastosDiarios,
    );
    return sanitizarCaminhosImagens(lojaBruta);
  }

  static Future<void> _deletarDependenciasLoja(
    DatabaseExecutor executor,
    String lojaId,
  ) async {
    await executor.delete('pedidos', where: 'loja_id = ?', whereArgs: [lojaId]);
    await executor.delete('movimentos_estoque',
        where: 'loja_id = ?', whereArgs: [lojaId]);
    await executor.delete('pagamentos_funcionarios',
        where: 'loja_id = ?', whereArgs: [lojaId]);
    await executor.delete('turnos_caixa',
        where: 'loja_id = ?', whereArgs: [lojaId]);
    await executor.delete('acoes_loja',
        where: 'loja_id = ?', whereArgs: [lojaId]);
    await executor.delete('gastos_diarios_loja',
        where: 'loja_id = ?', whereArgs: [lojaId]);
  }

  static Future<void> salvar(String cpf, List<Loja> lojas) async {
    final pendentes = _filasSalvamentoPorLoja.values.toList();
    Future<void> executar() async {
      for (final f in pendentes) {
        await f.catchError((_) {});
      }
      final db = await BancoDadosService.db;
      final idsExcluidas = await LojasExcluidasService.carregarIds();
      final lojasValidas = lojas
          .where(
            (l) =>
                !l.excluido &&
                !idsExcluidas.contains(l.id) &&
                !ehLojaHostFalsa(l.id, l.tags, l.nome),
          )
          .toList();
      final candidatos = _candidatosCpf(cpf);
      if (candidatos.isEmpty) return;
      final cpfPlaceholders = List.filled(candidatos.length, '?').join(',');

      await db.transaction((txn) async {
      final idsAtuais = lojasValidas.map((l) => l.id).toList();

      if (idsAtuais.isEmpty) {
        final lojasParaDeletar = await txn.query(
          'lojas',
          columns: ['id'],
          where: 'cpf_dono IN ($cpfPlaceholders)',
          whereArgs: candidatos,
        );
        for (final row in lojasParaDeletar) {
          await _deletarDependenciasLoja(txn, row['id'] as String);
        }
        await txn.delete('lojas',
            where: 'cpf_dono IN ($cpfPlaceholders)', whereArgs: candidatos);
      } else {
        final placeholders = List.filled(idsAtuais.length, '?').join(',');
        final lojasParaDeletar = await txn.query(
          'lojas',
          columns: ['id'],
          where: 'cpf_dono IN ($cpfPlaceholders) AND id NOT IN ($placeholders)',
          whereArgs: [...candidatos, ...idsAtuais],
        );
        for (final row in lojasParaDeletar) {
          await _deletarDependenciasLoja(txn, row['id'] as String);
        }
        await txn.delete(
          'lojas',
          where: 'cpf_dono IN ($cpfPlaceholders) AND id NOT IN ($placeholders)',
          whereArgs: [...candidatos, ...idsAtuais],
        );
      }

      for (var loja in lojasValidas) {
        loja = sanitizarCaminhosImagens(loja);
        final lojaMap = loja.toJson();
        final lojaBaseMap = Map<String, dynamic>.from(lojaMap)
          ..['pedidosLoja'] = const []
          ..['movimentosEstoque'] = const []
          ..['pagamentosFuncionarios'] = const []
          ..['turnosCaixa'] = const []
          ..['acoes'] = const []
          ..['gastosDiarios'] = const [];

        await txn.insert(
          'lojas',
          {
            'id': loja.id,
            'cpf_dono':
                loja.cpfDonoOriginal.isNotEmpty ? loja.cpfDonoOriginal : cpf,
            'nome': loja.nome,
            'dados_json': jsonEncode(lojaBaseMap),
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );

        await PedidosRepositorioLoja.salvarLote(
          txn,
          loja.id,
          loja.pedidosLoja,
        );

        await MovimentosRepositorioLoja.salvarLote(
          txn,
          loja.id,
          loja.movimentosEstoque,
        );

        await PagamentosRepositorioLoja.salvarLote(
          txn,
          loja.id,
          loja.pagamentosFuncionarios,
        );

        await TurnosRepositorioLoja.salvarLote(
          txn,
          loja.id,
          loja.turnosCaixa,
        );

        await AcoesRepositorioLoja.salvarLote(
          txn,
          loja.id,
          loja.acoes,
        );

        await GastosDiariosRepositorioLoja.salvarLote(
          txn,
          loja.id,
          loja.gastosDiarios,
        );

        // Proteção Soberana Local-First: nunca deleta pedidos, estoque, pagamentos
        // ou turnos existentes no banco SQLite por omissão na lista em memória!
      }
    });
    }

    final operacao = executar();
    final chaves = lojas.map((l) => l.id).toSet();
    for (final id in chaves) {
      _filasSalvamentoPorLoja[id] = operacao;
    }
    try {
      await operacao;
    } finally {
      for (final id in chaves) {
        if (identical(_filasSalvamentoPorLoja[id], operacao)) {
          _filasSalvamentoPorLoja.remove(id);
        }
      }
    }
  }

  /// Consulta pedidos da loja de forma paginada para relatórios e históricos sem carregar tudo na memória RAM.
  static Future<List<PedidoLoja>> carregarPedidosPaginados({
    required String lojaId,
    int? limite = 100,
    int offset = 0,
    DateTime? dataInicio,
    DateTime? dataFim,
    StatusPedido? status,
    bool incluirExcluidos = false,
  }) =>
      PedidosRepositorioLoja.carregarPaginado(
        lojaId: lojaId,
        limite: limite,
        offset: offset,
        dataInicio: dataInicio,
        dataFim: dataFim,
        status: status,
        incluirExcluidos: incluirExcluidos,
      );

  static Future<PedidoLoja?> buscarPedidoPorId(
    String lojaId,
    String pedidoId,
  ) =>
      PedidosRepositorioLoja.buscarPorId(lojaId, pedidoId);

  static Future<Map<String, PedidoLoja>> buscarPedidosPorIds(
    String lojaId,
    Iterable<String> ids,
  ) =>
      PedidosRepositorioLoja.buscarPorIds(lojaId, ids);

  static Future<List<PedidoLoja>> carregarPedidosAtualizadosRecentemente(
    String lojaId, {
    required DateTime desde,
  }) =>
      PedidosRepositorioLoja.carregarAtualizadosRecentemente(
        lojaId,
        desde: desde,
      );

  /// Consulta todo o histórico de pedidos de um cliente diretamente no SQLite.
  static Future<List<PedidoLoja>> carregarPedidosPorCliente({
    required String lojaId,
    required String clienteId,
    String clienteNome = '',
  }) =>
      PedidosRepositorioLoja.carregarPorCliente(
        lojaId: lojaId,
        clienteId: clienteId,
        clienteNome: clienteNome,
      );

  static Future<List<PedidoLoja>> buscarPedidosPorTermo({
    required String lojaId,
    required String termo,
    int limite = 120,
    DateTime? dataInicio,
  }) =>
      PedidosRepositorioLoja.buscarPorTermo(
        lojaId: lojaId,
        termo: termo,
        limite: limite,
        dataInicio: dataInicio,
      );

  static Future<List<MovimentoEstoque>> carregarMovimentosPaginados({
    required String lojaId,
    int? limite = 100,
    int offset = 0,
    DateTime? dataInicio,
    DateTime? dataFim,
    String? itemId,
  }) =>
      MovimentosRepositorioLoja.carregarPaginado(
        lojaId: lojaId,
        limite: limite,
        offset: offset,
        dataInicio: dataInicio,
        dataFim: dataFim,
        itemId: itemId,
      );

  static Future<List<PagamentoFuncionario>> carregarPagamentosPaginados({
    required String lojaId,
    int? limite = 100,
    int offset = 0,
    DateTime? dataInicio,
    DateTime? dataFim,
    String? cpfFuncionario,
  }) =>
      PagamentosRepositorioLoja.carregarPaginado(
        lojaId: lojaId,
        limite: limite,
        offset: offset,
        dataInicio: dataInicio,
        dataFim: dataFim,
        cpfFuncionario: cpfFuncionario,
      );

  static Future<List<TurnoCaixa>> carregarTurnosPaginados({
    required String lojaId,
    int? limite = 50,
    int offset = 0,
    DateTime? dataInicio,
    DateTime? dataFim,
  }) =>
      TurnosRepositorioLoja.carregarPaginado(
        lojaId: lojaId,
        limite: limite,
        offset: offset,
        dataInicio: dataInicio,
        dataFim: dataFim,
      );

  static Future<List<RegistroAcao>> carregarAcoesPaginadas({
    required String lojaId,
    int? limite = 100,
    int offset = 0,
    DateTime? dataInicio,
    DateTime? dataFim,
  }) =>
      AcoesRepositorioLoja.carregarPaginado(
        lojaId: lojaId,
        limite: limite,
        offset: offset,
        dataInicio: dataInicio,
        dataFim: dataFim,
      );

  static Future<List<GastoDiario>> carregarGastosDiariosPaginados({
    required String lojaId,
    int? limite = 150,
    int offset = 0,
    DateTime? dataInicio,
    DateTime? dataFim,
  }) =>
      GastosDiariosRepositorioLoja.carregarPaginado(
        lojaId: lojaId,
        limite: limite,
        offset: offset,
        dataInicio: dataInicio,
        dataFim: dataFim,
      );

  static Future<void> excluirGastoDiarioIndividual(
    String lojaId,
    String gastoId,
  ) =>
      GastosDiariosRepositorioLoja.excluirIndividual(lojaId, gastoId);

  /// Grava o gasto diário marcado com `excluido: true` (tombstone) no SQLite local,
  /// impedindo que reapareça ao reiniciar o app ou em reconciliações de rede.
  static Future<void> gravarTombstoneGastoDiario(
    String lojaId,
    GastoDiario gasto,
  ) {
    final anterior = _filasSalvamentoPorLoja[lojaId] ?? Future<void>.value();
    final atual = anterior.catchError((_) {}).then((_) async {
      final db = await BancoDadosService.db;
      final tombstone = gasto.excluido
          ? gasto
          : gasto.copyWith(
              excluido: true,
              atualizadaEm: RelogioRedeService.agora().toUtc(),
            );
      await GastosDiariosRepositorioLoja.salvarLote(db, lojaId, [tombstone]);
    });
    _filasSalvamentoPorLoja[lojaId] = atual;
    return atual.whenComplete(() {
      if (identical(_filasSalvamentoPorLoja[lojaId], atual)) {
        _filasSalvamentoPorLoja.remove(lojaId);
      }
    });
  }

  /// Retorna a contagem total de pedidos sob os filtros informados diretamente pelo SQLite.
  static Future<int> contarTotalPedidos({
    required String lojaId,
    DateTime? dataInicio,
    DateTime? dataFim,
    StatusPedido? status,
  }) =>
      PedidosRepositorioLoja.contarTotal(
        lojaId: lojaId,
        dataInicio: dataInicio,
        dataFim: dataFim,
        status: status,
      );


  static Future<void> excluirTodas(String cpf) async {
    final db = await BancoDadosService.db;
    final lojas = await carregar(cpf);
    await db.transaction((txn) async {
      for (final l in lojas) {
        await txn
            .delete('pedidos', where: 'loja_id = ?', whereArgs: [l.id]);
        await txn.delete('movimentos_estoque',
            where: 'loja_id = ?', whereArgs: [l.id]);
        await txn.delete('pagamentos_funcionarios',
            where: 'loja_id = ?', whereArgs: [l.id]);
        await txn.delete('turnos_caixa',
            where: 'loja_id = ?', whereArgs: [l.id]);
        await txn.delete('acoes_loja',
            where: 'loja_id = ?', whereArgs: [l.id]);
        await txn.delete('gastos_diarios_loja',
            where: 'loja_id = ?', whereArgs: [l.id]);
      }
      await txn.delete('lojas', where: 'cpf_dono = ?', whereArgs: [cpf]);
      await txn
          .delete('referencias_loja', where: 'cpf = ?', whereArgs: [cpf]);
    });
  }

  static Future<List<ReferenciaLoja>> carregarReferencias(String cpf) =>
      ReferenciasRepositorioLoja.carregar(cpf, ehHostFalsa: ehLojaHostFalsa);

  static Future<void> salvarReferencias(
    String cpf,
    List<ReferenciaLoja> referencias,
  ) =>
      ReferenciasRepositorioLoja.salvar(cpf, referencias);

  static Future<void> adicionarReferencia(
    String cpf,
    ReferenciaLoja referencia,
  ) =>
      ReferenciasRepositorioLoja.adicionar(
        cpf,
        referencia,
        ehHostFalsa: ehLojaHostFalsa,
      );

  static Future<void> removerReferencia(String cpf, String lojaId) =>
      ReferenciasRepositorioLoja.remover(cpf, lojaId);

  /// Salva ou atualiza uma única loja de forma atômica, serializada e isolada no SQLite,
  /// sem recarregar nem tocar nas demais lojas do mesmo CPF dono.
  static Future<void> salvarLojaIndividual(
    Loja loja, {
    bool mesclarColecoesRemotas = false,
  }) {
    if (loja.excluido || ehLojaHostFalsa(loja.id, loja.tags, loja.nome)) {
      return Future.value();
    }
    final anterior = _filasSalvamentoPorLoja[loja.id] ?? Future<void>.value();
    final atual = anterior.catchError((_) {}).then((_) async {
      if (await LojasExcluidasService.estaExcluida(loja.id)) return;
      final dono =
          loja.cpfDonoOriginal.isNotEmpty ? loja.cpfDonoOriginal : 'sistema';
      final existente = await carregarLojaPorId(loja.id);
      var lojaConsolidada = consolidarLojaComImagensLocais(
        loja.copyWith(cpfDonoOriginal: dono),
        existente,
        mesclarColecoesRemotas: mesclarColecoesRemotas,
      );
      lojaConsolidada = sanitizarCaminhosImagens(lojaConsolidada);

      final db = await BancoDadosService.db;
      await db.transaction((txn) async {
        final lojaMap = lojaConsolidada.toJson();
        final lojaBaseMap = Map<String, dynamic>.from(lojaMap)
          ..['pedidosLoja'] = const []
          ..['movimentosEstoque'] = const []
          ..['pagamentosFuncionarios'] = const []
          ..['turnosCaixa'] = const []
          ..['acoes'] = const []
          ..['gastosDiarios'] = const [];

        await txn.insert(
          'lojas',
          {
            'id': lojaConsolidada.id,
            'cpf_dono': dono,
            'nome': lojaConsolidada.nome,
            'dados_json': jsonEncode(lojaBaseMap),
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );

        await PedidosRepositorioLoja.salvarLote(
          txn,
          lojaConsolidada.id,
          lojaConsolidada.pedidosLoja,
        );

        await MovimentosRepositorioLoja.salvarLote(
          txn,
          lojaConsolidada.id,
          lojaConsolidada.movimentosEstoque,
        );

        await PagamentosRepositorioLoja.salvarLote(
          txn,
          lojaConsolidada.id,
          lojaConsolidada.pagamentosFuncionarios,
        );

        await TurnosRepositorioLoja.salvarLote(
          txn,
          lojaConsolidada.id,
          lojaConsolidada.turnosCaixa,
        );

        await AcoesRepositorioLoja.salvarLote(
          txn,
          lojaConsolidada.id,
          lojaConsolidada.acoes,
        );

        await GastosDiariosRepositorioLoja.salvarLote(
          txn,
          lojaConsolidada.id,
          lojaConsolidada.gastosDiarios,
        );
      });
    });
    _filasSalvamentoPorLoja[loja.id] = atual;
    return atual.whenComplete(() {
      if (identical(_filasSalvamentoPorLoja[loja.id], atual)) {
        _filasSalvamentoPorLoja.remove(loja.id);
      }
    });
  }

  /// Remove fisicamente uma loja e todas as suas coleções/referências/convites do SQLite local.
  static Future<void> excluirLojaFisicamenteDoBanco(String lojaId) async {
    final anterior = _filasSalvamentoPorLoja[lojaId] ?? Future<void>.value();
    final atual = anterior.catchError((_) {}).then((_) async {
      final db = await BancoDadosService.db;
      await db.transaction((txn) async {
        await _deletarDependenciasLoja(txn, lojaId);
        await txn.delete('lojas', where: 'id = ?', whereArgs: [lojaId]);
        await txn.delete(
          'referencias_loja',
          where: 'loja_id = ?',
          whereArgs: [lojaId],
        );
        await txn.delete(
          'outbox_eventos',
          where: 'loja_id = ?',
          whereArgs: [lojaId],
        );
        final convitesRows = await txn.query('convites');
        for (final row in convitesRows) {
          final raw = row['dados_json'] as String? ?? '';
          if (raw.contains(lojaId)) {
            try {
              final mapa = jsonDecode(raw) as Map<String, dynamic>;
              if (mapa['lojaId'] == lojaId) {
                await txn.delete(
                  'convites',
                  where: 'id = ?',
                  whereArgs: [row['id']],
                );
              }
            } catch (_) {}
          }
        }
      });
      await OutboxPdvService.limparPorLoja(lojaId);
    });
    _filasSalvamentoPorLoja[lojaId] = atual;
    return atual.whenComplete(() {
      if (identical(_filasSalvamentoPorLoja[lojaId], atual)) {
        _filasSalvamentoPorLoja.remove(lojaId);
      }
    });
  }

  static Future<void> excluirPedidoIndividual(
    String lojaId,
    String pedidoId,
  ) =>
      PedidosRepositorioLoja.excluirPorId(lojaId, pedidoId);

  /// Grava o pedido marcado com `excluido: true` (tombstone) no SQLite local,
  /// impedindo que reapareça em reconciliações de rede.
  static Future<void> gravarTombstonePedido(
    String lojaId,
    PedidoLoja pedido,
  ) {
    final anterior = _filasSalvamentoPorLoja[lojaId] ?? Future<void>.value();
    final atual = anterior.catchError((_) {}).then((_) async {
      final db = await BancoDadosService.db;
      final tombstone = pedido.excluido
          ? pedido
          : pedido.copyWith(
              excluido: true,
              atualizadaEm: RelogioRedeService.agora().toUtc(),
            );
      await PedidosRepositorioLoja.salvarLote(db, lojaId, [tombstone]);
    });
    _filasSalvamentoPorLoja[lojaId] = atual;
    return atual.whenComplete(() {
      if (identical(_filasSalvamentoPorLoja[lojaId], atual)) {
        _filasSalvamentoPorLoja.remove(lojaId);
      }
    });
  }

  /// Grava o turno de caixa marcado com `excluido: true` (tombstone) no SQLite local,
  /// impedindo que reapareça ao reiniciar o app ou em reconciliações de rede.
  static Future<void> gravarTombstoneTurno(
    String lojaId,
    TurnoCaixa turno,
  ) {
    final anterior = _filasSalvamentoPorLoja[lojaId] ?? Future<void>.value();
    final atual = anterior.catchError((_) {}).then((_) async {
      final db = await BancoDadosService.db;
      final tombstone = turno.excluido
          ? turno
          : turno.copyWith(
              excluido: true,
              atualizadaEm: RelogioRedeService.agora().toUtc(),
            );
      await TurnosRepositorioLoja.salvarLote(db, lojaId, [tombstone]);
    });
    _filasSalvamentoPorLoja[lojaId] = atual;
    return atual.whenComplete(() {
      if (identical(_filasSalvamentoPorLoja[lojaId], atual)) {
        _filasSalvamentoPorLoja.remove(lojaId);
      }
    });
  }

  static Future<void> excluirMovimentoEstoqueIndividual(
    String lojaId,
    String movimentoId,
  ) =>
      MovimentosRepositorioLoja.excluirPorId(lojaId, movimentoId);

  static Future<void> excluirPagamentoFuncionarioIndividual(
    String lojaId,
    String pagamentoId,
  ) =>
      PagamentosRepositorioLoja.excluirPorId(lojaId, pagamentoId);

  /// Remove fisicamente pedidos, movimentos de estoque e pagamentos de funcionários
  /// de uma loja específica durante o reset de transações financeiras.
  static Future<void> limparTransacoesBancoLoja(String lojaId) async {
    final db = await BancoDadosService.db;
    await db.transaction((txn) async {
      await PedidosRepositorioLoja.excluirTodosDaLoja(lojaId, executor: txn);
      await MovimentosRepositorioLoja.excluirTodosDaLoja(lojaId, executor: txn);
      await PagamentosRepositorioLoja.excluirTodosDaLoja(lojaId, executor: txn);
      await TurnosRepositorioLoja.excluirTodosDaLoja(lojaId, executor: txn);
    });
  }

  /// Executa uma verificação proativa de integridade nas lojas salvas no SQLite.
  /// Caso alguma imagem (logo, categorias, itens, clientes, fornecedores ou galeria)
  /// esteja apontando para um caminho inexistente (como /data/user/... no Windows
  /// ou caminhos de outras máquinas), tenta localizá-la nas pastas locais de imagens
  /// e nos backups automáticos históricos, curando o banco de dados silenciosamente.
  static Future<void> autocuraImagensDeLojas() =>
      AutocuraImagensLoja.executar();
}