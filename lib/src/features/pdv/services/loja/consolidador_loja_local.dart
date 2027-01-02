import 'package:nous/src/features/pdv/models/configuracoes_impressora.dart';
import 'package:nous/src/features/pdv/models/gasto_diario.dart';
import 'package:nous/src/features/pdv/models/gasto_fixo.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/mesa_loja.dart';
import 'package:nous/src/features/pdv/models/movimento_estoque.dart';
import 'package:nous/src/features/pdv/models/pagamento_funcionario.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/models/pedido_programado.dart';
import 'package:nous/src/features/pdv/models/registro_acao.dart';
import 'package:nous/src/features/pdv/models/turno_caixa.dart';
import 'package:nous/src/features/pdv/services/loja/consolidador/consolidador_config_e_operacao.dart';
import 'package:nous/src/features/pdv/services/loja/consolidador/consolidador_financeiro_e_estoque.dart';
import 'package:nous/src/features/pdv/services/loja/consolidador/consolidador_lww_e_midias.dart';
import 'package:nous/src/features/pdv/services/loja/consolidador/consolidador_pedidos_e_turnos.dart';
import 'package:nous/src/features/pdv/services/loja/sanitizador_imagens_loja.dart';

/// Responsável pela consolidação e merge de dados de uma Loja recebida
/// com a Loja local existente, preservando integridade de anexos e mídias físicas locais.
class ConsolidadorLojaLocal {
  ConsolidadorLojaLocal._();

