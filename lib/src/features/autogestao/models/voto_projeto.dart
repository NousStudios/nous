/// Registro histórico imutável de uma alteração anterior em um voto.
class HistoricoEdicaoVoto {
  final bool favoravelAnterior;
  final String justificativaAnterior;
  final bool eraPropostaAlternativa;
  final DateTime alteradoEm;

  const HistoricoEdicaoVoto({
    required this.favoravelAnterior,
    required this.justificativaAnterior,
    this.eraPropostaAlternativa = false,
    required this.alteradoEm,
  });

  HistoricoEdicaoVoto copyWith({
    bool? favoravelAnterior,
    String? justificativaAnterior,
    bool? eraPropostaAlternativa,
    DateTime? alteradoEm,
  }) {
    return HistoricoEdicaoVoto(
      favoravelAnterior: favoravelAnterior ?? this.favoravelAnterior,
      justificativaAnterior:
          justificativaAnterior ?? this.justificativaAnterior,
      eraPropostaAlternativa:
          eraPropostaAlternativa ?? this.eraPropostaAlternativa,
      alteradoEm: alteradoEm ?? this.alteradoEm,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'favoravelAnterior': favoravelAnterior,
      'justificativaAnterior': justificativaAnterior,
      'eraPropostaAlternativa': eraPropostaAlternativa,
      'alteradoEm': alteradoEm.toIso8601String(),
    };
  }

  factory HistoricoEdicaoVoto.fromJson(Map<String, dynamic> json) {
    return HistoricoEdicaoVoto(
      favoravelAnterior: json['favoravelAnterior'] as bool? ?? true,
      justificativaAnterior: json['justificativaAnterior'] as String? ?? '',
      eraPropostaAlternativa: json['eraPropostaAlternativa'] as bool? ?? false,
      alteradoEm:
          DateTime.tryParse(json['alteradoEm'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}

/// Voto nominal, público e obrigatoriamente justificado em um projeto comunitário.
class VotoProjeto {
  final String cpf;
  final String nome;
  final bool favoravel;
  final String justificativa;
  final bool ehPropostaAlternativa;
  final DateTime votadoEm;
  final DateTime atualizadoEm;
  final List<HistoricoEdicaoVoto> historico;

  const VotoProjeto({
    required this.cpf,
    this.nome = '',
    required this.favoravel,
    required this.justificativa,
    this.ehPropostaAlternativa = false,
    required this.votadoEm,
    required this.atualizadoEm,
    this.historico = const [],
  });

  bool get foiEditado => historico.isNotEmpty;

  VotoProjeto copyWith({
    String? cpf,
    String? nome,
    bool? favoravel,
    String? justificativa,
    bool? ehPropostaAlternativa,
    DateTime? votadoEm,
    DateTime? atualizadoEm,
    List<HistoricoEdicaoVoto>? historico,
  }) {
    return VotoProjeto(
      cpf: cpf ?? this.cpf,
      nome: nome ?? this.nome,
      favoravel: favoravel ?? this.favoravel,
      justificativa: justificativa ?? this.justificativa,
      ehPropostaAlternativa:
          ehPropostaAlternativa ?? this.ehPropostaAlternativa,
      votadoEm: votadoEm ?? this.votadoEm,
      atualizadoEm: atualizadoEm ?? this.atualizadoEm,
      historico: historico ?? this.historico,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'cpf': cpf,
      'nome': nome,
      'favoravel': favoravel,
      'justificativa': justificativa,
      'ehPropostaAlternativa': ehPropostaAlternativa,
      'votadoEm': votadoEm.toIso8601String(),
      'atualizadoEm': atualizadoEm.toIso8601String(),
      'historico': historico.map((h) => h.toJson()).toList(),
    };
  }

  factory VotoProjeto.fromJson(Map<String, dynamic> json) {
    return VotoProjeto(
      cpf: json['cpf'] as String? ?? '',
      nome: json['nome'] as String? ?? '',
      favoravel: json['favoravel'] as bool? ?? true,
      justificativa: json['justificativa'] as String? ?? '',
      ehPropostaAlternativa: json['ehPropostaAlternativa'] as bool? ?? false,
      votadoEm:
          DateTime.tryParse(json['votadoEm'] as String? ?? '') ??
          DateTime.now(),
      atualizadoEm:
          DateTime.tryParse(json['atualizadoEm'] as String? ?? '') ??
          DateTime.now(),
      historico: (json['historico'] as List<dynamic>? ?? const [])
          .whereType<Map>()
          .map((e) => HistoricoEdicaoVoto.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
    );
  }
}

/// Documento anexado a um projeto (orçamento PDF, planta, ata, etc.).
class DocumentoProjeto {
  final String nome;
  final String caminho;

  const DocumentoProjeto({
    required this.nome,
    required this.caminho,
  });

  DocumentoProjeto copyWith({
    String? nome,
    String? caminho,
  }) {
    return DocumentoProjeto(
      nome: nome ?? this.nome,
      caminho: caminho ?? this.caminho,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'nome': nome,
      'caminho': caminho,
    };
  }

  factory DocumentoProjeto.fromJson(Map<String, dynamic> json) {
    return DocumentoProjeto(
      nome: json['nome'] as String? ?? '',
      caminho: json['caminho'] as String? ?? '',
    );
  }
}

/// Registro de denúncia transparente sobre um projeto.
class DenunciaProjeto {
  final String cpfAutor;
  final String nomeAutor;
  final String motivo;
  final DateTime dataHora;

  const DenunciaProjeto({
    required this.cpfAutor,
    this.nomeAutor = '',
    required this.motivo,
    required this.dataHora,
  });

  DenunciaProjeto copyWith({
    String? cpfAutor,
    String? nomeAutor,
    String? motivo,
    DateTime? dataHora,
  }) {
    return DenunciaProjeto(
      cpfAutor: cpfAutor ?? this.cpfAutor,
      nomeAutor: nomeAutor ?? this.nomeAutor,
      motivo: motivo ?? this.motivo,
      dataHora: dataHora ?? this.dataHora,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'cpfAutor': cpfAutor,
      'nomeAutor': nomeAutor,
      'motivo': motivo,
      'dataHora': dataHora.toIso8601String(),
    };
  }

  factory DenunciaProjeto.fromJson(Map<String, dynamic> json) {
    return DenunciaProjeto(
      cpfAutor: json['cpfAutor'] as String? ?? '',
      nomeAutor: json['nomeAutor'] as String? ?? '',
      motivo: json['motivo'] as String? ?? '',
      dataHora:
          DateTime.tryParse(json['dataHora'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}
