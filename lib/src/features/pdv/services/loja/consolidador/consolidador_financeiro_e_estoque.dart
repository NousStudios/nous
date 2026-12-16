import 'package:nous/src/features/pdv/models/gasto_diario.dart';
import 'package:nous/src/features/pdv/models/gasto_fixo.dart';
import 'package:nous/src/features/pdv/models/movimento_estoque.dart';
import 'package:nous/src/features/pdv/models/pagamento_funcionario.dart';
import 'package:nous/src/features/pdv/services/loja/consolidador/consolidador_lww_e_midias.dart';

/// Consolidação de coleções financeiras e de estoque (movimentos, pagamentos e gastos).
class ConsolidadorFinanceiroEEstoque {
  ConsolidadorFinanceiroEEstoque._();

  static T _mesclarQuitavel<T>({
    required T a,
    required T b,
    required DateTime? Function(T) atualizadaEmDe,
    required bool Function(T) excluidoDe,
    required bool Function(T) pagoDe,
    required String Function(T) formaPagamentoDe,
    required T Function(
      T vencedor, {
      required bool pago,
      required String formaPagamento,
      required DateTime? atualizadaEm,
    }) copiarComQuitacao,
  }) {
    final lww = ConsolidadorLwwEMidias.bVencePorLwwOuTombstone(
      atualizadaEmA: atualizadaEmDe(a),
      excluidoA: excluidoDe(a),
      atualizadaEmB: atualizadaEmDe(b),
      excluidoB: excluidoDe(b),
    );
    if ((excluidoDe(a) || excluidoDe(b)) && lww != null) {
      return lww ? b : a;
    }
    if (excluidoDe(a) && excluidoDe(b)) return b;

    final vencedor =
        lww != null ? (lww ? b : a) : (pagoDe(b) && !pagoDe(a) ? b : a);
    final pagoFinal = pagoDe(a) || pagoDe(b);
    if (pagoDe(vencedor) == pagoFinal) return vencedor;

    final outro = identical(vencedor, a) ? b : a;
    final tsVencedor = atualizadaEmDe(vencedor)?.toUtc();
    final tsOutro = atualizadaEmDe(outro)?.toUtc();
    final tsMaior = (tsVencedor != null && tsOutro != null)
        ? (tsVencedor.isAfter(tsOutro) ? tsVencedor : tsOutro)
        : (tsVencedor ?? tsOutro);
    return copiarComQuitacao(
      vencedor,
      pago: pagoFinal,
      formaPagamento: formaPagamentoDe(outro).isNotEmpty
          ? formaPagamentoDe(outro)
          : formaPagamentoDe(vencedor),
      atualizadaEm: tsMaior,
    );
  }

  static List<MovimentoEstoque> consolidarMovimentosEstoque({
    required List<MovimentoEstoque> locais,
    required List<MovimentoEstoque> novos,
  }) {
    final mapa = <String, MovimentoEstoque>{for (final m in locais) m.id: m};
    for (final m in novos) {
      final existente = mapa[m.id];
      mapa[m.id] =
          existente == null ? m : mesclarDoisMovimentosEstoque(existente, m);
    }
    return mapa.values.toList()..sort((a, b) => b.dataHora.compareTo(a.dataHora));
  }

  static List<PagamentoFuncionario> consolidarPagamentosFuncionarios({
    required List<PagamentoFuncionario> locais,
    required List<PagamentoFuncionario> novos,
  }) {
    final mapa = <String, PagamentoFuncionario>{
      for (final pg in locais) pg.id: pg,
    };
    for (final pg in novos) {
      final existente = mapa[pg.id];
      mapa[pg.id] = existente == null
          ? pg
          : mesclarDoisPagamentosFuncionario(existente, pg);
    }
    return mapa.values.toList()..sort((a, b) => b.dataHora.compareTo(a.dataHora));
  }

  static List<GastoDiario> consolidarGastosDiarios({
    required List<GastoDiario> locais,
    required List<GastoDiario> novos,
  }) {
    final mapa = <String, GastoDiario>{for (final g in locais) g.id: g};
    for (final g in novos) {
      final existente = mapa[g.id];
      mapa[g.id] =
          existente == null ? g : mesclarDoisGastosDiarios(existente, g);
    }
    return mapa.values.toList()..sort((a, b) => b.dataHora.compareTo(a.dataHora));
  }

  static List<GastoFixo> consolidarGastosFixos({
    required List<GastoFixo> locais,
    required List<GastoFixo> novos,
  }) {
    final mapa = <String, GastoFixo>{for (final g in locais) g.id: g};
    for (final g in novos) {
      final existente = mapa[g.id];
      mapa[g.id] = existente == null ? g : mesclarDoisGastosFixos(existente, g);
    }
    return mapa.values.toList();
  }

  static MovimentoEstoque mesclarDoisMovimentosEstoque(
    MovimentoEstoque a,
    MovimentoEstoque b,
  ) =>
      _mesclarQuitavel<MovimentoEstoque>(
        a: a,
        b: b,
        atualizadaEmDe: (m) => m.atualizadaEm,
        excluidoDe: (m) => m.excluido,
        pagoDe: (m) => m.pago,
        formaPagamentoDe: (m) => m.formaPagamento,
        copiarComQuitacao: (v, {required pago, required formaPagamento, required atualizadaEm}) =>
            v.copyWith(
          pago: pago,
          formaPagamento: formaPagamento,
          atualizadaEm: atualizadaEm,
        ),
      );

  static PagamentoFuncionario mesclarDoisPagamentosFuncionario(
    PagamentoFuncionario a,
    PagamentoFuncionario b,
  ) =>
      _mesclarQuitavel<PagamentoFuncionario>(
        a: a,
        b: b,
        atualizadaEmDe: (p) => p.atualizadaEm,
        excluidoDe: (p) => p.excluido,
        pagoDe: (p) => p.pago,
        formaPagamentoDe: (p) => p.formaPagamento,
        copiarComQuitacao: (v, {required pago, required formaPagamento, required atualizadaEm}) =>
            v.copyWith(
          pago: pago,
          formaPagamento: formaPagamento,
          atualizadaEm: atualizadaEm,
        ),
      );

  static GastoDiario mesclarDoisGastosDiarios(GastoDiario a, GastoDiario b) =>
      _mesclarQuitavel<GastoDiario>(
        a: a,
        b: b,
        atualizadaEmDe: (g) => g.atualizadaEm,
        excluidoDe: (g) => g.excluido,
        pagoDe: (g) => g.pago,
        formaPagamentoDe: (g) => g.formaPagamento,
        copiarComQuitacao: (v, {required pago, required formaPagamento, required atualizadaEm}) =>
            v.copyWith(
          pago: pago,
          formaPagamento: formaPagamento,
          atualizadaEm: atualizadaEm,
        ),
      );

  static GastoFixo mesclarDoisGastosFixos(GastoFixo a, GastoFixo b) {
    final lww = ConsolidadorLwwEMidias.bVencePorLwwOuTombstone(
      atualizadaEmA: a.atualizadaEm,
      excluidoA: a.excluido,
      atualizadaEmB: b.atualizadaEm,
      excluidoB: b.excluido,
    );
    if ((a.excluido || b.excluido) && lww != null) {
      return lww ? b : a;
    }
    if (a.excluido && b.excluido) return b;
    return lww == false ? a : b;
  }
}
