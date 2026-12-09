import 'package:nous/src/features/delivery/models/veiculo_motorista.dart';

class TaxaCondominio {
  final String id;
  final String nomeCondominio;
  final double valor;

  const TaxaCondominio({
    required this.id,
    required this.nomeCondominio,
    required this.valor,
  });

  TaxaCondominio copyWith({
    String? nomeCondominio,
    double? valor,
  }) {
    return TaxaCondominio(
      id: id,
      nomeCondominio: nomeCondominio ?? this.nomeCondominio,
      valor: valor ?? this.valor,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'nomeCondominio': nomeCondominio,
      'valor': valor,
    };
  }

  factory TaxaCondominio.fromJson(Map<String, dynamic> json) {
    return TaxaCondominio(
      id: json['id'] as String? ?? '',
      nomeCondominio: json['nomeCondominio'] as String? ?? '',
      valor: (json['valor'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class ConfiguracaoMotorista {
  final String cnhNumero;
  final String cnhCategoria;
  final String cnhValidade;
  final String cnhPrimeiraHabilitacao;
  final String cnhOrgaoEmissor;
  final String cnhUfEmissao;
  final String cnhDataEmissao;
  final String cnhNumeroSeguranca;
  final String sexoCondutor;
  final String cnhFoto;
  final String cnhDocumentoPdf;
  final List<VeiculoMotorista> veiculos;
  final String veiculoAtivoId;
  final bool online;
  final bool temBag;
  final bool temCapaceteExtra;
  final double valorPorKm;
  final double valorMinimoCorrida;
  final List<TaxaCondominio> taxasCondominios;
  final List<String> bairrosPreferenciais;
  final DateTime? atualizadaEm;

  const ConfiguracaoMotorista({
    this.cnhNumero = '',
    this.cnhCategoria = '',
    this.cnhValidade = '',
    this.cnhPrimeiraHabilitacao = '',
    this.cnhOrgaoEmissor = '',
    this.cnhUfEmissao = '',
    this.cnhDataEmissao = '',
    this.cnhNumeroSeguranca = '',
    this.sexoCondutor = '',
    this.cnhFoto = '',
    this.cnhDocumentoPdf = '',
    this.veiculos = const [],
    this.veiculoAtivoId = '',
    this.online = false,
    this.temBag = false,
    this.temCapaceteExtra = false,
    this.valorPorKm = 0.0,
    this.valorMinimoCorrida = 0.0,
    this.taxasCondominios = const [],
    this.bairrosPreferenciais = const [],
    this.atualizadaEm,
  });

  List<VeiculoMotorista> get veiculosAtivos =>
      veiculos.where((v) => !v.excluido).toList();

  VeiculoMotorista? get veiculoAtivo {
    final ativos = veiculosAtivos;
    if (ativos.isEmpty) return null;
    if (veiculoAtivoId.isNotEmpty) {
      final encontrado =
          ativos.where((v) => v.id == veiculoAtivoId).firstOrNull;
      if (encontrado != null) return encontrado;
    }
    return ativos.first;
  }

  /// Remove dados sensíveis (CNH, RENAVAM, CRV, PDFs, multas, pedágios e placas) ao expor na vitrine/rede pública.
  ConfiguracaoMotorista toVisaoPublica() {
    return copyWith(
      cnhNumero: '',
      cnhValidade: '',
      cnhPrimeiraHabilitacao: '',
      cnhOrgaoEmissor: '',
      cnhUfEmissao: '',
      cnhDataEmissao: '',
      cnhNumeroSeguranca: '',
      sexoCondutor: '',
      cnhFoto: '',
      cnhDocumentoPdf: '',
      veiculos: veiculosAtivos
          .map(
            (v) => v.copyWith(
              placa: '',
              renavam: '',
              numeroSegurancaCrv: '',
              ultimoLicenciamento: '',
              proprietarioNome: '',
              proprietarioCpfCnpj: '',
              documentoPdf: '',
              multas: const [],
              pedagios: const [],
              revisoes: const [],
              pendencias: const [],
            ),
          )
          .toList(),
    );
  }

  ConfiguracaoMotorista copyWith({
    String? cnhNumero,
    String? cnhCategoria,
    String? cnhValidade,
    String? cnhPrimeiraHabilitacao,
    String? cnhOrgaoEmissor,
    String? cnhUfEmissao,
    String? cnhDataEmissao,
    String? cnhNumeroSeguranca,
    String? sexoCondutor,
    String? cnhFoto,
    String? cnhDocumentoPdf,
    List<VeiculoMotorista>? veiculos,
    String? veiculoAtivoId,
    bool? online,
    bool? temBag,
    bool? temCapaceteExtra,
    double? valorPorKm,
    double? valorMinimoCorrida,
    List<TaxaCondominio>? taxasCondominios,
    List<String>? bairrosPreferenciais,
    DateTime? atualizadaEm,
  }) {
    return ConfiguracaoMotorista(
      cnhNumero: cnhNumero ?? this.cnhNumero,
      cnhCategoria: cnhCategoria ?? this.cnhCategoria,
      cnhValidade: cnhValidade ?? this.cnhValidade,
      cnhPrimeiraHabilitacao:
          cnhPrimeiraHabilitacao ?? this.cnhPrimeiraHabilitacao,
      cnhOrgaoEmissor: cnhOrgaoEmissor ?? this.cnhOrgaoEmissor,
      cnhUfEmissao: cnhUfEmissao ?? this.cnhUfEmissao,
      cnhDataEmissao: cnhDataEmissao ?? this.cnhDataEmissao,
      cnhNumeroSeguranca: cnhNumeroSeguranca ?? this.cnhNumeroSeguranca,
      sexoCondutor: sexoCondutor ?? this.sexoCondutor,
      cnhFoto: cnhFoto ?? this.cnhFoto,
      cnhDocumentoPdf: cnhDocumentoPdf ?? this.cnhDocumentoPdf,
      veiculos: veiculos ?? this.veiculos,
      veiculoAtivoId: veiculoAtivoId ?? this.veiculoAtivoId,
      online: online ?? this.online,
      temBag: temBag ?? this.temBag,
      temCapaceteExtra: temCapaceteExtra ?? this.temCapaceteExtra,
      valorPorKm: valorPorKm ?? this.valorPorKm,
      valorMinimoCorrida: valorMinimoCorrida ?? this.valorMinimoCorrida,
      taxasCondominios: taxasCondominios ?? this.taxasCondominios,
      bairrosPreferenciais: bairrosPreferenciais ?? this.bairrosPreferenciais,
      atualizadaEm: atualizadaEm ?? this.atualizadaEm,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'cnhNumero': cnhNumero,
      'cnhCategoria': cnhCategoria,
      'cnhValidade': cnhValidade,
      'cnhPrimeiraHabilitacao': cnhPrimeiraHabilitacao,
      'cnhOrgaoEmissor': cnhOrgaoEmissor,
      'cnhUfEmissao': cnhUfEmissao,
      'cnhDataEmissao': cnhDataEmissao,
      'cnhNumeroSeguranca': cnhNumeroSeguranca,
      'sexoCondutor': sexoCondutor,
      'cnhFoto': cnhFoto,
      'cnhDocumentoPdf': cnhDocumentoPdf,
      'veiculos': veiculos.map((v) => v.toJson()).toList(),
      'veiculoAtivoId': veiculoAtivoId,
      'online': online,
      'temBag': temBag,
      'temCapaceteExtra': temCapaceteExtra,
      'valorPorKm': valorPorKm,
      'valorMinimoCorrida': valorMinimoCorrida,
      'taxasCondominios': taxasCondominios.map((t) => t.toJson()).toList(),
      'bairrosPreferenciais': bairrosPreferenciais,
      if (atualizadaEm != null)
        'atualizadaEm': atualizadaEm!.toIso8601String(),
    };
  }

  factory ConfiguracaoMotorista.fromJson(Map<String, dynamic> json) {
    return ConfiguracaoMotorista(
      cnhNumero: json['cnhNumero'] as String? ?? '',
      cnhCategoria: json['cnhCategoria'] as String? ?? '',
      cnhValidade: json['cnhValidade'] as String? ?? '',
      cnhPrimeiraHabilitacao:
          json['cnhPrimeiraHabilitacao'] as String? ?? '',
      cnhOrgaoEmissor: json['cnhOrgaoEmissor'] as String? ?? '',
      cnhUfEmissao: json['cnhUfEmissao'] as String? ?? '',
      cnhDataEmissao: json['cnhDataEmissao'] as String? ?? '',
      cnhNumeroSeguranca: json['cnhNumeroSeguranca'] as String? ?? '',
      sexoCondutor: json['sexoCondutor'] as String? ?? '',
      cnhFoto: json['cnhFoto'] as String? ?? '',
      cnhDocumentoPdf: json['cnhDocumentoPdf'] as String? ?? '',
      veiculos: (json['veiculos'] as List<dynamic>? ?? const [])
          .map((e) => VeiculoMotorista.fromJson(e as Map<String, dynamic>))
          .toList(),
      veiculoAtivoId: json['veiculoAtivoId'] as String? ?? '',
      online: json['online'] as bool? ?? false,
      temBag: json['temBag'] as bool? ?? false,
      temCapaceteExtra: json['temCapaceteExtra'] as bool? ?? false,
      valorPorKm: (json['valorPorKm'] as num?)?.toDouble() ?? 0.0,
      valorMinimoCorrida:
          (json['valorMinimoCorrida'] as num?)?.toDouble() ?? 0.0,
      taxasCondominios:
          (json['taxasCondominios'] as List<dynamic>? ?? const [])
              .map((e) => TaxaCondominio.fromJson(e as Map<String, dynamic>))
              .toList(),
      bairrosPreferenciais:
          (json['bairrosPreferenciais'] as List<dynamic>? ?? const [])
              .map((e) => e.toString())
              .where((e) => e.trim().isNotEmpty)
              .toList(),
      atualizadaEm: json['atualizadaEm'] != null
          ? DateTime.tryParse(json['atualizadaEm'] as String)
          : null,
    );
  }
}