  static Loja consolidar(
    Loja lojaNova,
    Loja? lojaLocal, {
    bool manterItensAusentes = false,
    bool mesclarColecoesRemotas = true,
  }) {
    if (lojaLocal == null) {
      return SanitizadorImagensLoja.sanitizar(lojaNova);
    }

    final logoFinal = ConsolidadorLwwEMidias.consolidarLogo(lojaNova, lojaLocal);
    final categoriasConsolidadas = ConsolidadorLwwEMidias.consolidarCategorias(
      lojaNova,
      lojaLocal,
      manterItensAusentes: manterItensAusentes,
    );
    final itensConsolidados = ConsolidadorLwwEMidias.consolidarItens(
      lojaNova,
      lojaLocal,
      manterItensAusentes: manterItensAusentes,
    );
    final gruposConsolidados =
        ConsolidadorLwwEMidias.consolidarGruposComponentes(
      lojaNova,
      lojaLocal,
      manterItensAusentes: manterItensAusentes,
    );
    final clientesConsolidados = ConsolidadorLwwEMidias.consolidarClientes(
      lojaNova,
      lojaLocal,
      manterItensAusentes: manterItensAusentes,
    );
    final fornecedoresConsolidados =
        ConsolidadorLwwEMidias.consolidarFornecedores(
      lojaNova,
      lojaLocal,
      manterItensAusentes: manterItensAusentes,
    );
    final galeriaConsolidada = ConsolidadorLwwEMidias.consolidarGaleria(
      lojaNova,
      lojaLocal,
      manterItensAusentes: manterItensAusentes,
    );
    final mesasConsolidadas = ConsolidadorConfigEOperacao.consolidarMesas(
      lojaNova,
      lojaLocal,
      manterItensAusentes: manterItensAusentes,
      mesclarColecoesRemotas: mesclarColecoesRemotas,
    );

    final musicasConsolidadas = ConsolidadorLwwEMidias.consolidarAnexos(
      lojaNova.musicas,
      lojaLocal.musicas,
    );
    final audiosConsolidados = ConsolidadorLwwEMidias.consolidarAnexos(
      lojaNova.arquivosAudio,
      lojaLocal.arquivosAudio,
    );
    final videosConsolidados = ConsolidadorLwwEMidias.consolidarAnexos(
      lojaNova.videos,
      lojaLocal.videos,
    );
    final arquivosConsolidados = ConsolidadorLwwEMidias.consolidarAnexos(
      lojaNova.arquivos,
      lojaLocal.arquivos,
    );

    if (!mesclarColecoesRemotas) {
      final pedidosProtegidos =
          ConsolidadorPedidosETurnos.protegerPedidosNaoMesclados(
        novos: lojaNova.pedidosLoja,
        locais: lojaLocal.pedidosLoja,
      );
      return SanitizadorImagensLoja.sanitizar(
        lojaNova.copyWith(
          logo: logoFinal,
          categoriasLoja: categoriasConsolidadas,
          itensLoja: itensConsolidados,
          gruposComponentesLoja: gruposConsolidados,
          clientesLoja: clientesConsolidados,
          fornecedoresLoja: fornecedoresConsolidados,
          pedidosLoja: pedidosProtegidos,
          galeria: galeriaConsolidada,
          musicas: musicasConsolidadas,
          arquivosAudio: audiosConsolidados,
          videos: videosConsolidados,
          arquivos: arquivosConsolidados,
          mesas: mesasConsolidadas,
        ),
      );
    }

    final baseEscalar =
        ConsolidadorConfigEOperacao.montarBaseEscalar(lojaNova, lojaLocal);

    return baseEscalar.copyWith(
      logo: logoFinal,
      categoriasLoja: categoriasConsolidadas,
      itensLoja: itensConsolidados,
      gruposComponentesLoja: gruposConsolidados,
      clientesLoja: clientesConsolidados,
      fornecedoresLoja: fornecedoresConsolidados,
      galeria: galeriaConsolidada,
      musicas: musicasConsolidadas,
      arquivosAudio: audiosConsolidados,
      videos: videosConsolidados,
      arquivos: arquivosConsolidados,
      mesas: mesasConsolidadas,
      acoes: ConsolidadorConfigEOperacao.consolidarAcoes(
        lojaLocal.acoes,
        lojaNova.acoes,
      ),
      pedidosLoja: ConsolidadorPedidosETurnos.consolidarPedidos(
        locais: lojaLocal.pedidosLoja,
        novos: lojaNova.pedidosLoja,
      ),
      turnosCaixa: ConsolidadorPedidosETurnos.consolidarTurnos(
        locais: lojaLocal.turnosCaixa,
        novos: lojaNova.turnosCaixa,
      ),
      movimentosEstoque:
          ConsolidadorFinanceiroEEstoque.consolidarMovimentosEstoque(
        locais: lojaLocal.movimentosEstoque,
        novos: lojaNova.movimentosEstoque,
      ),
      pagamentosFuncionarios:
          ConsolidadorFinanceiroEEstoque.consolidarPagamentosFuncionarios(
        locais: lojaLocal.pagamentosFuncionarios,
        novos: lojaNova.pagamentosFuncionarios,
      ),
      pedidosProgramados:
          ConsolidadorConfigEOperacao.consolidarPedidosProgramados(
        lojaNova,
        lojaLocal,
        manterItensAusentes: manterItensAusentes,
      ),
      membros: ConsolidadorConfigEOperacao.consolidarMembros(
        lojaNova,
        lojaLocal,
        manterItensAusentes: manterItensAusentes,
      ),
      cargosPersonalizados: ConsolidadorConfigEOperacao.consolidarCargos(
        lojaLocal.cargosPersonalizados,
        lojaNova.cargosPersonalizados,
      ),
      gastosDiarios: ConsolidadorFinanceiroEEstoque.consolidarGastosDiarios(
        locais: lojaLocal.gastosDiarios,
        novos: lojaNova.gastosDiarios,
      ),
      gastosFixos: ConsolidadorFinanceiroEEstoque.consolidarGastosFixos(
        locais: lojaLocal.gastosFixos,
        novos: lojaNova.gastosFixos,
      ),
      contratosTrabalho: ConsolidadorConfigEOperacao.consolidarContratos(
        lojaLocal.contratosTrabalho,
        lojaNova.contratosTrabalho,
      ),
      registrosPonto: ConsolidadorConfigEOperacao.consolidarPontos(
        lojaLocal.registrosPonto,
        lojaNova.registrosPonto,
      ),
      escalasTrabalho: ConsolidadorConfigEOperacao.consolidarEscalas(
        lojaLocal.escalasTrabalho,
        lojaNova.escalasTrabalho,
      ),
    );
  }

