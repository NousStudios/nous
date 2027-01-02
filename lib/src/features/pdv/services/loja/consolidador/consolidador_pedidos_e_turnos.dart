import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/models/turno_caixa.dart';
import 'package:nous/src/features/pdv/services/loja/consolidador/consolidador_lww_e_midias.dart';

/// Consolidação e mesclagem soberana de pedidos, quitações monotônicas e turnos de caixa.
class ConsolidadorPedidosETurnos {
  ConsolidadorPedidosETurnos._();

  static int _pesoStatus(StatusPedido s) {
    switch (s) {
      case StatusPedido.novo:
        return 1;
      case StatusPedido.aceito:
        return 2;
      case StatusPedido.concluido:
        return 3;
      case StatusPedido.cancelado:
        return 4;
    }
  }

  static List<PedidoLoja> protegerPedidosNaoMesclados({
    required List<PedidoLoja> novos,
    required List<PedidoLoja> locais,
  }) {
    final mapaLocalPedidos = <String, PedidoLoja>{
      for (final p in locais) p.id: p,
    };
    return novos.map((pNovo) {
      final pLocal = mapaLocalPedidos[pNovo.id];
      if (pLocal == null || pNovo.excluido) return pNovo;
      // Tombstone monotônico: pedido excluído localmente nunca ressuscita.
      if (pLocal.excluido) return pLocal;
      final pg = mesclarPagamentoMonotonico(
        pLocal,
        pNovo,
        valorReferencia: pNovo.valor,
      );
      final statusFinal =
          _pesoStatus(pLocal.status) > _pesoStatus(pNovo.status)
              ? pLocal.status
              : pNovo.status;
      final atualizadaEmFinal = (pLocal.atualizadaEm != null &&
              (pNovo.atualizadaEm == null ||
                  pLocal.atualizadaEm!.isAfter(pNovo.atualizadaEm!)))
          ? pLocal.atualizadaEm
          : pNovo.atualizadaEm;
      if (pg.quitado == pNovo.quitado &&
          (pg.valorPago - pNovo.valorPago).abs() < 0.0001 &&
          pg.pagamentosFiado.length == pNovo.pagamentosFiado.length &&
          statusFinal == pNovo.status &&
          atualizadaEmFinal == pNovo.atualizadaEm) {
        return pNovo;
      }
      final preservouCancelamentoLocal =
          pLocal.status == StatusPedido.cancelado &&
              pNovo.status != StatusPedido.cancelado;
      return pNovo.copyWith(
        status: statusFinal,
        quitado: pg.quitado,
        valorPago: pg.valorPago,
        pagamentosFiado: pg.pagamentosFiado,
        atualizadaEm: atualizadaEmFinal,
        motivoCancelamento: preservouCancelamentoLocal &&
                pLocal.motivoCancelamento.isNotEmpty
            ? pLocal.motivoCancelamento
            : pNovo.motivoCancelamento,
        dataHoraCancelamento: preservouCancelamentoLocal
            ? (pLocal.dataHoraCancelamento ?? pNovo.dataHoraCancelamento)
            : pNovo.dataHoraCancelamento,
        canceladoPorCpf: preservouCancelamentoLocal &&
                pLocal.canceladoPorCpf.isNotEmpty
            ? pLocal.canceladoPorCpf
            : pNovo.canceladoPorCpf,
        canceladoPorNome: preservouCancelamentoLocal &&
                pLocal.canceladoPorNome.isNotEmpty
            ? pLocal.canceladoPorNome
            : pNovo.canceladoPorNome,
        estoqueEstornado: preservouCancelamentoLocal
            ? (pLocal.estoqueEstornado || pNovo.estoqueEstornado)
            : pNovo.estoqueEstornado,
      );
    }).toList();
  }

  static List<PedidoLoja> consolidarPedidos({
    required List<PedidoLoja> locais,
    required List<PedidoLoja> novos,
  }) {
    final agora = DateTime.now();
    final pedidosMesclados = <String, PedidoLoja>{};
    for (final p in locais) {
      // Expurgo profilático: pedidos 'novo' abandonados há mais de 24h são zumbis.
      // (Evita descartar pedidos criados às 23:59 e sincronizados às 00:01.)
      if (p.status == StatusPedido.novo &&
          agora.difference(p.dataHora).inHours >= 24) {
        continue;
      }
      pedidosMesclados[p.id] = p;
    }
    for (final p in novos) {
      if (p.status == StatusPedido.novo &&
          agora.difference(p.dataHora).inHours >= 24) {
        continue;
      }
      final existente = pedidosMesclados[p.id];
      pedidosMesclados[p.id] =
          existente == null ? p : mesclarDoisPedidos(existente, p);
    }
    return pedidosMesclados.values.toList()
      ..sort((a, b) => b.dataHora.compareTo(a.dataHora));
  }

