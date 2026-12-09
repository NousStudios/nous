// Submodelos estruturados do histórico veicular do cidadão e motorista no Nous
// (multas, pedágios eletrônicos, revisões/manutenções com fotos e pendências).

class MultaVeiculo {
  final String id;
  final String data;
  final String descricao;
  final String orgao;
  final int pontos;
  final double valor;
  final bool paga;
  final DateTime? atualizadaEm;
  final bool excluido;

  const MultaVeiculo({
    required this.id,
    this.data = '',
    required this.descricao,
    this.orgao = '',
    this.pontos = 0,
    this.valor = 0.0,
    this.paga = false,
    this.atualizadaEm,
    this.excluido = false,
  });

  MultaVeiculo copyWith({
    String? data,
    String? descricao,
    String? orgao,
    int? pontos,
    double? valor,
    bool? paga,
    DateTime? atualizadaEm,
    bool? excluido,
  }) {
    return MultaVeiculo(
      id: id,
      data: data ?? this.data,
      descricao: descricao ?? this.descricao,
      orgao: orgao ?? this.orgao,
      pontos: pontos ?? this.pontos,
      valor: valor ?? this.valor,
      paga: paga ?? this.paga,
      atualizadaEm: atualizadaEm ?? this.atualizadaEm,
      excluido: excluido ?? this.excluido,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'data': data,
      'descricao': descricao,
      'orgao': orgao,
      'pontos': pontos,
      'valor': valor,
      'paga': paga,
      if (atualizadaEm != null) 'atualizadaEm': atualizadaEm!.toIso8601String(),
      'excluido': excluido,
    };
  }

  factory MultaVeiculo.fromJson(Map<String, dynamic> json) {
    return MultaVeiculo(
      id: json['id'] as String? ?? '',
      data: json['data'] as String? ?? '',
      descricao: json['descricao'] as String? ?? '',
      orgao: json['orgao'] as String? ?? '',
      pontos: (json['pontos'] as num?)?.toInt() ?? 0,
      valor: (json['valor'] as num?)?.toDouble() ?? 0.0,
      paga: json['paga'] as bool? ?? false,
      atualizadaEm: json['atualizadaEm'] != null
          ? DateTime.tryParse(json['atualizadaEm'] as String)
          : null,
      excluido: json['excluido'] as bool? ?? false,
    );
  }
}

class PedagioVeiculo {
  final String id;
  final String data;
  final String pracaRodovia;
  final double valor;
  final bool pago;
  final String tagOuPlaca;
  final DateTime? atualizadaEm;
  final bool excluido;

  const PedagioVeiculo({
    required this.id,
    this.data = '',
    required this.pracaRodovia,
    this.valor = 0.0,
    this.pago = false,
    this.tagOuPlaca = '',
    this.atualizadaEm,
    this.excluido = false,
  });

  PedagioVeiculo copyWith({
    String? data,
    String? pracaRodovia,
    double? valor,
    bool? pago,
    String? tagOuPlaca,
    DateTime? atualizadaEm,
    bool? excluido,
  }) {
    return PedagioVeiculo(
      id: id,
      data: data ?? this.data,
      pracaRodovia: pracaRodovia ?? this.pracaRodovia,
      valor: valor ?? this.valor,
      pago: pago ?? this.pago,
      tagOuPlaca: tagOuPlaca ?? this.tagOuPlaca,
      atualizadaEm: atualizadaEm ?? this.atualizadaEm,
      excluido: excluido ?? this.excluido,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'data': data,
      'pracaRodovia': pracaRodovia,
      'valor': valor,
      'pago': pago,
      'tagOuPlaca': tagOuPlaca,
      if (atualizadaEm != null) 'atualizadaEm': atualizadaEm!.toIso8601String(),
      'excluido': excluido,
    };
  }

  factory PedagioVeiculo.fromJson(Map<String, dynamic> json) {
    return PedagioVeiculo(
      id: json['id'] as String? ?? '',
      data: json['data'] as String? ?? '',
      pracaRodovia: json['pracaRodovia'] as String? ?? '',
      valor: (json['valor'] as num?)?.toDouble() ?? 0.0,
      pago: json['pago'] as bool? ?? false,
      tagOuPlaca: json['tagOuPlaca'] as String? ?? '',
      atualizadaEm: json['atualizadaEm'] != null
          ? DateTime.tryParse(json['atualizadaEm'] as String)
          : null,
      excluido: json['excluido'] as bool? ?? false,
    );
  }
}

class RevisaoVeiculo {
  final String id;
  final String data;
  final String titulo;
  final String descricao;
  final String quilometragem;
  final String mecanicoNome;
  final String mecanicoCpf;
  final String oficinaNome;
  final String oficinaLojaId;
  final double valor;
  final List<String> fotos;
  final DateTime? atualizadaEm;
  final bool excluido;

  const RevisaoVeiculo({
    required this.id,
    this.data = '',
    required this.titulo,
    this.descricao = '',
    this.quilometragem = '',
    this.mecanicoNome = '',
    this.mecanicoCpf = '',
    this.oficinaNome = '',
    this.oficinaLojaId = '',
    this.valor = 0.0,
    this.fotos = const [],
    this.atualizadaEm,
    this.excluido = false,
  });

  String get responsavelExibicao {
    final partes = [
      if (oficinaNome.trim().isNotEmpty) oficinaNome.trim(),
      if (mecanicoNome.trim().isNotEmpty) mecanicoNome.trim(),
    ];
    return partes.isEmpty ? 'Não informado' : partes.join(' • ');
  }

