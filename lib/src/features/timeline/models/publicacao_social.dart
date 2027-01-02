enum TipoFeedSocial {
  fotos,
  videos,
  documentos,
  livros,
  musicas,
  escritos,
  republicacoes,
  interacoes,
  cargos,
  salvos,
  likes,
  deslikes,
  denuncias,
}

/// Nível de visibilidade de uma publicação social.
enum VisibilidadePublicacao {
  publica,
  somenteSeguidores,
  privada,
}

extension VisibilidadePublicacaoExt on VisibilidadePublicacao {
  String get rotulo => switch (this) {
        VisibilidadePublicacao.publica => 'Pública',
        VisibilidadePublicacao.somenteSeguidores => 'Seguidores',
        VisibilidadePublicacao.privada => 'Somente eu',
      };

  String get descricao => switch (this) {
        VisibilidadePublicacao.publica =>
          'Qualquer pessoa no Nous pode ver esta publicação.',
        VisibilidadePublicacao.somenteSeguidores =>
          'Apenas você, colaboradores e quem segue você.',
        VisibilidadePublicacao.privada =>
          'Fica só com você neste aparelho e nunca é enviada a outras contas.',
      };

  String get textoBotaoPublicar => switch (this) {
        VisibilidadePublicacao.publica => 'Publicar (Pública)',
        VisibilidadePublicacao.somenteSeguidores => 'Publicar (Seguidores)',
        VisibilidadePublicacao.privada => 'Salvar (Somente eu)',
      };
}

enum PadraoExibicaoMidia {
  original,
  quadrado1x1,
  retrato4x5,
  paisagem16x9,
  vertical9x16,
  mosaico,
  personalizado,
}

class MidiaPublicacao {
  final String caminhoRelativo;
  final String nomeArquivo;
  final String mimeTipo;
  final int tamanhoBytes;
  final int largura;
  final int altura;
  final int duracaoSegundos;
  final double alinhamentoX;
  final double alinhamentoY;
  final double escalaZoom;

  const MidiaPublicacao({
    required this.caminhoRelativo,
    this.nomeArquivo = '',
    this.mimeTipo = '',
    this.tamanhoBytes = 0,
    this.largura = 0,
    this.altura = 0,
    this.duracaoSegundos = 0,
    this.alinhamentoX = 0.0,
    this.alinhamentoY = 0.0,
    this.escalaZoom = 1.0,
  });

  MidiaPublicacao copyWith({
    String? caminhoRelativo,
    String? nomeArquivo,
    String? mimeTipo,
    int? tamanhoBytes,
    int? largura,
    int? altura,
    int? duracaoSegundos,
    double? alinhamentoX,
    double? alinhamentoY,
    double? escalaZoom,
  }) {
    return MidiaPublicacao(
      caminhoRelativo: caminhoRelativo ?? this.caminhoRelativo,
      nomeArquivo: nomeArquivo ?? this.nomeArquivo,
      mimeTipo: mimeTipo ?? this.mimeTipo,
      tamanhoBytes: tamanhoBytes ?? this.tamanhoBytes,
      largura: largura ?? this.largura,
      altura: altura ?? this.altura,
      duracaoSegundos: duracaoSegundos ?? this.duracaoSegundos,
      alinhamentoX: alinhamentoX ?? this.alinhamentoX,
      alinhamentoY: alinhamentoY ?? this.alinhamentoY,
      escalaZoom: escalaZoom ?? this.escalaZoom,
    );
  }

  Map<String, dynamic> toJson() => {
        'caminhoRelativo': caminhoRelativo,
        'nomeArquivo': nomeArquivo,
        'mimeTipo': mimeTipo,
        'tamanhoBytes': tamanhoBytes,
        'largura': largura,
        'altura': altura,
        'duracaoSegundos': duracaoSegundos,
        'alinhamentoX': alinhamentoX,
        'alinhamentoY': alinhamentoY,
        'escalaZoom': escalaZoom,
      };

