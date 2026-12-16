import 'package:nous/src/features/pdv/models/cargo_loja.dart';
import 'package:nous/src/features/pdv/models/contrato_trabalho_membro.dart';
import 'package:nous/src/features/pdv/models/escala_trabalho_membro.dart';
import 'package:nous/src/features/pdv/models/gasto_diario.dart';
import 'package:nous/src/features/pdv/models/gasto_fixo.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/mesa_loja.dart';
import 'package:nous/src/features/pdv/models/movimento_estoque.dart';
import 'package:nous/src/features/pdv/models/pagamento_funcionario.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/models/pedido_programado.dart';
import 'package:nous/src/features/pdv/models/registro_acao.dart';
import 'package:nous/src/features/pdv/models/registro_ponto_membro.dart';
import 'package:nous/src/features/pdv/models/turno_caixa.dart';
import 'package:nous/src/features/pdv/services/loja/consolidador/consolidador_config_e_operacao.dart';
import 'package:nous/src/features/pdv/services/loja/consolidador_loja_local.dart';

/// Resultado da mesclagem de entidades de negócio entre nós da rede local.
class ResultadoMesclagemEntidades {
  final Loja loja;
  final bool houveCuraNoServidor;

  const ResultadoMesclagemEntidades({
    required this.loja,
    required this.houveCuraNoServidor,
  });
}

