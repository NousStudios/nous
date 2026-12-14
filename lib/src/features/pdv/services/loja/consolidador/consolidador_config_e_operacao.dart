import 'package:nous/src/features/pdv/models/cargo_loja.dart';
import 'package:nous/src/features/pdv/models/configuracoes_impressora.dart';
import 'package:nous/src/features/pdv/models/contrato_trabalho_membro.dart';
import 'package:nous/src/features/pdv/models/escala_trabalho_membro.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/membro_loja.dart';
import 'package:nous/src/features/pdv/models/mesa_loja.dart';
import 'package:nous/src/features/pdv/models/pedido_programado.dart';
import 'package:nous/src/features/pdv/models/registro_acao.dart';
import 'package:nous/src/features/pdv/models/registro_ponto_membro.dart';
import 'package:nous/src/features/pdv/services/loja/consolidador/consolidador_lww_e_midias.dart';

/// Consolidação de configurações da loja, impressora, mesas, pedidos programados e equipe.
class ConsolidadorConfigEOperacao {
  ConsolidadorConfigEOperacao._();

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

  static List<MesaLoja> consolidarMesas(
    Loja lojaNova,
    Loja lojaLocal, {
    required bool manterItensAusentes,
    required bool mesclarColecoesRemotas,
  }) {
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
    return mapaMesas.values.toList();
  }

