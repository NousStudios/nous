import 'package:nous/src/features/autogestao/models/movimento_orcamento_social.dart';
import 'package:nous/src/features/autogestao/models/voto_projeto.dart';

enum StatusProjetoComunitario { aberto, emAndamento, concluido }

/// Projeto comunitário de Autogestão Social unificado entre Mapa, Rede Social
/// e Governança e Gestão.
class ProjetoComunitario {
  final String id;
  final String titulo;
  final String descricao;
  final String categoria;
  final double latitude;
  final double longitude;
  final String enderecoResumo;
  final String criadorCpf;
  final String criadorNome;
  final String responsavelCpf;
  final String responsavelNome;
  final StatusProjetoComunitario status;
  final String caminhoFoto;
  final List<String> apoiadoresCpfs;
  final String pastaId;
  final String pastaNome;
  final double orcamentoSolicitado;
  final double valorArrecadado;
  final List<String> envolvidosCpfs;
  final List<String> envolvidosNomes;
  final List<String> galeria;
  final List<DocumentoProjeto> documentos;
  final List<VotoProjeto> votos;
  final List<MovimentoOrcamentoSocial> movimentosFinanceiros;
  final List<DenunciaProjeto> denuncias;
  final int compartilhamentos;
  final bool excluido;
  final DateTime criadoEm;
  final DateTime atualizadoEm;

  const ProjetoComunitario({
    required this.id,
    required this.titulo,
    this.descricao = '',
    this.categoria = 'Infraestrutura',
    this.latitude = 0.0,
    this.longitude = 0.0,
    this.enderecoResumo = '',
    required this.criadorCpf,
    this.criadorNome = '',
    this.responsavelCpf = '',
    this.responsavelNome = '',
    this.status = StatusProjetoComunitario.aberto,
    this.caminhoFoto = '',
    this.apoiadoresCpfs = const [],
    this.pastaId = '',
    this.pastaNome = '',
    this.orcamentoSolicitado = 0.0,
    this.valorArrecadado = 0.0,
    this.envolvidosCpfs = const [],
    this.envolvidosNomes = const [],
    this.galeria = const [],
    this.documentos = const [],
    this.votos = const [],
    this.movimentosFinanceiros = const [],
    this.denuncias = const [],
    this.compartilhamentos = 0,
    this.excluido = false,
    required this.criadoEm,
    required this.atualizadoEm,
  });

  bool get temResponsavel => responsavelCpf.trim().isNotEmpty;
  bool get temLocalNoMapa => latitude != 0.0 || longitude != 0.0;
  bool get temPasta => pastaId.trim().isNotEmpty;

  int get totalVotosPositivos => votos.where((v) => v.favoravel).length;
  int get totalVotosNegativos => votos.where((v) => !v.favoravel).length;
  int get saldoVotos => totalVotosPositivos - totalVotosNegativos;

  List<VotoProjeto> get propostasAlternativas =>
      votos.where((v) => v.ehPropostaAlternativa).toList();

  VotoProjeto? votoDoCpf(String cpf) {
    final limpo = cpf.replaceAll(RegExp(r'\D'), '');
    if (limpo.isEmpty) return null;
    for (final v in votos) {
      if (v.cpf.replaceAll(RegExp(r'\D'), '') == limpo) return v;
    }
    return null;
  }

  bool usuarioInteragiu(String cpf) {
    final limpo = cpf.replaceAll(RegExp(r'\D'), '');
    if (limpo.isEmpty) return false;
    final votou = votoDoCpf(limpo) != null;
    final apoiou = apoiadoresCpfs.any(
      (c) => c.replaceAll(RegExp(r'\D'), '') == limpo,
    );
    return votou || apoiou;
  }