  static ConfiguracoesImpressora mesclarConfiguracoesImpressora(
    ConfiguracoesImpressora local,
    ConfiguracoesImpressora nova,
  ) =>
      ConsolidadorConfigEOperacao.mesclarConfiguracoesImpressora(local, nova);

  static PedidoLoja mesclarDoisPedidos(PedidoLoja a, PedidoLoja b) =>
      ConsolidadorPedidosETurnos.mesclarDoisPedidos(a, b);

  static List<PedidoLoja> protegerPedidosNaoMesclados({
    required List<PedidoLoja> novos,
    required List<PedidoLoja> locais,
  }) =>
      ConsolidadorPedidosETurnos.protegerPedidosNaoMesclados(
        novos: novos,
        locais: locais,
      );

  static TurnoCaixa mesclarDoisTurnosCaixa(TurnoCaixa a, TurnoCaixa b) =>
      ConsolidadorPedidosETurnos.mesclarDoisTurnosCaixa(a, b);

  static MovimentoEstoque mesclarDoisMovimentosEstoque(
    MovimentoEstoque a,
    MovimentoEstoque b,
  ) =>
      ConsolidadorFinanceiroEEstoque.mesclarDoisMovimentosEstoque(a, b);

  static PagamentoFuncionario mesclarDoisPagamentosFuncionario(
    PagamentoFuncionario a,
    PagamentoFuncionario b,
  ) =>
      ConsolidadorFinanceiroEEstoque.mesclarDoisPagamentosFuncionario(a, b);

  static MesaLoja mesclarDuasMesas(MesaLoja a, MesaLoja b) =>
      ConsolidadorConfigEOperacao.mesclarDuasMesas(a, b);

  static PedidoProgramado mesclarDoisPedidosProgramados(
    PedidoProgramado a,
    PedidoProgramado b,
  ) =>
      ConsolidadorConfigEOperacao.mesclarDoisPedidosProgramados(a, b);

  static GastoDiario mesclarDoisGastosDiarios(GastoDiario a, GastoDiario b) =>
      ConsolidadorFinanceiroEEstoque.mesclarDoisGastosDiarios(a, b);

  static GastoFixo mesclarDoisGastosFixos(GastoFixo a, GastoFixo b) =>
      ConsolidadorFinanceiroEEstoque.mesclarDoisGastosFixos(a, b);

