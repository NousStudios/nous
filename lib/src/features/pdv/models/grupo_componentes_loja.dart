import 'package:nous/src/core/services/gerador_id.dart';

class GrupoComponentesLoja {
  final String id;
  final String nome;
  final String foto;
  final List<String> itemIds;
  final bool ativo;

  const GrupoComponentesLoja({
    required this.id,
    required this.nome,
    this.foto = '',
    this.itemIds = const [],
    this.ativo = true,
  });

  factory GrupoComponentesLoja.novo({
    required String nome,
    String foto = '',
    List<String> itemIds = const [],
    bool ativo = true,
  }) {
    return GrupoComponentesLoja(
      id: gerarIdUnico(),
      nome: nome,
      foto: foto,
      itemIds: itemIds,
      ativo: ativo,
    );
  }

  GrupoComponentesLoja copyWith({
    String? nome,
    String? foto,
    List<String>? itemIds,
    bool? ativo,
  }) {
    return GrupoComponentesLoja(
      id: id,
      nome: nome ?? this.nome,
      foto: foto ?? this.foto,
      itemIds: itemIds ?? this.itemIds,
      ativo: ativo ?? this.ativo,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'nome': nome,
      'foto': foto,
      'itemIds': itemIds,
      'ativo': ativo,
    };
  }

  factory GrupoComponentesLoja.fromJson(Map<String, dynamic> json) {
    return GrupoComponentesLoja(
      id: json['id'] as String,
      nome: json['nome'] as String,
      foto: json['foto'] as String? ?? '',
      itemIds: (json['itemIds'] as List<dynamic>? ?? const [])
          .map((item) => item as String)
          .toList(),
      ativo: json['ativo'] as bool? ?? true,
    );
  }
}