  factory MidiaPublicacao.fromJson(Map<String, dynamic> json) {
    return MidiaPublicacao(
      caminhoRelativo: json['caminhoRelativo'] as String? ?? '',
      nomeArquivo: json['nomeArquivo'] as String? ?? '',
      mimeTipo: json['mimeTipo'] as String? ?? '',
      tamanhoBytes: (json['tamanhoBytes'] as num?)?.toInt() ?? 0,
      largura: (json['largura'] as num?)?.toInt() ?? 0,
      altura: (json['altura'] as num?)?.toInt() ?? 0,
      duracaoSegundos: (json['duracaoSegundos'] as num?)?.toInt() ?? 0,
      alinhamentoX: (json['alinhamentoX'] as num?)?.toDouble() ?? 0.0,
      alinhamentoY: (json['alinhamentoY'] as num?)?.toDouble() ?? 0.0,
      escalaZoom: (json['escalaZoom'] as num?)?.toDouble() ?? 1.0,
    );
  }
}

class PublicacaoSocial {
  final String id;
  final String autorCpf;
  final String autorNome;
  final String autorFoto;
  final List<String> coautoresCpfs;
  final List<String> coautoresPendentesCpfs;
  final TipoFeedSocial tipo;
  final String texto;
  final List<MidiaPublicacao> midias;
  final PadraoExibicaoMidia padraoExibicao;
  final double? proporcaoCustom;
  final int colunasMosaico;
  final bool permitirDownload;
  final String publicacaoOriginalId;
  final double alinhamentoX;
  final double alinhamentoY;
  final double escalaZoom;
  final List<String> tags;
  final String lojaIdTag;
  final String itemLojaIdTag;
  final String itemLojaNomeTag;
  final String itemLojaPrecoTag;
  final DateTime criadaEm;
  final DateTime atualizadaEm;
  final bool excluida;
  final bool arquivada;
  final bool fixada;
  final bool somenteSeguidores;
  final VisibilidadePublicacao visibilidade;
  final int ordemManual;
  final int visualizacoes;
  final Map<String, int> visualizacoesPorOrigem;
  final int tempoMedioVisualizacaoSegundos;
  final String capaCaminho;
  final String cifraLetra;
  final String entidadeCompartilhadaTipo;
  final String entidadeCompartilhadaId;
  final List<String> visualizadoresCpfs;
  final Map<String, int> tempoPorVisualizador;

  const PublicacaoSocial({
    required this.id,
    required this.autorCpf,
    this.autorNome = '',
    this.autorFoto = '',
    this.coautoresCpfs = const [],
    this.coautoresPendentesCpfs = const [],
    required this.tipo,
    this.texto = '',
    this.midias = const [],
    this.padraoExibicao = PadraoExibicaoMidia.original,
    this.proporcaoCustom,
    this.colunasMosaico = 3,
    this.permitirDownload = true,
    this.publicacaoOriginalId = '',
    this.alinhamentoX = 0.0,
    this.alinhamentoY = 0.0,
    this.escalaZoom = 1.0,
    this.tags = const [],
    this.lojaIdTag = '',
    this.itemLojaIdTag = '',
    this.itemLojaNomeTag = '',
    this.itemLojaPrecoTag = '',
    required this.criadaEm,
    required this.atualizadaEm,
    this.excluida = false,
    this.arquivada = false,
    this.fixada = false,
    this.somenteSeguidores = false,
    this.visibilidade = VisibilidadePublicacao.publica,
    this.ordemManual = 0,
    this.visualizacoes = 0,
    this.visualizacoesPorOrigem = const {},
    this.tempoMedioVisualizacaoSegundos = 0,
    this.capaCaminho = '',
    this.cifraLetra = '',
    this.entidadeCompartilhadaTipo = '',
    this.entidadeCompartilhadaId = '',
    this.visualizadoresCpfs = const [],
    this.tempoPorVisualizador = const {},
  });