  static List<TurnoCaixa> consolidarTurnos({
    required List<TurnoCaixa> locais,
    required List<TurnoCaixa> novos,
  }) {
    final turnosMesclados = <String, TurnoCaixa>{
      for (final t in locais) t.id: t,
    };
    for (final t in novos) {
      final existente = turnosMesclados[t.id];
      turnosMesclados[t.id] =
          existente == null ? t : mesclarDoisTurnosCaixa(existente, t);
    }
    return turnosMesclados.values.toList()
      ..sort((a, b) => a.dataAbertura.compareTo(b.dataAbertura));
  }

  /// Mescla soberana de dois pedidos com o mesmo ID respeitando tombstones,
  /// LWW para metadados, máquina de estados, quitações monotônicas e comentários.
  static PedidoLoja mesclarDoisPedidos(PedidoLoja a, PedidoLoja b) {
    // Tombstone monotônico: uma vez excluído, nunca ressuscita.
    if (a.excluido && b.excluido) {
      final lww = ConsolidadorLwwEMidias.bVencePorLwwOuTombstone(
        atualizadaEmA: a.atualizadaEm,
        excluidoA: true,
        atualizadaEmB: b.atualizadaEm,
        excluidoB: true,
      );
      return (lww == true) ? b : a;
    }
    if (a.excluido) return a;
    if (b.excluido) return b;
    final lww = ConsolidadorLwwEMidias.bVencePorLwwOuTombstone(
      atualizadaEmA: a.atualizadaEm,
      excluidoA: false,
      atualizadaEmB: b.atualizadaEm,
      excluidoB: false,
    );

    final pesoA = _pesoStatus(a.status);
    final pesoB = _pesoStatus(b.status);

    final StatusPedido statusFinal;
    String motivoCancelamentoFinal = a.motivoCancelamento.isNotEmpty
        ? a.motivoCancelamento
        : b.motivoCancelamento;

    if (pesoB > pesoA) {
      statusFinal = b.status;
      if (b.motivoCancelamento.isNotEmpty) {
        motivoCancelamentoFinal = b.motivoCancelamento;
      }
    } else {
      statusFinal = a.status;
    }

    final comandaFinal = (lww == true)
        ? b.comanda
        : (lww == false
            ? a.comanda
            : (b.comanda.isNotEmpty ? b.comanda : a.comanda));

    String comentarioFinal = a.comentario;
    String cpfAutorFinal = a.comentarioAutorCpf;
    String nomeAutorFinal = a.comentarioAutorNome;
    String emailAutorFinal = a.comentarioAutorEmail;
    DateTime? dataHoraComentarioFinal = a.comentarioDataHora;

    if (b.comentario.isNotEmpty) {
      final dataA = a.comentarioDataHora ?? a.dataHora;
      final dataB = b.comentarioDataHora ?? b.dataHora;
      if (a.comentario.isEmpty || dataB.isAfter(dataA)) {
        comentarioFinal = b.comentario;
        cpfAutorFinal = b.comentarioAutorCpf;
        nomeAutorFinal = b.comentarioAutorNome;
        emailAutorFinal = b.comentarioAutorEmail;
        dataHoraComentarioFinal = b.comentarioDataHora;
      }
    }

    final pedidoBase = lww != null
        ? (lww ? b : a)
        : (a.dataHora.isBefore(b.dataHora) ? a : b);

    final pg = mesclarPagamentoMonotonico(
      a,
      b,
      valorReferencia: pedidoBase.valor,
    );

    DateTime? atualizadaEmFinal = a.atualizadaEm ?? b.atualizadaEm;
    if (a.atualizadaEm != null && b.atualizadaEm != null) {
      atualizadaEmFinal = a.atualizadaEm!.isAfter(b.atualizadaEm!)
          ? a.atualizadaEm
          : b.atualizadaEm;
    }

    return pedidoBase.copyWith(
      status: statusFinal,
      motivoCancelamento: motivoCancelamentoFinal,
      dataHoraCancelamento: statusFinal == StatusPedido.cancelado
          ? (a.status == StatusPedido.cancelado
              ? (a.dataHoraCancelamento ?? b.dataHoraCancelamento)
              : b.dataHoraCancelamento)
          : pedidoBase.dataHoraCancelamento,
      canceladoPorCpf: statusFinal == StatusPedido.cancelado
          ? (a.canceladoPorCpf.isNotEmpty
              ? a.canceladoPorCpf
              : b.canceladoPorCpf)
          : pedidoBase.canceladoPorCpf,
      canceladoPorNome: statusFinal == StatusPedido.cancelado
          ? (a.canceladoPorNome.isNotEmpty
              ? a.canceladoPorNome
              : b.canceladoPorNome)
          : pedidoBase.canceladoPorNome,
      estoqueEstornado: statusFinal == StatusPedido.cancelado
          ? (a.estoqueEstornado || b.estoqueEstornado)
          : pedidoBase.estoqueEstornado,
      quitado: pg.quitado,
      valorPago: pg.valorPago,
      pagamentosFiado: pg.pagamentosFiado,
      comanda: comandaFinal,
      comentario: comentarioFinal,
      comentarioAutorCpf: cpfAutorFinal,
      comentarioAutorNome: nomeAutorFinal,
      comentarioAutorEmail: emailAutorFinal,
      comentarioDataHora: dataHoraComentarioFinal,
      atualizadaEm: atualizadaEmFinal,
    );
  }