  /// Poda apenas a cópia em memória RAM após persistência no SQLite,
  /// evitando crescimento infinito em sessões longas (sem apagar nada do banco).
  /// Preserva SEMPRE 100% dos pedidos ativos (`novo`, `aceito`), todas as dívidas
  /// `aPrazoEmAberto`, todas as despesas `!pago` e todos os turnos abertos.
  static Loja podarJanelaMemoria(
    Loja loja, {
    int limitePedidosHistorico = 120,
    int limiteMovimentos = 150,
    int limitePagamentos = 120,
    int limiteTurnosFechados = 50,
    int limiteAcoes = 150,
    int limiteGastos = 180,
  }) {
    var mudou = false;

    List<PedidoLoja> pedidosPodados = loja.pedidosLoja;
    if (loja.pedidosLoja.length > limitePedidosHistorico + 40) {
      final essenciais = <PedidoLoja>[];
      final historico = <PedidoLoja>[];
      for (final p in loja.pedidosLoja) {
        if (p.excluido) continue;
        if (p.status == StatusPedido.novo ||
            p.status == StatusPedido.aceito ||
            p.aPrazoEmAberto) {
          essenciais.add(p);
        } else {
          historico.add(p);
        }
      }
      if (historico.length > limitePedidosHistorico) {
        historico.sort((a, b) => b.dataHora.compareTo(a.dataHora));
        pedidosPodados = [
          ...essenciais,
          ...historico.take(limitePedidosHistorico),
        ]..sort((a, b) => b.dataHora.compareTo(a.dataHora));
        mudou = true;
      }
    }

    List<MovimentoEstoque> movsPodados = loja.movimentosEstoque;
    if (loja.movimentosEstoque.length > limiteMovimentos + 40) {
      final naoPagos = loja.movimentosEstoque
          .where((m) => !m.excluido && !m.pago)
          .toList();
      final pagos = loja.movimentosEstoque
          .where((m) => !m.excluido && m.pago)
          .toList()
        ..sort((a, b) => b.dataHora.compareTo(a.dataHora));
      if (pagos.length > limiteMovimentos) {
        movsPodados = [...naoPagos, ...pagos.take(limiteMovimentos)]
          ..sort((a, b) => b.dataHora.compareTo(a.dataHora));
        mudou = true;
      }
    }

    List<PagamentoFuncionario> pagsPodados = loja.pagamentosFuncionarios;
    if (loja.pagamentosFuncionarios.length > limitePagamentos + 40) {
      final naoPagos = loja.pagamentosFuncionarios
          .where((p) => !p.excluido && !p.pago)
          .toList();
      final pagos = loja.pagamentosFuncionarios
          .where((p) => !p.excluido && p.pago)
          .toList()
        ..sort((a, b) => b.dataHora.compareTo(a.dataHora));
      if (pagos.length > limitePagamentos) {
        pagsPodados = [...naoPagos, ...pagos.take(limitePagamentos)]
          ..sort((a, b) => b.dataHora.compareTo(a.dataHora));
        mudou = true;
      }
    }

    List<TurnoCaixa> turnosPodados = loja.turnosCaixa;
    if (loja.turnosCaixa.length > limiteTurnosFechados + 10) {
      final abertos =
          loja.turnosCaixa.where((t) => !t.excluido && t.aberto).toList();
      final fechados =
          loja.turnosCaixa.where((t) => !t.excluido && !t.aberto).toList()
            ..sort((a, b) => b.dataAbertura.compareTo(a.dataAbertura));
      if (fechados.length > limiteTurnosFechados) {
        turnosPodados = [...abertos, ...fechados.take(limiteTurnosFechados)]
          ..sort((a, b) => b.dataAbertura.compareTo(a.dataAbertura));
        mudou = true;
      }
    }

    List<RegistroAcao> acoesPodadas = loja.acoes;
    if (loja.acoes.length > limiteAcoes + 50) {
      final ordenadas = [...loja.acoes]
        ..sort((a, b) => b.dataHora.compareTo(a.dataHora));
      acoesPodadas = ordenadas.take(limiteAcoes).toList();
      mudou = true;
    }

    List<GastoDiario> gastosPodados = loja.gastosDiarios;
    if (loja.gastosDiarios.length > limiteGastos + 40) {
      final naoPagos =
          loja.gastosDiarios.where((g) => !g.excluido && !g.pago).toList();
      final pagos =
          loja.gastosDiarios.where((g) => !g.excluido && g.pago).toList()
            ..sort((a, b) => b.dataHora.compareTo(a.dataHora));
      if (pagos.length > limiteGastos) {
        gastosPodados = [...naoPagos, ...pagos.take(limiteGastos)]
          ..sort((a, b) => b.dataHora.compareTo(a.dataHora));
        mudou = true;
      }
    }

    final baseCompactada =
        ConsolidadorConfigEOperacao.compactarTombstonesAntigos(loja);
    if (!mudou) return baseCompactada;
    return baseCompactada.copyWith(
      pedidosLoja: pedidosPodados,
      movimentosEstoque: movsPodados,
      pagamentosFuncionarios: pagsPodados,
      turnosCaixa: turnosPodados,
      acoes: acoesPodadas,
      gastosDiarios: gastosPodados,
    );
  }
}