  /// Extrai #tags normalizadas (minúsculas, sem '#') de um texto.
  static List<String> extrairTags(String texto) {
    final regex = RegExp(r'#([\p{L}\p{N}_]+)', unicode: true);
    return regex
        .allMatches(texto)
        .map((m) => (m.group(1) ?? '').toLowerCase())
        .where((t) => t.isNotEmpty)
        .toSet()
        .toList();
  }

  /// Extrai @menções normalizadas (minúsculas, sem '@') de um texto.
  static List<String> extrairMencoes(String texto) {
    final regex = RegExp(r'@([a-zA-Z0-9._]+)');
    return regex
        .allMatches(texto)
        .map((m) => (m.group(1) ?? '').toLowerCase())
        .where((t) => t.isNotEmpty)
        .toSet()
        .toList();
  }

  /// Retorna a lista de CPFs únicos e normalizados que visualizaram esta publicação.
  List<String> get visualizadoresUnicosCpfs => visualizadoresCpfs
      .map((c) => c.replaceAll(RegExp(r'\D'), ''))
      .where((c) => c.isNotEmpty)
      .toSet()
      .toList();

  /// Total de visualizações únicas (1 por usuário identificado).
  int get totalVisualizacoesUnicas => visualizadoresUnicosCpfs.length;

  /// Visibilidade efetiva, mantendo compatibilidade com o campo legado
  /// [somenteSeguidores].
  VisibilidadePublicacao get visibilidadeEfetiva {
    if (visibilidade == VisibilidadePublicacao.privada) {
      return VisibilidadePublicacao.privada;
    }
    if (visibilidade == VisibilidadePublicacao.somenteSeguidores ||
        somenteSeguidores) {
      return VisibilidadePublicacao.somenteSeguidores;
    }
    return VisibilidadePublicacao.publica;
  }

  bool get ehPrivada => visibilidadeEfetiva == VisibilidadePublicacao.privada;

  bool get ehPublica => visibilidadeEfetiva == VisibilidadePublicacao.publica;

  /// Verifica se esta publicação pode ser exibida para [cpfVisualizador].
  bool visivelPara(
    String? cpfVisualizador, {
    Iterable<String> seguindoCpfs = const [],
  }) {
    final vis = visibilidadeEfetiva;
    if (vis == VisibilidadePublicacao.publica) return true;
    final norm = (cpfVisualizador ?? '').replaceAll(RegExp(r'\D'), '');
    if (norm.isEmpty) return false;
    final autorNorm = autorCpf.replaceAll(RegExp(r'\D'), '');
    if (norm == autorNorm) return true;
    if (vis == VisibilidadePublicacao.privada) return false;
    if (coautoresCpfs.any((c) => c.replaceAll(RegExp(r'\D'), '') == norm)) {
      return true;
    }
    return seguindoCpfs
        .any((c) => c.replaceAll(RegExp(r'\D'), '') == autorNorm);
  }

  double? get aspectRatioEfetivo {
    switch (padraoExibicao) {
      case PadraoExibicaoMidia.quadrado1x1:
        return 1.0;
      case PadraoExibicaoMidia.retrato4x5:
        return 4 / 5;
      case PadraoExibicaoMidia.paisagem16x9:
        return 16 / 9;
      case PadraoExibicaoMidia.vertical9x16:
        return 9 / 16;
      case PadraoExibicaoMidia.personalizado:
        return (proporcaoCustom != null && proporcaoCustom! > 0.1)
            ? proporcaoCustom
            : null;
      case PadraoExibicaoMidia.original:
      case PadraoExibicaoMidia.mosaico:
        return null;
    }
  }