  /// Mescla soberana de dois turnos de caixa com o mesmo ID, respeitando LWW,
  /// tombstones, movimentações e priorizando o estado fechado.
  static TurnoCaixa mesclarDoisTurnosCaixa(TurnoCaixa a, TurnoCaixa b) {
    if (a.excluido) return a;
    if (b.excluido) return b;
    final lww = ConsolidadorLwwEMidias.bVencePorLwwOuTombstone(
      atualizadaEmA: a.atualizadaEm,
      excluidoA: a.excluido,
      atualizadaEmB: b.atualizadaEm,
      excluidoB: b.excluido,
    );

    final mapaMovs = <String, MovimentoCaixa>{
      for (final m in a.movimentacoes) m.id: m,
    };
    for (final m in b.movimentacoes) {
      mapaMovs[m.id] = m;
    }
    final movsMescladas = mapaMovs.values.toList()
      ..sort((x, y) => x.dataHora.compareTo(y.dataHora));

    final TurnoCaixa base;
    if (a.aberto && !b.aberto) {
      base = b;
    } else if (!a.aberto && b.aberto) {
      base = a;
    } else if (lww != null) {
      base = lww ? b : a;
    } else {
      base = b;
    }

    double? saldoEsperadoAtualizado = base.saldoEsperadoFechamento;
    if (!base.aberto && saldoEsperadoAtualizado != null) {
      final totalSuprimentos = movsMescladas
          .where((m) => m.tipo == TipoMovimentoCaixa.suprimento)
          .fold(0.0, (acc, m) => acc + m.valor);
      final totalSangrias = movsMescladas
          .where((m) => m.tipo == TipoMovimentoCaixa.sangria)
          .fold(0.0, (acc, m) => acc + m.valor);
      final alterouMovimentos =
          movsMescladas.length != base.movimentacoes.length ||
              (totalSuprimentos - base.totalSuprimentos).abs() > 0.005 ||
              (totalSangrias - base.totalSangrias).abs() > 0.005;
      if (alterouMovimentos) {
        final novoEsperado = base.saldoInicial +
            (base.vendasDinheiroFechamento ?? 0.0) +
            totalSuprimentos -
            totalSangrias;
        saldoEsperadoAtualizado = novoEsperado < 0 ? 0.0 : novoEsperado;
      }
    }

    return base.copyWith(
      movimentacoes: movsMescladas,
      saldoEsperadoFechamento: saldoEsperadoAtualizado,
      atualizadaEm: base.atualizadaEm ?? a.atualizadaEm ?? b.atualizadaEm,
    );
  }

