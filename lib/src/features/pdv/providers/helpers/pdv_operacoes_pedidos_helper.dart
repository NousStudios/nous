import 'package:flutter/foundation.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/core/services/relogio_rede_service.dart';
import 'package:nous/src/features/delivery/services/delivery_service.dart';
import 'package:nous/src/features/pdv/models/gasto_diario.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/movimento_estoque.dart';
import 'package:nous/src/features/pdv/models/pagamento_funcionario.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/models/pedido_programado.dart';
import 'package:nous/src/features/pdv/models/registro_acao.dart';
import 'package:nous/src/features/pdv/models/turno_caixa.dart';
import 'package:nous/src/features/pdv/providers/helpers/pdv_estoque_financeiro_helper.dart';
import 'package:nous/src/features/pdv/providers/helpers/pdv_pedidos_programados_helper.dart';
import 'package:nous/src/features/pdv/providers/helpers/pdv_sessao_rede_helper.dart';
import 'package:nous/src/features/pdv/services/loja/consolidador_loja_local.dart';
import 'package:nous/src/features/pdv/services/loja/pedidos_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/lojas_service.dart';
import 'package:nous/src/features/pdv/services/rede_local/cliente_rede_local.dart';
import 'package:nous/src/features/pdv/services/rede_local/servidor_rede_local.dart';

/// Helper que centraliza operações de pedidos, pedidos programados e quitação de vendas.
class PdvOperacoesPedidosHelper {
  static List<PedidoLoja> _mesclarLocaisERemotos(
    List<PedidoLoja> locais,
    List<PedidoLoja> remotos,
  ) {
    final mapa = <String, PedidoLoja>{
      for (final p in locais) p.id: p,
    };
    for (final remoto in remotos) {
      final existente = mapa[remoto.id];
      mapa[remoto.id] = existente == null
          ? remoto
          : ConsolidadorLojaLocal.mesclarDoisPedidos(existente, remoto);
    }
    return mapa.values.toList()
      ..sort((a, b) => b.dataHora.compareTo(a.dataHora));
  }

  static Future<List<PedidoLoja>> _mesclarEPersistirRemotos(
    String lojaId,
    List<PedidoLoja> locais,
    List<PedidoLoja> remotos,
  ) async {
    if (remotos.isEmpty) return locais;
    Map<String, PedidoLoja> existentesBanco = const {};
    try {
      existentesBanco = await PedidosRepositorioLoja.buscarPorIds(
        lojaId,
        remotos.map((p) => p.id),
      );
      final paraSalvar = <PedidoLoja>[];
      for (final r in remotos) {
        final b = existentesBanco[r.id];
        paraSalvar.add(
          b != null ? ConsolidadorLojaLocal.mesclarDoisPedidos(b, r) : r,
        );
      }
      final db = await BancoDadosService.db;
      await db.transaction(
        (txn) => PedidosRepositorioLoja.salvarLote(txn, lojaId, paraSalvar),
      );
    } catch (e) {
      debugPrint(
        '[PdvOperacoesPedidosHelper] Erro ao persistir pedidos remotos mesclados: $e',
      );
    }
    final remotosFiltrados = remotos.where((r) {
      final b = existentesBanco[r.id];
      return !r.excluido && (b == null || !b.excluido);
    }).toList();
    return _mesclarLocaisERemotos(locais, remotosFiltrados);
  }

  static Future<List<PedidoLoja>> obterHistoricoPedidosPaginado({
    required String lojaId,
    int? limite = 100,
    int offset = 0,
    DateTime? dataInicio,
    DateTime? dataFim,
    StatusPedido? status,
  }) async {
    final locais = await LojasService.carregarPedidosPaginados(
      lojaId: lojaId,
      limite: limite,
      offset: offset,
      dataInicio: dataInicio,
      dataFim: dataFim,
      status: status,
    );
    if (!ClienteRedeLocal().conectado) return locais;
    final remotos = await ClienteRedeLocal().consultarPedidosRemotos(
      lojaId: lojaId,
      modo: 'paginado',
      limite: limite,
      offset: offset,
      dataInicio: dataInicio,
      dataFim: dataFim,
      status: status,
    );
    if (remotos.isEmpty) return locais;
    return _mesclarEPersistirRemotos(lojaId, locais, remotos);
  }

