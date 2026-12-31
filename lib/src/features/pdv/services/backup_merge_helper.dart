import 'package:nous/src/features/pdv/models/categoria_loja.dart';
import 'package:nous/src/features/pdv/models/cliente.dart';
import 'package:nous/src/features/pdv/models/fornecedor.dart';
import 'package:nous/src/features/pdv/models/gasto_diario.dart';
import 'package:nous/src/features/pdv/models/gasto_fixo.dart';
import 'package:nous/src/features/pdv/models/grupo_componentes_loja.dart';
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
import 'package:nous/src/features/pdv/services/backup_service.dart';
import 'package:nous/src/features/pdv/services/loja/consolidador_loja_local.dart';

/// Helper responsável pela mesclagem profunda e não-destrutiva de objetos [Loja]
/// durante importações de backup.
class BackupMergeHelper {
  BackupMergeHelper._();

  static Loja mesclarLojas({
    required Loja existente,
    required Loja importada,
  }) {
    final categoriasFinal = existente.categorias.trim().isNotEmpty
        ? existente.categorias
        : importada.categorias;

    final nomeFinal = existente.nome.trim().isNotEmpty
        ? existente.nome
        : importada.nome;
    final cnpjFinal = existente.cnpj.trim().isNotEmpty
        ? existente.cnpj
        : importada.cnpj;
    final telefoneFinal = existente.telefone.trim().isNotEmpty
        ? existente.telefone
        : importada.telefone;
    final enderecoFinal = existente.endereco.trim().isNotEmpty
        ? existente.endereco
        : importada.endereco;
    final numeroFinal = existente.numero.trim().isNotEmpty
        ? existente.numero
        : importada.numero;
    final emailFinal = existente.email.trim().isNotEmpty
        ? existente.email
        : importada.email;
    final redesSociaisFinal = existente.redesSociais.trim().isNotEmpty
        ? existente.redesSociais
        : importada.redesSociais;
    final tagsFinal = existente.tags.trim().isNotEmpty
        ? existente.tags
        : importada.tags;
    final logoFinal = existente.logo.trim().isNotEmpty
        ? existente.logo
        : importada.logo;

    final itensMesclados = <ItemLoja>[...existente.itensLoja];
    for (final itemImp in importada.itensLoja) {
      final idx = itensMesclados.indexWhere((i) {
        if (i.id == itemImp.id) return true;
        return i.nome.trim().isNotEmpty &&
            i.nome.trim().toLowerCase() == itemImp.nome.trim().toLowerCase();
      });

      if (idx == -1) {
        itensMesclados.add(itemImp);
      } else {
        final atual = itensMesclados[idx];
        final imagensUnidas =
            <String>{...atual.imagens, ...itemImp.imagens}.toList();
        final variantesUnidas = <VarianteItem>[...atual.variantes];
        for (final v in itemImp.variantes) {
          if (!variantesUnidas.any((existenteV) =>
              existenteV.nome.trim().toLowerCase() ==
              v.nome.trim().toLowerCase())) {
            variantesUnidas.add(v);
          }
        }

        itensMesclados[idx] = atual.copyWith(
          tipo: atual.tipo ?? itemImp.tipo,
          preco: atual.preco.trim().isNotEmpty ? atual.preco : itemImp.preco,
          precoCusto: atual.precoCusto.trim().isNotEmpty
              ? atual.precoCusto
              : itemImp.precoCusto,
          codigoBarras: atual.codigoBarras.trim().isNotEmpty
              ? atual.codigoBarras
              : itemImp.codigoBarras,
          descricao: atual.descricao.trim().isNotEmpty
              ? atual.descricao
              : itemImp.descricao,
          estoqueMinimo: atual.estoqueMinimo.trim().isNotEmpty
              ? atual.estoqueMinimo
              : itemImp.estoqueMinimo,
          unidadeBase: atual.unidadeBase != UnidadeItemLoja.un
              ? atual.unidadeBase
              : itemImp.unidadeBase,
          consumoPorVenda: atual.consumoPorVenda != 1.0
              ? atual.consumoPorVenda
              : itemImp.consumoPorVenda,
          imagens: imagensUnidas,
          variantes: variantesUnidas,
          possuiDelivery: atual.possuiDelivery || itemImp.possuiDelivery,
        );
      }
    }

    final clientesMesclados = <Cliente>[...existente.clientesLoja];
    final mapaClienteIds = <String, String>{};
    for (final cImp in importada.clientesLoja) {
      final idx = clientesMesclados.indexWhere((c) {
        if (c.id == cImp.id) return true;
        if (BackupService.mesmoDocumento(c.cnpj, cImp.cnpj)) return true;
        return c.nome.trim().isNotEmpty &&
            c.nome.trim().toLowerCase() == cImp.nome.trim().toLowerCase();
      });

      if (idx == -1) {
        clientesMesclados.add(cImp);
      } else {
        final atual = clientesMesclados[idx];
        if (cImp.id.isNotEmpty && cImp.id != atual.id) {
          mapaClienteIds[cImp.id] = atual.id;
        }
        var mesclado = atual.copyWith(
          cnpj: atual.cnpj.trim().isNotEmpty ? atual.cnpj : cImp.cnpj,
          telefone: atual.telefone.trim().isNotEmpty
              ? atual.telefone
              : cImp.telefone,
          endereco: atual.endereco.trim().isNotEmpty
              ? atual.endereco
              : cImp.endereco,
          numero: atual.numero.trim().isNotEmpty ? atual.numero : cImp.numero,
          email: atual.email.trim().isNotEmpty ? atual.email : cImp.email,
          redesSociais: atual.redesSociais.trim().isNotEmpty
              ? atual.redesSociais
              : cImp.redesSociais,
          descricao: atual.descricao.trim().isNotEmpty
              ? atual.descricao
              : cImp.descricao,
          foto: atual.foto.trim().isNotEmpty ? atual.foto : cImp.foto,
          fretePadrao:
              atual.fretePadrao > 0 ? atual.fretePadrao : cImp.fretePadrao,
          isentoFrete: atual.isentoFrete || cImp.isentoFrete,
          camposClienteComanda:
              atual.camposClienteComanda ?? cImp.camposClienteComanda,
        );
        for (final tel in cImp.todosTelefones) {
          mesclado = mesclado.adicionarTelefoneSeNovo(tel);
        }
        for (final email in cImp.todosEmails) {
          mesclado = mesclado.adicionarEmailSeNovo(email);
        }
        for (final end in cImp.todosEnderecos) {
          if (end.vazio) continue;
          mesclado = mesclado.adicionarEnderecoSeNovo(
            endereco: end.endereco,
            numero: end.numero,
            complemento: end.complemento,
            cep: end.cep,
            rotulo: end.rotulo,
          );
          if (end.freteFixo != null) {
            final extras = mesclado.enderecosAdicionais.map((e) {
              if (e.chaveNormalizada == end.chaveNormalizada &&
                  e.freteFixo == null) {
                return e.copyWith(freteFixo: end.freteFixo);
              }
              return e;
            }).toList();
            mesclado = mesclado.copyWith(enderecosAdicionais: extras);
          }
        }
        clientesMesclados[idx] = mesclado;
      }
    }

    final categoriasLojaMescladas =
        <CategoriaLoja>[...existente.categoriasLoja];
    for (final catImp in importada.categoriasLoja) {
      final idx = categoriasLojaMescladas.indexWhere((c) {
        if (c.id == catImp.id) return true;
        return c.nome.trim().isNotEmpty &&
            c.nome.trim().toLowerCase() == catImp.nome.trim().toLowerCase();
      });

      if (idx == -1) {
        categoriasLojaMescladas.add(catImp);
      } else {
        final atual = categoriasLojaMescladas[idx];
        final itemIdsUnidos =
            <String>{...atual.itemIds, ...catImp.itemIds}.toList();
        final grupoIdsUnidos =
            <String>{...atual.grupoIds, ...catImp.grupoIds}.toList();
        categoriasLojaMescladas[idx] = atual.copyWith(
          itemIds: itemIdsUnidos,
          grupoIds: grupoIdsUnidos,
          foto: atual.foto.trim().isNotEmpty ? atual.foto : catImp.foto,
          tipo: atual.tipo ?? catImp.tipo,
        );
      }
    }

    final fornecedoresMesclados = <Fornecedor>[...existente.fornecedoresLoja];
    for (final fImp in importada.fornecedoresLoja) {
      final idx = fornecedoresMesclados.indexWhere((f) {
        if (f.id == fImp.id) return true;
        if (BackupService.mesmoDocumento(f.cnpj, fImp.cnpj)) return true;
        return f.nome.trim().isNotEmpty &&
            f.nome.trim().toLowerCase() == fImp.nome.trim().toLowerCase();
      });

      if (idx == -1) {
        fornecedoresMesclados.add(fImp);
      } else {
        final atual = fornecedoresMesclados[idx];
        fornecedoresMesclados[idx] = atual.copyWith(
          cnpj: atual.cnpj.trim().isNotEmpty ? atual.cnpj : fImp.cnpj,
          telefone: atual.telefone.trim().isNotEmpty
              ? atual.telefone
              : fImp.telefone,
          endereco: atual.endereco.trim().isNotEmpty
              ? atual.endereco
              : fImp.endereco,
          numero: atual.numero.trim().isNotEmpty ? atual.numero : fImp.numero,
          email: atual.email.trim().isNotEmpty ? atual.email : fImp.email,
          redesSociais: atual.redesSociais.trim().isNotEmpty
              ? atual.redesSociais
              : fImp.redesSociais,
          descricao: atual.descricao.trim().isNotEmpty
              ? atual.descricao
              : fImp.descricao,
          foto: atual.foto.trim().isNotEmpty ? atual.foto : fImp.foto,
        );
      }
    }

    final gruposMesclados =
        <GrupoComponentesLoja>[...existente.gruposComponentesLoja];
    for (final gImp in importada.gruposComponentesLoja) {
      final idx = gruposMesclados.indexWhere((g) {
        if (g.id == gImp.id) return true;
        return g.nome.trim().isNotEmpty &&
            g.nome.trim().toLowerCase() == gImp.nome.trim().toLowerCase();
      });
      if (idx == -1) {
        gruposMesclados.add(gImp);
      }
    }

    final acoesMescladas = <RegistroAcao>[...existente.acoes];
    for (final aImp in importada.acoes) {
      if (!acoesMescladas.any((a) => a.id == aImp.id)) {
        acoesMescladas.add(aImp);
      }
    }
    acoesMescladas.sort((a, b) => b.dataHora.compareTo(a.dataHora));

    final pedidosMesclados = <PedidoLoja>[...existente.pedidosLoja];
    for (final pImpBruto in importada.pedidosLoja) {
      final clienteIdRemapeado = pImpBruto.clienteId != null
          ? (mapaClienteIds[pImpBruto.clienteId!] ?? pImpBruto.clienteId)
          : null;
      final pImp = clienteIdRemapeado != pImpBruto.clienteId
          ? pImpBruto.copyWith(clienteId: clienteIdRemapeado)
          : pImpBruto;
      final idx = pedidosMesclados.indexWhere((p) => p.id == pImp.id);
      if (idx == -1) {
        pedidosMesclados.add(pImp);
      } else {
        pedidosMesclados[idx] = ConsolidadorLojaLocal.mesclarDoisPedidos(
          pedidosMesclados[idx],
          pImp,
        );
      }
    }
    pedidosMesclados.sort((a, b) => b.dataHora.compareTo(a.dataHora));

    final estoqueMesclado = <MovimentoEstoque>[...existente.movimentosEstoque];
    for (final mImp in importada.movimentosEstoque) {
      final idx = estoqueMesclado.indexWhere((m) => m.id == mImp.id);
      if (idx == -1) {
        estoqueMesclado.add(mImp);
      } else {
        estoqueMesclado[idx] = ConsolidadorLojaLocal.mesclarDoisMovimentosEstoque(
          estoqueMesclado[idx],
          mImp,
        );
      }
    }
    estoqueMesclado.sort((a, b) => b.dataHora.compareTo(a.dataHora));

    final pagamentosMesclados =
        <PagamentoFuncionario>[...existente.pagamentosFuncionarios];
    for (final pagImp in importada.pagamentosFuncionarios) {
      final idx = pagamentosMesclados.indexWhere((pag) => pag.id == pagImp.id);
      if (idx == -1) {
        pagamentosMesclados.add(pagImp);
      } else {
        pagamentosMesclados[idx] =
            ConsolidadorLojaLocal.mesclarDoisPagamentosFuncionario(
          pagamentosMesclados[idx],
          pagImp,
        );
      }
    }
    pagamentosMesclados.sort((a, b) => b.dataHora.compareTo(a.dataHora));

    final membrosMesclados = <MembroLoja>[...existente.membros];
    for (final mImp in importada.membros) {
      final jaExiste = mImp.ehPerfilProfissional &&
              (mImp.perfilVinculadoId ?? '').isNotEmpty
          ? membrosMesclados.any(
              (m) =>
                  m.ehPerfilProfissional &&
                  m.perfilVinculadoId == mImp.perfilVinculadoId,
            )
          : membrosMesclados.any(
              (m) => !m.ehPerfilProfissional && m.cpf == mImp.cpf,
            );
      if (!jaExiste) {
        membrosMesclados.add(mImp);
      }
    }

    final mesasMescladas = <MesaLoja>[...existente.mesas];
    for (final mesaImp in importada.mesas) {
      final idxId = mesasMescladas.indexWhere((m) => m.id == mesaImp.id);
      if (idxId != -1) {
        mesasMescladas[idxId] =
            ConsolidadorLojaLocal.mesclarDuasMesas(mesasMescladas[idxId], mesaImp);
      } else if (!mesasMescladas.any((m) =>
          !m.excluido &&
          m.numero.trim().isNotEmpty &&
          m.numero.trim() == mesaImp.numero.trim())) {
        mesasMescladas.add(mesaImp);
      }
    }

    final galeriaFinal =
        <String>{...existente.galeria, ...importada.galeria}.toList();
    final arquivosFinal =
        <String>{...existente.arquivos, ...importada.arquivos}.toList();
    final musicasFinal =
        <String>{...existente.musicas, ...importada.musicas}.toList();
    final videosFinal =
        <String>{...existente.videos, ...importada.videos}.toList();
    final audiosFinal =
        <String>{...existente.arquivosAudio, ...importada.arquivosAudio}
            .toList();
    final descricoesFinal = <String, String>{
      ...importada.descricoesAnexos,
      ...existente.descricoesAnexos,
    };

    final impressoraFinal = (existente.configuracoesImpressora.nomeImpressora.isNotEmpty ||
            existente.configuracoesImpressora.enderecoRede.isNotEmpty)
        ? existente.configuracoesImpressora
        : importada.configuracoesImpressora;

    final turnosMesclados = <TurnoCaixa>[...existente.turnosCaixa];
    for (final tImp in importada.turnosCaixa) {
      final idx = turnosMesclados.indexWhere((t) => t.id == tImp.id);
      if (idx == -1) {
        turnosMesclados.add(tImp);
      } else {
        turnosMesclados[idx] = ConsolidadorLojaLocal.mesclarDoisTurnosCaixa(
          turnosMesclados[idx],
          tImp,
        );
      }
    }
    turnosMesclados.sort((a, b) => b.dataAbertura.compareTo(a.dataAbertura));

    final atalhosFinais = <String, String>{
      ...importada.atalhosTeclado,
      ...existente.atalhosTeclado,
    };

    final tempoFinal = existente.tempoConclusaoMinutos > 0
        ? existente.tempoConclusaoMinutos
        : importada.tempoConclusaoMinutos;

    final sonsFinal = <String, String>{
      ...importada.sonsAlertas,
      ...existente.sonsAlertas,
    };

    final cidadeFinal = existente.cidade.trim().isNotEmpty
        ? existente.cidade
        : importada.cidade;
    final cepFinal = existente.cep.trim().isNotEmpty
        ? existente.cep
        : importada.cep;
    final biografiaFinal = existente.biografiaPublica.trim().isNotEmpty
        ? existente.biografiaPublica
        : importada.biografiaPublica;
    final linksFinais =
        <String>{...existente.linksPublicos, ...importada.linksPublicos}
            .toList();
    final corFundoFinal = existente.corFundoPerfilHex.trim().isNotEmpty
        ? existente.corFundoPerfilHex
        : importada.corFundoPerfilHex;
    final corDestaqueFinal = existente.corDestaquePerfilHex.trim().isNotEmpty
        ? existente.corDestaquePerfilHex
        : importada.corDestaquePerfilHex;
    final latFinal = existente.latitude ?? importada.latitude;
    final lngFinal = existente.longitude ?? importada.longitude;

    final programadosMesclados = <PedidoProgramado>[...existente.pedidosProgramados];
    for (final pImpBruto in importada.pedidosProgramados) {
      final clienteIdRemapeado = pImpBruto.clienteId.isNotEmpty
          ? (mapaClienteIds[pImpBruto.clienteId] ?? pImpBruto.clienteId)
          : pImpBruto.clienteId;
      final pImp = clienteIdRemapeado != pImpBruto.clienteId
          ? pImpBruto.copyWith(clienteId: clienteIdRemapeado)
          : pImpBruto;
      final idx = programadosMesclados.indexWhere((e) => e.id == pImp.id);
      if (idx == -1) {
        programadosMesclados.add(pImp);
      } else {
        programadosMesclados[idx] =
            ConsolidadorLojaLocal.mesclarDoisPedidosProgramados(
          programadosMesclados[idx],
          pImp,
        );
      }
    }

    final gastosDiariosMesclados = <GastoDiario>[...existente.gastosDiarios];
    for (final gImp in importada.gastosDiarios) {
      final idx = gastosDiariosMesclados.indexWhere((e) => e.id == gImp.id);
      if (idx == -1) {
        gastosDiariosMesclados.add(gImp);
      } else {
        gastosDiariosMesclados[idx] =
            ConsolidadorLojaLocal.mesclarDoisGastosDiarios(
          gastosDiariosMesclados[idx],
          gImp,
        );
      }
    }

    final gastosFixosMesclados = <GastoFixo>[...existente.gastosFixos];
    for (final gImp in importada.gastosFixos) {
      final idx = gastosFixosMesclados.indexWhere((e) => e.id == gImp.id);
      if (idx == -1) {
        gastosFixosMesclados.add(gImp);
      } else {
        gastosFixosMesclados[idx] =
            ConsolidadorLojaLocal.mesclarDoisGastosFixos(
          gastosFixosMesclados[idx],
          gImp,
        );
      }
    }
    final contratosMesclados = [
      ...existente.contratosTrabalho,
      ...importada.contratosTrabalho.where(
        (c) => !existente.contratosTrabalho.any((e) => e.cpf == c.cpf),
      ),
    ];
    final pontosMesclados = [
      ...existente.registrosPonto,
      ...importada.registrosPonto.where(
        (p) => !existente.registrosPonto.any((e) => e.id == p.id),
      ),
    ];
    final escalasMescladas = [
      ...existente.escalasTrabalho,
      ...importada.escalasTrabalho.where(
        (e) => !existente.escalasTrabalho.any((x) => x.cpf == e.cpf),
      ),
    ];
    final cargosMesclados = [
      ...existente.cargosPersonalizados,
      ...importada.cargosPersonalizados.where(
        (c) => !existente.cargosPersonalizados.any((e) => e.id == c.id),
      ),
    ];
    final permissoesNativasFinais = <String, Map<String, bool>>{
      ...importada.permissoesCargosNativos,
      ...existente.permissoesCargosNativos,
    };
    final dadosAtzFinal = existente.dadosAtualizadosEm == null
        ? importada.dadosAtualizadosEm
        : (importada.dadosAtualizadosEm != null &&
                importada.dadosAtualizadosEm!.isAfter(existente.dadosAtualizadosEm!)
            ? importada.dadosAtualizadosEm
            : existente.dadosAtualizadosEm);

    return existente.copyWith(
      nome: nomeFinal,
      cnpj: cnpjFinal,
      telefone: telefoneFinal,
      endereco: enderecoFinal,
      numero: numeroFinal,
      cidade: cidadeFinal,
      cep: cepFinal,
      email: emailFinal,
      redesSociais: redesSociaisFinal,
      categorias: categoriasFinal,
      tags: tagsFinal,
      logo: logoFinal,
      biografiaPublica: biografiaFinal,
      linksPublicos: linksFinais,
      corFundoPerfilHex: corFundoFinal,
      corDestaquePerfilHex: corDestaqueFinal,
      latitude: latFinal,
      longitude: lngFinal,
      dadosAtualizadosEm: dadosAtzFinal,
      categoriasLoja: categoriasLojaMescladas,
      itensLoja: itensMesclados,
      gruposComponentesLoja: gruposMesclados,
      clientesLoja: clientesMesclados,
      fornecedoresLoja: fornecedoresMesclados,
      pedidosLoja: pedidosMesclados,
      acoes: acoesMescladas,
      membros: membrosMesclados,
      cargosPersonalizados: cargosMesclados,
      permissoesCargosNativos: permissoesNativasFinais,
      mesas: mesasMescladas,
      movimentosEstoque: estoqueMesclado,
      pagamentosFuncionarios: pagamentosMesclados,
      turnosCaixa: turnosMesclados,
      pedidosProgramados: programadosMesclados,
      gastosDiarios: gastosDiariosMesclados,
      gastosFixos: gastosFixosMesclados,
      contratosTrabalho: contratosMesclados,
      registrosPonto: pontosMesclados,
      escalasTrabalho: escalasMescladas,
      galeria: galeriaFinal,
      arquivos: arquivosFinal,
      musicas: musicasFinal,
      videos: videosFinal,
      arquivosAudio: audiosFinal,
      descricoesAnexos: descricoesFinal,
      configuracoesImpressora: impressoraFinal,
      sonsAlertas: sonsFinal,
      atalhosTeclado: atalhosFinais,
      tempoConclusaoMinutos: tempoFinal,
      perguntarBaixaEstoqueAoVender: existente.perguntarBaixaEstoqueAoVender,
      layoutExpandido: existente.layoutExpandido,
      tipoLayoutMaior: existente.tipoLayoutMaior.isNotEmpty
          ? existente.tipoLayoutMaior
          : importada.tipoLayoutMaior,
    );
  }
}
