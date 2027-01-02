import 'package:flutter/foundation.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/features/banco/models/lancamento_carteira.dart';
import 'package:nous/src/features/banco/models/transacao_pagamento.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Resultado estruturado de operações financeiras do ledger.
class ResultadoOperacaoCarteira {
  final bool sucesso;
  final bool duplicadoIdempotente;
  final int saldoAtualCentavos;
  final LancamentoCarteira? lancamento;
  final String erro;

  const ResultadoOperacaoCarteira({
    required this.sucesso,
    this.duplicadoIdempotente = false,
    this.saldoAtualCentavos = 0,
    this.lancamento,
    this.erro = '',
  });
}

/// Serviço soberano do Razão Contábil (Ledger) da Carteira Nous.
///
/// Regras de segurança aplicadas:
/// - **Append-only**: nenhum lançamento é apagado ou editado para mudar valor.
/// - **Precisão em centavos (`int`)**: nunca usa `double` para contas.
/// - **Idempotência obrigatória**: `chave_idempotencia UNIQUE` impede cobrança dupla.
/// - **Atomicidade**: verificação de saldo e débito rodam na mesma transação SQLite.
/// - **Fail-closed**: valores <= 0, CPF vazio ou saldo insuficiente são recusados.
class CarteiraLedgerService {
  CarteiraLedgerService._();

  static const String tabelaLancamentos = 'carteira_lancamentos';
  static const String tabelaTransacoes = 'transacoes_pagamento';

  /// Notificador reativo disparado sempre que há alteração de saldo/lançamento.
  static final ValueNotifier<int> versaoCarteiraNotifier = ValueNotifier<int>(0);

  static String _normalizarCpf(String cpf) =>
      cpf.replaceAll(RegExp(r'\D'), '');

  static void _notificarMudanca() {
    versaoCarteiraNotifier.value = versaoCarteiraNotifier.value + 1;
  }