  RevisaoVeiculo copyWith({
    String? data,
    String? titulo,
    String? descricao,
    String? quilometragem,
    String? mecanicoNome,
    String? mecanicoCpf,
    String? oficinaNome,
    String? oficinaLojaId,
    double? valor,
    List<String>? fotos,
    DateTime? atualizadaEm,
    bool? excluido,
  }) {
    return RevisaoVeiculo(
      id: id,
      data: data ?? this.data,
      titulo: titulo ?? this.titulo,
      descricao: descricao ?? this.descricao,
      quilometragem: quilometragem ?? this.quilometragem,
      mecanicoNome: mecanicoNome ?? this.mecanicoNome,
      mecanicoCpf: mecanicoCpf ?? this.mecanicoCpf,
      oficinaNome: oficinaNome ?? this.oficinaNome,
      oficinaLojaId: oficinaLojaId ?? this.oficinaLojaId,
      valor: valor ?? this.valor,
      fotos: fotos ?? this.fotos,
      atualizadaEm: atualizadaEm ?? this.atualizadaEm,
      excluido: excluido ?? this.excluido,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'data': data,
      'titulo': titulo,
      'descricao': descricao,
      'quilometragem': quilometragem,
      'mecanicoNome': mecanicoNome,
      'mecanicoCpf': mecanicoCpf,
      'oficinaNome': oficinaNome,
      'oficinaLojaId': oficinaLojaId,
      'valor': valor,
      'fotos': fotos,
      if (atualizadaEm != null) 'atualizadaEm': atualizadaEm!.toIso8601String(),
      'excluido': excluido,
    };
  }

  factory RevisaoVeiculo.fromJson(Map<String, dynamic> json) {
    return RevisaoVeiculo(
      id: json['id'] as String? ?? '',
      data: json['data'] as String? ?? '',
      titulo: json['titulo'] as String? ?? '',
      descricao: json['descricao'] as String? ?? '',
      quilometragem: json['quilometragem'] as String? ?? '',
      mecanicoNome: json['mecanicoNome'] as String? ?? '',
      mecanicoCpf: json['mecanicoCpf'] as String? ?? '',
      oficinaNome: json['oficinaNome'] as String? ?? '',
      oficinaLojaId: json['oficinaLojaId'] as String? ?? '',
      valor: (json['valor'] as num?)?.toDouble() ?? 0.0,
      fotos: (json['fotos'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .where((e) => e.trim().isNotEmpty)
          .toList(),
      atualizadaEm: json['atualizadaEm'] != null
          ? DateTime.tryParse(json['atualizadaEm'] as String)
          : null,
      excluido: json['excluido'] as bool? ?? false,
    );
  }
}

class PendenciaVeiculo {
  final String id;
  final String tipo;
  final String exercicio;
  final String descricao;
  final double valor;
  final bool resolvida;
  final String dataResolucao;
  final String comprovantePdf;
  final DateTime? atualizadaEm;
  final bool excluido;

  const PendenciaVeiculo({
    required this.id,
    this.tipo = 'licenciamento',
    this.exercicio = '',
    required this.descricao,
    this.valor = 0.0,
    this.resolvida = false,
    this.dataResolucao = '',
    this.comprovantePdf = '',
    this.atualizadaEm,
    this.excluido = false,
  });

  PendenciaVeiculo copyWith({
    String? tipo,
    String? exercicio,
    String? descricao,
    double? valor,
    bool? resolvida,
    String? dataResolucao,
    String? comprovantePdf,
    DateTime? atualizadaEm,
    bool? excluido,
  }) {
    return PendenciaVeiculo(
      id: id,
      tipo: tipo ?? this.tipo,
      exercicio: exercicio ?? this.exercicio,
      descricao: descricao ?? this.descricao,
      valor: valor ?? this.valor,
      resolvida: resolvida ?? this.resolvida,
      dataResolucao: dataResolucao ?? this.dataResolucao,
      comprovantePdf: comprovantePdf ?? this.comprovantePdf,
      atualizadaEm: atualizadaEm ?? this.atualizadaEm,
      excluido: excluido ?? this.excluido,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'tipo': tipo,
      'exercicio': exercicio,
      'descricao': descricao,
      'valor': valor,
      'resolvida': resolvida,
      'dataResolucao': dataResolucao,
      'comprovantePdf': comprovantePdf,
      if (atualizadaEm != null) 'atualizadaEm': atualizadaEm!.toIso8601String(),
      'excluido': excluido,
    };
  }

  factory PendenciaVeiculo.fromJson(Map<String, dynamic> json) {
    return PendenciaVeiculo(
      id: json['id'] as String? ?? '',
      tipo: json['tipo'] as String? ?? 'licenciamento',
      exercicio: json['exercicio'] as String? ?? '',
      descricao: json['descricao'] as String? ?? '',
      valor: (json['valor'] as num?)?.toDouble() ?? 0.0,
      resolvida: json['resolvida'] as bool? ?? false,
      dataResolucao: json['dataResolucao'] as String? ?? '',
      comprovantePdf: json['comprovantePdf'] as String? ?? '',
      atualizadaEm: json['atualizadaEm'] != null
          ? DateTime.tryParse(json['atualizadaEm'] as String)
          : null,
      excluido: json['excluido'] as bool? ?? false,
    );
  }
}