  /// Recalcula os totais congelados de um turno já fechado caso pedidos
  /// atrasados (criados offline na janela do turno) tenham chegado depois.
  static TurnoCaixa reconciliarTurnoComPedidos(
    TurnoCaixa turno,
    List<PedidoLoja> pedidos,
  ) {
    if (turno.aberto || turno.dataFechamento == null) return turno;
    final fechamento = turno.dataFechamento!;
    double dinheiro = 0.0;
    double eletronico = 0.0;
    double aPrazo = 0.0;

    for (final p in pedidos) {
      if (p.excluido ||
          p.status == StatusPedido.cancelado ||
          p.status == StatusPedido.novo) {
        continue;
      }
      if (p.dataHora.isBefore(turno.dataAbertura) ||
          p.dataHora.isAfter(fechamento)) {
        continue;
      }
      final pags = p.pagamentosLiquidos;
      if (pags.isEmpty) continue;
      for (final pag in pags) {
        final f = pag.forma.toLowerCase();
        if (f.contains('dinheiro')) {
          dinheiro += pag.valor;
        } else if (f.contains('prazo') || f.contains('fiado')) {
          aPrazo += pag.valor;
        } else {
          eletronico += pag.valor;
        }
      }
    }

    final novoEsperadoBruto = turno.saldoInicial +
        dinheiro +
        turno.totalSuprimentos -
        turno.totalSangrias;
    final novoEsperado = novoEsperadoBruto < 0 ? 0.0 : novoEsperadoBruto;

    final mudou =
        ((turno.vendasDinheiroFechamento ?? 0.0) - dinheiro).abs() > 0.005 ||
            ((turno.vendasEletronicoFechamento ?? 0.0) - eletronico).abs() >
                0.005 ||
            ((turno.vendasAPrazoFechamento ?? 0.0) - aPrazo).abs() > 0.005 ||
            ((turno.saldoEsperadoFechamento ?? 0.0) - novoEsperado).abs() >
                0.005;

    if (!mudou) return turno;

    return turno.copyWith(
      vendasDinheiroFechamento: dinheiro,
      vendasEletronicoFechamento: eletronico,
      vendasAPrazoFechamento: aPrazo,
      saldoEsperadoFechamento: novoEsperado,
      atualizadaEm: DateTime.now().toUtc(),
    );
  }

  static ({bool quitado, double valorPago, List<PagamentoFiado> pagamentosFiado})
      mesclarPagamentoMonotonico(
    PedidoLoja a,
    PedidoLoja b, {
    double? valorReferencia,
    bool? temAPrazo,
  }) {
    final mapa = <String, PagamentoFiado>{
      for (final pg in a.pagamentosFiado) pg.id: pg,
    };
    for (final pg in b.pagamentosFiado) {
      mapa.putIfAbsent(pg.id, () => pg);
    }
    final lista = mapa.values.toList()
      ..sort((x, y) => x.dataHora.compareTo(y.dataHora));

    final valRef = valorReferencia ?? (a.valor >= b.valor ? a.valor : b.valor);
    final aPrazo = temAPrazo ?? (a.temAPrazo || b.temAPrazo);
    final somaA = a.pagamentosFiado.fold<double>(0.0, (s, p) => s + p.valor);
    final somaB = b.pagamentosFiado.fold<double>(0.0, (s, p) => s + p.valor);
    final somaFinal = lista.fold<double>(0.0, (s, p) => s + p.valor);

    final entA = (a.valorPago - somaA).clamp(0.0, valRef);
    final entB = (b.valorPago - somaB).clamp(0.0, valRef);
    final entBase = entA >= entB ? entA : entB;
    final porSoma = entBase + somaFinal;
    final maxPg = a.valorPago >= b.valorPago ? a.valorPago : b.valorPago;
    final bruto = porSoma > maxPg ? porSoma : maxPg;

    // Quitação monotônica: uma quitação válida nunca regride, mas se o valor
    // do pedido foi aumentado acima do que já foi pago, a diferença não é
    // quitada silenciosamente sem pagamento correspondente.
    final aQuitadoValido = a.quitado && a.valor >= valRef - 0.005;
    final bQuitadoValido = b.quitado && b.valor >= valRef - 0.005;
    final quitado = aQuitadoValido ||
        bQuitadoValido ||
        (aPrazo && valRef > 0 && bruto >= valRef - 0.005);
    final valorPago = quitado
        ? (valRef > 0 ? valRef : bruto)
        : (bruto > valRef && valRef > 0 ? valRef : bruto);
    return (quitado: quitado, valorPago: valorPago, pagamentosFiado: lista);
  }
}
