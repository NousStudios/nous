import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/features/banco/services/dinheiro_centavos_helper.dart';
import 'package:nous/src/features/compras/models/cupom_desconto.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Resultado da validação fail-closed de um cupom.
class ResultadoValidacaoCupom {
  final bool valido;
  final CupomDesconto? cupom;
  final int descontoCentavos;
  final String erro;

  const ResultadoValidacaoCupom({
    required this.valido,
    this.cupom,
    this.descontoCentavos = 0,
    this.erro = '',
  });
}

/// Serviço soberano de cupons (por loja e globais Nous) em SQLite.
class CuponsService {
  CuponsService._();

  static const String tabelaCupons = 'cupons_desconto';
  static const String tabelaUsos = 'cupons_usos';

  static String _normalizarCodigo(String raw) => raw.trim().toUpperCase();
  static String _normalizarCpf(String raw) => raw.replaceAll(RegExp(r'\D'), '');

  /// Garante a criação idempotente das tabelas de cupons e usos.
  static Future<void> garantirTabelas([Database? dbExterno]) async {
    final db = dbExterno ?? await BancoDadosService.db;
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tabelaCupons (
        id TEXT PRIMARY KEY,
        codigo TEXT NOT NULL UNIQUE,
        descricao TEXT NOT NULL DEFAULT '',
        escopo TEXT NOT NULL DEFAULT 'loja',
        loja_id TEXT,
        tipo TEXT NOT NULL DEFAULT 'percentualBps',
        valor INTEGER NOT NULL,
        valor_minimo_centavos INTEGER NOT NULL DEFAULT 0,
        desconto_maximo_centavos INTEGER NOT NULL DEFAULT 0,
        limite_usos_total INTEGER NOT NULL DEFAULT 0,
        usos_atuais INTEGER NOT NULL DEFAULT 0,
        limite_por_cpf INTEGER NOT NULL DEFAULT 1,
        valido_de TEXT,
        valido_ate TEXT,
        ativo INTEGER NOT NULL DEFAULT 1,
        excluido INTEGER NOT NULL DEFAULT 0,
        atualizada_em TEXT NOT NULL
      );
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tabelaUsos (
        id TEXT PRIMARY KEY,
        cupom_id TEXT NOT NULL,
        cpf_usuario TEXT NOT NULL,
        checkout_id TEXT NOT NULL,
        desconto_centavos INTEGER NOT NULL,
        usado_em TEXT NOT NULL,
        UNIQUE(cupom_id, checkout_id)
      );
    ''');
  }

  /// Cadastra ou atualiza um cupom de forma segura.
  static Future<void> salvarCupom(CupomDesconto cupom) async {
    final db = await BancoDadosService.db;
    await garantirTabelas(db);
    await db.insert(
      tabelaCupons,
      {
        'id': cupom.id,
        'codigo': _normalizarCodigo(cupom.codigo),
        'descricao': cupom.descricao,
        'escopo': cupom.escopo.name,
        'loja_id': cupom.lojaId,
        'tipo': cupom.tipo.name,
        'valor': cupom.valor,
        'valor_minimo_centavos': cupom.valorMinimoCentavos,
        'desconto_maximo_centavos': cupom.descontoMaximoCentavos,
        'limite_usos_total': cupom.limiteUsosTotal,
        'usos_atuais': cupom.usosAtuais,
        'limite_por_cpf': cupom.limitePorCpf,
        'valido_de': cupom.validoDe?.toUtc().toIso8601String(),
        'valido_ate': cupom.validoAte?.toUtc().toIso8601String(),
        'ativo': cupom.ativo ? 1 : 0,
        'excluido': cupom.excluido ? 1 : 0,
        'atualizada_em': cupom.atualizadaEm.toUtc().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Busca um cupom ativo/não excluído pelo código.
  static Future<CupomDesconto?> buscarPorCodigo(String codigo) async {
    final cod = _normalizarCodigo(codigo);
    if (cod.isEmpty) return null;
    final db = await BancoDadosService.db;
    await garantirTabelas(db);
    final rows = await db.query(
      tabelaCupons,
      where: 'codigo = ? AND excluido = 0',
      whereArgs: [cod],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _mapRowParaCupom(rows.first);
  }

  /// Exclusão lógica (soft-delete) pronta para sincronização.
  static Future<void> excluirLogicamente(String cupomId) async {
    final db = await BancoDadosService.db;
    await garantirTabelas(db);
    await db.update(
      tabelaCupons,
      {
        'excluido': 1,
        'ativo': 0,
        'atualizada_em': DateTime.now().toUtc().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [cupomId],
    );
  }

  /// Validação completa fail-closed de cupom de loja ou global.
  static Future<ResultadoValidacaoCupom> validarCupom({
    required String codigo,
    required int subtotalCentavos,
    required EscopoCupom escopoEsperado,
    String? lojaId,
    String cpfUsuario = '',
    DateTime? agora,
  }) async {
    final cod = _normalizarCodigo(codigo);
    if (cod.isEmpty) {
      return const ResultadoValidacaoCupom(
        valido: false,
        erro: 'Digite o código do cupom.',
      );
    }
    if (subtotalCentavos <= 0) {
      return const ResultadoValidacaoCupom(
        valido: false,
        erro: 'Selecione ao menos um item para aplicar cupom.',
      );
    }

    final cupom = await buscarPorCodigo(cod);
    if (cupom == null) {
      return const ResultadoValidacaoCupom(
        valido: false,
        erro: 'Cupom não encontrado.',
      );
    }
    if (!cupom.ativo || cupom.excluido) {
      return const ResultadoValidacaoCupom(
        valido: false,
        erro: 'Este cupom não está mais ativo.',
      );
    }
    if (cupom.escopo != escopoEsperado) {
      return ResultadoValidacaoCupom(
        valido: false,
        erro: escopoEsperado == EscopoCupom.global
            ? 'Este cupom é exclusivo de uma loja.'
            : 'Este cupom é global. Aplique no resumo da compra.',
      );
    }
    if (escopoEsperado == EscopoCupom.loja &&
        (lojaId == null || lojaId.isEmpty || cupom.lojaId != lojaId)) {
      return const ResultadoValidacaoCupom(
        valido: false,
        erro: 'Este cupom não é válido para esta loja.',
      );
    }

    final refAgora = (agora ?? DateTime.now()).toUtc();
    if (cupom.validoDe != null && refAgora.isBefore(cupom.validoDe!)) {
      return const ResultadoValidacaoCupom(
        valido: false,
        erro: 'Este cupom ainda não entrou em vigência.',
      );
    }
    if (cupom.validoAte != null && refAgora.isAfter(cupom.validoAte!)) {
      return const ResultadoValidacaoCupom(
        valido: false,
        erro: 'Este cupom expirou.',
      );
    }
    if (cupom.valorMinimoCentavos > 0 &&
        subtotalCentavos < cupom.valorMinimoCentavos) {
      final minFmt =
          DinheiroCentavosHelper.formatarBrl(cupom.valorMinimoCentavos);
      return ResultadoValidacaoCupom(
        valido: false,
        erro: 'Pedido mínimo de $minFmt para usar este cupom.',
      );
    }
    if (cupom.limiteUsosTotal > 0 && cupom.usosAtuais >= cupom.limiteUsosTotal) {
      return const ResultadoValidacaoCupom(
        valido: false,
        erro: 'Este cupom atingiu o limite máximo de usos.',
      );
    }

    final cpfLimpo = _normalizarCpf(cpfUsuario);
    if (cupom.limitePorCpf > 0 && cpfLimpo.isNotEmpty) {
      final db = await BancoDadosService.db;
      await garantirTabelas(db);
      final countRow = await db.rawQuery(
        'SELECT COUNT(*) AS total FROM $tabelaUsos WHERE cupom_id = ? AND cpf_usuario = ?',
        [cupom.id, cpfLimpo],
      );
      final usosCpf = (countRow.first['total'] as num?)?.toInt() ?? 0;
      if (usosCpf >= cupom.limitePorCpf) {
        return const ResultadoValidacaoCupom(
          valido: false,
          erro: 'Você já atingiu o limite de uso deste cupom.',
        );
      }
    }

    final desconto = cupom.calcularDescontoCentavos(subtotalCentavos);
    if (desconto <= 0) {
      return const ResultadoValidacaoCupom(
        valido: false,
        erro: 'Este cupom não gera desconto para o valor atual.',
      );
    }

    return ResultadoValidacaoCupom(
      valido: true,
      cupom: cupom,
      descontoCentavos: desconto,
    );
  }

  /// Registra o uso do cupom de forma idempotente (1 uso por par cupom+checkout).
  static Future<bool> registrarUso({
    required CupomDesconto cupom,
    required String cpfUsuario,
    required String checkoutId,
    required int descontoCentavos,
  }) async {
    final db = await BancoDadosService.db;
    await garantirTabelas(db);
    final cpfLimpo = _normalizarCpf(cpfUsuario);
    final agora = DateTime.now().toUtc();

    return db.transaction<bool>((txn) async {
      final jaExiste = await txn.query(
        tabelaUsos,
        where: 'cupom_id = ? AND checkout_id = ?',
        whereArgs: [cupom.id, checkoutId],
        limit: 1,
      );
      if (jaExiste.isNotEmpty) return true;

      await txn.insert(tabelaUsos, {
        'id': 'uso_${agora.microsecondsSinceEpoch}_${cupom.id.hashCode.abs()}',
        'cupom_id': cupom.id,
        'cpf_usuario': cpfLimpo,
        'checkout_id': checkoutId,
        'desconto_centavos': descontoCentavos,
        'usado_em': agora.toIso8601String(),
      });

      await txn.rawUpdate(
        '''
        UPDATE $tabelaCupons
        SET usos_atuais = usos_atuais + 1,
            atualizada_em = ?
        WHERE id = ?
        ''',
        [agora.toIso8601String(), cupom.id],
      );
      return true;
    });
  }

  static CupomDesconto _mapRowParaCupom(Map<String, Object?> r) {
    return CupomDesconto(
      id: r['id']?.toString() ?? '',
      codigo: r['codigo']?.toString() ?? '',
      descricao: r['descricao']?.toString() ?? '',
      escopo: EscopoCupom.values.firstWhere(
        (e) => e.name == r['escopo']?.toString(),
        orElse: () => EscopoCupom.loja,
      ),
      lojaId: r['loja_id']?.toString(),
      tipo: TipoDescontoCupom.values.firstWhere(
        (e) => e.name == r['tipo']?.toString(),
        orElse: () => TipoDescontoCupom.percentualBps,
      ),
      valor: (r['valor'] as num?)?.toInt() ?? 0,
      valorMinimoCentavos: (r['valor_minimo_centavos'] as num?)?.toInt() ?? 0,
      descontoMaximoCentavos:
          (r['desconto_maximo_centavos'] as num?)?.toInt() ?? 0,
      limiteUsosTotal: (r['limite_usos_total'] as num?)?.toInt() ?? 0,
      usosAtuais: (r['usos_atuais'] as num?)?.toInt() ?? 0,
      limitePorCpf: (r['limite_por_cpf'] as num?)?.toInt() ?? 1,
      validoDe: DateTime.tryParse(r['valido_de']?.toString() ?? '')?.toUtc(),
      validoAte: DateTime.tryParse(r['valido_ate']?.toString() ?? '')?.toUtc(),
      ativo: ((r['ativo'] as num?)?.toInt() ?? 1) == 1,
      excluido: ((r['excluido'] as num?)?.toInt() ?? 0) == 1,
      atualizadaEm:
          DateTime.tryParse(r['atualizada_em']?.toString() ?? '')?.toUtc() ??
              DateTime.now().toUtc(),
    );
  }
}
