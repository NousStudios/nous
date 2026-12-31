/// Modelos imutáveis do Mapa Arquitetural embutido no app Nous.
/// Espelha o JSON leve gerado por `D:\Nous\nous-mapa-visual\atualizar_mapa.ps1`
/// em `assets/mapa/mapa_arquitetural.json` (sem o código-fonte bruto).
class MapaArquiteturalSaude {
  final int saudaveis;
  final int atencao;
  final int acimaTeto;

  const MapaArquiteturalSaude({
    required this.saudaveis,
    required this.atencao,
    required this.acimaTeto,
  });

  factory MapaArquiteturalSaude.fromJson(Map<String, dynamic>? json) {
    final map = json ?? const {};
    return MapaArquiteturalSaude(
      saudaveis: (map['saudaveis'] as num?)?.toInt() ?? 0,
      atencao: (map['atencao'] as num?)?.toInt() ?? 0,
      acimaTeto: (map['acimaTeto'] as num?)?.toInt() ?? 0,
    );
  }
}

class MapaArquiteturalMeta {
  final String geradoEm;
  final String versao;
  final String sdkDart;
  final int totalModulos;
  final int totalFeatures;
  final int totalCore;
  final int totalArquivos;
  final int totalArquivosComMain;
  final int totalLinhas;
  final int totalLinhasComMain;
  final int totalConexoesModulos;
  final int totalConexoesArquivos;
  final int totalTabelasSqlite;
  final int totalEndpointsApi;
  final int totalEventosWs;
  final int totalArquivosTeste;
  final int totalCasosTeste;
  final int totalDepsDiretas;
  final int totalCurados;
  final MapaArquiteturalSaude saude;
  final Map<String, int> camadas;

  const MapaArquiteturalMeta({
    required this.geradoEm,
    required this.versao,
    required this.sdkDart,
    required this.totalModulos,
    required this.totalFeatures,
    required this.totalCore,
    required this.totalArquivos,
    required this.totalArquivosComMain,
    required this.totalLinhas,
    required this.totalLinhasComMain,
    required this.totalConexoesModulos,
    required this.totalConexoesArquivos,
    required this.totalTabelasSqlite,
    required this.totalEndpointsApi,
    required this.totalEventosWs,
    required this.totalArquivosTeste,
    required this.totalCasosTeste,
    required this.totalDepsDiretas,
    required this.totalCurados,
    required this.saude,
    required this.camadas,
  });

  factory MapaArquiteturalMeta.fromJson(Map<String, dynamic>? json) {
    final map = json ?? const {};
    final camadasRaw = map['camadas'] as Map<String, dynamic>? ?? const {};
    return MapaArquiteturalMeta(
      geradoEm: map['geradoEm']?.toString() ?? '',
      versao: map['versao']?.toString() ?? '',
      sdkDart: map['sdkDart']?.toString() ?? '',
      totalModulos: (map['totalModulos'] as num?)?.toInt() ?? 0,
      totalFeatures: (map['totalFeatures'] as num?)?.toInt() ?? 0,
      totalCore: (map['totalCore'] as num?)?.toInt() ?? 0,
      totalArquivos: (map['totalArquivos'] as num?)?.toInt() ?? 0,
      totalArquivosComMain: (map['totalArquivosComMain'] as num?)?.toInt() ?? 0,
      totalLinhas: (map['totalLinhas'] as num?)?.toInt() ?? 0,
      totalLinhasComMain: (map['totalLinhasComMain'] as num?)?.toInt() ?? 0,
      totalConexoesModulos: (map['totalConexoesModulos'] as num?)?.toInt() ?? 0,
      totalConexoesArquivos:
          (map['totalConexoesArquivos'] as num?)?.toInt() ?? 0,
      totalTabelasSqlite: (map['totalTabelasSqlite'] as num?)?.toInt() ?? 0,
      totalEndpointsApi: (map['totalEndpointsApi'] as num?)?.toInt() ?? 0,
      totalEventosWs: (map['totalEventosWs'] as num?)?.toInt() ?? 0,
      totalArquivosTeste: (map['totalArquivosTeste'] as num?)?.toInt() ?? 0,
      totalCasosTeste: (map['totalCasosTeste'] as num?)?.toInt() ?? 0,
      totalDepsDiretas: (map['totalDepsDiretas'] as num?)?.toInt() ?? 0,
      totalCurados: (map['totalCurados'] as num?)?.toInt() ?? 0,
      saude: MapaArquiteturalSaude.fromJson(
        map['saude'] as Map<String, dynamic>?,
      ),
      camadas: {
        for (final entry in camadasRaw.entries)
          entry.key: (entry.value as num?)?.toInt() ?? 0,
      },
    );
  }
}

