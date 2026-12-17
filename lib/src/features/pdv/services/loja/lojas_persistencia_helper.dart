import 'dart:async';
import 'dart:convert';

import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:nous/src/core/services/log_diagnostico_service.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/services/loja/acoes_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/loja/clientes_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/loja/gastos_diarios_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/loja/movimentos_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/loja/pagamentos_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/loja/pedidos_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/loja/registros_ponto_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/loja/turnos_repositorio_loja.dart';

/// Persiste a loja e suas coleções no SQLite protegendo os pedidos contra
/// falhas em tabelas auxiliares por meio de SAVEPOINTs individuais.
class LojasPersistenciaHelper {
  LojasPersistenciaHelper._();

  static final Map<String, List<String>> _errosParciaisPorLoja = {};

  /// Retorna e limpa os erros parciais registrados na última persistência da loja.
  static List<String> consumirErrosParciais(String lojaId) {
    return _errosParciaisPorLoja.remove(lojaId) ?? const [];
  }

  static Future<void> persistirLojaBaseEColecoes(
    DatabaseExecutor txn,
    Loja lojaBruta,
    String cpfDono, {
    required Loja Function(Loja) sanitizarCaminhosImagens,
  }) async {
    final loja = sanitizarCaminhosImagens(lojaBruta);
    final lojaBaseMap = loja.toJson(incluirColecoesExtraidas: false);

    // Núcleo crítico: loja e pedidos devem sempre ser gravados com atomicidade estrita.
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

    // Coleções auxiliares: isoladas por SAVEPOINT para que um erro de schema ou
    // registro secundário nunca provoque rollback dos pedidos/vendas já gravados.
    final errosParciais = <String>[];

    await _executarComSavepoint(
      txn,
      nome: 'movimentos_estoque',
      lojaId: loja.id,
      errosParciais: errosParciais,
      acao: () => MovimentosRepositorioLoja.salvarLote(
        txn,
        loja.id,
        loja.movimentosEstoque,
      ),
    );
    await _executarComSavepoint(
      txn,
      nome: 'pagamentos_funcionarios',
      lojaId: loja.id,
      errosParciais: errosParciais,
      acao: () => PagamentosRepositorioLoja.salvarLote(
        txn,
        loja.id,
        loja.pagamentosFuncionarios,
      ),
    );
    await _executarComSavepoint(
      txn,
      nome: 'turnos_caixa',
      lojaId: loja.id,
      errosParciais: errosParciais,
      acao: () => TurnosRepositorioLoja.salvarLote(
        txn,
        loja.id,
        loja.turnosCaixa,
      ),
    );
    await _executarComSavepoint(
      txn,
      nome: 'acoes_loja',
      lojaId: loja.id,
      errosParciais: errosParciais,
      acao: () => AcoesRepositorioLoja.salvarLote(
        txn,
        loja.id,
        loja.acoes,
      ),
    );
    await _executarComSavepoint(
      txn,
      nome: 'gastos_diarios_loja',
      lojaId: loja.id,
      errosParciais: errosParciais,
      acao: () => GastosDiariosRepositorioLoja.salvarLote(
        txn,
        loja.id,
        loja.gastosDiarios,
      ),
    );
    await _executarComSavepoint(
      txn,
      nome: 'clientes_loja',
      lojaId: loja.id,
      errosParciais: errosParciais,
      acao: () => ClientesRepositorioLoja.salvarLote(
        txn,
        loja.id,
        loja.clientesLoja,
      ),
    );
    await _executarComSavepoint(
      txn,
      nome: 'registros_ponto_loja',
      lojaId: loja.id,
      errosParciais: errosParciais,
      acao: () => RegistrosPontoRepositorioLoja.salvarLote(
        txn,
        loja.id,
        loja.registrosPonto,
      ),
    );

    if (errosParciais.isNotEmpty) {
      _errosParciaisPorLoja[loja.id] = errosParciais;
    } else {
      _errosParciaisPorLoja.remove(loja.id);
    }
  }

  static Future<void> _executarComSavepoint(
    DatabaseExecutor txn, {
    required String nome,
    required String lojaId,
    required List<String> errosParciais,
    required Future<void> Function() acao,
  }) async {
    final sp = 'sp_$nome';
    await txn.execute('SAVEPOINT $sp;');
    try {
      await acao();
      await txn.execute('RELEASE SAVEPOINT $sp;');
    } catch (e, st) {
      try {
        await txn.execute('ROLLBACK TO SAVEPOINT $sp;');
        await txn.execute('RELEASE SAVEPOINT $sp;');
      } catch (_) {}
      errosParciais.add('$nome: $e');
      unawaited(
        LogDiagnosticoService.registrar(
          'DB_PERSISTENCIA',
          'Falha parcial ao salvar "$nome" da loja $lojaId: $e | $st',
        ),
      );
    }
  }
}
