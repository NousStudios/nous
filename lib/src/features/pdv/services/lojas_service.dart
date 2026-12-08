import 'dart:convert';

import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/core/services/relogio_rede_service.dart';
import 'package:nous/src/features/auth/services/contas_nous_service.dart';
import 'package:nous/src/features/auth/services/cpf_validator.dart';
import 'package:nous/src/features/pdv/models/cliente.dart';
import 'package:nous/src/features/pdv/models/gasto_diario.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/movimento_estoque.dart';
import 'package:nous/src/features/pdv/models/pagamento_funcionario.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/models/referencia_loja.dart';
import 'package:nous/src/features/pdv/models/registro_acao.dart';
import 'package:nous/src/features/pdv/models/registro_ponto_membro.dart';
import 'package:nous/src/features/pdv/models/turno_caixa.dart';
import 'package:nous/src/features/pdv/services/loja/acoes_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/loja/autocura_imagens_loja.dart';
import 'package:nous/src/features/pdv/services/loja/clientes_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/loja/consolidador_loja_local.dart';
import 'package:nous/src/features/pdv/services/loja/gastos_diarios_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/loja/lojas_ciclo_vida_helper.dart';
import 'package:nous/src/features/pdv/services/loja/lojas_excluidas_service.dart';
import 'package:nous/src/features/pdv/services/loja/movimentos_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/loja/pagamentos_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/loja/pedidos_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/loja/referencias_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/loja/registros_ponto_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/loja/sanitizador_imagens_loja.dart';
import 'package:nous/src/features/pdv/services/loja/turnos_repositorio_loja.dart';

class LojasService {
  LojasService._();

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

  /// Verifica se um identificador, tag ou nome pertence a uma criação de host falso/temporário.
  static bool ehLojaHostFalsa(String? id, [String? tags, String? nome]) {
    if (id != null && (id.startsWith('host_') || id.startsWith('temp_host_'))) {
      return true;
    }
    if (tags != null && tags.contains('host_pessoal')) return true;
    if (nome != null && (nome.startsWith('Host:') || nome.startsWith('Host '))) {
      return true;
    }
    return false;
  }

  static Future<void> expurgarLojasHostFalsas() =>
      LojasCicloVidaHelper.expurgarLojasHostFalsas();

  static Future<Loja?> _hidratarLojaDoBanco(
    DatabaseExecutor db,
    String lojaId,
    Map<String, dynamic> lojaMap, {
    bool completo = false,
  }) async {
    final lojaDesserializada = Loja.fromJson(lojaMap);
    if (lojaDesserializada.excluido) return null;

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
      limite:
          completo ? null : GastosDiariosRepositorioLoja.limitePadraoMemoria,
      executor: db,
    );
    final clientes = await ClientesRepositorioLoja.carregarParaMemoria(
      lojaId,
      executor: db,
    );
    final registrosPonto =
        await RegistrosPontoRepositorioLoja.carregarParaMemoria(
      lojaId,
      limite: completo
          ? null
          : RegistrosPontoRepositorioLoja.limitePadraoMemoria,
      executor: db,
    );

