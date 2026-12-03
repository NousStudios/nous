import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:nous/src/features/pdv/models/cargo_loja.dart';
import 'package:nous/src/features/pdv/models/categoria_loja.dart';
import 'package:nous/src/features/pdv/models/cliente.dart';
import 'package:nous/src/features/pdv/models/configuracoes_impressora.dart';
import 'package:nous/src/features/pdv/models/fornecedor.dart';
import 'package:nous/src/features/pdv/models/gasto_diario.dart';
import 'package:nous/src/features/pdv/models/gasto_fixo.dart';
import 'package:nous/src/features/pdv/models/contrato_trabalho_membro.dart';
import 'package:nous/src/features/pdv/models/registro_ponto_membro.dart';
import 'package:nous/src/features/pdv/models/escala_trabalho_membro.dart';
import 'package:nous/src/features/pdv/models/item_loja.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/membro_loja.dart';
import 'package:nous/src/features/pdv/models/mesa_loja.dart';
import 'package:nous/src/features/pdv/models/movimento_estoque.dart';
import 'package:nous/src/features/pdv/models/pagamento_funcionario.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/models/pedido_programado.dart';
import 'package:nous/src/features/pdv/models/registro_acao.dart';
import 'package:nous/src/features/pdv/models/turno_caixa.dart';
import 'package:nous/src/features/pdv/services/imagem_service.dart';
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

    // 1. Logo da loja
    String logoFinal = lojaNova.logo;
    final dtNova = lojaNova.dadosAtualizadosEm;
    final dtLocal = lojaLocal.dadosAtualizadosEm;
    final remotoEhMaisRecente = dtNova != null &&
        (dtLocal == null || dtNova.isAfter(dtLocal));
    if (ImagemService.ehAsset(lojaNova.logo)) {
      logoFinal = lojaNova.logo;
    } else {
      final logoResolvida = ImagemService.resolverCaminhoExistente(lojaNova.logo);
      if (logoResolvida != null) {
        logoFinal = logoResolvida;
      } else if (!remotoEhMaisRecente &&
          lojaLocal.logo.isNotEmpty &&
          ImagemService.existe(lojaLocal.logo)) {
        logoFinal = ImagemService.ehAsset(lojaLocal.logo)
            ? lojaLocal.logo
            : (ImagemService.resolverCaminhoExistente(lojaLocal.logo) ?? lojaLocal.logo);
      }
    }

    // 2. Categorias
    final categoriasConsolidadas = <CategoriaLoja>[];
    for (final catNova in lojaNova.categoriasLoja) {
      CategoriaLoja? catLocal;
      for (final c in lojaLocal.categoriasLoja) {
        if (c.id == catNova.id) {
          catLocal = c;
          break;
        }
      }

      String fotoFinal = catNova.foto;
      final fotoResolvida = ImagemService.resolverCaminhoExistente(catNova.foto);
      if (fotoResolvida != null) {
        fotoFinal = fotoResolvida;
      } else if (catLocal != null &&
          catLocal.foto.isNotEmpty &&
          ImagemService.existe(catLocal.foto)) {
        fotoFinal = ImagemService.resolverCaminhoExistente(catLocal.foto) ?? catLocal.foto;
      }

      categoriasConsolidadas.add(catNova.copyWith(foto: fotoFinal));
    }
    if (manterItensAusentes) {
      for (final cLocal in lojaLocal.categoriasLoja) {
        if (!categoriasConsolidadas.any((c) => c.id == cLocal.id)) {
          categoriasConsolidadas.add(cLocal);
        }
      }
    }

    // 3. Itens
    final itensConsolidados = <ItemLoja>[];
    for (final itemNovo in lojaNova.itensLoja) {
      ItemLoja? itemLocal;
      for (final i in lojaLocal.itensLoja) {
        if (i.id == itemNovo.id) {
          itemLocal = i;
          break;
        }
      }

      final novasImagens = <String>[];
      for (final img in itemNovo.imagens) {
        final imgResolvida = ImagemService.resolverCaminhoExistente(img);
        if (imgResolvida != null) {
          novasImagens.add(imgResolvida);
        }
      }

      if (novasImagens.isEmpty && itemLocal != null && itemLocal.imagens.isNotEmpty) {
        for (final imgLocal in itemLocal.imagens) {
          final imgLocalResolvida = ImagemService.resolverCaminhoExistente(imgLocal);
          if (imgLocalResolvida != null) {
            novasImagens.add(imgLocalResolvida);
          }
        }
      }

      itensConsolidados.add(itemNovo.copyWith(
        imagens: novasImagens.isNotEmpty ? novasImagens : itemNovo.imagens,
      ));
    }
    if (manterItensAusentes) {
      for (final iLocal in lojaLocal.itensLoja) {
        if (!itensConsolidados.any((i) => i.id == iLocal.id)) {
          itensConsolidados.add(iLocal);
        }
      }
    }

    // 4. Clientes
    final clientesConsolidados = <Cliente>[];
    for (final cliNovo in lojaNova.clientesLoja) {
      Cliente? cliLocal;
      for (final c in lojaLocal.clientesLoja) {
        if (c.id == cliNovo.id) {
          cliLocal = c;
          break;
        }
      }

      String fotoFinal = cliNovo.foto;
      final fotoResolvida = ImagemService.resolverCaminhoExistente(cliNovo.foto);
      if (fotoResolvida != null) {
        fotoFinal = fotoResolvida;
      } else if (cliLocal != null &&
          cliLocal.foto.isNotEmpty &&
          ImagemService.existe(cliLocal.foto)) {
        fotoFinal = ImagemService.resolverCaminhoExistente(cliLocal.foto) ?? cliLocal.foto;
      }

      clientesConsolidados.add(cliNovo.copyWith(foto: fotoFinal));
    }
    if (manterItensAusentes) {
      for (final cLocal in lojaLocal.clientesLoja) {
        if (!clientesConsolidados.any((c) => c.id == cLocal.id)) {
          clientesConsolidados.add(cLocal);
        }
      }
    }

    // 5. Fornecedores
    final fornecedoresConsolidados = <Fornecedor>[];
    for (final fornNovo in lojaNova.fornecedoresLoja) {
      Fornecedor? fornLocal;
      for (final f in lojaLocal.fornecedoresLoja) {
        if (f.id == fornNovo.id) {
          fornLocal = f;
          break;
        }
      }

      String fotoFinal = fornNovo.foto;
      final fotoResolvida = ImagemService.resolverCaminhoExistente(fornNovo.foto);
      if (fotoResolvida != null) {
        fotoFinal = fotoResolvida;
      } else if (fornLocal != null &&
          fornLocal.foto.isNotEmpty &&
          ImagemService.existe(fornLocal.foto)) {
        fotoFinal = ImagemService.resolverCaminhoExistente(fornLocal.foto) ?? fornLocal.foto;
      }

      fornecedoresConsolidados.add(fornNovo.copyWith(foto: fotoFinal));
    }
    if (manterItensAusentes) {
      for (final fLocal in lojaLocal.fornecedoresLoja) {
        if (!fornecedoresConsolidados.any((f) => f.id == fLocal.id)) {
          fornecedoresConsolidados.add(fLocal);
        }
      }
    }

    // 6. Galeria
    final galeriaConsolidada = <String>[];
    for (final g in lojaNova.galeria) {
      final gResolvido = ImagemService.resolverCaminhoExistente(g);
      if (gResolvido != null) {
        galeriaConsolidada.add(gResolvido);
      } else {
        final baseNovo = p.basename(g);
        String? localEncontrado;
        for (final gLocal in lojaLocal.galeria) {
          if (p.basename(gLocal) == baseNovo && ImagemService.existe(gLocal)) {
            localEncontrado = ImagemService.resolverCaminhoExistente(gLocal);
            break;
          }
        }
        galeriaConsolidada.add(localEncontrado ?? g);
      }
    }
    if (manterItensAusentes && galeriaConsolidada.isEmpty && lojaLocal.galeria.isNotEmpty) {
      for (final g in lojaLocal.galeria) {
        final gResolvido = ImagemService.resolverCaminhoExistente(g);
        if (gResolvido != null) {
          galeriaConsolidada.add(gResolvido);
        }
      }
    }

    // 7. Mesas da loja (respeitando LWW, tombstones e mesclagem aditiva de itens)
    final mapaMesasLocais = <String, MesaLoja>{
      for (final m in lojaLocal.mesas) m.id: m,
    };
    final mapaMesas = <String, MesaLoja>{};
    if (mesclarColecoesRemotas && manterItensAusentes) {
      mapaMesas.addAll(mapaMesasLocais);
    }
    for (final mNovo in lojaNova.mesas) {
      final mLocal = mapaMesasLocais[mNovo.id];
      mapaMesas[mNovo.id] =
          mLocal != null ? mesclarDuasMesas(mLocal, mNovo) : mNovo;
    }
    if (mesclarColecoesRemotas && !manterItensAusentes) {
      for (final mLocal in lojaLocal.mesas) {
        if (mLocal.excluido && !mapaMesas.containsKey(mLocal.id)) {
          mapaMesas[mLocal.id] = mLocal;
        }
      }
    }
    final mesasConsolidadas = mapaMesas.values.toList();

    // 8. Anexos
    List<String> consolidarAnexos(List<String> novaLista, List<String> localLista) {
      final resultado = <String>[];
      for (final itemNovo in novaLista) {
        final resolvido = ImagemService.resolverCaminhoExistente(itemNovo);
        if (resolvido != null && File(resolvido).existsSync()) {
          resultado.add(resolvido);
        } else {
          final baseNovo = p.basename(itemNovo);
          String? localEncontrado;
          for (final itemLocal in localLista) {
            if (p.basename(itemLocal) == baseNovo && File(itemLocal).existsSync()) {
              localEncontrado = itemLocal;
              break;
            }
          }
          resultado.add(localEncontrado ?? itemNovo);
        }
      }
      return resultado;
    }

    final musicasConsolidadas = consolidarAnexos(lojaNova.musicas, lojaLocal.musicas);
    final audiosConsolidados = consolidarAnexos(lojaNova.arquivosAudio, lojaLocal.arquivosAudio);
    final videosConsolidados = consolidarAnexos(lojaNova.videos, lojaLocal.videos);
    final arquivosConsolidados = consolidarAnexos(lojaNova.arquivos, lojaLocal.arquivos);

    if (!mesclarColecoesRemotas) {
      final mapaLocalPedidos = <String, PedidoLoja>{
        for (final p in lojaLocal.pedidosLoja) p.id: p,
      };
      int pesoStatus(StatusPedido s) {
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

      final pedidosProtegidos = lojaNova.pedidosLoja.map((pNovo) {
        final pLocal = mapaLocalPedidos[pNovo.id];
        if (pLocal == null || pNovo.excluido) return pNovo;
        if (pLocal.excluido) {
          final lww = _bVencePorLwwOuTombstone(
            atualizadaEmA: pLocal.atualizadaEm,
            excluidoA: true,
            atualizadaEmB: pNovo.atualizadaEm,
            excluidoB: false,
          );
          if (lww != true) return pLocal;
        }
        final pg = _mesclarPagamentoMonotonico(pLocal, pNovo);
        final statusFinal = pesoStatus(pLocal.status) > pesoStatus(pNovo.status)
            ? pLocal.status
            : pNovo.status;
        if (pg.quitado == pNovo.quitado &&
            (pg.valorPago - pNovo.valorPago).abs() < 0.0001 &&
            pg.pagamentosFiado.length == pNovo.pagamentosFiado.length &&
            statusFinal == pNovo.status) {
          return pNovo;
        }
        return pNovo.copyWith(
          status: statusFinal,
          quitado: pg.quitado,
          valorPago: pg.valorPago,
          pagamentosFiado: pg.pagamentosFiado,
        );
      }).toList();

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

    // 9. Histórico de Ações
    final acoesMescladas = List<RegistroAcao>.from(lojaLocal.acoes);
    for (final a in lojaNova.acoes) {
      if (!acoesMescladas.any((ex) => ex.id == a.id)) {
        acoesMescladas.add(a);
      }
    }

    // 10. Pedidos (Finanças / Vendas) - UNIÃO SOBERANA E NÃO-DESTRUTIVA
    final agora = DateTime.now();
    bool mesmoDia(DateTime? a, DateTime b) {
      if (a == null) return false;
      return a.year == b.year && a.month == b.month && a.day == b.day;
    }

    final pedidosMesclados = <String, PedidoLoja>{};
    for (final p in lojaLocal.pedidosLoja) {
      // Expurgo profilático: pedidos com status 'novo' de dias anteriores são zumbis
      // e não devem ser mantidos vivos na memória nem na lista ativa da loja.
      if (p.status == StatusPedido.novo && !mesmoDia(p.dataHora, agora)) {
        continue;
      }
      pedidosMesclados[p.id] = p;
    }
    for (final p in lojaNova.pedidosLoja) {
      if (p.status == StatusPedido.novo && !mesmoDia(p.dataHora, agora)) {
        continue;
      }
      if (!pedidosMesclados.containsKey(p.id)) {
        pedidosMesclados[p.id] = p;
      } else {
        final existente = pedidosMesclados[p.id]!;
        pedidosMesclados[p.id] = mesclarDoisPedidos(existente, p);
      }
    }
    final listaPedidos = pedidosMesclados.values.toList()
      ..sort((a, b) => b.dataHora.compareTo(a.dataHora));

    // 11. Turnos de Caixa - UNIÃO SOBERANA (preserva movimentações de suprimento/sangria no turno aberto)
    final turnosMesclados = <String, TurnoCaixa>{};
    for (final t in lojaLocal.turnosCaixa) {
      turnosMesclados[t.id] = t;
    }
    for (final t in lojaNova.turnosCaixa) {
      if (!turnosMesclados.containsKey(t.id)) {
        turnosMesclados[t.id] = t;
      } else {
        final existente = turnosMesclados[t.id]!;
        turnosMesclados[t.id] = mesclarDoisTurnosCaixa(existente, t);
      }
    }
    final listaTurnos = turnosMesclados.values.toList()
      ..sort((a, b) => a.dataAbertura.compareTo(b.dataAbertura));

    // 12. Movimentos de Estoque (LWW + Tombstone + quitação mais recente)
    final estoqueMesclado = <String, MovimentoEstoque>{};
    for (final m in lojaLocal.movimentosEstoque) {
      estoqueMesclado[m.id] = m;
    }
    for (final m in lojaNova.movimentosEstoque) {
      final existente = estoqueMesclado[m.id];
      estoqueMesclado[m.id] = existente == null
          ? m
          : mesclarDoisMovimentosEstoque(existente, m);
    }
    final listaEstoque = estoqueMesclado.values.toList()
      ..sort((a, b) => b.dataHora.compareTo(a.dataHora));

    // 13. Pagamentos de Funcionários (LWW + Tombstone + quitação mais recente)
    final pagamentosMesclados = <String, PagamentoFuncionario>{};
    for (final pg in lojaLocal.pagamentosFuncionarios) {
      pagamentosMesclados[pg.id] = pg;
    }
    for (final pg in lojaNova.pagamentosFuncionarios) {
      final existente = pagamentosMesclados[pg.id];
      pagamentosMesclados[pg.id] = existente == null
          ? pg
          : mesclarDoisPagamentosFuncionario(existente, pg);
    }
    final listaPagamentos = pagamentosMesclados.values.toList()
      ..sort((a, b) => b.dataHora.compareTo(a.dataHora));

    // 14. Pedidos Programados (LWW + tombstone + ultimaDataGerado mais recente)
    final mapaProgramadosLocais = <String, PedidoProgramado>{
      for (final pp in lojaLocal.pedidosProgramados) pp.id: pp,
    };
    final mapaProgramados = <String, PedidoProgramado>{};
    if (manterItensAusentes) {
      mapaProgramados.addAll(mapaProgramadosLocais);
    }
    for (final ppNovo in lojaNova.pedidosProgramados) {
      final ppLocal = mapaProgramadosLocais[ppNovo.id];
      mapaProgramados[ppNovo.id] = ppLocal != null
          ? mesclarDoisPedidosProgramados(ppLocal, ppNovo)
          : ppNovo;
    }
    if (!manterItensAusentes) {
      for (final ppLocal in lojaLocal.pedidosProgramados) {
        if (ppLocal.excluido && !mapaProgramados.containsKey(ppLocal.id)) {
          mapaProgramados[ppLocal.id] = ppLocal;
        }
      }
    }
    final listaProgramados = mapaProgramados.values.toList();

    // 15. Membros da Loja
    // Em lojas comerciais, a lista de membros da lojaNova é autoritativa para
    // que remoções de funcionários persistam. Apenas na loja coletiva Nous (ou
    // quando manterItensAusentes == true) fazemos união com a lista local.
    final List<MembroLoja> listaMembros;
    if (manterItensAusentes || lojaNova.id == 'loja_nous_coletiva') {
      final membrosMesclados = <String, MembroLoja>{};
      for (final m in lojaLocal.membros) {
        membrosMesclados[m.cpf.replaceAll(RegExp(r'\D'), '')] = m;
      }
      for (final m in lojaNova.membros) {
        final cpfNorm = m.cpf.replaceAll(RegExp(r'\D'), '');
        membrosMesclados[cpfNorm] = m;
      }
      listaMembros = membrosMesclados.values.toList();
    } else {
      listaMembros = List<MembroLoja>.from(lojaNova.membros);
    }

    // 16. Cargos Personalizados
    final cargosMesclados = <String, CargoLoja>{};
    for (final c in lojaLocal.cargosPersonalizados) {
      cargosMesclados[c.id] = c;
    }
    for (final c in lojaNova.cargosPersonalizados) {
      cargosMesclados[c.id] = c;
    }
    final listaCargos = cargosMesclados.values.toList();

    // 17. Gastos Diários Operacionais (LWW + tombstone + quitação monotônica)
    final gastosMesclados = <String, GastoDiario>{};
    for (final g in lojaLocal.gastosDiarios) {
      gastosMesclados[g.id] = g;
    }
    for (final g in lojaNova.gastosDiarios) {
      final existente = gastosMesclados[g.id];
      gastosMesclados[g.id] =
          existente == null ? g : mesclarDoisGastosDiarios(existente, g);
    }
    final listaGastos = gastosMesclados.values.toList()
      ..sort((a, b) => b.dataHora.compareTo(a.dataHora));

    // 18. Gastos Fixos Recorrentes (LWW + tombstone)
    final gastosFixosMesclados = <String, GastoFixo>{};
    for (final g in lojaLocal.gastosFixos) {
      gastosFixosMesclados[g.id] = g;
    }
    for (final g in lojaNova.gastosFixos) {
      final existente = gastosFixosMesclados[g.id];
      gastosFixosMesclados[g.id] =
          existente == null ? g : mesclarDoisGastosFixos(existente, g);
    }
    final listaGastosFixos = gastosFixosMesclados.values.toList();

    // 19. Contratos de Trabalho
    final contratosMesclados = <String, ContratoTrabalhoMembro>{};
    for (final c in lojaLocal.contratosTrabalho) {
      contratosMesclados[c.cpf] = c;
    }
    for (final c in lojaNova.contratosTrabalho) {
      contratosMesclados[c.cpf] = c;
    }
    final listaContratos = contratosMesclados.values.toList();

    // 20. Registros de Ponto (preserva registro com saída já finalizada)
    final pontosMesclados = <String, RegistroPontoMembro>{};
    for (final p in lojaLocal.registrosPonto) {
      pontosMesclados[p.id] = p;
    }
    for (final p in lojaNova.registrosPonto) {
      final existente = pontosMesclados[p.id];
      if (existente == null ||
          p.dataHoraSaida != null ||
          existente.dataHoraSaida == null) {
        pontosMesclados[p.id] = p;
      }
    }
    final listaPontos = pontosMesclados.values.toList()
      ..sort((a, b) => b.dataHoraEntrada.compareTo(a.dataHoraEntrada));

    // 21. Escalas de Trabalho
    final escalasMescladas = <String, EscalaTrabalhoMembro>{};
    for (final e in lojaLocal.escalasTrabalho) {
      escalasMescladas[e.cpf] = e;
    }
    for (final e in lojaNova.escalasTrabalho) {
      escalasMescladas[e.cpf] = e;
    }
    final listaEscalas = escalasMescladas.values.toList();

    final dadosLocal = lojaLocal.dadosAtualizadosEm ?? lojaLocal.atualizadaEm;
    final dadosNova = lojaNova.dadosAtualizadosEm ?? lojaNova.atualizadaEm;
    final localMaisRecente = dadosLocal != null &&
        (dadosNova == null || dadosLocal.isAfter(dadosNova));
    final baseEscalar = localMaisRecente ? lojaLocal : lojaNova;

    final configuracoesImpressoraFinal = mesclarConfiguracoesImpressora(
      lojaLocal.configuracoesImpressora,
      lojaNova.configuracoesImpressora,
    );
    final cidadeFinal = baseEscalar.cidade.trim().isNotEmpty
        ? baseEscalar.cidade
        : (lojaNova.cidade.trim().isNotEmpty
            ? lojaNova.cidade
            : lojaLocal.cidade);
    final cepFinal = baseEscalar.cep.trim().isNotEmpty
        ? baseEscalar.cep
        : (lojaNova.cep.trim().isNotEmpty ? lojaNova.cep : lojaLocal.cep);
    final latFinal = baseEscalar.latitude ?? lojaNova.latitude ?? lojaLocal.latitude;
    final lonFinal =
        baseEscalar.longitude ?? lojaNova.longitude ?? lojaLocal.longitude;
    final outraLoja = localMaisRecente ? lojaNova : lojaLocal;
    final permissoesNativasFinais = <String, Map<String, bool>>{};
    for (final entry in outraLoja.permissoesCargosNativos.entries) {
      permissoesNativasFinais[entry.key] = Map<String, bool>.from(entry.value);
    }
    for (final entry in baseEscalar.permissoesCargosNativos.entries) {
      final atual = permissoesNativasFinais[entry.key] ?? <String, bool>{};
      atual.addAll(entry.value);
      permissoesNativasFinais[entry.key] = atual;
    }

    final motLocal = lojaLocal.configuracaoMotorista;
    final motNova = lojaNova.configuracaoMotorista;
    final tsMotLocal = motLocal?.atualizadaEm;
    final tsMotNova = motNova?.atualizadaEm;
    final motoristaFinal = (tsMotLocal != null &&
            (tsMotNova == null || tsMotLocal.isAfter(tsMotNova)))
        ? motLocal
        : (tsMotNova != null && tsMotLocal == null
            ? motNova
            : (baseEscalar.configuracaoMotorista ?? motLocal ?? motNova));

    return baseEscalar.copyWith(
      cidade: cidadeFinal,
      cep: cepFinal,
      latitude: latFinal,
      longitude: lonFinal,
      permissoesCargosNativos: permissoesNativasFinais,
      configuracaoMotorista: motoristaFinal,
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
      acoes: acoesMescladas,
      pedidosLoja: listaPedidos,
      turnosCaixa: listaTurnos,
      movimentosEstoque: listaEstoque,
      pagamentosFuncionarios: listaPagamentos,
      pedidosProgramados: listaProgramados,
      membros: listaMembros,
      cargosPersonalizados: listaCargos,
      gastosDiarios: listaGastos,
      gastosFixos: listaGastosFixos,
      contratosTrabalho: listaContratos,
      registrosPonto: listaPontos,
      escalasTrabalho: listaEscalas,
      configuracoesImpressora: configuracoesImpressoraFinal,
      layoutExpandido: lojaLocal.layoutExpandido,
      tipoLayoutMaior: lojaLocal.tipoLayoutMaior.isNotEmpty
          ? lojaLocal.tipoLayoutMaior
          : baseEscalar.tipoLayoutMaior,
    );
  }

  /// Mescla configurações de impressora garantindo que um aparelho novo com
  /// configuração padrão nunca resete as configurações personalizadas da loja.
  /// O hardware físico (`tipoConexao`, `nomeImpressora`, `enderecoRede`) é sempre
  /// preservado localmente quando configurado no aparelho [local].
  static ConfiguracoesImpressora mesclarConfiguracoesImpressora(
    ConfiguracoesImpressora local,
    ConfiguracoesImpressora nova,
  ) {
    final ConfiguracoesImpressora escolhida;
    if (local.ehPersonalizada && !nova.ehPersonalizada) {
      escolhida = local;
    } else if (!local.ehPersonalizada && nova.ehPersonalizada) {
      escolhida = nova;
    } else if (local.ehPersonalizada && nova.ehPersonalizada) {
      final tsLocal = local.atualizadaEm;
      final tsNova = nova.atualizadaEm;
      if (tsLocal != null && tsNova != null) {
        escolhida = tsNova.isAfter(tsLocal) ? nova : local;
      } else if (tsNova != null && tsLocal == null) {
        escolhida = nova;
      } else {
        escolhida = local;
      }
    } else {
      escolhida = local;
    }

    final localTemHardware = local.nomeImpressora.trim().isNotEmpty ||
        local.enderecoRede.trim().isNotEmpty;
    return localTemHardware
        ? escolhida.copyWith(
            tipoConexao: local.tipoConexao,
            nomeImpressora: local.nomeImpressora,
            enderecoRede: local.enderecoRede,
          )
        : escolhida;
  }

  /// Resolve conflito LWW + Tombstone entre duas versões [a] e [b].
  /// Retorna `true` se [b] deve vencer, `false` se [a] deve vencer,
  /// ou `null` se houver empate/ausência de timestamps que exija regra específica.
  static bool? _bVencePorLwwOuTombstone({
    required DateTime? atualizadaEmA,
    required bool excluidoA,
    required DateTime? atualizadaEmB,
    required bool excluidoB,
  }) {
    if (excluidoA || excluidoB) {
      if (excluidoA && excluidoB) {
        if (atualizadaEmA != null && atualizadaEmB != null) {
          if (atualizadaEmB.isAfter(atualizadaEmA)) return true;
          if (atualizadaEmA.isAfter(atualizadaEmB)) return false;
          return null;
        }
        if (atualizadaEmB != null && atualizadaEmA == null) return true;
        if (atualizadaEmA != null && atualizadaEmB == null) return false;
        return null;
      }
      if (excluidoA && !excluidoB) {
        if (atualizadaEmA != null &&
            atualizadaEmB != null &&
            atualizadaEmB.isAfter(atualizadaEmA)) {
          return true;
        }
        return false;
      }
      if (!excluidoA && excluidoB) {
        if (atualizadaEmA != null &&
            atualizadaEmB != null &&
            atualizadaEmA.isAfter(atualizadaEmB)) {
          return false;
        }
        return true;
      }
    }

    if (atualizadaEmA != null && atualizadaEmB != null) {
      if (atualizadaEmB.isAfter(atualizadaEmA)) return true;
      if (atualizadaEmA.isAfter(atualizadaEmB)) return false;
    }

    return null;
  }

  /// Mescla soberana de dois pedidos com o mesmo ID respeitando tombstones,
  /// LWW para metadados, máquina de estados, quitações monotônicas (nunca regridem)
  /// e integridade de itens e comentários.
  static PedidoLoja mesclarDoisPedidos(PedidoLoja a, PedidoLoja b) {
    final lww = _bVencePorLwwOuTombstone(
      atualizadaEmA: a.atualizadaEm,
      excluidoA: a.excluido,
      atualizadaEmB: b.atualizadaEm,
      excluidoB: b.excluido,
    );
    if ((a.excluido || b.excluido) && lww != null) {
      return lww ? b : a;
    }
    if (a.excluido && b.excluido) return b;

    int pesoStatus(StatusPedido s) {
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

    final pesoA = pesoStatus(a.status);
    final pesoB = pesoStatus(b.status);

    final StatusPedido statusFinal;
    String motivoCancelamentoFinal = a.motivoCancelamento.isNotEmpty
        ? a.motivoCancelamento
        : b.motivoCancelamento;

    if (pesoB > pesoA) {
      statusFinal = b.status;
      if (b.motivoCancelamento.isNotEmpty) {
        motivoCancelamentoFinal = b.motivoCancelamento;
      }
    } else if (pesoA > pesoB) {
      statusFinal = a.status;
    } else {
      statusFinal = a.status;
    }

    final pg = _mesclarPagamentoMonotonico(a, b);
    final quitadoFinal = pg.quitado;
    final valorPagoFinal = pg.valorPago;
    final pagamentosFiadoFinal = pg.pagamentosFiado;

    final comandaFinal = b.comanda.isNotEmpty ? b.comanda : a.comanda;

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

    DateTime? atualizadaEmFinal = a.atualizadaEm ?? b.atualizadaEm;
    if (a.atualizadaEm != null && b.atualizadaEm != null) {
      atualizadaEmFinal = a.atualizadaEm!.isAfter(b.atualizadaEm!)
          ? a.atualizadaEm
          : b.atualizadaEm;
    }

    return pedidoBase.copyWith(
      status: statusFinal,
      motivoCancelamento: motivoCancelamentoFinal,
      quitado: quitadoFinal,
      valorPago: valorPagoFinal,
      pagamentosFiado: pagamentosFiadoFinal,
      comanda: comandaFinal,
      comentario: comentarioFinal,
      comentarioAutorCpf: cpfAutorFinal,
      comentarioAutorNome: nomeAutorFinal,
      comentarioAutorEmail: emailAutorFinal,
      comentarioDataHora: dataHoraComentarioFinal,
      atualizadaEm: atualizadaEmFinal,
    );
  }

  /// Mescla soberana de dois turnos de caixa com o mesmo ID, respeitando LWW e tombstones,
  /// preservando todas as movimentações (sangrias e suprimentos) e priorizando o estado fechado.
  static TurnoCaixa mesclarDoisTurnosCaixa(TurnoCaixa a, TurnoCaixa b) {
    final lww = _bVencePorLwwOuTombstone(
      atualizadaEmA: a.atualizadaEm,
      excluidoA: a.excluido,
      atualizadaEmB: b.atualizadaEm,
      excluidoB: b.excluido,
    );
    if (lww != null && (a.excluido || b.excluido)) {
      return lww ? b : a;
    }
    if (a.excluido && b.excluido) return b;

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
      // Fechamento de caixa é monotônico: um turno fechado nunca reabre
      base = b;
    } else if (!a.aberto && b.aberto) {
      base = a;
    } else if (lww != null) {
      base = lww ? b : a;
    } else {
      base = b;
    }

    return base.copyWith(
      movimentacoes: movsMescladas,
      atualizadaEm: base.atualizadaEm ?? a.atualizadaEm ?? b.atualizadaEm,
    );
  }

  static ({bool quitado, double valorPago, List<PagamentoFiado> pagamentosFiado})
      _mesclarPagamentoMonotonico(
    PedidoLoja a,
    PedidoLoja b, {
    double? valorReferencia,
    bool? temAPrazo,
  }) {
    final mapa = <String, PagamentoFiado>{};
    for (final pg in a.pagamentosFiado) {
      mapa[pg.id] = pg;
    }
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

    final quitado = a.quitado ||
        b.quitado ||
        (aPrazo && valRef > 0 && bruto >= valRef - 0.005);
    final valorPago = quitado
        ? (valRef > 0 ? valRef : bruto)
        : (bruto > valRef && valRef > 0 ? valRef : bruto);
    return (quitado: quitado, valorPago: valorPago, pagamentosFiado: lista);
  }

  /// Mescla dois movimentos de estoque respeitando LWW, tombstones e quitação monotônica.
  static MovimentoEstoque mesclarDoisMovimentosEstoque(
    MovimentoEstoque a,
    MovimentoEstoque b,
  ) {
    final lww = _bVencePorLwwOuTombstone(
      atualizadaEmA: a.atualizadaEm,
      excluidoA: a.excluido,
      atualizadaEmB: b.atualizadaEm,
      excluidoB: b.excluido,
    );
    if ((a.excluido || b.excluido) && lww != null) {
      return lww ? b : a;
    }
    if (a.excluido && b.excluido) return b;
    final vencedor = lww != null ? (lww ? b : a) : (b.pago && !a.pago ? b : a);
    final pagoFinal = a.pago || b.pago;
    if (vencedor.pago == pagoFinal) return vencedor;
    final outro = identical(vencedor, a) ? b : a;
    return vencedor.copyWith(
      pago: pagoFinal,
      formaPagamento: outro.formaPagamento.isNotEmpty
          ? outro.formaPagamento
          : vencedor.formaPagamento,
      atualizadaEm: outro.atualizadaEm ?? vencedor.atualizadaEm,
    );
  }

  /// Mescla dois pagamentos de funcionário respeitando LWW, tombstones e quitação monotônica.
  static PagamentoFuncionario mesclarDoisPagamentosFuncionario(
    PagamentoFuncionario a,
    PagamentoFuncionario b,
  ) {
    final lww = _bVencePorLwwOuTombstone(
      atualizadaEmA: a.atualizadaEm,
      excluidoA: a.excluido,
      atualizadaEmB: b.atualizadaEm,
      excluidoB: b.excluido,
    );
    if ((a.excluido || b.excluido) && lww != null) {
      return lww ? b : a;
    }
    if (a.excluido && b.excluido) return b;
    final vencedor = lww != null ? (lww ? b : a) : (b.pago && !a.pago ? b : a);
    final pagoFinal = a.pago || b.pago;
    if (vencedor.pago == pagoFinal) return vencedor;
    final outro = identical(vencedor, a) ? b : a;
    return vencedor.copyWith(
      pago: pagoFinal,
      formaPagamento: outro.formaPagamento.isNotEmpty
          ? outro.formaPagamento
          : vencedor.formaPagamento,
      atualizadaEm: outro.atualizadaEm ?? vencedor.atualizadaEm,
    );
  }

  /// Mescla duas versões de [MesaLoja] respeitando LWW, tombstones e união aditiva de itens em mesas ocupadas.
  static MesaLoja mesclarDuasMesas(MesaLoja a, MesaLoja b) {
    final lww = _bVencePorLwwOuTombstone(
      atualizadaEmA: a.atualizadaEm,
      excluidoA: a.excluido,
      atualizadaEmB: b.atualizadaEm,
      excluidoB: b.excluido,
    );
    if ((a.excluido || b.excluido) && lww != null) {
      return lww ? b : a;
    }
    if (a.excluido && b.excluido) return b;

    if (a.status == StatusMesa.ocupada && b.status == StatusMesa.ocupada) {
      final DateTime? aberturaRef;
      if (a.dataHoraAbertura != null && b.dataHoraAbertura != null) {
        aberturaRef = a.dataHoraAbertura!.isAfter(b.dataHoraAbertura!)
            ? a.dataHoraAbertura
            : b.dataHoraAbertura;
      } else {
        aberturaRef = a.dataHoraAbertura ?? b.dataHoraAbertura;
      }
      final aberturaMinima =
          aberturaRef?.subtract(const Duration(seconds: 5));
      final mapaItens = <String, ItemComandaMesa>{};
      for (final itB in b.itens) {
        if (aberturaMinima != null && itB.dataHora.isBefore(aberturaMinima)) {
          continue;
        }
        mapaItens[itB.id] = itB;
      }
      var itensAdicionados = false;
      for (final itA in a.itens) {
        if (aberturaMinima != null && itA.dataHora.isBefore(aberturaMinima)) {
          continue;
        }
        if (!mapaItens.containsKey(itA.id)) {
          mapaItens[itA.id] = itA;
          itensAdicionados = true;
        }
      }
      final itensMescladosDeB = mapaItens.length != a.itens.length;
      if (itensAdicionados || itensMescladosDeB) {
        final todosItens = mapaItens.values.toList()
          ..sort((x, y) => x.dataHora.compareTo(y.dataHora));
        final base = lww == false ? a : b;
        final outro = lww == false ? b : a;
        return base.copyWith(
          itens: todosItens,
          status: StatusMesa.ocupada,
          clienteNome: base.clienteNome.isNotEmpty
              ? base.clienteNome
              : outro.clienteNome,
          observacoes: base.observacoes.isNotEmpty
              ? base.observacoes
              : outro.observacoes,
        );
      }
    }

    if (lww != null) return lww ? b : a;
    return b;
  }

  /// Mescla dois pedidos programados respeitando LWW, tombstones e preservação do `ultimaDataGerado` mais recente.
  static PedidoProgramado mesclarDoisPedidosProgramados(
    PedidoProgramado a,
    PedidoProgramado b,
  ) {
    final lww = _bVencePorLwwOuTombstone(
      atualizadaEmA: a.atualizadaEm,
      excluidoA: a.excluido,
      atualizadaEmB: b.atualizadaEm,
      excluidoB: b.excluido,
    );
    if ((a.excluido || b.excluido) && lww != null) {
      return lww ? b : a;
    }
    if (a.excluido && b.excluido) return b;

    final base = lww == false ? a : b;
    final outro = lww == false ? b : a;
    if (outro.ultimaDataGerado != null &&
        (base.ultimaDataGerado == null ||
            outro.ultimaDataGerado!.isAfter(base.ultimaDataGerado!))) {
      return base.copyWith(ultimaDataGerado: outro.ultimaDataGerado);
    }
    return base;
  }

  /// Mescla dois gastos diários respeitando LWW, tombstones e quitação monotônica.
  static GastoDiario mesclarDoisGastosDiarios(GastoDiario a, GastoDiario b) {
    final lww = _bVencePorLwwOuTombstone(
      atualizadaEmA: a.atualizadaEm,
      excluidoA: a.excluido,
      atualizadaEmB: b.atualizadaEm,
      excluidoB: b.excluido,
    );
    if ((a.excluido || b.excluido) && lww != null) {
      return lww ? b : a;
    }
    if (a.excluido && b.excluido) return b;
    final vencedor = lww != null ? (lww ? b : a) : (b.pago && !a.pago ? b : a);
    final pagoFinal = a.pago || b.pago;
    if (vencedor.pago == pagoFinal) return vencedor;
    final outro = identical(vencedor, a) ? b : a;
    return vencedor.copyWith(
      pago: pagoFinal,
      formaPagamento: outro.formaPagamento.isNotEmpty
          ? outro.formaPagamento
          : vencedor.formaPagamento,
      atualizadaEm: outro.atualizadaEm ?? vencedor.atualizadaEm,
    );
  }

  /// Mescla dois gastos fixos respeitando LWW e tombstones.
  static GastoFixo mesclarDoisGastosFixos(GastoFixo a, GastoFixo b) {
    final lww = _bVencePorLwwOuTombstone(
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
