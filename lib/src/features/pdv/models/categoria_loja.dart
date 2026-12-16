import 'package:nous/src/core/services/gerador_id.dart';
import 'package:nous/src/core/services/relogio_rede_service.dart';
import 'package:nous/src/features/pdv/models/item_loja.dart';

class CategoriaLoja {
  final String id;
  final String nome;
  final String preco;
  final TipoItemLoja? tipo;
  final String foto;
  final List<String> itemIds;
  final List<String> grupoIds;
  final bool ativo;
  final DateTime? atualizadaEm;
  final bool excluido;

  const CategoriaLoja({
    required this.id,
    required this.nome,
    this.preco = '',
    this.tipo,
    this.foto = '',
    this.itemIds = const [],
    this.grupoIds = const [],
    this.ativo = true,
    this.atualizadaEm,
    this.excluido = false,
  });

  factory CategoriaLoja.nova({
    required String nome,
    String preco = '',
    TipoItemLoja? tipo,
    String foto = '',
    List<String> itemIds = const [],
    List<String> grupoIds = const [],
    bool ativo = true,
  }) {
    return CategoriaLoja(
      id: gerarIdUnico(),
      nome: nome,
      preco: preco,
      tipo: tipo,
      foto: foto,
      itemIds: itemIds,
      grupoIds: grupoIds,
      ativo: ativo,
      atualizadaEm: RelogioRedeService.agora().toUtc(),
    );
  }

  CategoriaLoja copyWith({
    String? nome,
    String? preco,
    TipoItemLoja? tipo,
    String? foto,
    List<String>? itemIds,
    List<String>? grupoIds,
    bool? ativo,
    DateTime? atualizadaEm,
    bool? excluido,
  }) {
    return CategoriaLoja(
      id: id,
      nome: nome ?? this.nome,
      preco: preco ?? this.preco,
      tipo: tipo ?? this.tipo,
      foto: foto ?? this.foto,
      itemIds: itemIds ?? this.itemIds,
      grupoIds: grupoIds ?? this.grupoIds,
      ativo: ativo ?? this.ativo,
      atualizadaEm: atualizadaEm ?? this.atualizadaEm,
      excluido: excluido ?? this.excluido,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'nome': nome,
      'preco': preco,
      'tipo': tipo?.name,
      'foto': foto,
      'itemIds': itemIds,
      'grupoIds': grupoIds,
      'ativo': ativo,
      if (atualizadaEm != null) 'atualizadaEm': atualizadaEm!.toIso8601String(),
      if (excluido) 'excluido': true,
    };
  }

  factory CategoriaLoja.fromJson(Map<String, dynamic> json) {
    final tipoTexto = json['tipo'] as String?;
    return CategoriaLoja(
      id: json['id'] as String? ?? '',
      nome: json['nome'] as String? ?? '',
      preco: json['preco'] as String? ?? '',
      tipo: tipoTexto == null
          ? null
          : TipoItemLoja.values.firstWhere(
              (t) => t.name == tipoTexto,
              orElse: () => TipoItemLoja.produto,
            ),
      foto: json['foto'] as String? ?? '',
      itemIds: (json['itemIds'] as List<dynamic>? ?? const [])
          .map((item) => item as String)
          .toList(),
      grupoIds: (json['grupoIds'] as List<dynamic>? ?? const [])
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