  PublicacaoSocial copyWith({
    String? id,
    String? autorCpf,
    String? autorNome,
    String? autorFoto,
    List<String>? coautoresCpfs,
    List<String>? coautoresPendentesCpfs,
    TipoFeedSocial? tipo,
    String? texto,
    List<MidiaPublicacao>? midias,
    PadraoExibicaoMidia? padraoExibicao,
    double? proporcaoCustom,
    int? colunasMosaico,
    bool? permitirDownload,
    String? publicacaoOriginalId,
    double? alinhamentoX,
    double? alinhamentoY,
    double? escalaZoom,
    List<String>? tags,
    String? lojaIdTag,
    String? itemLojaIdTag,
    String? itemLojaNomeTag,
    String? itemLojaPrecoTag,
    DateTime? criadaEm,
    DateTime? atualizadaEm,
    bool? excluida,
    bool? arquivada,
    bool? fixada,
    bool? somenteSeguidores,
    VisibilidadePublicacao? visibilidade,
    int? ordemManual,
    int? visualizacoes,
    Map<String, int>? visualizacoesPorOrigem,
    int? tempoMedioVisualizacaoSegundos,
    String? capaCaminho,
    String? cifraLetra,
    String? entidadeCompartilhadaTipo,
    String? entidadeCompartilhadaId,
    List<String>? visualizadoresCpfs,
    Map<String, int>? tempoPorVisualizador,
  }) {
    final VisibilidadePublicacao visResolvida;
    final bool somenteSegResolvido;
    if (visibilidade != null) {
      visResolvida = visibilidade;
      somenteSegResolvido =
          visibilidade == VisibilidadePublicacao.somenteSeguidores;
    } else if (somenteSeguidores != null) {
      somenteSegResolvido = somenteSeguidores;
      visResolvida = somenteSeguidores
          ? VisibilidadePublicacao.somenteSeguidores
          : (this.visibilidade == VisibilidadePublicacao.privada
              ? VisibilidadePublicacao.privada
              : VisibilidadePublicacao.publica);
    } else {
      visResolvida = this.visibilidade;
      somenteSegResolvido = this.somenteSeguidores;
    }
    return PublicacaoSocial(
      id: id ?? this.id,
      autorCpf: autorCpf ?? this.autorCpf,
      autorNome: autorNome ?? this.autorNome,
      autorFoto: autorFoto ?? this.autorFoto,
      coautoresCpfs: coautoresCpfs ?? this.coautoresCpfs,
      coautoresPendentesCpfs:
          coautoresPendentesCpfs ?? this.coautoresPendentesCpfs,
      tipo: tipo ?? this.tipo,
      texto: texto ?? this.texto,
      midias: midias ?? this.midias,
      padraoExibicao: padraoExibicao ?? this.padraoExibicao,
      proporcaoCustom: proporcaoCustom ?? this.proporcaoCustom,
      colunasMosaico: colunasMosaico ?? this.colunasMosaico,
      permitirDownload: permitirDownload ?? this.permitirDownload,
      publicacaoOriginalId: publicacaoOriginalId ?? this.publicacaoOriginalId,
      alinhamentoX: alinhamentoX ?? this.alinhamentoX,
      alinhamentoY: alinhamentoY ?? this.alinhamentoY,
      escalaZoom: escalaZoom ?? this.escalaZoom,
      tags: tags ?? this.tags,
      lojaIdTag: lojaIdTag ?? this.lojaIdTag,
      itemLojaIdTag: itemLojaIdTag ?? this.itemLojaIdTag,
      itemLojaNomeTag: itemLojaNomeTag ?? this.itemLojaNomeTag,
      itemLojaPrecoTag: itemLojaPrecoTag ?? this.itemLojaPrecoTag,
      criadaEm: criadaEm ?? this.criadaEm,
      atualizadaEm: atualizadaEm ?? this.atualizadaEm,
      excluida: excluida ?? this.excluida,
      arquivada: arquivada ?? this.arquivada,
      fixada: fixada ?? this.fixada,
      somenteSeguidores: somenteSegResolvido,
      visibilidade: visResolvida,
      ordemManual: ordemManual ?? this.ordemManual,
      visualizacoes: visualizacoes ?? this.visualizacoes,
      visualizacoesPorOrigem:
          visualizacoesPorOrigem ?? this.visualizacoesPorOrigem,
      tempoMedioVisualizacaoSegundos:
          tempoMedioVisualizacaoSegundos ?? this.tempoMedioVisualizacaoSegundos,
      capaCaminho: capaCaminho ?? this.capaCaminho,
      cifraLetra: cifraLetra ?? this.cifraLetra,
      entidadeCompartilhadaTipo:
          entidadeCompartilhadaTipo ?? this.entidadeCompartilhadaTipo,
      entidadeCompartilhadaId:
          entidadeCompartilhadaId ?? this.entidadeCompartilhadaId,
      visualizadoresCpfs: visualizadoresCpfs ?? this.visualizadoresCpfs,
      tempoPorVisualizador: tempoPorVisualizador ?? this.tempoPorVisualizador,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'autorCpf': autorCpf,
        'autorNome': autorNome,
        'autorFoto': autorFoto,
        'coautoresCpfs': coautoresCpfs,
        'coautoresPendentesCpfs': coautoresPendentesCpfs,
        'tipo': tipo.name,
        'texto': texto,
        'midias': midias.map((m) => m.toJson()).toList(),
        'padraoExibicao': padraoExibicao.name,
        'proporcaoCustom': proporcaoCustom,
        'colunasMosaico': colunasMosaico,
        'permitirDownload': permitirDownload,
        'publicacaoOriginalId': publicacaoOriginalId,
        'alinhamentoX': alinhamentoX,
        'alinhamentoY': alinhamentoY,
        'escalaZoom': escalaZoom,
        'tags': tags,
        'lojaIdTag': lojaIdTag,
        'itemLojaIdTag': itemLojaIdTag,
        'itemLojaNomeTag': itemLojaNomeTag,
        'itemLojaPrecoTag': itemLojaPrecoTag,
        'criadaEm': criadaEm.toIso8601String(),
        'atualizadaEm': atualizadaEm.toIso8601String(),
        'excluida': excluida,
        'arquivada': arquivada,
        'fixada': fixada,
        'somenteSeguidores':
            visibilidadeEfetiva == VisibilidadePublicacao.somenteSeguidores,
        'visibilidade': visibilidadeEfetiva.name,
        'ordemManual': ordemManual,
        'visualizacoes': visualizacoes,
        'visualizacoesPorOrigem': visualizacoesPorOrigem,
        'tempoMedioVisualizacaoSegundos': tempoMedioVisualizacaoSegundos,
        'capaCaminho': capaCaminho,
        'cifraLetra': cifraLetra,
        'entidadeCompartilhadaTipo': entidadeCompartilhadaTipo,
        'entidadeCompartilhadaId': entidadeCompartilhadaId,
        'visualizadoresCpfs': visualizadoresCpfs,
        'tempoPorVisualizador': tempoPorVisualizador,
      };

  factory PublicacaoSocial.fromJson(Map<String, dynamic> json) {
    final agora = DateTime.now();
    final legadoSomenteSeg = json['somenteSeguidores'] == true ||
        json['somenteSeguidores'] == 1;
    final visRaw = (json['visibilidade'] as String? ?? '').trim();
    final visResolvida = visRaw.isNotEmpty
        ? VisibilidadePublicacao.values.firstWhere(
            (e) => e.name == visRaw,
            orElse: () => legadoSomenteSeg
                ? VisibilidadePublicacao.somenteSeguidores
                : VisibilidadePublicacao.publica,
          )
        : (legadoSomenteSeg
            ? VisibilidadePublicacao.somenteSeguidores
            : VisibilidadePublicacao.publica);
    return PublicacaoSocial(
      id: json['id'] as String? ?? '',
      autorCpf: json['autorCpf'] as String? ?? '',
      autorNome: json['autorNome'] as String? ?? '',
      autorFoto: json['autorFoto'] as String? ?? '',
      coautoresCpfs: (json['coautoresCpfs'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .where((e) => e.isNotEmpty)
          .toList(),
      coautoresPendentesCpfs:
          (json['coautoresPendentesCpfs'] as List<dynamic>? ?? const [])
              .map((e) => e.toString())
              .where((e) => e.isNotEmpty)
              .toList(),
      tipo: TipoFeedSocial.values.firstWhere(
        (e) => e.name == json['tipo'],
        orElse: () => TipoFeedSocial.fotos,
      ),
      texto: json['texto'] as String? ?? '',
      midias: (json['midias'] as List<dynamic>? ?? const [])
          .whereType<Map>()
          .map((m) => MidiaPublicacao.fromJson(Map<String, dynamic>.from(m)))
          .toList(),
      padraoExibicao: PadraoExibicaoMidia.values.firstWhere(
        (e) => e.name == json['padraoExibicao'],
        orElse: () => PadraoExibicaoMidia.original,
      ),
      proporcaoCustom: (json['proporcaoCustom'] as num?)?.toDouble(),
      colunasMosaico: (json['colunasMosaico'] as num?)?.toInt() ?? 3,
      permitirDownload: json['permitirDownload'] as bool? ?? true,
      publicacaoOriginalId: json['publicacaoOriginalId'] as String? ?? '',
      alinhamentoX: (json['alinhamentoX'] as num?)?.toDouble() ?? 0.0,
      alinhamentoY: (json['alinhamentoY'] as num?)?.toDouble() ?? 0.0,
      escalaZoom: (json['escalaZoom'] as num?)?.toDouble() ?? 1.0,
      tags: (json['tags'] as List<dynamic>? ?? const [])
          .map((e) => e.toString().toLowerCase())
          .where((e) => e.isNotEmpty)
          .toList(),
      lojaIdTag: json['lojaIdTag'] as String? ?? '',
      itemLojaIdTag: json['itemLojaIdTag'] as String? ?? '',
      itemLojaNomeTag: json['itemLojaNomeTag'] as String? ?? '',
      itemLojaPrecoTag: json['itemLojaPrecoTag'] as String? ?? '',
      criadaEm: DateTime.tryParse(json['criadaEm'] as String? ?? '') ?? agora,
      atualizadaEm:
          DateTime.tryParse(json['atualizadaEm'] as String? ?? '') ?? agora,
      excluida: json['excluida'] == true || json['excluida'] == 1,
      arquivada: json['arquivada'] == true || json['arquivada'] == 1,
      fixada: json['fixada'] == true || json['fixada'] == 1,
      somenteSeguidores:
          visResolvida == VisibilidadePublicacao.somenteSeguidores,
      visibilidade: visResolvida,
      ordemManual: (json['ordemManual'] as num?)?.toInt() ?? 0,
      visualizacoes: (json['visualizacoes'] as num?)?.toInt() ?? 0,
      visualizacoesPorOrigem:
          (json['visualizacoesPorOrigem'] as Map<dynamic, dynamic>? ?? const {})
              .map((k, v) => MapEntry(k.toString(), (v as num?)?.toInt() ?? 0)),
      tempoMedioVisualizacaoSegundos:
          (json['tempoMedioVisualizacaoSegundos'] as num?)?.toInt() ?? 0,
      capaCaminho: json['capaCaminho'] as String? ?? '',
      cifraLetra: json['cifraLetra'] as String? ?? '',
      entidadeCompartilhadaTipo:
          json['entidadeCompartilhadaTipo'] as String? ?? '',
      entidadeCompartilhadaId:
          json['entidadeCompartilhadaId'] as String? ?? '',
      visualizadoresCpfs:
          (json['visualizadoresCpfs'] as List<dynamic>? ?? const [])
              .map((e) => e.toString())
              .where((e) => e.isNotEmpty)
              .toList(),
      tempoPorVisualizador:
          (json['tempoPorVisualizador'] as Map<dynamic, dynamic>? ?? const {})
              .map((k, v) => MapEntry(k.toString(), (v as num?)?.toInt() ?? 0)),
    );
  }
}
