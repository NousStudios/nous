import 'dart:convert';

enum CategoriaRegistroIdentidade {
  saude,
  patrimonio,
  juridico,
  documento,
}

enum CamadaVisibilidadeIdentidade {
  publico,
  emergencia,
  privadoAutorizado,
}

/// Registro modular da Identidade Soberana do Cidadão ligado ao CPF.
///
/// Mantém históricos de saúde, patrimônio, registros jurídicos e documentos
/// fora do JSON principal de `UsuarioNous`, com suporte a assinatura Ed25519
/// do emissor e controle granular de visibilidade.
class RegistroIdentidade {
  final String id;
  final String cpf;
  final CategoriaRegistroIdentidade categoria;
  final String titulo;
  final String descricao;
  final Map<String, dynamic> dadosJson;
  final bool autodeclarado;
  final String emissorCpf;
  final String emissorNome;
  final String emissorChavePublica;
  final String assinaturaEmissor;
  final CamadaVisibilidadeIdentidade camadaVisibilidade;
  final String criadoEm;
  final String atualizadaEm;
  final bool excluido;

  const RegistroIdentidade({
    required this.id,
    required this.cpf,
    required this.categoria,
    required this.titulo,
    this.descricao = '',
    this.dadosJson = const {},
    this.autodeclarado = true,
    this.emissorCpf = '',
    this.emissorNome = '',
    this.emissorChavePublica = '',
    this.assinaturaEmissor = '',
    this.camadaVisibilidade = CamadaVisibilidadeIdentidade.privadoAutorizado,
    this.criadoEm = '',
    this.atualizadaEm = '',
    this.excluido = false,
  });

  /// Carga canônica utilizada na assinatura e verificação Ed25519.
  String get cargaAssinavel =>
      '$id|$cpf|${categoria.name}|$titulo|$descricao|${jsonEncode(dadosJson)}|$emissorCpf|$criadoEm';

  bool get possuiAssinatura =>
      assinaturaEmissor.trim().isNotEmpty &&
      emissorChavePublica.trim().isNotEmpty;

  /// Verifica se um visualizador tem permissão para ler este registro.
  bool podeVisualizar({
    required String? cpfVisualizador,
    List<String> cpfsAutorizados = const [],
  }) {
    if (excluido) return false;
    final normDono = cpf.replaceAll(RegExp(r'\D'), '');
    final normVis = (cpfVisualizador ?? '').replaceAll(RegExp(r'\D'), '');
    final normEmissor = emissorCpf.replaceAll(RegExp(r'\D'), '');

    if (normVis.isNotEmpty && (normVis == normDono || normVis == normEmissor)) {
      return true;
    }

    switch (camadaVisibilidade) {
      case CamadaVisibilidadeIdentidade.publico:
      case CamadaVisibilidadeIdentidade.emergencia:
        return true;
      case CamadaVisibilidadeIdentidade.privadoAutorizado:
        if (normVis.isEmpty) return false;
        return cpfsAutorizados
            .map((e) => e.replaceAll(RegExp(r'\D'), ''))
            .contains(normVis);
    }
  }

  RegistroIdentidade copyWith({
    String? id,
    String? cpf,
    CategoriaRegistroIdentidade? categoria,
    String? titulo,
    String? descricao,
    Map<String, dynamic>? dadosJson,
    bool? autodeclarado,
    String? emissorCpf,
    String? emissorNome,
    String? emissorChavePublica,
    String? assinaturaEmissor,
    CamadaVisibilidadeIdentidade? camadaVisibilidade,
    String? criadoEm,
    String? atualizadaEm,
    bool? excluido,
  }) {
    return RegistroIdentidade(
      id: id ?? this.id,
      cpf: cpf ?? this.cpf,
      categoria: categoria ?? this.categoria,
      titulo: titulo ?? this.titulo,
      descricao: descricao ?? this.descricao,
      dadosJson: dadosJson ?? this.dadosJson,
      autodeclarado: autodeclarado ?? this.autodeclarado,
      emissorCpf: emissorCpf ?? this.emissorCpf,
      emissorNome: emissorNome ?? this.emissorNome,
      emissorChavePublica: emissorChavePublica ?? this.emissorChavePublica,
      assinaturaEmissor: assinaturaEmissor ?? this.assinaturaEmissor,
      camadaVisibilidade: camadaVisibilidade ?? this.camadaVisibilidade,
      criadoEm: criadoEm ?? this.criadoEm,
      atualizadaEm: atualizadaEm ?? this.atualizadaEm,
      excluido: excluido ?? this.excluido,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'cpf': cpf,
      'categoria': categoria.name,
      'titulo': titulo,
      'descricao': descricao,
      'dadosJson': dadosJson,
      'autodeclarado': autodeclarado,
      'emissorCpf': emissorCpf,
      'emissorNome': emissorNome,
      'emissorChavePublica': emissorChavePublica,
      'assinaturaEmissor': assinaturaEmissor,
      'camadaVisibilidade': camadaVisibilidade.name,
      'criadoEm': criadoEm,
      'atualizadaEm': atualizadaEm,
      'excluido': excluido,
    };
  }

  factory RegistroIdentidade.fromJson(Map<String, dynamic> json) {
    final catNome = json['categoria']?.toString() ?? '';
    final visNome = json['camadaVisibilidade']?.toString() ?? '';
    final dadosBrutos = json['dadosJson'];
    return RegistroIdentidade(
      id: json['id']?.toString() ?? '',
      cpf: json['cpf']?.toString() ?? '',
      categoria: CategoriaRegistroIdentidade.values.firstWhere(
        (c) => c.name == catNome,
        orElse: () => CategoriaRegistroIdentidade.documento,
      ),
      titulo: json['titulo']?.toString() ?? '',
      descricao: json['descricao']?.toString() ?? '',
      dadosJson: dadosBrutos is Map
          ? Map<String, dynamic>.from(dadosBrutos)
          : const {},
      autodeclarado: json['autodeclarado'] != false,
      emissorCpf: json['emissorCpf']?.toString() ?? '',
      emissorNome: json['emissorNome']?.toString() ?? '',
      emissorChavePublica: json['emissorChavePublica']?.toString() ?? '',
      assinaturaEmissor: json['assinaturaEmissor']?.toString() ?? '',
      camadaVisibilidade: CamadaVisibilidadeIdentidade.values.firstWhere(
        (v) => v.name == visNome,
        orElse: () => CamadaVisibilidadeIdentidade.privadoAutorizado,
      ),
      criadoEm: json['criadoEm']?.toString() ?? '',
      atualizadaEm: json['atualizadaEm']?.toString() ?? '',
      excluido: json['excluido'] == true,
    );
  }

  /// Mescla duas versões preservando exclusão lógica de forma monotônica.
  RegistroIdentidade mesclarCom(RegistroIdentidade outro) {
    final dtLocal = DateTime.tryParse(atualizadaEm);
    final dtOutro = DateTime.tryParse(outro.atualizadaEm);
    final usarOutro = dtOutro != null &&
        (dtLocal == null || dtOutro.isAfter(dtLocal));
    final base = usarOutro ? outro : this;
    return base.copyWith(excluido: excluido || outro.excluido);
  }
}
