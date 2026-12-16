import 'package:nous/src/core/services/gerador_id.dart';
import 'package:nous/src/core/services/relogio_rede_service.dart';

class GrupoComponentesLoja {
  final String id;
  final String nome;
  final String foto;
  final List<String> itemIds;
  final bool ativo;
  final DateTime? atualizadaEm;
  final bool excluido;

  const GrupoComponentesLoja({
    required this.id,
    required this.nome,
    this.foto = '',
    this.itemIds = const [],
    this.ativo = true,
    this.atualizadaEm,
    this.excluido = false,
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
      atualizadaEm: RelogioRedeService.agora().toUtc(),
    );
  }

  GrupoComponentesLoja copyWith({
    String? nome,
    String? foto,
    List<String>? itemIds,
    bool? ativo,
    DateTime? atualizadaEm,
    bool? excluido,
  }) {
    return GrupoComponentesLoja(
      id: id,
      nome: nome ?? this.nome,
      foto: foto ?? this.foto,
      itemIds: itemIds ?? this.itemIds,
      ativo: ativo ?? this.ativo,
      atualizadaEm: atualizadaEm ?? this.atualizadaEm,
      excluido: excluido ?? this.excluido,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'nome': nome,
      'foto': foto,
      'itemIds': itemIds,
      'ativo': ativo,
      if (atualizadaEm != null) 'atualizadaEm': atualizadaEm!.toIso8601String(),
      if (excluido) 'excluido': true,
    };
  }

  factory GrupoComponentesLoja.fromJson(Map<String, dynamic> json) {
    return GrupoComponentesLoja(
      id: json['id'] as String? ?? '',
      nome: json['nome'] as String? ?? '',
      foto: json['foto'] as String? ?? '',
      itemIds: (json['itemIds'] as List<dynamic>? ?? const [])
          .map((item) => item as String)
          .toList(),
      ativo: json['ativo'] as bool? ?? true,
      atualizadaEm: json['atualizadaEm'] != null
          ? DateTime.tryParse(json['atualizadaEm'] as String)
          : null,
      excluido: json['excluido'] as bool? ?? false,
    );
  }
}