  static Future<List<PedidoLoja>> obterPedidosComFiadoNoPeriodo({
    required String lojaId,
    DateTime? dataInicio,
    DateTime? dataFim,
  }) =>
      PedidosRepositorioLoja.carregarComPagamentosFiado(
        lojaId: lojaId,
        dataInicio: dataInicio,
        dataFim: dataFim,
      );

  static Future<List<PedidoLoja>> obterHistoricoPedidosCliente({
    required String lojaId,
    required String clienteId,
    String clienteNome = '',
  }) async {
    final locais = await LojasService.carregarPedidosPorCliente(
      lojaId: lojaId,
      clienteId: clienteId,
      clienteNome: clienteNome,
    );
    if (!ClienteRedeLocal().conectado) return locais;
    final remotos = await ClienteRedeLocal().consultarPedidosRemotos(
      lojaId: lojaId,
      modo: 'cliente',
      clienteId: clienteId,
      clienteNome: clienteNome,
    );
    if (remotos.isEmpty) return locais;
    return _mesclarEPersistirRemotos(lojaId, locais, remotos);
  }

  static Future<List<PedidoLoja>> buscarPedidosPorTermo({
    required String lojaId,
    required String termo,
    int limite = 120,
    DateTime? dataInicio,
  }) async {
    final locais = await LojasService.buscarPedidosPorTermo(
      lojaId: lojaId,
      termo: termo,
      limite: limite,
      dataInicio: dataInicio,
    );
    if (!ClienteRedeLocal().conectado) return locais;
    final remotos = await ClienteRedeLocal().consultarPedidosRemotos(
      lojaId: lojaId,
      modo: 'busca',
      termo: termo,
      limite: limite,
      dataInicio: dataInicio,
    );
    if (remotos.isEmpty) return locais;
    return _mesclarLocaisERemotos(locais, remotos);
  }

  static Future<List<MovimentoEstoque>> obterHistoricoMovimentosPaginado({
    required String lojaId,
    int? limite = 100,
    int offset = 0,
    DateTime? dataInicio,
    DateTime? dataFim,
    String? itemId,
  }) async {
    final locais = await LojasService.carregarMovimentosPaginados(
      lojaId: lojaId,
      limite: limite,
      offset: offset,
      dataInicio: dataInicio,
      dataFim: dataFim,
      itemId: itemId,
    );
    if (!ClienteRedeLocal().conectado) return locais;
    final remotosRaw = await ClienteRedeLocal().consultarEntidadesRemotas(
      lojaId: lojaId,
      entidade: 'movimentos',
      limite: limite,
      offset: offset,
      dataInicio: dataInicio,
      dataFim: dataFim,
      itemId: itemId,
    );
    if (remotosRaw.isEmpty) return locais;
    final mapa = <String, MovimentoEstoque>{
      for (final m in locais) m.id: m,
      for (final raw in remotosRaw)
        MovimentoEstoque.fromJson(raw).id: MovimentoEstoque.fromJson(raw),
    };
    return mapa.values.toList()
      ..sort((a, b) => b.dataHora.compareTo(a.dataHora));
  }

  static Future<List<PagamentoFuncionario>> obterHistoricoPagamentosPaginado({
    required String lojaId,
    int? limite = 100,
    int offset = 0,
    DateTime? dataInicio,
    DateTime? dataFim,
    String? cpfFuncionario,
  }) async {
    final locais = await LojasService.carregarPagamentosPaginados(
      lojaId: lojaId,
      limite: limite,
      offset: offset,
      dataInicio: dataInicio,
      dataFim: dataFim,
      cpfFuncionario: cpfFuncionario,
    );
    if (!ClienteRedeLocal().conectado) return locais;
    final remotosRaw = await ClienteRedeLocal().consultarEntidadesRemotas(
      lojaId: lojaId,
      entidade: 'pagamentos',
      limite: limite,
      offset: offset,
      dataInicio: dataInicio,
      dataFim: dataFim,
      cpfFuncionario: cpfFuncionario,
    );
    if (remotosRaw.isEmpty) return locais;
    final mapa = <String, PagamentoFuncionario>{
      for (final p in locais) p.id: p,
      for (final raw in remotosRaw)
        PagamentoFuncionario.fromJson(raw).id:
            PagamentoFuncionario.fromJson(raw),
    };
    return mapa.values.toList()
      ..sort((a, b) => b.dataHora.compareTo(a.dataHora));
  }

