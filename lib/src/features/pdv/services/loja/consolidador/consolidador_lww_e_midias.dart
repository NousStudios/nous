import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:nous/src/core/services/relogio_rede_service.dart';
import 'package:nous/src/features/pdv/models/categoria_loja.dart';
import 'package:nous/src/features/pdv/models/cliente.dart';
import 'package:nous/src/features/pdv/models/fornecedor.dart';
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

  static List<T> _consolidarListaComFoto<T>({
    required List<T> novos,
    required List<T> locais,
    required String Function(T) idDe,
    required String Function(T) fotoDe,
    required T Function(T, String foto) copiarComFoto,
    required bool manterItensAusentes,
  }) {
    final mapaLocais = <String, T>{for (final l in locais) idDe(l): l};
    final resultado = <T>[];
    for (final novo in novos) {
      final local = mapaLocais[idDe(novo)];
      final fotoFinal =
          resolverFotoEntidade(fotoDe(novo), local != null ? fotoDe(local) : null);
      resultado.add(copiarComFoto(novo, fotoFinal));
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

  static List<CategoriaLoja> consolidarCategorias(
    Loja lojaNova,
    Loja lojaLocal, {
    required bool manterItensAusentes,
  }) =>
      _consolidarListaComFoto<CategoriaLoja>(
        novos: lojaNova.categoriasLoja,
        locais: lojaLocal.categoriasLoja,
        idDe: (c) => c.id,
        fotoDe: (c) => c.foto,
        copiarComFoto: (c, f) => c.copyWith(foto: f),
        manterItensAusentes: manterItensAusentes,
      );

  static List<Cliente> consolidarClientes(
    Loja lojaNova,
    Loja lojaLocal, {
    required bool manterItensAusentes,
  }) =>
      _consolidarListaComFoto<Cliente>(
        novos: lojaNova.clientesLoja,
        locais: lojaLocal.clientesLoja,
        idDe: (c) => c.id,
        fotoDe: (c) => c.foto,
        copiarComFoto: (c, f) => c.copyWith(foto: f),
        manterItensAusentes: manterItensAusentes,
      );

  static List<Fornecedor> consolidarFornecedores(
    Loja lojaNova,
    Loja lojaLocal, {
    required bool manterItensAusentes,
  }) =>
      _consolidarListaComFoto<Fornecedor>(
        novos: lojaNova.fornecedoresLoja,
        locais: lojaLocal.fornecedoresLoja,
        idDe: (f) => f.id,
        fotoDe: (f) => f.foto,
        copiarComFoto: (f, foto) => f.copyWith(foto: foto),
        manterItensAusentes: manterItensAusentes,
      );

  static List<ItemLoja> consolidarItens(
    Loja lojaNova,
    Loja lojaLocal, {
    required bool manterItensAusentes,
  }) {
    final mapaLocais = <String, ItemLoja>{
      for (final i in lojaLocal.itensLoja) i.id: i,
    };
    final itensConsolidados = <ItemLoja>[];
    for (final itemNovo in lojaNova.itensLoja) {
      final itemLocal = mapaLocais[itemNovo.id];
      final novasImagens = <String>[];
      for (final img in itemNovo.imagens) {
        final imgResolvida = ImagemService.resolverCaminhoExistente(img);
        if (imgResolvida != null) {
          novasImagens.add(imgResolvida);
        }
      }
      if (novasImagens.isEmpty &&
          itemLocal != null &&
          itemLocal.imagens.isNotEmpty) {
        for (final imgLocal in itemLocal.imagens) {
          final imgLocalResolvida =
              ImagemService.resolverCaminhoExistente(imgLocal);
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
      final ids = itensConsolidados.map((i) => i.id).toSet();
      for (final iLocal in lojaLocal.itensLoja) {
        if (!ids.contains(iLocal.id)) {
          itensConsolidados.add(iLocal);
        }
      }
    }
    return itensConsolidados;
  }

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