  static MesaLoja mesclarDuasMesas(MesaLoja a, MesaLoja b) {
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

    if (a.status == StatusMesa.ocupada && b.status == StatusMesa.ocupada) {
      final DateTime? aberturaRef;
      if (a.dataHoraAbertura != null && b.dataHoraAbertura != null) {
        aberturaRef = a.dataHoraAbertura!.isAfter(b.dataHoraAbertura!)
            ? a.dataHoraAbertura
            : b.dataHoraAbertura;
      } else {
        aberturaRef = a.dataHoraAbertura ?? b.dataHoraAbertura;
      }
      final aberturaMinima = aberturaRef?.subtract(const Duration(seconds: 5));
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

  static List<PedidoProgramado> consolidarPedidosProgramados(
    Loja lojaNova,
    Loja lojaLocal, {
    required bool manterItensAusentes,
  }) {
    final mapaLocais = <String, PedidoProgramado>{
      for (final pp in lojaLocal.pedidosProgramados) pp.id: pp,
    };
    final mapa = <String, PedidoProgramado>{};
    if (manterItensAusentes) {
      mapa.addAll(mapaLocais);
    }
    for (final ppNovo in lojaNova.pedidosProgramados) {
      final ppLocal = mapaLocais[ppNovo.id];
      mapa[ppNovo.id] = ppLocal != null
          ? mesclarDoisPedidosProgramados(ppLocal, ppNovo)
          : ppNovo;
    }
    if (!manterItensAusentes) {
      for (final ppLocal in lojaLocal.pedidosProgramados) {
        if (ppLocal.excluido && !mapa.containsKey(ppLocal.id)) {
          mapa[ppLocal.id] = ppLocal;
        }
      }
    }
    return mapa.values.toList();
  }

  static PedidoProgramado mesclarDoisPedidosProgramados(
    PedidoProgramado a,
    PedidoProgramado b,
  ) {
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

    final base = lww == false ? a : b;
    final outro = lww == false ? b : a;
    if (outro.ultimaDataGerado != null &&
        (base.ultimaDataGerado == null ||
            outro.ultimaDataGerado!.isAfter(base.ultimaDataGerado!))) {
      return base.copyWith(ultimaDataGerado: outro.ultimaDataGerado);
    }
    return base;
  }

  static List<RegistroAcao> consolidarAcoes(
    List<RegistroAcao> locais,
    List<RegistroAcao> novas,
  ) {
    final acoesMescladas = List<RegistroAcao>.from(locais);
    final ids = acoesMescladas.map((a) => a.id).toSet();
    for (final a in novas) {
      if (ids.add(a.id)) {
        acoesMescladas.add(a);
      }
    }
    acoesMescladas.sort((a, b) => b.dataHora.compareTo(a.dataHora));
    return acoesMescladas;
  }

  static String _chaveMembro(MembroLoja m) {
    if (m.ehPerfilProfissional && (m.perfilVinculadoId ?? '').isNotEmpty) {
      return 'perfil:${m.perfilVinculadoId}';
    }
    return 'cpf:${m.cpf.replaceAll(RegExp(r'\D'), '')}';
  }

  static List<MembroLoja> consolidarMembros(
    Loja lojaNova,
    Loja lojaLocal, {
    required bool manterItensAusentes,
  }) {
    if (manterItensAusentes || lojaNova.id == 'loja_nous_coletiva') {
      final membrosMesclados = <String, MembroLoja>{};
      for (final m in lojaLocal.membros) {
        membrosMesclados[_chaveMembro(m)] = m;
      }
      for (final m in lojaNova.membros) {
        membrosMesclados[_chaveMembro(m)] = m;
      }
      return membrosMesclados.values.toList();
    }
    return List<MembroLoja>.from(lojaNova.membros);
  }

  static List<CargoLoja> consolidarCargos(
    List<CargoLoja> locais,
    List<CargoLoja> novos,
  ) {
    final mapa = <String, CargoLoja>{for (final c in locais) c.id: c};
    for (final c in novos) {
      mapa[c.id] = c;
    }
    return mapa.values.toList();
  }

  static List<ContratoTrabalhoMembro> consolidarContratos(
    List<ContratoTrabalhoMembro> locais,
    List<ContratoTrabalhoMembro> novos,
  ) {
    final mapa = <String, ContratoTrabalhoMembro>{
      for (final c in locais) c.cpf: c,
    };
    for (final c in novos) {
      mapa[c.cpf] = c;
    }
    return mapa.values.toList();
  }

  static List<RegistroPontoMembro> consolidarPontos(
    List<RegistroPontoMembro> locais,
    List<RegistroPontoMembro> novos,
  ) {
    final mapa = <String, RegistroPontoMembro>{for (final p in locais) p.id: p};
    for (final p in novos) {
      final existente = mapa[p.id];
      if (existente == null ||
          p.dataHoraSaida != null ||
          existente.dataHoraSaida == null) {
        mapa[p.id] = p;
      }
    }
    return mapa.values.toList()
      ..sort((a, b) => b.dataHoraEntrada.compareTo(a.dataHoraEntrada));
  }

  static List<EscalaTrabalhoMembro> consolidarEscalas(
    List<EscalaTrabalhoMembro> locais,
    List<EscalaTrabalhoMembro> novos,
  ) {
    final mapa = <String, EscalaTrabalhoMembro>{
      for (final e in locais) e.cpf: e,
    };
    for (final e in novos) {
      mapa[e.cpf] = e;
    }
    return mapa.values.toList();
  }

  static Loja montarBaseEscalar(Loja lojaNova, Loja lojaLocal) {
    final dadosLocal = lojaLocal.dadosAtualizadosEm ?? lojaLocal.atualizadaEm;
    final dadosNova = lojaNova.dadosAtualizadosEm ?? lojaNova.atualizadaEm;
    final localMaisRecente = dadosLocal != null &&
        (dadosNova == null || dadosLocal.isAfter(dadosNova));
    final baseEscalar = localMaisRecente ? lojaLocal : lojaNova;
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
      cidade: baseEscalar.cidade.trim().isNotEmpty
          ? baseEscalar.cidade
          : (lojaNova.cidade.trim().isNotEmpty
              ? lojaNova.cidade
              : lojaLocal.cidade),
      cep: baseEscalar.cep.trim().isNotEmpty
          ? baseEscalar.cep
          : (lojaNova.cep.trim().isNotEmpty ? lojaNova.cep : lojaLocal.cep),
      latitude: baseEscalar.latitude ?? lojaNova.latitude ?? lojaLocal.latitude,
      longitude:
          baseEscalar.longitude ?? lojaNova.longitude ?? lojaLocal.longitude,
      permissoesCargosNativos: permissoesNativasFinais,
      configuracaoMotorista: motoristaFinal,
      configuracoesImpressora: mesclarConfiguracoesImpressora(
        lojaLocal.configuracoesImpressora,
        lojaNova.configuracoesImpressora,
      ),
      layoutExpandido: lojaLocal.layoutExpandido,
      tipoLayoutMaior: lojaLocal.tipoLayoutMaior.isNotEmpty
          ? lojaLocal.tipoLayoutMaior
          : baseEscalar.tipoLayoutMaior,
    );
  }
}