  static Future<List<GastoDiario>> obterHistoricoGastosDiariosPaginado({
    required String lojaId,
    int? limite = 150,
    int offset = 0,
    DateTime? dataInicio,
    DateTime? dataFim,
  }) =>
      LojasService.carregarGastosDiariosPaginados(
        lojaId: lojaId,
        limite: limite,
        offset: offset,
        dataInicio: dataInicio,
        dataFim: dataFim,
      );

  static Future<List<TurnoCaixa>> obterHistoricoTurnosPaginado({
    required String lojaId,
    int? limite = 50,
    int offset = 0,
    DateTime? dataInicio,
    DateTime? dataFim,
  }) async {
    final locais = await LojasService.carregarTurnosPaginados(
      lojaId: lojaId,
      limite: limite,
      offset: offset,
      dataInicio: dataInicio,
      dataFim: dataFim,
    );
    if (!ClienteRedeLocal().conectado) return locais;
    final remotosRaw = await ClienteRedeLocal().consultarEntidadesRemotas(
      lojaId: lojaId,
      entidade: 'turnos',
      limite: limite,
      offset: offset,
      dataInicio: dataInicio,
      dataFim: dataFim,
    );
    if (remotosRaw.isEmpty) return locais;
    final mapa = <String, TurnoCaixa>{
      for (final t in locais)
        if (!t.excluido) t.id: t,
      for (final raw in remotosRaw)
        if (!TurnoCaixa.fromJson(raw).excluido)
          TurnoCaixa.fromJson(raw).id: TurnoCaixa.fromJson(raw),
    };
    return mapa.values.toList()
      ..sort((a, b) => b.dataAbertura.compareTo(a.dataAbertura));
  }

  static Future<List<RegistroAcao>> obterHistoricoAcoesPaginado({
    required String lojaId,
    int? limite = 100,
    int offset = 0,
    DateTime? dataInicio,
    DateTime? dataFim,
  }) async {
    final locais = await LojasService.carregarAcoesPaginadas(
      lojaId: lojaId,
      limite: limite,
      offset: offset,
      dataInicio: dataInicio,
      dataFim: dataFim,
    );
    if (!ClienteRedeLocal().conectado) return locais;
    final remotosRaw = await ClienteRedeLocal().consultarEntidadesRemotas(
      lojaId: lojaId,
      entidade: 'acoes',
      limite: limite,
      offset: offset,
      dataInicio: dataInicio,
      dataFim: dataFim,
    );
    if (remotosRaw.isEmpty) return locais;
    final mapa = <String, RegistroAcao>{
      for (final a in locais) a.id: a,
      for (final raw in remotosRaw)
        RegistroAcao.fromJson(raw).id: RegistroAcao.fromJson(raw),
    };
    return mapa.values.toList()
      ..sort((a, b) => b.dataHora.compareTo(a.dataHora));
  }

  static Future<int> obterTotalPedidos({
    required String lojaId,
    DateTime? dataInicio,
    DateTime? dataFim,
    StatusPedido? status,
  }) =>
      LojasService.contarTotalPedidos(
        lojaId: lojaId,
        dataInicio: dataInicio,
        dataFim: dataFim,
        status: status,
      );

