enum PapelMembro { dono, socio, admin, funcionario }

class MembroLoja {
  final String cpf;
  final String nome;
  final PapelMembro papel;
  final DateTime desde;
  final String? cargoPersonalizadoId;
  final bool ehPerfilProfissional;
  final String? perfilVinculadoId;
  final String? cnpjPerfil;
  final String? registroProfissional;

  const MembroLoja({
    required this.cpf,
    required this.nome,
    required this.papel,
    required this.desde,
    this.cargoPersonalizadoId,
    this.ehPerfilProfissional = false,
    this.perfilVinculadoId,
    this.cnpjPerfil,
    this.registroProfissional,
  });

  MembroLoja copyWith({
    String? nome,
    PapelMembro? papel,
    DateTime? desde,
    String? cargoPersonalizadoId,
    bool limparCargoPersonalizado = false,
    bool? ehPerfilProfissional,
    String? perfilVinculadoId,
    String? cnpjPerfil,
    String? registroProfissional,
  }) {
    return MembroLoja(
      cpf: cpf,
      nome: nome ?? this.nome,
      papel: papel ?? this.papel,
      desde: desde ?? this.desde,
      cargoPersonalizadoId: limparCargoPersonalizado
          ? null
          : (cargoPersonalizadoId ?? this.cargoPersonalizadoId),
      ehPerfilProfissional: ehPerfilProfissional ?? this.ehPerfilProfissional,
      perfilVinculadoId: perfilVinculadoId ?? this.perfilVinculadoId,
      cnpjPerfil: cnpjPerfil ?? this.cnpjPerfil,
      registroProfissional: registroProfissional ?? this.registroProfissional,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'cpf': cpf,
      'nome': nome,
      'papel': papel.name,
      'desde': desde.toIso8601String(),
      if (cargoPersonalizadoId != null)
        'cargoPersonalizadoId': cargoPersonalizadoId,
      if (ehPerfilProfissional) 'ehPerfilProfissional': ehPerfilProfissional,
      if (perfilVinculadoId != null && perfilVinculadoId!.isNotEmpty)
        'perfilVinculadoId': perfilVinculadoId,
      if (cnpjPerfil != null && cnpjPerfil!.isNotEmpty)
        'cnpjPerfil': cnpjPerfil,
      if (registroProfissional != null && registroProfissional!.isNotEmpty)
        'registroProfissional': registroProfissional,
    };
  }

  factory MembroLoja.fromJson(Map<String, dynamic> json) {
    final papelStr = json['papel'] as String? ?? '';
    return MembroLoja(
      cpf: json['cpf'] as String? ?? '',
      nome: json['nome'] as String? ?? '',
      papel: PapelMembro.values.firstWhere(
        (e) => e.name == papelStr,
        orElse: () => PapelMembro.funcionario,
      ),
      desde: DateTime.tryParse(json['desde'] as String? ?? '') ?? DateTime.now(),
      cargoPersonalizadoId: json['cargoPersonalizadoId'] as String?,
      ehPerfilProfissional: json['ehPerfilProfissional'] as bool? ?? false,
      perfilVinculadoId: json['perfilVinculadoId'] as String?,
      cnpjPerfil: json['cnpjPerfil'] as String?,
      registroProfissional: json['registroProfissional'] as String?,
    );
  }
}