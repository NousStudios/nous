import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:nous/src/core/services/relogio_rede_service.dart';
import 'package:nous/src/features/pdv/models/categoria_loja.dart';
import 'package:nous/src/features/pdv/models/cliente.dart';
import 'package:nous/src/features/pdv/models/fornecedor.dart';
import 'package:nous/src/features/pdv/models/grupo_componentes_loja.dart';
import 'package:nous/src/features/pdv/models/item_loja.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/services/imagem_service.dart';

/// Utilitários compartilhados de resolução LWW/Tombstone e consolidação de mídias
/// físicas da loja (logo, fotos, galeria e anexos).
class ConsolidadorLwwEMidias {
  ConsolidadorLwwEMidias._();

  static DateTime? _limitarTimestampFuturo(DateTime? dt, DateTime tetoUtc) {
    if (dt == null) return null;
    final utc = dt.toUtc();
    return utc.isAfter(tetoUtc) ? tetoUtc : utc;
  }

  /// Resolve conflito LWW + Tombstone entre duas versões [a] e [b].
  /// Retorna `true` se [b] deve vencer, `false` se [a] deve vencer,
  /// ou `null` se houver empate/ausência de timestamps que exija regra específica.
  static bool? bVencePorLwwOuTombstone({
    required DateTime? atualizadaEmA,
    required bool excluidoA,
    required DateTime? atualizadaEmB,
    required bool excluidoB,
  }) {
    final tetoUtc = RelogioRedeService.agoraComUltimoOffset()
        .toUtc()
        .add(const Duration(minutes: 5));
    final tsA = _limitarTimestampFuturo(atualizadaEmA, tetoUtc);
    final tsB = _limitarTimestampFuturo(atualizadaEmB, tetoUtc);

    if (excluidoA || excluidoB) {
      if (excluidoA && excluidoB) {
        if (tsA != null && tsB != null) {
          if (tsB.isAfter(tsA)) return true;
          if (tsA.isAfter(tsB)) return false;
          return null;
        }
        if (tsB != null && tsA == null) return true;
        if (tsA != null && tsB == null) return false;
        return null;
      }
      if (excluidoA && !excluidoB) {
        if (tsA != null && tsB != null && tsB.isAfter(tsA)) {
          return true;
        }
        return false;
      }
      if (!excluidoA && excluidoB) {
        if (tsA != null && tsB != null && tsA.isAfter(tsB)) {
          return false;
        }
        return true;
      }
    }

    if (tsA != null && tsB != null) {
      if (tsB.isAfter(tsA)) return true;
      if (tsA.isAfter(tsB)) return false;
    }

    return null;
  }

  static String resolverFotoEntidade(String fotoNova, String? fotoLocal) {
    final fotoResolvida = ImagemService.resolverCaminhoExistente(fotoNova);
    if (fotoResolvida != null) return fotoResolvida;
    if (fotoLocal != null &&
        fotoLocal.isNotEmpty &&
        ImagemService.existe(fotoLocal)) {
      return ImagemService.resolverCaminhoExistente(fotoLocal) ?? fotoLocal;
    }
    return fotoNova;
  }

  static String consolidarLogo(Loja lojaNova, Loja lojaLocal) {
    final dtNova = lojaNova.dadosAtualizadosEm;
    final dtLocal = lojaLocal.dadosAtualizadosEm;
    final remotoEhMaisRecente =
        dtNova != null && (dtLocal == null || dtNova.isAfter(dtLocal));
    if (ImagemService.ehAsset(lojaNova.logo)) {
      return lojaNova.logo;
    }
    final logoResolvida = ImagemService.resolverCaminhoExistente(lojaNova.logo);
    if (logoResolvida != null) {
      return logoResolvida;
    }
    if (!remotoEhMaisRecente &&
        lojaLocal.logo.isNotEmpty &&
        ImagemService.existe(lojaLocal.logo)) {
      return ImagemService.ehAsset(lojaLocal.logo)
          ? lojaLocal.logo
          : (ImagemService.resolverCaminhoExistente(lojaLocal.logo) ??
              lojaLocal.logo);
    }
    return lojaNova.logo;
  }

  static List<T> _consolidarListaLwwComFoto<T>({
    required List<T> novos,
    required List<T> locais,
    required String Function(T) idDe,
    required T Function(T local, T novo) mesclar,
    required T Function(T novo) prepararNovo,
    required bool manterItensAusentes,
  }) {
    final mapaLocais = <String, T>{for (final l in locais) idDe(l): l};
    final resultado = <T>[];
    for (final novo in novos) {
      final local = mapaLocais[idDe(novo)];
      resultado.add(local != null ? mesclar(local, novo) : prepararNovo(novo));
    }
    if (manterItensAusentes) {
      final ids = resultado.map(idDe).toSet();
      for (final local in locais) {
        if (!ids.contains(idDe(local))) {
          resultado.add(local);
        }
      }
    }
    return resultado;
  }