/// Especialista em mesclagem determinística e de alta performance das entidades
/// de negócio entre o estado recebido da rede e o estado persistido localmente.
class MescladorEntidadesRede {
  /// Executa a mesclagem das coleções da loja (mesas, ações, pedidos, turnos, pontos, etc.)
  static ResultadoMesclagemEntidades mesclarEntidades({
    required Loja lojaBase,
    required Loja lojaLocal,
  }) {
    var houveCura = false;
    Loja lojaMesclada = lojaBase;

    // 1. Mesas com LWW + tombstones + mesclagem aditiva granular de itens
    final mapaMesas = <String, MesaLoja>{
      for (final m in lojaMesclada.mesas) m.id: m,
    };
    for (final mLocal in lojaLocal.mesas) {
      final mExistente = mapaMesas[mLocal.id];
      if (mExistente == null) {
        mapaMesas[mLocal.id] = mLocal;
        houveCura = true;
      } else {
        final mesclada =
            ConsolidadorLojaLocal.mesclarDuasMesas(mExistente, mLocal);
        if (mesclada != mExistente) {
          mapaMesas[mLocal.id] = mesclada;
          houveCura = true;
        }
      }
    }
    lojaMesclada = lojaMesclada.copyWith(mesas: mapaMesas.values.toList());

    // 2. Histórico de Auditoria (Ações) - Com janela de retenção de 2.000 itens para evitar OOM
    final acoesMescladas = List<RegistroAcao>.from(lojaMesclada.acoes);
    final idsAcoes = acoesMescladas.map((a) => a.id).toSet();
    for (final aLocal in lojaLocal.acoes) {
      if (idsAcoes.add(aLocal.id)) {
        acoesMescladas.add(aLocal);
        houveCura = true;
      }
    }
    acoesMescladas.sort((a, b) => b.dataHora.compareTo(a.dataHora));
    final acoesLimitadas = acoesMescladas.length > 2000
        ? acoesMescladas.sublist(0, 2000)
        : acoesMescladas;
    lojaMesclada = lojaMesclada.copyWith(acoes: acoesLimitadas);

    // 3. Pedidos, Movimentos de Estoque e Pagamentos - Indexação O(1)
    final agora = DateTime.now();
    bool mesmoDia(DateTime? a, DateTime b) {
      if (a == null) return false;
      return a.year == b.year && a.month == b.month && a.day == b.day;
    }

    final mapaPedidos = <String, PedidoLoja>{
      for (final p in lojaMesclada.pedidosLoja) p.id: p,
    };
    for (final pLocal in lojaLocal.pedidosLoja) {
      if (!mapaPedidos.containsKey(pLocal.id)) {
        final ehDeHoje = mesmoDia(pLocal.dataHora, agora);
        final ehNovo = pLocal.status == StatusPedido.novo;
        final atualizadoRecentemente = pLocal.atualizadaEm != null &&
            agora.difference(pLocal.atualizadaEm!).inDays <= 30;
        final temFiadoRelevante =
            pLocal.aPrazoEmAberto || pLocal.pagamentosFiado.isNotEmpty;
        if (!ehNovo &&
            (ehDeHoje || temFiadoRelevante || atualizadoRecentemente)) {
          mapaPedidos[pLocal.id] = pLocal;
          houveCura = true;
        }
      } else {
        final existente = mapaPedidos[pLocal.id]!;
        final mesclado =
            ConsolidadorLojaLocal.mesclarDoisPedidos(existente, pLocal);
        if (mesclado != existente) {
          mapaPedidos[pLocal.id] = mesclado;
          if (mesclado.status != existente.status ||
              mesclado.quitado != existente.quitado ||
              mesclado.valorPago != existente.valorPago ||
              mesclado.excluido != existente.excluido ||
              mesclado.atualizadaEm != existente.atualizadaEm) {
            houveCura = true;
          }
        }
      }
    }
    final pedidosMesclados = mapaPedidos.values.toList()
      ..sort((a, b) => b.dataHora.compareTo(a.dataHora));

    final mapaMovimentos = <String, MovimentoEstoque>{
      for (final m in lojaMesclada.movimentosEstoque) m.id: m,
    };
    for (final mLocal in lojaLocal.movimentosEstoque) {
      final existente = mapaMovimentos[mLocal.id];
      if (existente == null) {
        mapaMovimentos[mLocal.id] = mLocal;
        houveCura = true;
      } else {
        final mesclado = ConsolidadorLojaLocal.mesclarDoisMovimentosEstoque(
          existente,
          mLocal,
        );
        if (!identical(mesclado, existente)) {
          mapaMovimentos[mLocal.id] = mesclado;
          houveCura = true;
        }
      }
    }
    final movimentosMesclados = mapaMovimentos.values.toList()
      ..sort((a, b) => b.dataHora.compareTo(a.dataHora));
    final movimentosLimitados = movimentosMesclados.length > 2000
        ? movimentosMesclados.sublist(0, 2000)
        : movimentosMesclados;

    final mapaPagamentos = <String, PagamentoFuncionario>{
      for (final pg in lojaMesclada.pagamentosFuncionarios) pg.id: pg,
    };
    for (final pgLocal in lojaLocal.pagamentosFuncionarios) {
      final existente = mapaPagamentos[pgLocal.id];
      if (existente == null) {
        mapaPagamentos[pgLocal.id] = pgLocal;
        houveCura = true;
      } else {
        final mesclado =
            ConsolidadorLojaLocal.mesclarDoisPagamentosFuncionario(
          existente,
          pgLocal,
        );
        if (!identical(mesclado, existente)) {
          mapaPagamentos[pgLocal.id] = mesclado;
          houveCura = true;
        }
      }
    }
    final pagamentosMesclados = mapaPagamentos.values.toList()
      ..sort((a, b) => b.dataHora.compareTo(a.dataHora));
    final pagamentosLimitados = pagamentosMesclados.length > 1000
        ? pagamentosMesclados.sublist(0, 1000)
        : pagamentosMesclados;

    // 4. Turnos de Caixa (Finanças e Fechamento) - Map O(1) com união de movimentações
    final mapaTurnos = <String, TurnoCaixa>{
      for (final t in lojaMesclada.turnosCaixa) t.id: t,
    };
    for (final tLocal in lojaLocal.turnosCaixa) {
      final tExistente = mapaTurnos[tLocal.id];
      if (tExistente == null) {
        mapaTurnos[tLocal.id] = tLocal;
        houveCura = true;
      } else {
        final mesclado =
            ConsolidadorLojaLocal.mesclarDoisTurnosCaixa(tExistente, tLocal);
        if (mesclado.aberto != tExistente.aberto ||
            mesclado.movimentacoes.length != tExistente.movimentacoes.length ||
            mesclado.excluido != tExistente.excluido ||
            mesclado.atualizadaEm != tExistente.atualizadaEm) {
          mapaTurnos[tLocal.id] = mesclado;
          houveCura = true;
        }
      }
    }
    final turnosMesclados = mapaTurnos.values.toList()
      ..sort((a, b) => b.dataAbertura.compareTo(a.dataAbertura));

    // 5. Pedidos Programados - LWW + tombstone + ultimaDataGerado mais recente
    final mapaProgramados = <String, PedidoProgramado>{
      for (final pp in lojaMesclada.pedidosProgramados) pp.id: pp,
    };
    for (final ppLocal in lojaLocal.pedidosProgramados) {
      final ppRemoto = mapaProgramados[ppLocal.id];
      if (ppRemoto == null) {
        mapaProgramados[ppLocal.id] = ppLocal;
        houveCura = true;
      } else {
        final mesclado = ConsolidadorLojaLocal.mesclarDoisPedidosProgramados(
          ppRemoto,
          ppLocal,
        );
        if (mesclado != ppRemoto) {
          mapaProgramados[ppLocal.id] = mesclado;
          houveCura = true;
        }
      }
    }
    final programadosMesclados = mapaProgramados.values.toList();

    // 6. Cargos Personalizados (LWW + tombstone)
    final mapaCargos = <String, CargoLoja>{
      for (final c in lojaMesclada.cargosPersonalizados) c.id: c,
    };
    for (final cLocal in lojaLocal.cargosPersonalizados) {
      final cRemoto = mapaCargos[cLocal.id];
      if (cRemoto == null) {
        mapaCargos[cLocal.id] = cLocal;
        houveCura = true;
      } else {
        final mesclado =
            ConsolidadorConfigEOperacao.mesclarDoisCargos(cRemoto, cLocal);
        if (!identical(mesclado, cRemoto)) {
          mapaCargos[cLocal.id] = mesclado;
          houveCura = true;
        }
      }
    }
    final cargosMesclados = mapaCargos.values.toList();

    // 7. Gastos Diários Operacionais (LWW + tombstone + quitação monotônica)
    final mapaGastos = <String, GastoDiario>{
      for (final g in lojaMesclada.gastosDiarios) g.id: g,
    };
    for (final gLocal in lojaLocal.gastosDiarios) {
      final gRemoto = mapaGastos[gLocal.id];
      if (gRemoto == null) {
        mapaGastos[gLocal.id] = gLocal;
        houveCura = true;
      } else {
        final mesclado =
            ConsolidadorLojaLocal.mesclarDoisGastosDiarios(gRemoto, gLocal);
        if (mesclado != gRemoto) {
          mapaGastos[gLocal.id] = mesclado;
          houveCura = true;
        }
      }
    }
    final gastosMesclados = mapaGastos.values.toList()
      ..sort((a, b) => b.dataHora.compareTo(a.dataHora));

    // 8. Gastos Fixos Recorrentes (LWW + tombstone)
    final mapaGastosFixos = <String, GastoFixo>{
      for (final g in lojaMesclada.gastosFixos) g.id: g,
    };
    for (final gLocal in lojaLocal.gastosFixos) {
      final gRemoto = mapaGastosFixos[gLocal.id];
      if (gRemoto == null) {
        mapaGastosFixos[gLocal.id] = gLocal;
        houveCura = true;
      } else {
        final mesclado =
            ConsolidadorLojaLocal.mesclarDoisGastosFixos(gRemoto, gLocal);
        if (mesclado != gRemoto) {
          mapaGastosFixos[gLocal.id] = mesclado;
          houveCura = true;
        }
      }
    }
    final gastosFixosMesclados = mapaGastosFixos.values.toList();

    // 9. Contratos de Trabalho (LWW + tombstone)
    final mapaContratos = <String, ContratoTrabalhoMembro>{
      for (final c in lojaMesclada.contratosTrabalho) c.cpf: c,
    };
    for (final cLocal in lojaLocal.contratosTrabalho) {
      final cRemoto = mapaContratos[cLocal.cpf];
      if (cRemoto == null) {
        mapaContratos[cLocal.cpf] = cLocal;
        houveCura = true;
      } else {
        final mesclado =
            ConsolidadorConfigEOperacao.mesclarDoisContratos(cRemoto, cLocal);
        if (!identical(mesclado, cRemoto)) {
          mapaContratos[cLocal.cpf] = mesclado;
          houveCura = true;
        }
      }
    }
    final contratosMesclados = mapaContratos.values.toList();

    // 10. Registros de Ponto (LWW + tombstone + saída monotônica)
    final mapaPontos = <String, RegistroPontoMembro>{
      for (final p in lojaMesclada.registrosPonto) p.id: p,
    };
    for (final pLocal in lojaLocal.registrosPonto) {
      final existente = mapaPontos[pLocal.id];
      if (existente == null) {
        mapaPontos[pLocal.id] = pLocal;
        houveCura = true;
      } else {
        final mesclado =
            ConsolidadorConfigEOperacao.mesclarDoisPontos(existente, pLocal);
        if (!identical(mesclado, existente)) {
          mapaPontos[pLocal.id] = mesclado;
          houveCura = true;
        }
      }
    }
    final pontosMesclados = mapaPontos.values.toList();

    // 11. Escalas de Trabalho (LWW + tombstone)
    final mapaEscalas = <String, EscalaTrabalhoMembro>{
      for (final e in lojaMesclada.escalasTrabalho) e.cpf: e,
    };
    for (final eLocal in lojaLocal.escalasTrabalho) {
      final eRemoto = mapaEscalas[eLocal.cpf];
      if (eRemoto == null) {
        mapaEscalas[eLocal.cpf] = eLocal;
        houveCura = true;
      } else {
        final mesclado =
            ConsolidadorConfigEOperacao.mesclarDuasEscalas(eRemoto, eLocal);
        if (!identical(mesclado, eRemoto)) {
          mapaEscalas[eLocal.cpf] = mesclado;
          houveCura = true;
        }
      }
    }
    final escalasMescladas = mapaEscalas.values.toList();

    lojaMesclada = lojaMesclada.copyWith(
      pedidosLoja: pedidosMesclados,
      movimentosEstoque: movimentosLimitados,
      pagamentosFuncionarios: pagamentosLimitados,
      turnosCaixa: turnosMesclados,
      pedidosProgramados: programadosMesclados,
      cargosPersonalizados: cargosMesclados,
      gastosDiarios: gastosMesclados,
      gastosFixos: gastosFixosMesclados,
      contratosTrabalho: contratosMesclados,
      registrosPonto: pontosMesclados,
      escalasTrabalho: escalasMescladas,
    );

    return ResultadoMesclagemEntidades(
      loja: lojaMesclada,
      houveCuraNoServidor: houveCura,
    );
  }
}