  ProjetoComunitario copyWith({
    String? titulo,
    String? descricao,
    String? categoria,
    double? latitude,
    double? longitude,
    String? enderecoResumo,
    String? criadorCpf,
    String? criadorNome,
    String? responsavelCpf,
    String? responsavelNome,
    StatusProjetoComunitario? status,
    String? caminhoFoto,
    List<String>? apoiadoresCpfs,
    String? pastaId,
    String? pastaNome,
    double? orcamentoSolicitado,
    double? valorArrecadado,
    List<String>? envolvidosCpfs,
    List<String>? envolvidosNomes,
    List<String>? galeria,
    List<DocumentoProjeto>? documentos,
    List<VotoProjeto>? votos,
    List<MovimentoOrcamentoSocial>? movimentosFinanceiros,
    List<DenunciaProjeto>? denuncias,
    int? compartilhamentos,
    bool? excluido,
    DateTime? criadoEm,
    DateTime? atualizadoEm,
  }) {
    return ProjetoComunitario(
      id: id,
      titulo: titulo ?? this.titulo,
      descricao: descricao ?? this.descricao,
      categoria: categoria ?? this.categoria,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      enderecoResumo: enderecoResumo ?? this.enderecoResumo,
      criadorCpf: criadorCpf ?? this.criadorCpf,
      criadorNome: criadorNome ?? this.criadorNome,
      responsavelCpf: responsavelCpf ?? this.responsavelCpf,
      responsavelNome: responsavelNome ?? this.responsavelNome,
      status: status ?? this.status,
      caminhoFoto: caminhoFoto ?? this.caminhoFoto,
      apoiadoresCpfs: apoiadoresCpfs ?? this.apoiadoresCpfs,
      pastaId: pastaId ?? this.pastaId,
      pastaNome: pastaNome ?? this.pastaNome,
      orcamentoSolicitado: orcamentoSolicitado ?? this.orcamentoSolicitado,
      valorArrecadado: valorArrecadado ?? this.valorArrecadado,
      envolvidosCpfs: envolvidosCpfs ?? this.envolvidosCpfs,
      envolvidosNomes: envolvidosNomes ?? this.envolvidosNomes,
      galeria: galeria ?? this.galeria,
      documentos: documentos ?? this.documentos,
      votos: votos ?? this.votos,
      movimentosFinanceiros:
          movimentosFinanceiros ?? this.movimentosFinanceiros,
      denuncias: denuncias ?? this.denuncias,
      compartilhamentos: compartilhamentos ?? this.compartilhamentos,
      excluido: excluido ?? this.excluido,
      criadoEm: criadoEm ?? this.criadoEm,
      atualizadoEm: atualizadoEm ?? this.atualizadoEm,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'titulo': titulo,
      'descricao': descricao,
      'categoria': categoria,
      'latitude': latitude,
      'longitude': longitude,
      'enderecoResumo': enderecoResumo,
      'criadorCpf': criadorCpf,
      'criadorNome': criadorNome,
      'responsavelCpf': responsavelCpf,
      'responsavelNome': responsavelNome,
      'status': status.name,
      'caminhoFoto': caminhoFoto,
      'apoiadoresCpfs': apoiadoresCpfs,
      'pastaId': pastaId,
      'pastaNome': pastaNome,
      'orcamentoSolicitado': orcamentoSolicitado,
      'valorArrecadado': valorArrecadado,
      'envolvidosCpfs': envolvidosCpfs,
      'envolvidosNomes': envolvidosNomes,
      'galeria': galeria,
      'documentos': documentos.map((d) => d.toJson()).toList(),
      'votos': votos.map((v) => v.toJson()).toList(),
      'movimentosFinanceiros':
          movimentosFinanceiros.map((m) => m.toJson()).toList(),
      'denuncias': denuncias.map((d) => d.toJson()).toList(),
      'compartilhamentos': compartilhamentos,
      'excluido': excluido,
      'criadoEm': criadoEm.toIso8601String(),
      'atualizadoEm': atualizadoEm.toIso8601String(),
    };
  }

  factory ProjetoComunitario.fromJson(Map<String, dynamic> json) {
    final statusRaw = (json['status'] as String? ?? 'aberto').trim();
    return ProjetoComunitario(
      id: json['id'] as String? ?? '',
      titulo: json['titulo'] as String? ?? '',
      descricao: json['descricao'] as String? ?? '',
      categoria: json['categoria'] as String? ?? 'Infraestrutura',
      latitude: (json['latitude'] as num?)?.toDouble() ?? 0.0,
      longitude: (json['longitude'] as num?)?.toDouble() ?? 0.0,
      enderecoResumo: json['enderecoResumo'] as String? ?? '',
      criadorCpf: json['criadorCpf'] as String? ?? '',
      criadorNome: json['criadorNome'] as String? ?? '',
      responsavelCpf: json['responsavelCpf'] as String? ?? '',
      responsavelNome: json['responsavelNome'] as String? ?? '',
      status: StatusProjetoComunitario.values.firstWhere(
        (s) => s.name == statusRaw,
        orElse: () => StatusProjetoComunitario.aberto,
      ),
      caminhoFoto: json['caminhoFoto'] as String? ?? '',
      apoiadoresCpfs: (json['apoiadoresCpfs'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .where((e) => e.isNotEmpty)
          .toList(),
      pastaId: json['pastaId'] as String? ?? '',
      pastaNome: json['pastaNome'] as String? ?? '',
      orcamentoSolicitado:
          (json['orcamentoSolicitado'] as num?)?.toDouble() ?? 0.0,
      valorArrecadado: (json['valorArrecadado'] as num?)?.toDouble() ?? 0.0,
      envolvidosCpfs: (json['envolvidosCpfs'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .where((e) => e.isNotEmpty)
          .toList(),
      envolvidosNomes: (json['envolvidosNomes'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .where((e) => e.isNotEmpty)
          .toList(),
      galeria: (json['galeria'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .where((e) => e.isNotEmpty)
          .toList(),
      documentos: (json['documentos'] as List<dynamic>? ?? const [])
          .whereType<Map>()
          .map(
            (e) => DocumentoProjeto.fromJson(Map<String, dynamic>.from(e)),
          )
          .toList(),
      votos: (json['votos'] as List<dynamic>? ?? const [])
          .whereType<Map>()
          .map((e) => VotoProjeto.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      movimentosFinanceiros:
          (json['movimentosFinanceiros'] as List<dynamic>? ?? const [])
              .whereType<Map>()
              .map(
                (e) => MovimentoOrcamentoSocial.fromJson(
                  Map<String, dynamic>.from(e),
                ),
              )
              .toList(),
      denuncias: (json['denuncias'] as List<dynamic>? ?? const [])
          .whereType<Map>()
          .map(
            (e) => DenunciaProjeto.fromJson(Map<String, dynamic>.from(e)),
          )
          .toList(),
      compartilhamentos: (json['compartilhamentos'] as num?)?.toInt() ?? 0,
      excluido: json['excluido'] as bool? ?? false,
      criadoEm:
          DateTime.tryParse(json['criadoEm'] as String? ?? '') ??
          DateTime.now(),
      atualizadoEm:
          DateTime.tryParse(json['atualizadoEm'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}
