import 'package:nous/src/core/utils/texto_utils.dart';

class Cliente {
  final String id;
  final String nome;
  final String cnpj;
  final String telefone;
  final String endereco;
  final String numero;
  final String email;
  final String redesSociais;
  final String descricao;
  final String foto;
  final double fretePadrao;
  final bool isentoFrete;
  final DateTime? atualizadaEm;
  final bool excluido;

  const Cliente({
    required this.id,
    required this.nome,
    this.cnpj = '',
    this.telefone = '',
    this.endereco = '',
    this.numero = '',
    this.email = '',
    this.redesSociais = '',
    this.descricao = '',
    this.foto = '',
    this.fretePadrao = 0.0,
    this.isentoFrete = false,
    this.atualizadaEm,
    this.excluido = false,
  });

  Cliente copyWith({
    String? nome,
    String? cnpj,
    String? telefone,
    String? endereco,
    String? numero,
    String? email,
    String? redesSociais,
    String? descricao,
    String? foto,
    double? fretePadrao,
    bool? isentoFrete,
    DateTime? atualizadaEm,
    bool? excluido,
  }) {
    return Cliente(
      id: id,
      nome: nome ?? this.nome,
      cnpj: cnpj ?? this.cnpj,
      telefone: telefone ?? this.telefone,
      endereco: endereco ?? this.endereco,
      numero: numero ?? this.numero,
      email: email ?? this.email,
      redesSociais: redesSociais ?? this.redesSociais,
      descricao: descricao ?? this.descricao,
      foto: foto ?? this.foto,
      fretePadrao: fretePadrao ?? this.fretePadrao,
      isentoFrete: isentoFrete ?? this.isentoFrete,
      atualizadaEm: atualizadaEm ?? this.atualizadaEm,
      excluido: excluido ?? this.excluido,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'nome': nome,
      'cnpj': cnpj,
      'telefone': telefone,
      'endereco': endereco,
      'numero': numero,
      'email': email,
      'redesSociais': redesSociais,
      'descricao': descricao,
      'foto': foto,
      'fretePadrao': fretePadrao,
      'isentoFrete': isentoFrete,
      if (atualizadaEm != null) 'atualizadaEm': atualizadaEm!.toIso8601String(),
      'excluido': excluido,
    };
  }

  factory Cliente.fromJson(Map<String, dynamic> json) {
    return Cliente(
      id: json['id'] as String,
      nome: json['nome'] as String,
      cnpj: json['cnpj'] as String? ?? '',
      telefone: json['telefone'] as String? ?? '',
      endereco: json['endereco'] as String? ?? '',
      numero: json['numero'] as String? ?? '',
      email: json['email'] as String? ?? '',
      redesSociais: json['redesSociais'] as String? ?? '',
      descricao: json['descricao'] as String? ?? '',
      foto: json['foto'] as String? ?? '',
      fretePadrao: (json['fretePadrao'] as num?)?.toDouble() ?? 0.0,
      isentoFrete: json['isentoFrete'] as bool? ?? false,
      atualizadaEm: json['atualizadaEm'] != null
          ? DateTime.tryParse(json['atualizadaEm'] as String)
          : null,
      excluido: json['excluido'] as bool? ?? false,
    );
  }

  bool correspondeABusca(String termo) {
    if (termo.isEmpty) return true;
    final termoLimpo = termo.trim();
    if (termoLimpo.isEmpty) return true;

    final termoDigitos = termo.replaceAll(RegExp(r'[^0-9]'), '');

    if (TextoUtils.contemIgnorandoAcentos(nome, termoLimpo)) return true;
    if (TextoUtils.contemIgnorandoAcentos(endereco, termoLimpo)) return true;
    if (TextoUtils.contemIgnorandoAcentos(numero, termoLimpo)) return true;
    if (TextoUtils.contemIgnorandoAcentos(email, termoLimpo)) return true;
    if (TextoUtils.contemIgnorandoAcentos(redesSociais, termoLimpo)) return true;
    if (TextoUtils.contemIgnorandoAcentos(descricao, termoLimpo)) return true;
    if (TextoUtils.contemIgnorandoAcentos(cnpj, termoLimpo)) return true;
    if (TextoUtils.contemIgnorandoAcentos(telefone, termoLimpo)) return true;

    if (termoDigitos.isNotEmpty) {
      final docDigitos = cnpj.replaceAll(RegExp(r'[^0-9]'), '');
      if (docDigitos.contains(termoDigitos)) return true;
      final telDigitos = telefone.replaceAll(RegExp(r'[^0-9]'), '');
      if (telDigitos.contains(termoDigitos)) return true;
    }

    return false;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Cliente && runtimeType == other.runtimeType && id == other.id;

  @override
  int get hashCode => id.hashCode;
}