  static Future<bool> executarQuitarPedido({
    required Loja? loja,
    required String pedidoId,
    required String formaRecebimento,
    required String autorCpf,
    required String autorNome,
    required String autorEmail,
    String comentario = '',
    PedidoLoja? pedidoFallback,
    required Future<void> Function(Loja) salvarEAtualizar,
    required Future<void> Function(
      String lojaId, {
      required TipoMovimentoCaixa tipo,
      required double valor,
      required String motivo,
      required String cpf,
      required String nome,
    }) registrarMovimentoCaixa,
    required void Function(String lojaId, RegistroAcao acao) registrarAcao,
  }) async {
    if (loja == null) return false;
    return PdvEstoqueFinanceiroHelper.executarQuitarPedido(
      loja: loja,
      pedidoId: pedidoId,
      formaRecebimento: formaRecebimento,
      autorCpf: autorCpf,
      autorNome: autorNome,
      autorEmail: autorEmail,
      comentario: comentario,
      pedidoFallback: pedidoFallback,
      salvarEAtualizar: salvarEAtualizar,
      registrarSuprimentoCaixa: (valor, motivo) => registrarMovimentoCaixa(
        loja.id,
        tipo: TipoMovimentoCaixa.suprimento,
        valor: valor,
        motivo: motivo,
        cpf: autorCpf,
        nome: autorNome,
      ),
      registrarAcao: (acao) => registrarAcao(loja.id, acao),
    );
  }

  static Future<void> adicionarPedidoProgramado({
    required String lojaId,
    required PedidoProgramado pedido,
    required Future<void> Function(String, Loja? Function(Loja)) mutarLojaAsync,
    required Future<bool> Function(String) verificarEGerar,
  }) async {
    await mutarLojaAsync(
      lojaId,
      (l) => PdvPedidosProgramadosHelper.adicionarPedidoProgramado(l, pedido),
    );
    if (!PdvSessaoRedeHelper.clienteRedeConectado) {
      await verificarEGerar(lojaId);
    }
  }

  static Future<void> atualizarPedidoProgramado({
    required Loja? loja,
    required PedidoProgramado pedido,
    required Future<void> Function(Loja) salvarEAtualizar,
    required Future<bool> Function(String) verificarEGerar,
  }) async {
    if (loja == null) return;
    final res = PdvPedidosProgramadosHelper.atualizarPedidoProgramado(loja, pedido);
    await PdvPedidosProgramadosHelper.purgarPedidosRemovidos(res.idsPedidosRemovidos, loja.id);
    await salvarEAtualizar(res.loja);
    if (!PdvSessaoRedeHelper.clienteRedeConectado) {
      await verificarEGerar(loja.id);
    }
  }

  static Future<void> removerPedidoProgramado({
    required Loja? loja,
    required String pedidoId,
    required Future<void> Function(Loja) salvarEAtualizar,
  }) async {
    if (loja == null) return;
    final res = PdvPedidosProgramadosHelper.removerPedidoProgramado(loja, pedidoId);
    await PdvPedidosProgramadosHelper.purgarPedidosRemovidos(res.idsPedidosRemovidos, loja.id);
    await salvarEAtualizar(res.loja);
  }

  static Future<void> alternarAtivoPedidoProgramado({
    required Loja? loja,
    required String pedidoId,
    required Future<void> Function(Loja) salvarEAtualizar,
    required Future<bool> Function(String) verificarEGerar,
  }) async {
    if (loja == null) return;
    final res = PdvPedidosProgramadosHelper.alternarAtivoPedidoProgramado(loja, pedidoId);
    await PdvPedidosProgramadosHelper.purgarPedidosRemovidos(res.idsPedidosRemovidos, loja.id);
    await salvarEAtualizar(res.loja);
    if (!PdvSessaoRedeHelper.clienteRedeConectado) {
      await verificarEGerar(loja.id);
    }
  }