  /// Garante a criação idempotente das tabelas financeiras no SQLite.
  static Future<void> garantirTabelas([Database? dbExterno]) async {
    final db = dbExterno ?? await BancoDadosService.db;
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tabelaLancamentos (
        id TEXT PRIMARY KEY,
        cpf_titular TEXT NOT NULL,
        moeda TEXT NOT NULL DEFAULT 'BRL',
        tipo TEXT NOT NULL,
        valor_centavos INTEGER NOT NULL CHECK(valor_centavos > 0),
        chave_idempotencia TEXT NOT NULL UNIQUE,
        checkout_id TEXT,
        transacao_id TEXT,
        referencia_id TEXT,
        descricao TEXT NOT NULL DEFAULT '',
        sandbox INTEGER NOT NULL DEFAULT 1,
        excluido INTEGER NOT NULL DEFAULT 0,
        criada_em TEXT NOT NULL,
        atualizada_em TEXT NOT NULL
      );
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_carteira_lanc_cpf_moeda
      ON $tabelaLancamentos (cpf_titular, moeda, excluido, criada_em DESC);
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tabelaTransacoes (
        id TEXT PRIMARY KEY,
        checkout_id TEXT NOT NULL,
        cpf_pagador TEXT NOT NULL,
        metodo TEXT NOT NULL,
        status TEXT NOT NULL,
        valor_centavos INTEGER NOT NULL CHECK(valor_centavos >= 0),
        valor_estornado_centavos INTEGER NOT NULL DEFAULT 0,
        moeda TEXT NOT NULL DEFAULT 'BRL',
        chave_idempotencia TEXT NOT NULL UNIQUE,
        provedor TEXT NOT NULL DEFAULT 'nous_sandbox_local',
        codigo_externo TEXT NOT NULL DEFAULT '',
        copia_cola_pix TEXT NOT NULL DEFAULT '',
        mensagem_erro TEXT NOT NULL DEFAULT '',
        sandbox INTEGER NOT NULL DEFAULT 1,
        excluido INTEGER NOT NULL DEFAULT 0,
        criada_em TEXT NOT NULL,
        atualizada_em TEXT NOT NULL
      );
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_transacoes_checkout
      ON $tabelaTransacoes (checkout_id, excluido);
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_transacoes_pagador
      ON $tabelaTransacoes (cpf_pagador, excluido, criada_em DESC);
    ''');
  }

  /// Calcula o saldo real somando todos os lançamentos imutáveis não excluídos.
  static Future<int> obterSaldoCentavos(
    String cpf, {
    String moeda = 'BRL',
    DatabaseExecutor? executor,
  }) async {
    final cpfLimpo = _normalizarCpf(cpf);
    if (cpfLimpo.isEmpty) return 0;
    final db = executor ?? await BancoDadosService.db;
    if (executor == null) await garantirTabelas(db as Database);

    final rows = await db.query(
      tabelaLancamentos,
      columns: ['tipo', 'valor_centavos'],
      where: 'cpf_titular = ? AND moeda = ? AND excluido = 0',
      whereArgs: [cpfLimpo, moeda.toUpperCase()],
    );

    int soma = 0;
    for (final r in rows) {
      final tipoNome = r['tipo']?.toString() ?? '';
      final valor = (r['valor_centavos'] as num?)?.toInt() ?? 0;
      final tipo = TipoLancamentoCarteira.values.firstWhere(
        (e) => e.name == tipoNome,
        orElse: () => TipoLancamentoCarteira.creditoDeposito,
      );
      soma += tipo.ehCredito ? valor : -valor;
    }
    return soma;
  }

  /// Lista os lançamentos de um CPF com paginação (pronto para Servidor Mãe).
  static Future<List<LancamentoCarteira>> listarLancamentos(
    String cpf, {
    String moeda = 'BRL',
    int limite = 50,
    int offset = 0,
  }) async {
    final cpfLimpo = _normalizarCpf(cpf);
    if (cpfLimpo.isEmpty) return const [];
    final db = await BancoDadosService.db;
    await garantirTabelas(db);

    final rows = await db.query(
      tabelaLancamentos,
      where: 'cpf_titular = ? AND moeda = ? AND excluido = 0',
      whereArgs: [cpfLimpo, moeda.toUpperCase()],
      orderBy: 'criada_em DESC',
      limit: limite.clamp(1, 200),
      offset: offset < 0 ? 0 : offset,
    );
    return rows.map(_mapRowParaLancamento).toList();
  }

  /// Registra um lançamento no ledger de forma atômica e idempotente.
  static Future<ResultadoOperacaoCarteira> registrarLancamento({
    required String cpfTitular,
    required TipoLancamentoCarteira tipo,
    required int valorCentavos,
    required String chaveIdempotencia,
    String moeda = 'BRL',
    String? checkoutId,
    String? transacaoId,
    String? referenciaId,
    String descricao = '',
    bool sandbox = true,
    bool exigirSaldoSuficiente = true,
  }) async {
    final cpfLimpo = _normalizarCpf(cpfTitular);
    final chave = chaveIdempotencia.trim();
    final moedaNorm = moeda.trim().toUpperCase();

    if (cpfLimpo.isEmpty) {
      return const ResultadoOperacaoCarteira(
        sucesso: false,
        erro: 'CPF do titular é obrigatório para movimentar a carteira.',
      );
    }
    if (valorCentavos <= 0) {
      return const ResultadoOperacaoCarteira(
        sucesso: false,
        erro: 'O valor da movimentação deve ser maior que zero.',
      );
    }
    if (chave.isEmpty) {
      return const ResultadoOperacaoCarteira(
        sucesso: false,
        erro: 'Chave de idempotência obrigatória.',
      );
    }

    final db = await BancoDadosService.db;
    await garantirTabelas(db);

    final resultado = await db.transaction<ResultadoOperacaoCarteira>(
      (txn) async {
        // 1. Verifica idempotência antes de qualquer débito/crédito
        final existente = await txn.query(
          tabelaLancamentos,
          where: 'chave_idempotencia = ?',
          whereArgs: [chave],
          limit: 1,
        );
        if (existente.isNotEmpty) {
          final saldoAtual = await obterSaldoCentavos(
            cpfLimpo,
            moeda: moedaNorm,
            executor: txn,
          );
          return ResultadoOperacaoCarteira(
            sucesso: true,
            duplicadoIdempotente: true,
            saldoAtualCentavos: saldoAtual,
            lancamento: _mapRowParaLancamento(existente.first),
          );
        }

        // 2. Valida saldo suficiente em débitos
        final saldoAntes = await obterSaldoCentavos(
          cpfLimpo,
          moeda: moedaNorm,
          executor: txn,
        );
        if (!tipo.ehCredito &&
            exigirSaldoSuficiente &&
            saldoAntes < valorCentavos) {
          return ResultadoOperacaoCarteira(
            sucesso: false,
            saldoAtualCentavos: saldoAntes,
            erro: 'Saldo insuficiente na Carteira Nous.',
          );
        }

        final agora = DateTime.now().toUtc();
        final lanc = LancamentoCarteira(
          id: 'lc_${agora.microsecondsSinceEpoch}_${chave.hashCode.abs()}',
          cpfTitular: cpfLimpo,
          moeda: moedaNorm,
          tipo: tipo,
          valorCentavos: valorCentavos,
          chaveIdempotencia: chave,
          checkoutId: checkoutId,
          transacaoId: transacaoId,
          referenciaId: referenciaId,
          descricao: descricao.trim(),
          sandbox: sandbox,
          excluido: false,
          criadaEm: agora,
          atualizadaEm: agora,
        );

        await txn.insert(
          tabelaLancamentos,
          {
            'id': lanc.id,
            'cpf_titular': lanc.cpfTitular,
            'moeda': lanc.moeda,
            'tipo': lanc.tipo.name,
            'valor_centavos': lanc.valorCentavos,
            'chave_idempotencia': lanc.chaveIdempotencia,
            'checkout_id': lanc.checkoutId,
            'transacao_id': lanc.transacaoId,
            'referencia_id': lanc.referenciaId,
            'descricao': lanc.descricao,
            'sandbox': lanc.sandbox ? 1 : 0,
            'excluido': 0,
            'criada_em': lanc.criadaEm.toIso8601String(),
            'atualizada_em': lanc.atualizadaEm.toIso8601String(),
          },
        );

        final saldoDepois = saldoAntes + lanc.valorComSinalCentavos;
        return ResultadoOperacaoCarteira(
          sucesso: true,
          saldoAtualCentavos: saldoDepois,
          lancamento: lanc,
        );
      },
    );

    if (resultado.sucesso && !resultado.duplicadoIdempotente) {
      _notificarMudanca();
    }
    return resultado;
  }

  /// Atalho seguro para depósito em modo Sandbox (simulação local / testes).
  static Future<ResultadoOperacaoCarteira> depositarSandbox({
    required String cpfTitular,
    required int valorCentavos,
    required String chaveIdempotencia,
    String moeda = 'BRL',
    String descricao = 'Depósito de teste (Sandbox)',
  }) {
    return registrarLancamento(
      cpfTitular: cpfTitular,
      tipo: TipoLancamentoCarteira.creditoDeposito,
      valorCentavos: valorCentavos,
      chaveIdempotencia: chaveIdempotencia,
      moeda: moeda,
      descricao: descricao,
      sandbox: true,
    );
  }

  /// Persiste ou atualiza uma [TransacaoPagamento].
  static Future<void> salvarTransacao(TransacaoPagamento transacao) async {
    final db = await BancoDadosService.db;
    await garantirTabelas(db);
    await db.insert(
      tabelaTransacoes,
      {
        'id': transacao.id,
        'checkout_id': transacao.checkoutId,
        'cpf_pagador': _normalizarCpf(transacao.cpfPagador),
        'metodo': transacao.metodo.name,
        'status': transacao.status.name,
        'valor_centavos': transacao.valorCentavos,
        'valor_estornado_centavos': transacao.valorEstornadoCentavos,
        'moeda': transacao.moeda,
        'chave_idempotencia': transacao.chaveIdempotencia,
        'provedor': transacao.provedor,
        'codigo_externo': transacao.codigoExterno,
        'copia_cola_pix': transacao.copiaColaPix,
        'mensagem_erro': transacao.mensagemErro,
        'sandbox': transacao.sandbox ? 1 : 0,
        'excluido': transacao.excluido ? 1 : 0,
        'criada_em': transacao.criadaEm.toUtc().toIso8601String(),
        'atualizada_em': transacao.atualizadaEm.toUtc().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    _notificarMudanca();
  }

  /// Busca uma transação pelo ID (com filtro opcional por [cpfPagador]).
  static Future<TransacaoPagamento?> buscarTransacaoPorId(
    String id, {
    String? cpfPagador,
  }) async {
    final db = await BancoDadosService.db;
    await garantirTabelas(db);
    final cpfLimpo = (cpfPagador ?? '').replaceAll(RegExp(r'\D'), '');
    final rows = cpfLimpo.length == 11
        ? await db.query(
            tabelaTransacoes,
            where: 'id = ? AND cpf_pagador = ? AND excluido = 0',
            whereArgs: [id, cpfLimpo],
            limit: 1,
          )
        : await db.query(
            tabelaTransacoes,
            where: 'id = ? AND excluido = 0',
            whereArgs: [id],
            limit: 1,
          );
    if (rows.isEmpty) return null;
    return _mapRowParaTransacao(rows.first);
  }

  /// Busca uma transação pela chave de idempotência (com filtro opcional por [cpfPagador]).
  static Future<TransacaoPagamento?> buscarTransacaoPorIdempotencia(
    String chaveIdempotencia, {
    String? cpfPagador,
  }) async {
    final db = await BancoDadosService.db;
    await garantirTabelas(db);
    final cpfLimpo = (cpfPagador ?? '').replaceAll(RegExp(r'\D'), '');
    final rows = cpfLimpo.length == 11
        ? await db.query(
            tabelaTransacoes,
            where: 'chave_idempotencia = ? AND cpf_pagador = ? AND excluido = 0',
            whereArgs: [chaveIdempotencia.trim(), cpfLimpo],
            limit: 1,
          )
        : await db.query(
            tabelaTransacoes,
            where: 'chave_idempotencia = ? AND excluido = 0',
            whereArgs: [chaveIdempotencia.trim()],
            limit: 1,
          );
    if (rows.isEmpty) return null;
    return _mapRowParaTransacao(rows.first);
  }

  /// Estorno compensatório (total ou parcial) preservando o débito original,
  /// executado atomicamente em uma única transação SQLite.
  static Future<ResultadoOperacaoCarteira> estornarTransacao({
    required String transacaoId,
    required int valorEstornoCentavos,
    required String chaveIdempotencia,
    String motivo = 'Estorno de pedido',
  }) async {
    if (valorEstornoCentavos <= 0) {
      return const ResultadoOperacaoCarteira(
        sucesso: false,
        erro: 'Valor de estorno deve ser maior que zero.',
      );
    }
    final chave = chaveIdempotencia.trim();
    if (chave.isEmpty) {
      return const ResultadoOperacaoCarteira(
        sucesso: false,
        erro: 'Chave de idempotência obrigatória.',
      );
    }

    final db = await BancoDadosService.db;
    await garantirTabelas(db);

    return db.transaction<ResultadoOperacaoCarteira>((txn) async {
      final rowsTx = await txn.query(
        tabelaTransacoes,
        where: 'id = ? AND excluido = 0',
        whereArgs: [transacaoId.trim()],
        limit: 1,
      );
      if (rowsTx.isEmpty) {
        return const ResultadoOperacaoCarteira(
          sucesso: false,
          erro: 'Transação não encontrada para estorno.',
        );
      }
      final transacao = _mapRowParaTransacao(rowsTx.first);

      final existenteLanc = await txn.query(
        tabelaLancamentos,
        where: 'chave_idempotencia = ?',
        whereArgs: [chave],
        limit: 1,
      );
      if (existenteLanc.isNotEmpty) {
        final saldoAtual = await obterSaldoCentavos(
          transacao.cpfPagador,
          moeda: transacao.moeda,
          executor: txn,
        );
        return ResultadoOperacaoCarteira(
          sucesso: true,
          duplicadoIdempotente: true,
          saldoAtualCentavos: saldoAtual,
          lancamento: _mapRowParaLancamento(existenteLanc.first),
        );
      }

      if (transacao.status != StatusTransacaoPagamento.confirmado &&
          transacao.status != StatusTransacaoPagamento.estornadoParcial) {
        return const ResultadoOperacaoCarteira(
          sucesso: false,
          erro: 'Apenas transações confirmadas podem ser estornadas.',
        );
      }

      if (valorEstornoCentavos > transacao.valorLiquidoCentavos) {
        return const ResultadoOperacaoCarteira(
          sucesso: false,
          erro: 'O estorno excede o valor líquido restante da transação.',
        );
      }

      final agora = DateTime.now().toUtc();
      final lanc = LancamentoCarteira(
        id: 'lc_${agora.microsecondsSinceEpoch}_${chave.hashCode.abs()}',
        cpfTitular: transacao.cpfPagador,
        moeda: transacao.moeda,
        tipo: TipoLancamentoCarteira.creditoEstorno,
        valorCentavos: valorEstornoCentavos,
        chaveIdempotencia: chave,
        checkoutId: transacao.checkoutId,
        transacaoId: transacao.id,
        descricao: motivo.trim(),
        sandbox: transacao.sandbox,
        excluido: false,
        criadaEm: agora,
        atualizadaEm: agora,
      );

      await txn.insert(
        tabelaLancamentos,
        {
          'id': lanc.id,
          'cpf_titular': lanc.cpfTitular,
          'moeda': lanc.moeda,
          'tipo': lanc.tipo.name,
          'valor_centavos': lanc.valorCentavos,
          'chave_idempotencia': lanc.chaveIdempotencia,
          'checkout_id': lanc.checkoutId,
          'transacao_id': lanc.transacaoId,
          'referencia_id': lanc.referenciaId,
          'descricao': lanc.descricao,
          'sandbox': lanc.sandbox ? 1 : 0,
          'excluido': 0,
          'criada_em': lanc.criadaEm.toIso8601String(),
          'atualizada_em': lanc.atualizadaEm.toIso8601String(),
        },
        conflictAlgorithm: ConflictAlgorithm.abort,
      );

      final novoEstornado =
          transacao.valorEstornadoCentavos + valorEstornoCentavos;
      final novoStatus = novoEstornado >= transacao.valorCentavos
          ? StatusTransacaoPagamento.estornado
          : StatusTransacaoPagamento.estornadoParcial;
      await txn.update(
        tabelaTransacoes,
        {
          'valor_estornado_centavos': novoEstornado,
          'status': novoStatus.name,
          'atualizada_em': agora.toIso8601String(),
        },
        where: 'id = ?',
        whereArgs: [transacao.id],
      );

      final saldoAtual = await obterSaldoCentavos(
        transacao.cpfPagador,
        moeda: transacao.moeda,
        executor: txn,
      );
      return ResultadoOperacaoCarteira(
        sucesso: true,
        saldoAtualCentavos: saldoAtual,
        lancamento: lanc,
      );
    });
  }

  static LancamentoCarteira _mapRowParaLancamento(Map<String, Object?> r) {
    final agora = DateTime.now().toUtc();
    return LancamentoCarteira(
      id: r['id']?.toString() ?? '',
      cpfTitular: r['cpf_titular']?.toString() ?? '',
      moeda: r['moeda']?.toString() ?? 'BRL',
      tipo: TipoLancamentoCarteira.values.firstWhere(
        (e) => e.name == r['tipo']?.toString(),
        orElse: () => TipoLancamentoCarteira.creditoDeposito,
      ),
      valorCentavos: (r['valor_centavos'] as num?)?.toInt() ?? 0,
      chaveIdempotencia: r['chave_idempotencia']?.toString() ?? '',
      checkoutId: r['checkout_id']?.toString(),
      transacaoId: r['transacao_id']?.toString(),
      referenciaId: r['referencia_id']?.toString(),
      descricao: r['descricao']?.toString() ?? '',
      sandbox: ((r['sandbox'] as num?)?.toInt() ?? 1) == 1,
      excluido: ((r['excluido'] as num?)?.toInt() ?? 0) == 1,
      criadaEm: DateTime.tryParse(r['criada_em']?.toString() ?? '')?.toUtc() ??
          agora,
      atualizadaEm:
          DateTime.tryParse(r['atualizada_em']?.toString() ?? '')?.toUtc() ??
              agora,
    );
  }

  static TransacaoPagamento _mapRowParaTransacao(Map<String, Object?> r) {
    final agora = DateTime.now().toUtc();
    return TransacaoPagamento(
      id: r['id']?.toString() ?? '',
      checkoutId: r['checkout_id']?.toString() ?? '',
      cpfPagador: r['cpf_pagador']?.toString() ?? '',
      metodo: MetodoPagamentoCheckout.values.firstWhere(
        (e) => e.name == r['metodo']?.toString(),
        orElse: () => MetodoPagamentoCheckout.combinarComLoja,
      ),
      status: StatusTransacaoPagamento.values.firstWhere(
        (e) => e.name == r['status']?.toString(),
        orElse: () => StatusTransacaoPagamento.pendente,
      ),
      valorCentavos: (r['valor_centavos'] as num?)?.toInt() ?? 0,
      valorEstornadoCentavos:
          (r['valor_estornado_centavos'] as num?)?.toInt() ?? 0,
      moeda: r['moeda']?.toString() ?? 'BRL',
      chaveIdempotencia: r['chave_idempotencia']?.toString() ?? '',
      provedor: r['provedor']?.toString() ?? 'nous_sandbox_local',
      codigoExterno: r['codigo_externo']?.toString() ?? '',
      copiaColaPix: r['copia_cola_pix']?.toString() ?? '',
      mensagemErro: r['mensagem_erro']?.toString() ?? '',
      sandbox: ((r['sandbox'] as num?)?.toInt() ?? 1) == 1,
      excluido: ((r['excluido'] as num?)?.toInt() ?? 0) == 1,
      criadaEm: DateTime.tryParse(r['criada_em']?.toString() ?? '')?.toUtc() ??
          agora,
      atualizadaEm:
          DateTime.tryParse(r['atualizada_em']?.toString() ?? '')?.toUtc() ??
              agora,
    );
  }
}
