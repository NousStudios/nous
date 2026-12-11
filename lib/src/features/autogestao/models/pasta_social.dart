import 'package:nous/src/features/autogestao/models/movimento_orcamento_social.dart';
import 'package:nous/src/features/autogestao/models/voto_projeto.dart';

enum NivelPastaSocial {
  mundo,
  pais,
  estado,
  municipio,
  bairro,
  comunitaria,
}

extension NivelPastaSocialExt on NivelPastaSocial {
  String get rotulo {
    switch (this) {
      case NivelPastaSocial.mundo:
        return 'Mundo';
      case NivelPastaSocial.pais:
        return 'País';
      case NivelPastaSocial.estado:
        return 'Estado';
      case NivelPastaSocial.municipio:
        return 'Município';
      case NivelPastaSocial.bairro:
        return 'Bairro';
      case NivelPastaSocial.comunitaria:
        return 'Comunitária';
    }
  }
}

/// Comentário público em uma Pasta Social (pastas não têm votação +/- interna).
class ComentarioPastaSocial {
  final String id;
  final String autorCpf;
  final String autorNome;
  final String texto;
  final DateTime dataHora;

  const ComentarioPastaSocial({
    required this.id,
    required this.autorCpf,
    this.autorNome = '',
    required this.texto,
    required this.dataHora,
  });

  ComentarioPastaSocial copyWith({
    String? id,
    String? autorCpf,
    String? autorNome,
    String? texto,
    DateTime? dataHora,
  }) {
    return ComentarioPastaSocial(
      id: id ?? this.id,
      autorCpf: autorCpf ?? this.autorCpf,
      autorNome: autorNome ?? this.autorNome,
      texto: texto ?? this.texto,
      dataHora: dataHora ?? this.dataHora,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'autorCpf': autorCpf,
      'autorNome': autorNome,
      'texto': texto,
      'dataHora': dataHora.toIso8601String(),
    };
  }

