/// Registro de um dispositivo confiável vinculado via biometria ao CPF do cidadão.
///
/// Nunca armazena imagens ou moldes biométricos brutos; registra apenas os
/// metadados do dispositivo e sua chave pública para auditoria e revogação.
class BiometriaDispositivo {
  final String id;
  final String cpf;
  final String idDispositivo;
  final String modeloAparelho;
  final String tipoBiometria;
  final String chavePublicaDispositivo;
  final String vinculadoEm;
  final String ultimoUsoEm;
  final bool revogado;
  final String revogadoEm;
  final String atualizadaEm;
  final bool excluido;

  const BiometriaDispositivo({
    required this.id,
    required this.cpf,
    required this.idDispositivo,
    this.modeloAparelho = '',
    this.tipoBiometria = 'strong',
    this.chavePublicaDispositivo = '',
    this.vinculadoEm = '',
    this.ultimoUsoEm = '',
    this.revogado = false,
    this.revogadoEm = '',
    this.atualizadaEm = '',
    this.excluido = false,
  });

  BiometriaDispositivo copyWith({
    String? id,
    String? cpf,
    String? idDispositivo,
    String? modeloAparelho,
    String? tipoBiometria,
    String? chavePublicaDispositivo,
    String? vinculadoEm,
    String? ultimoUsoEm,
    bool? revogado,
    String? revogadoEm,
    String? atualizadaEm,
    bool? excluido,
  }) {
    return BiometriaDispositivo(
      id: id ?? this.id,
      cpf: cpf ?? this.cpf,
      idDispositivo: idDispositivo ?? this.idDispositivo,
      modeloAparelho: modeloAparelho ?? this.modeloAparelho,
      tipoBiometria: tipoBiometria ?? this.tipoBiometria,
      chavePublicaDispositivo:
          chavePublicaDispositivo ?? this.chavePublicaDispositivo,
      vinculadoEm: vinculadoEm ?? this.vinculadoEm,
      ultimoUsoEm: ultimoUsoEm ?? this.ultimoUsoEm,
      revogado: revogado ?? this.revogado,
      revogadoEm: revogadoEm ?? this.revogadoEm,
      atualizadaEm: atualizadaEm ?? this.atualizadaEm,
      excluido: excluido ?? this.excluido,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'cpf': cpf,
      'idDispositivo': idDispositivo,
      'modeloAparelho': modeloAparelho,
      'tipoBiometria': tipoBiometria,
      'chavePublicaDispositivo': chavePublicaDispositivo,
      'vinculadoEm': vinculadoEm,
      'ultimoUsoEm': ultimoUsoEm,
      'revogado': revogado,
      'revogadoEm': revogadoEm,
      'atualizadaEm': atualizadaEm,
      'excluido': excluido,
    };
  }

  factory BiometriaDispositivo.fromJson(Map<String, dynamic> json) {
    return BiometriaDispositivo(
      id: json['id']?.toString() ?? '',
      cpf: json['cpf']?.toString() ?? '',
      idDispositivo: json['idDispositivo']?.toString() ?? '',
      modeloAparelho: json['modeloAparelho']?.toString() ?? '',
      tipoBiometria: json['tipoBiometria']?.toString() ?? 'strong',
      chavePublicaDispositivo:
          json['chavePublicaDispositivo']?.toString() ?? '',
      vinculadoEm: json['vinculadoEm']?.toString() ?? '',
      ultimoUsoEm: json['ultimoUsoEm']?.toString() ?? '',
      revogado: json['revogado'] == true,
      revogadoEm: json['revogadoEm']?.toString() ?? '',
      atualizadaEm: json['atualizadaEm']?.toString() ?? '',
      excluido: json['excluido'] == true,
    );
  }

  /// Mescla duas versões preservando revogação e exclusão de forma monotônica.
  BiometriaDispositivo mesclarCom(BiometriaDispositivo outro) {
    final dtLocal = DateTime.tryParse(atualizadaEm);
    final dtOutro = DateTime.tryParse(outro.atualizadaEm);
    final usarOutro = dtOutro != null &&
        (dtLocal == null || dtOutro.isAfter(dtLocal));
    final base = usarOutro ? outro : this;
    return base.copyWith(
      revogado: revogado || outro.revogado,
      revogadoEm: base.revogadoEm.isNotEmpty
          ? base.revogadoEm
          : (revogadoEm.isNotEmpty ? revogadoEm : outro.revogadoEm),
      excluido: excluido || outro.excluido,
    );
  }
}