  static Future<bool> verificarEGerarPedidosProgramados({
    required Loja? loja,
    required Future<void> Function(Loja) salvarEAtualizar,
  }) async {
    if (loja == null) return false;
    final cliente = ClienteRedeLocal();
    final ehTerminalSecundario = PdvSessaoRedeHelper.clienteRedeConectado ||
        cliente.estaConectado.value ||
        cliente.conectando ||
        (cliente.ipServidor != null && !ServidorRedeLocal().ativo);
    if (ehTerminalSecundario) return false;
    final res = PdvPedidosProgramadosHelper.verificarEGerar(loja);
    if (res.alterou) {
      await salvarEAtualizar(res.loja);
      PdvPedidosProgramadosHelper.despacharPedidosGeradosNaRede(res.pedidosGerados, loja.id);
      return res.pedidosGerados.isNotEmpty;
    }
    return false;
  }

  static Future<Loja?> excluirPedidoHistorico({
    required Loja? loja,
    required String lojaId,
    required PedidoLoja pedido,
    required String autorCpf,
    required String autorNome,
  }) async {
    final agoraLocal = RelogioRedeService.agora();
    final agoraUtc = agoraLocal.toUtc();
    final tombstone = pedido.copyWith(
      lojaId: pedido.lojaId.isNotEmpty ? pedido.lojaId : lojaId,
      excluido: true,
      atualizadaEm: agoraUtc,
    );
    await LojasService.gravarTombstonePedido(lojaId, tombstone);
    if (pedido.corridaFreteId.trim().isNotEmpty) {
      await DeliveryService.excluirCorridaLogicamente(pedido.corridaFreteId);
    }
    if (ServidorRedeLocal().ativo) {
      ServidorRedeLocal().notificarTodos({
        'tipo': 'pedido_atualizado',
        'lojaId': lojaId,
        'pedido': tombstone.toJson(),
      });
    } else {
      ClienteRedeLocal().enviarPedido(tombstone);
    }

    if (loja == null) return null;

    final numero = '#${pedido.numero.toString().padLeft(4, '0')}';
    final valorStr =
        'R\$ ${pedido.valor.toStringAsFixed(2).replaceAll('.', ',')}';
    final acao = RegistroAcao.criarEncadeada(
      id: 'acao_excl_${pedido.id}',
      cpfAutor: autorCpf,
      nomeAutor: autorNome.isNotEmpty ? autorNome : loja.nome,
      emailAutor: '',
      tipo: TipoAcao.pedidoExcluido,
      descricao: 'Registro $numero excluído ($valorStr)',
      dataHora: agoraLocal,
      acoesExistentes: loja.acoes,
    );
    return loja.copyWith(
      pedidosLoja: loja.pedidosLoja.where((p) => p.id != pedido.id).toList(),
      acoes: [acao, ...loja.acoes],
      atualizadaEm: agoraUtc,
    );
  }

  /// Atualiza itens, valor e observação de um pedido em aberto (inclusive programado)
  /// sem interromper o fluxo de recebimento, persistindo e propagando na rede local.
  static Future<void> editarItensEObservacaoPedido({
    required Loja? loja,
    required String lojaId,
    required PedidoLoja pedidoAtualizado,
    required Future<void> Function(Loja) salvarEAtualizar,
  }) async {
    if (loja == null) return;
    final agora = RelogioRedeService.agora().toUtc();
    final atualizado = pedidoAtualizado.copyWith(
      lojaId: pedidoAtualizado.lojaId.isNotEmpty
          ? pedidoAtualizado.lojaId
          : lojaId,
      atualizadaEm: agora,
    );

    var encontrou = false;
    final pedidosAtualizados = loja.pedidosLoja.map((p) {
      if (p.id == atualizado.id) {
        encontrou = true;
        return atualizado;
      }
      return p;
    }).toList();
    if (!encontrou) {
      pedidosAtualizados.insert(0, atualizado);
    }

    await salvarEAtualizar(
      loja.copyWith(
        pedidosLoja: pedidosAtualizados,
        atualizadaEm: agora,
      ),
    );

    if (ClienteRedeLocal().conectado) {
      ClienteRedeLocal().enviarPedido(atualizado);
    }
    if (ServidorRedeLocal().ativo) {
      ServidorRedeLocal().notificarTodos({
        'tipo': 'pedido_atualizado',
        'lojaId': lojaId,
        'pedido': atualizado.toJson(),
      });
    }
  }
}
