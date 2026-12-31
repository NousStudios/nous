import 'package:flutter/services.dart';
import 'package:nous/src/core/utils/json_isolate_utils.dart';
import 'package:nous/src/core/utils/texto_utils.dart';
import 'package:nous/src/features/pdv/models/mapa_arquitetural.dart';

/// Carrega e indexa o JSON leve do Mapa Arquitetural embutido em
/// `assets/mapa/mapa_arquitetural.json`, mantendo cache em memória.
class MapaArquiteturalService {
  static const String assetPath = 'assets/mapa/mapa_arquitetural.json';
  static const String urlMapaSite = 'https://www.nousstudios.com.br/mapa-arquitetural/';
  static const String urlBaseGitHub =
      'https://github.com/nousstudios72-sudo/nous/blob/main/lib/src/';

  static MapaArquiteturalDados? _cache;

  static Future<MapaArquiteturalDados> carregar({bool forcarRecarga = false}) async {
    if (_cache != null && !forcarRecarga) {
      return _cache!;
    }
    final bruto = await rootBundle.loadString(assetPath);
    final map = await decodificarJsonMapaSeguro(bruto);
    final dados = _indexar(map);
    _cache = dados;
    return dados;
  }

  /// Permite carregar diretamente de uma string JSON (útil em testes unitários).
  static MapaArquiteturalDados parseJsonSync(Map<String, dynamic> map) {
    return _indexar(map);
  }

  static MapaArquiteturalDados _indexar(Map<String, dynamic> map) {
    final meta = MapaArquiteturalMeta.fromJson(
      map['meta'] as Map<String, dynamic>?,
    );
    final modulosRaw = map['modulos'] as List<dynamic>? ?? const [];
    final arquivosRaw = map['arquivos'] as List<dynamic>? ?? const [];

    final modulos = <MapaArquiteturalModulo>[];
    final modulosPorId = <String, MapaArquiteturalModulo>{};
    for (final item in modulosRaw) {
      if (item is Map<String, dynamic>) {
        final mod = MapaArquiteturalModulo.fromJson(item);
        modulos.add(mod);
        modulosPorId[mod.id] = mod;
      }
    }

    final arquivos = <MapaArquiteturalArquivo>[];
    final arquivosPorId = <String, MapaArquiteturalArquivo>{};
    final arquivosPorModulo = <String, List<MapaArquiteturalArquivo>>{};
    final usadoPor = <String, List<String>>{};

    for (final item in arquivosRaw) {
      if (item is Map<String, dynamic>) {
        final arq = MapaArquiteturalArquivo.fromJson(item);
        arquivos.add(arq);
        arquivosPorId[arq.id] = arq;
        arquivosPorModulo.putIfAbsent(arq.mod, () => []).add(arq);
        for (final depId in arq.deps) {
          usadoPor.putIfAbsent(depId, () => []).add(arq.id);
        }
      }
    }

    return MapaArquiteturalDados(
      meta: meta,
      modulos: modulos,
      arquivos: arquivos,
      modulosPorId: modulosPorId,
      arquivosPorId: arquivosPorId,
      arquivosPorModulo: arquivosPorModulo,
      usadoPor: usadoPor,
    );
  }

  static List<MapaArquiteturalArquivo> buscarArquivos(
    MapaArquiteturalDados dados,
    String termo, {
    String? moduloId,
  }) {
    final query = TextoUtils.normalizarParaBusca(termo.trim());
    if (query.isEmpty) return const [];
    final base = moduloId != null
        ? (dados.arquivosPorModulo[moduloId] ?? const <MapaArquiteturalArquivo>[])
        : dados.arquivos;

    final resultado = <MapaArquiteturalArquivo>[];
    for (final arq in base) {
      final alvo = TextoUtils.normalizarParaBusca(
        '${arq.id} ${arq.file} ${arq.name} ${arq.summary} ${arq.classes.join(' ')} ${arq.tables.join(' ')} ${arq.rotuloCamadaAtual}',
      );
      if (alvo.contains(query)) {
        resultado.add(arq);
      }
    }
    return resultado;
  }

  static String formatarNumeroMilhar(int valor) {
    final texto = valor.toString();
    final buffer = StringBuffer();
    for (var i = 0; i < texto.length; i++) {
      final posReversa = texto.length - i;
      buffer.write(texto[i]);
      if (posReversa > 1 && posReversa % 3 == 1) {
        buffer.write('.');
      }
    }
    return buffer.toString();
  }

  static String urlArquivoGitHub(MapaArquiteturalArquivo arquivo) {
    return '$urlBaseGitHub${arquivo.id}';
  }
}