  static T _escolherVencedorLww<T>(
    T a,
    T b, {
    required DateTime? atualizadaEmA,
    required bool excluidoA,
    required DateTime? atualizadaEmB,
    required bool excluidoB,
  }) {
    final lww = bVencePorLwwOuTombstone(
      atualizadaEmA: atualizadaEmA,
      excluidoA: excluidoA,
      atualizadaEmB: atualizadaEmB,
      excluidoB: excluidoB,
    );
    if (lww == false) return a;
    if (lww == true) return b;
    if (atualizadaEmA != null && atualizadaEmB == null) return a;
    return b;
  }

  static CategoriaLoja mesclarDuasCategorias(CategoriaLoja a, CategoriaLoja b) {
    final vencedor = _escolherVencedorLww(
      a,
      b,
      atualizadaEmA: a.atualizadaEm,
      excluidoA: a.excluido,
      atualizadaEmB: b.atualizadaEm,
      excluidoB: b.excluido,
    );
    final outro = identical(vencedor, a) ? b : a;
    return vencedor.copyWith(foto: resolverFotoEntidade(vencedor.foto, outro.foto));
  }

  static List<CategoriaLoja> consolidarCategorias(
    Loja lojaNova,
    Loja lojaLocal, {
    required bool manterItensAusentes,
  }) =>
      _consolidarListaLwwComFoto<CategoriaLoja>(
        novos: lojaNova.categoriasLoja,
        locais: lojaLocal.categoriasLoja,
        idDe: (c) => c.id,
        mesclar: mesclarDuasCategorias,
        prepararNovo: (c) => c.copyWith(foto: resolverFotoEntidade(c.foto, null)),
        manterItensAusentes: manterItensAusentes,
      );

  static GrupoComponentesLoja mesclarDoisGruposComponentes(
    GrupoComponentesLoja a,
    GrupoComponentesLoja b,
  ) {
    final vencedor = _escolherVencedorLww(
      a,
      b,
      atualizadaEmA: a.atualizadaEm,
      excluidoA: a.excluido,
      atualizadaEmB: b.atualizadaEm,
      excluidoB: b.excluido,
    );
    final outro = identical(vencedor, a) ? b : a;
    return vencedor.copyWith(foto: resolverFotoEntidade(vencedor.foto, outro.foto));
  }

  static List<GrupoComponentesLoja> consolidarGruposComponentes(
    Loja lojaNova,
    Loja lojaLocal, {
    required bool manterItensAusentes,
  }) =>
      _consolidarListaLwwComFoto<GrupoComponentesLoja>(
        novos: lojaNova.gruposComponentesLoja,
        locais: lojaLocal.gruposComponentesLoja,
        idDe: (g) => g.id,
        mesclar: mesclarDoisGruposComponentes,
        prepararNovo: (g) => g.copyWith(foto: resolverFotoEntidade(g.foto, null)),
        manterItensAusentes: manterItensAusentes,
      );

