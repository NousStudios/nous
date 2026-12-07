import 'package:nous/src/features/pdv/models/configuracoes_impressora.dart';
import 'package:nous/src/features/pdv/models/gasto_diario.dart';
import 'package:nous/src/features/pdv/models/gasto_fixo.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/mesa_loja.dart';
import 'package:nous/src/features/pdv/models/movimento_estoque.dart';
import 'package:nous/src/features/pdv/models/pagamento_funcionario.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/models/pedido_programado.dart';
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
}