  factory ComentarioPastaSocial.fromJson(Map<String, dynamic> json) {
    return ComentarioPastaSocial(
      id: json['id'] as String? ?? '',
      autorCpf: json['autorCpf'] as String? ?? '',
      autorNome: json['autorNome'] as String? ?? '',
      texto: json['texto'] as String? ?? '',
      dataHora:
          DateTime.tryParse(json['dataHora'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}

/// Pasta de Gestão Social: funciona como entidade coletiva com saldo público
/// transparente, histórico, mídias, comentários e membros.
class PastaSocial {
  final String id;
  final String nome;
  final NivelPastaSocial nivel;
  final String descricao;
  final String caminhoFoto;
  final String criadorCpf;
  final String criadorNome;
  final List<String> membrosCpfs;
  final double saldoPublico;
  final List<MovimentoOrcamentoSocial> movimentos;
  final List<String> galeria;
  final List<ComentarioPastaSocial> comentarios;
  final List<DenunciaProjeto> denuncias;
  final int compartilhamentos;
  final bool exclusaoPendente;
  final DateTime? exclusaoSolicitadaEm;
  final List<String> pendentesExclusaoCpfs;
  final List<String> aprovacoesExclusaoCpfs;
  final bool ehPadraoSistema;
  final bool excluida;
  final DateTime criadaEm;
  final DateTime atualizadaEm;

  const PastaSocial({
    required this.id,
    required this.nome,
    this.nivel = NivelPastaSocial.comunitaria,
    this.descricao = '',
    this.caminhoFoto = '',
    this.criadorCpf = '',
    this.criadorNome = '',
    this.membrosCpfs = const [],
    this.saldoPublico = 0.0,
    this.movimentos = const [],
    this.galeria = const [],
    this.comentarios = const [],
    this.denuncias = const [],
    this.compartilhamentos = 0,
    this.exclusaoPendente = false,
    this.exclusaoSolicitadaEm,
    this.pendentesExclusaoCpfs = const [],
    this.aprovacoesExclusaoCpfs = const [],
    this.ehPadraoSistema = false,
    this.excluida = false,
    required this.criadaEm,
    required this.atualizadaEm,
  });

  bool contemMembro(String cpf) {
    final limpo = cpf.replaceAll(RegExp(r'\D'), '');
    if (limpo.isEmpty) return false;
    return membrosCpfs.any((m) => m.replaceAll(RegExp(r'\D'), '') == limpo);
  }

  bool ehCriador(String cpf) {
    final limpo = cpf.replaceAll(RegExp(r'\D'), '');
    if (limpo.isEmpty) return false;
    return criadorCpf.replaceAll(RegExp(r'\D'), '') == limpo;
  }

  PastaSocial copyWith({
    String? nome,
    NivelPastaSocial? nivel,
    String? descricao,
    String? caminhoFoto,
    String? criadorCpf,
    String? criadorNome,
    List<String>? membrosCpfs,
    double? saldoPublico,
    List<MovimentoOrcamentoSocial>? movimentos,
    List<String>? galeria,
    List<ComentarioPastaSocial>? comentarios,
    List<DenunciaProjeto>? denuncias,
    int? compartilhamentos,
    bool? exclusaoPendente,
    DateTime? exclusaoSolicitadaEm,
    List<String>? pendentesExclusaoCpfs,
    List<String>? aprovacoesExclusaoCpfs,
    bool? ehPadraoSistema,
    bool? excluida,
    DateTime? criadaEm,
    DateTime? atualizadaEm,
  }) {
    return PastaSocial(
      id: id,
      nome: nome ?? this.nome,
      nivel: nivel ?? this.nivel,
      descricao: descricao ?? this.descricao,
      caminhoFoto: caminhoFoto ?? this.caminhoFoto,
      criadorCpf: criadorCpf ?? this.criadorCpf,
      criadorNome: criadorNome ?? this.criadorNome,
      membrosCpfs: membrosCpfs ?? this.membrosCpfs,
      saldoPublico: saldoPublico ?? this.saldoPublico,
      movimentos: movimentos ?? this.movimentos,
      galeria: galeria ?? this.galeria,
      comentarios: comentarios ?? this.comentarios,
      denuncias: denuncias ?? this.denuncias,
      compartilhamentos: compartilhamentos ?? this.compartilhamentos,
      exclusaoPendente: exclusaoPendente ?? this.exclusaoPendente,
      exclusaoSolicitadaEm: exclusaoSolicitadaEm ?? this.exclusaoSolicitadaEm,
      pendentesExclusaoCpfs:
          pendentesExclusaoCpfs ?? this.pendentesExclusaoCpfs,
      aprovacoesExclusaoCpfs:
          aprovacoesExclusaoCpfs ?? this.aprovacoesExclusaoCpfs,
      ehPadraoSistema: ehPadraoSistema ?? this.ehPadraoSistema,
      excluida: excluida ?? this.excluida,
      criadaEm: criadaEm ?? this.criadaEm,
      atualizadaEm: atualizadaEm ?? this.atualizadaEm,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'nome': nome,
      'nivel': nivel.name,
      'descricao': descricao,
      'caminhoFoto': caminhoFoto,
      'criadorCpf': criadorCpf,
      'criadorNome': criadorNome,
      'membrosCpfs': membrosCpfs,
      'saldoPublico': saldoPublico,
      'movimentos': movimentos.map((m) => m.toJson()).toList(),
      'galeria': galeria,
      'comentarios': comentarios.map((c) => c.toJson()).toList(),
      'denuncias': denuncias.map((d) => d.toJson()).toList(),
      'compartilhamentos': compartilhamentos,
      'exclusaoPendente': exclusaoPendente,
      'exclusaoSolicitadaEm': exclusaoSolicitadaEm?.toIso8601String(),
      'pendentesExclusaoCpfs': pendentesExclusaoCpfs,
      'aprovacoesExclusaoCpfs': aprovacoesExclusaoCpfs,
      'ehPadraoSistema': ehPadraoSistema,
      'excluida': excluida,
      'criadaEm': criadaEm.toIso8601String(),
      'atualizadaEm': atualizadaEm.toIso8601String(),
    };
  }

  factory PastaSocial.fromJson(Map<String, dynamic> json) {
    final nivelRaw = (json['nivel'] as String? ?? 'comunitaria').trim();
    return PastaSocial(
      id: json['id'] as String? ?? '',
      nome: json['nome'] as String? ?? '',
      nivel: NivelPastaSocial.values.firstWhere(
        (n) => n.name == nivelRaw,
        orElse: () => NivelPastaSocial.comunitaria,
      ),
      descricao: json['descricao'] as String? ?? '',
      caminhoFoto: json['caminhoFoto'] as String? ?? '',
      criadorCpf: json['criadorCpf'] as String? ?? '',
      criadorNome: json['criadorNome'] as String? ?? '',
      membrosCpfs: (json['membrosCpfs'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .where((e) => e.isNotEmpty)
          .toList(),
      saldoPublico: (json['saldoPublico'] as num?)?.toDouble() ?? 0.0,
      movimentos: (json['movimentos'] as List<dynamic>? ?? const [])
          .whereType<Map>()
          .map(
            (e) => MovimentoOrcamentoSocial.fromJson(
              Map<String, dynamic>.from(e),
            ),
          )
          .toList(),
      galeria: (json['galeria'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .where((e) => e.isNotEmpty)
          .toList(),
      comentarios: (json['comentarios'] as List<dynamic>? ?? const [])
          .whereType<Map>()
          .map(
            (e) =>
                ComentarioPastaSocial.fromJson(Map<String, dynamic>.from(e)),
          )
          .toList(),
      denuncias: (json['denuncias'] as List<dynamic>? ?? const [])
          .whereType<Map>()
          .map((e) => DenunciaProjeto.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      compartilhamentos: (json['compartilhamentos'] as num?)?.toInt() ?? 0,
      exclusaoPendente: json['exclusaoPendente'] as bool? ?? false,
      exclusaoSolicitadaEm: json['exclusaoSolicitadaEm'] != null
          ? DateTime.tryParse(json['exclusaoSolicitadaEm'] as String)
          : null,
      pendentesExclusaoCpfs:
          (json['pendentesExclusaoCpfs'] as List<dynamic>? ?? const [])
              .map((e) => e.toString())
              .where((e) => e.isNotEmpty)
              .toList(),
      aprovacoesExclusaoCpfs:
          (json['aprovacoesExclusaoCpfs'] as List<dynamic>? ?? const [])
              .map((e) => e.toString())
              .where((e) => e.isNotEmpty)
              .toList(),
      ehPadraoSistema: json['ehPadraoSistema'] as bool? ?? false,
      excluida: json['excluida'] as bool? ?? false,
      criadaEm:
          DateTime.tryParse(json['criadaEm'] as String? ?? '') ??
          DateTime.now(),
      atualizadaEm:
          DateTime.tryParse(json['atualizadaEm'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}