    final lojaBruta = lojaDesserializada.copyWith(
      pedidosLoja: pedidos,
      movimentosEstoque: movimentos,
      pagamentosFuncionarios: pagamentos,
      turnosCaixa: turnos.isNotEmpty ? turnos : lojaDesserializada.turnosCaixa,
      acoes: acoes.isNotEmpty ? acoes : lojaDesserializada.acoes,
      gastosDiarios: gastosDiarios.isNotEmpty
          ? gastosDiarios
          : lojaDesserializada.gastosDiarios,
      clientesLoja: clientes.isNotEmpty
          ? clientes
          : lojaDesserializada.clientesLoja.where((c) => !c.excluido).toList(),
      registrosPonto: registrosPonto.isNotEmpty
          ? registrosPonto
          : lojaDesserializada.registrosPonto
              .where((r) => !r.excluido)
              .toList(),
    );
    return sanitizarCaminhosImagens(lojaBruta);
  }

  static Future<void> _persistirLojaBaseEColecoes(
    DatabaseExecutor txn,
    Loja lojaBruta,
    String cpfDono,
  ) async {
    final loja = sanitizarCaminhosImagens(lojaBruta);
    final lojaBaseMap = loja.toJson(incluirColecoesExtraidas: false);

    await txn.insert(
      'lojas',
      {
        'id': loja.id,
        'cpf_dono': cpfDono,
        'nome': loja.nome,
        'dados_json': jsonEncode(lojaBaseMap),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );

    await PedidosRepositorioLoja.salvarLote(txn, loja.id, loja.pedidosLoja);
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
    await TurnosRepositorioLoja.salvarLote(txn, loja.id, loja.turnosCaixa);
    await AcoesRepositorioLoja.salvarLote(txn, loja.id, loja.acoes);
    await GastosDiariosRepositorioLoja.salvarLote(
      txn,
      loja.id,
      loja.gastosDiarios,
    );
    await ClientesRepositorioLoja.salvarLote(txn, loja.id, loja.clientesLoja);
    await RegistrosPontoRepositorioLoja.salvarLote(
      txn,
      loja.id,
      loja.registrosPonto,
    );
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
      final loja = await _hidratarLojaDoBanco(
        db,
        lojaId,
        lojaMap,
        completo: completo,
      );
      if (loja != null) listaLojas.add(loja);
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

  static Future<Loja?> carregarLojaPorId(
    String lojaId, {
    bool completo = false,
  }) async {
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

    final lojaMap =
        jsonDecode(rows.first['dados_json'] as String) as Map<String, dynamic>;
    return _hidratarLojaDoBanco(db, lojaId, lojaMap, completo: completo);
  }

  /// Carrega apenas os dados base da loja (sem hidratar as 6 tabelas transacionais).
  /// Usado em gravações locais rápidas para preservar imagens/metadados sem varrer o histórico.
  static Future<Loja?> _carregarLojaBasePorId(
    DatabaseExecutor db,
    String lojaId,
  ) async {
    final rows = await db.query(
      'lojas',
      where: 'id = ?',
      whereArgs: [lojaId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final lojaMap =
        jsonDecode(rows.first['dados_json'] as String) as Map<String, dynamic>;
    final lojaBase = Loja.fromJson(lojaMap);
    if (lojaBase.excluido) return null;
    return sanitizarCaminhosImagens(lojaBase);
  }

  static Future<void> salvar(String cpf, List<Loja> lojas) async {
    final pendentes = LojasCicloVidaHelper.filasSalvamentoPorLoja.values.toList();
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
            await LojasCicloVidaHelper.deletarDependenciasLoja(
              txn,
              row['id'] as String,
            );
          }
          await txn.delete(
            'lojas',
            where: 'cpf_dono IN ($cpfPlaceholders)',
            whereArgs: candidatos,
          );
        } else {
          final placeholders = List.filled(idsAtuais.length, '?').join(',');
          final lojasParaDeletar = await txn.query(
            'lojas',
            columns: ['id'],
            where:
                'cpf_dono IN ($cpfPlaceholders) AND id NOT IN ($placeholders)',
            whereArgs: [...candidatos, ...idsAtuais],
          );
          for (final row in lojasParaDeletar) {
            await LojasCicloVidaHelper.deletarDependenciasLoja(
              txn,
              row['id'] as String,
            );
          }
          await txn.delete(
            'lojas',
            where:
                'cpf_dono IN ($cpfPlaceholders) AND id NOT IN ($placeholders)',
            whereArgs: [...candidatos, ...idsAtuais],
          );
        }

        for (final loja in lojasValidas) {
          final lojaProtegida = await _protegerColecoesBanco(txn, loja);
          await _persistirLojaBaseEColecoes(
            txn,
            lojaProtegida,
            loja.cpfDonoOriginal.isNotEmpty ? loja.cpfDonoOriginal : cpf,
          );
        }
      });
    }

    final operacao = executar();
    final chaves = lojas.map((l) => l.id).toSet();
    for (final id in chaves) {
      LojasCicloVidaHelper.filasSalvamentoPorLoja[id] = operacao;
    }
    try {
      await operacao;
    } finally {
      for (final id in chaves) {
        if (identical(LojasCicloVidaHelper.filasSalvamentoPorLoja[id], operacao)) {
          LojasCicloVidaHelper.filasSalvamentoPorLoja.remove(id);
        }
      }
    }
  }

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

  static Future<PedidoLoja?> buscarPedidoPorId(String lojaId, String pedidoId) =>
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

  static Future<void> gravarTombstoneGastoDiario(
    String lojaId,
    GastoDiario gasto,
  ) =>
      LojasCicloVidaHelper.enfileirarPorLoja(lojaId, () async {
        final db = await BancoDadosService.db;
        final tombstone = gasto.excluido
            ? gasto
            : gasto.copyWith(
                excluido: true,
                atualizadaEm: RelogioRedeService.agora().toUtc(),
              );
        await GastosDiariosRepositorioLoja.salvarLote(db, lojaId, [tombstone]);
      });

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
        await LojasCicloVidaHelper.deletarDependenciasLoja(txn, l.id);
      }
      await txn.delete('lojas', where: 'cpf_dono = ?', whereArgs: [cpf]);
      await txn.delete('referencias_loja', where: 'cpf = ?', whereArgs: [cpf]);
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
  /// Retorna a loja consolidada e protegida persistida no banco (ou `null` se ignorada).
  static Future<Loja?> salvarLojaIndividual(
    Loja loja, {
    bool mesclarColecoesRemotas = false,
  }) async {
    if (loja.excluido || ehLojaHostFalsa(loja.id, loja.tags, loja.nome)) {
      return null;
    }
    Loja? lojaSalva;
    await LojasCicloVidaHelper.enfileirarPorLoja(loja.id, () async {
      if (await LojasExcluidasService.estaExcluida(loja.id)) return;
      final dono =
          loja.cpfDonoOriginal.isNotEmpty ? loja.cpfDonoOriginal : 'sistema';
      final db = await BancoDadosService.db;
      final existente = mesclarColecoesRemotas
          ? await carregarLojaPorId(loja.id, completo: false)
          : await _carregarLojaBasePorId(db, loja.id);
      final lojaConsolidada = consolidarLojaComImagensLocais(
        loja.copyWith(cpfDonoOriginal: dono),
        existente,
        mesclarColecoesRemotas: mesclarColecoesRemotas,
      );
      await db.transaction((txn) async {
        final lojaProtegida = await _protegerColecoesBanco(txn, lojaConsolidada);
        await _persistirLojaBaseEColecoes(txn, lojaProtegida, dono);
        lojaSalva = lojaProtegida.copyWith(
          pedidosLoja:
              lojaProtegida.pedidosLoja.where((p) => !p.excluido).toList(),
          movimentosEstoque: lojaProtegida.movimentosEstoque
              .where((m) => !m.excluido)
              .toList(),
          turnosCaixa:
              lojaProtegida.turnosCaixa.where((t) => !t.excluido).toList(),
          gastosDiarios:
              lojaProtegida.gastosDiarios.where((g) => !g.excluido).toList(),
          pagamentosFuncionarios: lojaProtegida.pagamentosFuncionarios
              .where((p) => !p.excluido)
              .toList(),
          clientesLoja:
              lojaProtegida.clientesLoja.where((c) => !c.excluido).toList(),
          registrosPonto: lojaProtegida.registrosPonto
              .where((r) => !r.excluido)
              .toList(),
        );
      });
    });
    return lojaSalva;
  }

  static Future<void> excluirLojaFisicamenteDoBanco(String lojaId) =>
      LojasCicloVidaHelper.excluirLojaFisicamenteDoBanco(lojaId);

  static Future<void> excluirPedidoIndividual(String lojaId, String pedidoId) =>
      PedidosRepositorioLoja.excluirPorId(lojaId, pedidoId);

  static Future<void> gravarTombstonePedido(String lojaId, PedidoLoja pedido) =>
      LojasCicloVidaHelper.enfileirarPorLoja(lojaId, () async {
        final db = await BancoDadosService.db;
        final tombstone = pedido.excluido
            ? pedido
            : pedido.copyWith(
                excluido: true,
                atualizadaEm: RelogioRedeService.agora().toUtc(),
              );
        await PedidosRepositorioLoja.salvarLote(db, lojaId, [tombstone]);
      });

  static Future<void> gravarTombstoneTurno(String lojaId, TurnoCaixa turno) =>
      LojasCicloVidaHelper.enfileirarPorLoja(lojaId, () async {
        final db = await BancoDadosService.db;
        final tombstone = turno.excluido
            ? turno
            : turno.copyWith(
                excluido: true,
                atualizadaEm: RelogioRedeService.agora().toUtc(),
              );
        await TurnosRepositorioLoja.salvarLote(db, lojaId, [tombstone]);
      });

  static Future<Loja> _protegerColecoesBanco(
    DatabaseExecutor txn,
    Loja loja,
  ) async {
    final pedidosBanco = await PedidosRepositorioLoja.buscarPorIds(
      loja.id,
      loja.pedidosLoja.map((p) => p.id),
      executor: txn,
    );
    final movsBanco = await MovimentosRepositorioLoja.buscarPorIds(
      loja.id,
      loja.movimentosEstoque.map((m) => m.id),
      executor: txn,
    );
    final turnosBanco = await TurnosRepositorioLoja.buscarPorIds(
      loja.id,
      loja.turnosCaixa.map((t) => t.id),
      executor: txn,
    );
    final gastosBanco = await GastosDiariosRepositorioLoja.buscarPorIds(
      loja.id,
      loja.gastosDiarios.map((g) => g.id),
      executor: txn,
    );
    final pagamentosBanco = await PagamentosRepositorioLoja.buscarPorIds(
      loja.id,
      loja.pagamentosFuncionarios.map((p) => p.id),
      executor: txn,
    );

    if (pedidosBanco.isEmpty &&
        movsBanco.isEmpty &&
        turnosBanco.isEmpty &&
        gastosBanco.isEmpty &&
        pagamentosBanco.isEmpty) {
      return loja;
    }

    final pedidosProt = pedidosBanco.isEmpty
        ? loja.pedidosLoja
        : ConsolidadorLojaLocal.protegerPedidosNaoMesclados(
            novos: loja.pedidosLoja,
            locais: pedidosBanco.values.toList(),
          );
    final movsProt = movsBanco.isEmpty
        ? loja.movimentosEstoque
        : loja.movimentosEstoque
            .map(
              (m) => movsBanco[m.id] != null
                  ? ConsolidadorLojaLocal.mesclarDoisMovimentosEstoque(
                      movsBanco[m.id]!,
                      m,
                    )
                  : m,
            )
            .toList();
    final turnosProt = turnosBanco.isEmpty
        ? loja.turnosCaixa
        : loja.turnosCaixa
            .map(
              (t) => turnosBanco[t.id] != null
                  ? ConsolidadorLojaLocal.mesclarDoisTurnosCaixa(
                      turnosBanco[t.id]!,
                      t,
                    )
                  : t,
            )
            .toList();
    final gastosProt = gastosBanco.isEmpty
        ? loja.gastosDiarios
        : loja.gastosDiarios
            .map(
              (g) => gastosBanco[g.id] != null
                  ? ConsolidadorLojaLocal.mesclarDoisGastosDiarios(
                      gastosBanco[g.id]!,
                      g,
                    )
                  : g,
            )
            .toList();
    final pagamentosProt = pagamentosBanco.isEmpty
        ? loja.pagamentosFuncionarios
        : loja.pagamentosFuncionarios
            .map(
              (p) => pagamentosBanco[p.id] != null
                  ? ConsolidadorLojaLocal.mesclarDoisPagamentosFuncionario(
                      pagamentosBanco[p.id]!,
                      p,
                    )
                  : p,
            )
            .toList();

    final clientesBanco = await ClientesRepositorioLoja.buscarPorIds(
      loja.id,
      loja.clientesLoja.map((c) => c.id),
      executor: txn,
    );
    final clientesProt = clientesBanco.isEmpty
        ? loja.clientesLoja
        : loja.clientesLoja.map((c) {
            final b = clientesBanco[c.id];
            if (b == null) return c;
            if (b.excluido || c.excluido) {
              return (b.excluido ? b : c).copyWith(excluido: true);
            }
            return c;
          }).toList();

    final pontosBanco = await RegistrosPontoRepositorioLoja.buscarPorIds(
      loja.id,
      loja.registrosPonto.map((r) => r.id),
      executor: txn,
    );
    final pontosProt = pontosBanco.isEmpty
        ? loja.registrosPonto
        : loja.registrosPonto.map((r) {
            final b = pontosBanco[r.id];
            if (b == null) return r;
            if (b.excluido || r.excluido) {
              return (b.excluido ? b : r).copyWith(excluido: true);
            }
            if (b.dataHoraSaida != null && r.dataHoraSaida == null) {
              return r.copyWith(dataHoraSaida: b.dataHoraSaida);
            }
            return r;
          }).toList();

    return loja.copyWith(
      pedidosLoja: pedidosProt,
      movimentosEstoque: movsProt,
      turnosCaixa: turnosProt,
      gastosDiarios: gastosProt,
      pagamentosFuncionarios: pagamentosProt,
      clientesLoja: clientesProt,
      registrosPonto: pontosProt,
    );
  }

  static Future<void> gravarTombstoneCliente(String lojaId, Cliente cliente) =>
      LojasCicloVidaHelper.enfileirarPorLoja(lojaId, () async {
        final db = await BancoDadosService.db;
        final tombstone = cliente.excluido
            ? cliente
            : cliente.copyWith(
                excluido: true,
                atualizadaEm: RelogioRedeService.agora().toUtc(),
              );
        await ClientesRepositorioLoja.salvarLote(db, lojaId, [tombstone]);
      });

  static Future<void> gravarTombstoneRegistroPonto(
    String lojaId,
    RegistroPontoMembro registro,
  ) =>
      LojasCicloVidaHelper.enfileirarPorLoja(lojaId, () async {
        final db = await BancoDadosService.db;
        final tombstone = registro.excluido
            ? registro
            : registro.copyWith(
                excluido: true,
                atualizadaEm: RelogioRedeService.agora().toUtc(),
              );
        await RegistrosPontoRepositorioLoja.salvarLote(db, lojaId, [tombstone]);
      });

  static Future<void> gravarTombstoneMovimentoEstoque(
    String lojaId,
    MovimentoEstoque movimento,
  ) =>
      LojasCicloVidaHelper.enfileirarPorLoja(lojaId, () async {
        final db = await BancoDadosService.db;
        final tombstone = movimento.excluido
            ? movimento
            : movimento.copyWith(
                excluido: true,
                atualizadaEm: RelogioRedeService.agora().toUtc(),
              );
        await MovimentosRepositorioLoja.salvarLote(db, lojaId, [tombstone]);
      });

  static Future<void> excluirMovimentoEstoqueIndividual(
    String lojaId,
    String movimentoId,
  ) =>
      LojasCicloVidaHelper.enfileirarPorLoja(lojaId, () async {
        final existente = await MovimentosRepositorioLoja.buscarPorId(
          lojaId,
          movimentoId,
        );
        if (existente != null) {
          final db = await BancoDadosService.db;
          final tombstone = existente.excluido
              ? existente
              : existente.copyWith(
                  excluido: true,
                  atualizadaEm: RelogioRedeService.agora().toUtc(),
                );
          await MovimentosRepositorioLoja.salvarLote(db, lojaId, [tombstone]);
        }
      });

  static Future<void> excluirPagamentoFuncionarioIndividual(
    String lojaId,
    String pagamentoId,
  ) =>
      LojasCicloVidaHelper.enfileirarPorLoja(lojaId, () async {
        final encontrados = await PagamentosRepositorioLoja.buscarPorIds(
          lojaId,
          [pagamentoId],
        );
        final existente = encontrados[pagamentoId];
        if (existente != null) {
          final db = await BancoDadosService.db;
          final tombstone = existente.excluido
              ? existente
              : existente.copyWith(
                  excluido: true,
                  atualizadaEm: RelogioRedeService.agora().toUtc(),
                );
          await PagamentosRepositorioLoja.salvarLote(db, lojaId, [tombstone]);
        }
      });

  static Future<void> limparTransacoesBancoLoja(String lojaId) =>
      LojasCicloVidaHelper.limparTransacoesBancoLoja(lojaId);

  static Future<void> autocuraImagensDeLojas() =>
      AutocuraImagensLoja.executar();
}