  /// Mescla duas versões de [Cliente] respeitando LWW + tombstone (`excluido`),
  /// preservando a foto física local e unindo telefones, e-mails e endereços adicionais
  /// para evitar perda de dados em edições concorrentes offline.
  static Cliente mesclarDoisClientes(Cliente a, Cliente b) {
    final vencedor = _escolherVencedorLww(
      a,
      b,
      atualizadaEmA: a.atualizadaEm,
      excluidoA: a.excluido,
      atualizadaEmB: b.atualizadaEm,
      excluidoB: b.excluido,
    );
    final outro = identical(vencedor, a) ? b : a;
    var mesclado = vencedor.copyWith(
      foto: resolverFotoEntidade(vencedor.foto, outro.foto),
    );
    for (final tel in outro.todosTelefones) {
      mesclado = mesclado.adicionarTelefoneSeNovo(tel);
    }
    for (final email in outro.todosEmails) {
      mesclado = mesclado.adicionarEmailSeNovo(email);
    }
    for (final end in outro.todosEnderecos) {
      if (end.vazio) continue;
      mesclado = mesclado.adicionarEnderecoSeNovo(
        id: end.id.isNotEmpty && end.id != 'principal' ? end.id : null,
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
    return mesclado;
  }

  static List<Cliente> consolidarClientes(
    Loja lojaNova,
    Loja lojaLocal, {
    required bool manterItensAusentes,
  }) =>
      _consolidarListaLwwComFoto<Cliente>(
        novos: lojaNova.clientesLoja,
        locais: lojaLocal.clientesLoja,
        idDe: (c) => c.id,
        mesclar: mesclarDoisClientes,
        prepararNovo: (c) => c.copyWith(foto: resolverFotoEntidade(c.foto, null)),
        manterItensAusentes: manterItensAusentes,
      );

  static Fornecedor mesclarDoisFornecedores(Fornecedor a, Fornecedor b) {
    final vencedor = _escolherVencedorLww(
      a,
      b,
      atualizadaEmA: a.atualizadaEm,
      excluidoA: a.excluido,
      atualizadaEmB: b.atualizadaEm,
      excluidoB: b.excluido,
    );
    final outro = identical(vencedor, a) ? b : a;
    return vencedor.copyWith(foto: resolverFotoEntidade(vencedor.foto, outro.foto));
  }

  static List<Fornecedor> consolidarFornecedores(
    Loja lojaNova,
    Loja lojaLocal, {
    required bool manterItensAusentes,
  }) =>
      _consolidarListaLwwComFoto<Fornecedor>(
        novos: lojaNova.fornecedoresLoja,
        locais: lojaLocal.fornecedoresLoja,
        idDe: (f) => f.id,
        mesclar: mesclarDoisFornecedores,
        prepararNovo: (f) => f.copyWith(foto: resolverFotoEntidade(f.foto, null)),
        manterItensAusentes: manterItensAusentes,
      );

  static ItemLoja mesclarDoisItens(ItemLoja a, ItemLoja b) {
    final vencedor = _escolherVencedorLww(
      a,
      b,
      atualizadaEmA: a.atualizadaEm,
      excluidoA: a.excluido,
      atualizadaEmB: b.atualizadaEm,
      excluidoB: b.excluido,
    );
    final outro = identical(vencedor, a) ? b : a;
    final novasImagens = <String>[];
    for (final img in vencedor.imagens) {
      final imgResolvida = ImagemService.resolverCaminhoExistente(img);
      if (imgResolvida != null) {
        novasImagens.add(imgResolvida);
      }
    }
    if (novasImagens.isEmpty && outro.imagens.isNotEmpty) {
      for (final imgOutro in outro.imagens) {
        final imgResolvida = ImagemService.resolverCaminhoExistente(imgOutro);
        if (imgResolvida != null) {
          novasImagens.add(imgResolvida);
        }
      }
    }
    return vencedor.copyWith(
      imagens: novasImagens.isNotEmpty ? novasImagens : vencedor.imagens,
    );
  }

  static List<ItemLoja> consolidarItens(
    Loja lojaNova,
    Loja lojaLocal, {
    required bool manterItensAusentes,
  }) =>
      _consolidarListaLwwComFoto<ItemLoja>(
        novos: lojaNova.itensLoja,
        locais: lojaLocal.itensLoja,
        idDe: (i) => i.id,
        mesclar: mesclarDoisItens,
        prepararNovo: (i) {
          final novasImagens = <String>[];
          for (final img in i.imagens) {
            final imgResolvida = ImagemService.resolverCaminhoExistente(img);
            if (imgResolvida != null) novasImagens.add(imgResolvida);
          }
          return i.copyWith(
            imagens: novasImagens.isNotEmpty ? novasImagens : i.imagens,
          );
        },
        manterItensAusentes: manterItensAusentes,
      );

  static List<String> consolidarGaleria(
    Loja lojaNova,
    Loja lojaLocal, {
    required bool manterItensAusentes,
  }) {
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
    if (manterItensAusentes &&
        galeriaConsolidada.isEmpty &&
        lojaLocal.galeria.isNotEmpty) {
      for (final g in lojaLocal.galeria) {
        final gResolvido = ImagemService.resolverCaminhoExistente(g);
        if (gResolvido != null) {
          galeriaConsolidada.add(gResolvido);
        }
      }
    }
    return galeriaConsolidada;
  }

  static List<String> consolidarAnexos(
    List<String> novaLista,
    List<String> localLista,
  ) {
    final resultado = <String>[];
    for (final itemNovo in novaLista) {
      final resolvido = ImagemService.resolverCaminhoExistente(itemNovo);
      if (resolvido != null && File(resolvido).existsSync()) {
        resultado.add(resolvido);
      } else {
        final baseNovo = p.basename(itemNovo);
        String? localEncontrado;
        for (final itemLocal in localLista) {
          if (p.basename(itemLocal) == baseNovo &&
              File(itemLocal).existsSync()) {
            localEncontrado = itemLocal;
            break;
          }
        }
        resultado.add(localEncontrado ?? itemNovo);
      }
    }
    return resultado;
  }
}