class MapaArquiteturalModulo {
  final String id;
  final String name;
  final String label;
  final String group;
  final int files;
  final int lines;
  final String desc;
  final Map<String, int> layers;
  final Map<String, int> deps;

  const MapaArquiteturalModulo({
    required this.id,
    required this.name,
    required this.label,
    required this.group,
    required this.files,
    required this.lines,
    required this.desc,
    required this.layers,
    required this.deps,
  });

  bool get ehFeature => group == 'feature';

  factory MapaArquiteturalModulo.fromJson(Map<String, dynamic> json) {
    final layersRaw = json['layers'] as Map<String, dynamic>? ?? const {};
    final depsRaw = json['deps'] as Map<String, dynamic>? ?? const {};
    return MapaArquiteturalModulo(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      label: json['label']?.toString() ?? '',
      group: json['group']?.toString() ?? 'feature',
      files: (json['files'] as num?)?.toInt() ?? 0,
      lines: (json['lines'] as num?)?.toInt() ?? 0,
      desc: json['desc']?.toString() ?? '',
      layers: {
        for (final entry in layersRaw.entries)
          entry.key: (entry.value as num?)?.toInt() ?? 0,
      },
      deps: {
        for (final entry in depsRaw.entries)
          entry.key: (entry.value as num?)?.toInt() ?? 0,
      },
    );
  }
}

enum SaudeArquivoMapa { saudavel, atencao, acimaTeto }

class MapaArquiteturalArquivo {
  final String id;
  final String mod;
  final String name;
  final String file;
  final String sub;
  final String layer;
  final int lines;
  final List<String> deps;
  final String summary;
  final List<String> classes;
  final List<String> texts;
  final bool curated;
  final String techDoc;
  final List<String> methods;
  final List<String> tables;

  const MapaArquiteturalArquivo({
    required this.id,
    required this.mod,
    required this.name,
    required this.file,
    required this.sub,
    required this.layer,
    required this.lines,
    required this.deps,
    required this.summary,
    required this.classes,
    required this.texts,
    required this.curated,
    required this.techDoc,
    required this.methods,
    required this.tables,
  });

  SaudeArquivoMapa get saude {
    if (lines > 800) return SaudeArquivoMapa.acimaTeto;
    if (lines > 500) return SaudeArquivoMapa.atencao;
    return SaudeArquivoMapa.saudavel;
  }

  static String rotuloCamada(String layer) {
    switch (layer) {
      case 'views':
        return 'Telas';
      case 'widgets':
        return 'Componentes';
      case 'dialogs':
        return 'Diálogos';
      case 'state':
        return 'Estado';
      case 'services':
        return 'Serviços';
      case 'models':
        return 'Modelos';
      default:
        return 'Outros';
    }
  }

  String get rotuloCamadaAtual => rotuloCamada(layer);

  factory MapaArquiteturalArquivo.fromJson(Map<String, dynamic> json) {
    List<String> lerLista(dynamic valor) {
      if (valor is List) {
        return valor.map((e) => e.toString()).toList(growable: false);
      }
      return const [];
    }

    return MapaArquiteturalArquivo(
      id: json['id']?.toString() ?? '',
      mod: json['mod']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      file: json['file']?.toString() ?? '',
      sub: json['sub']?.toString() ?? '',
      layer: json['layer']?.toString() ?? 'outros',
      lines: (json['lines'] as num?)?.toInt() ?? 0,
      deps: lerLista(json['deps']),
      summary: json['summary']?.toString() ?? '',
      classes: lerLista(json['classes']),
      texts: lerLista(json['texts']),
      curated: json['curated'] == true,
      techDoc: json['techDoc']?.toString() ?? '',
      methods: lerLista(json['methods']),
      tables: lerLista(json['tables']),
    );
  }
}

class MapaArquiteturalDados {
  final MapaArquiteturalMeta meta;
  final List<MapaArquiteturalModulo> modulos;
  final List<MapaArquiteturalArquivo> arquivos;
  final Map<String, MapaArquiteturalModulo> modulosPorId;
  final Map<String, MapaArquiteturalArquivo> arquivosPorId;
  final Map<String, List<MapaArquiteturalArquivo>> arquivosPorModulo;
  final Map<String, List<String>> usadoPor;

  const MapaArquiteturalDados({
    required this.meta,
    required this.modulos,
    required this.arquivos,
    required this.modulosPorId,
    required this.arquivosPorId,
    required this.arquivosPorModulo,
    required this.usadoPor,
  });
}
