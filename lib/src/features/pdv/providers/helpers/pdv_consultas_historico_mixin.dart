import 'package:nous/src/features/pdv/models/gasto_diario.dart';
import 'package:nous/src/features/pdv/models/movimento_estoque.dart';
import 'package:nous/src/features/pdv/models/pagamento_funcionario.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/models/registro_acao.dart';
import 'package:nous/src/features/pdv/models/turno_caixa.dart';
import 'package:nous/src/features/pdv/providers/helpers/pdv_operacoes_pedidos_helper.dart';

/// Mixin com consultas paginadas e buscas sob demanda no histórico SQLite da loja.
mixin PdvConsultasHistoricoMixin {
  Future<List<PedidoLoja>> obterHistoricoPedidosPaginado({
    required String lojaId,
    int? limite = 100,
    int offset = 0,
    DateTime? dataInicio,
    DateTime? dataFim,
    StatusPedido? status,
  }) =>
      PdvOperacoesPedidosHelper.obterHistoricoPedidosPaginado(
        lojaId: lojaId,
        limite: limite,
        offset: offset,
        dataInicio: dataInicio,
        dataFim: dataFim,
        status: status,
      );

  Future<List<PedidoLoja>> obterPedidosComFiadoNoPeriodo({
    required String lojaId,
    DateTime? dataInicio,
    DateTime? dataFim,
  }) =>
      PdvOperacoesPedidosHelper.obterPedidosComFiadoNoPeriodo(
        lojaId: lojaId,
        dataInicio: dataInicio,
        dataFim: dataFim,
      );

  Future<List<PedidoLoja>> obterHistoricoPedidosCliente({
    required String lojaId,
    required String clienteId,
    String clienteNome = '',
  }) =>
      PdvOperacoesPedidosHelper.obterHistoricoPedidosCliente(
        lojaId: lojaId,
        clienteId: clienteId,
        clienteNome: clienteNome,
      );

  Future<List<PedidoLoja>> buscarPedidosPorTermo({
    required String lojaId,
    required String termo,
    int limite = 120,
    DateTime? dataInicio,
  }) =>
      PdvOperacoesPedidosHelper.buscarPedidosPorTermo(
        lojaId: lojaId,
        termo: termo,
        limite: limite,
        dataInicio: dataInicio,
      );

  Future<List<MovimentoEstoque>> obterHistoricoMovimentosPaginado({
    required String lojaId,
    int? limite = 100,
    int offset = 0,
    DateTime? dataInicio,
    DateTime? dataFim,
    String? itemId,
  }) =>
      PdvOperacoesPedidosHelper.obterHistoricoMovimentosPaginado(
        lojaId: lojaId,
        limite: limite,
        offset: offset,
        dataInicio: dataInicio,
        dataFim: dataFim,
        itemId: itemId,
      );

  Future<List<PagamentoFuncionario>> obterHistoricoPagamentosPaginado({
    required String lojaId,
    int? limite = 100,
    int offset = 0,
    DateTime? dataInicio,
    DateTime? dataFim,
    String? cpfFuncionario,
  }) =>
      PdvOperacoesPedidosHelper.obterHistoricoPagamentosPaginado(
        lojaId: lojaId,
        limite: limite,
        offset: offset,
        dataInicio: dataInicio,
        dataFim: dataFim,
        cpfFuncionario: cpfFuncionario,
      );

  Future<List<GastoDiario>> obterHistoricoGastosDiariosPaginado({
    required String lojaId,
    int? limite = 150,
    int offset = 0,
    DateTime? dataInicio,
    DateTime? dataFim,
  }) =>
      PdvOperacoesPedidosHelper.obterHistoricoGastosDiariosPaginado(
        lojaId: lojaId,
        limite: limite,
        offset: offset,
        dataInicio: dataInicio,
        dataFim: dataFim,
      );

  Future<List<TurnoCaixa>> obterHistoricoTurnosPaginado({
    required String lojaId,
    int? limite = 50,
    int offset = 0,
    DateTime? dataInicio,
    DateTime? dataFim,
  }) =>
      PdvOperacoesPedidosHelper.obterHistoricoTurnosPaginado(
        lojaId: lojaId,
        limite: limite,
        offset: offset,
        dataInicio: dataInicio,
        dataFim: dataFim,
      );

  Future<List<RegistroAcao>> obterHistoricoAcoesPaginado({
    required String lojaId,
    int? limite = 100,
    int offset = 0,
    DateTime? dataInicio,
    DateTime? dataFim,
  }) =>
      PdvOperacoesPedidosHelper.obterHistoricoAcoesPaginado(
        lojaId: lojaId,
        limite: limite,
        offset: offset,
        dataInicio: dataInicio,
        dataFim: dataFim,
      );

  Future<int> obterTotalPedidos({
    required String lojaId,
    DateTime? dataInicio,
    DateTime? dataFim,
    StatusPedido? status,
  }) =>
      PdvOperacoesPedidosHelper.obterTotalPedidos(
        lojaId: lojaId,
        dataInicio: dataInicio,
        dataFim: dataFim,
        status: status,
      );
}
