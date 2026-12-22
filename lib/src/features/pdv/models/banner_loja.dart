/// Banner/anúncio editável e compartilhável exibido no topo da Vitrine da Loja
/// e do Catálogo Web (ex.: Prato do Dia, Alta Demanda, Promoção, Aviso).
class BannerLoja {
  final String id;
  final String titulo;
  final String texto;
  final bool ativo;
  final String imagem;
  final bool excluido;
  final DateTime? atualizadaEm;

  const BannerLoja({
    required this.id,
    this.titulo = '',
    this.texto = '',
    this.ativo = true,
    this.imagem = '',
    this.excluido = false,
    this.atualizadaEm,
  });

  bool get temConteudo => titulo.trim().isNotEmpty || texto.trim().isNotEmpty;

  BannerLoja copyWith({
    String? id,
    String? titulo,
    String? texto,
    bool? ativo,
    String? imagem,
    bool? excluido,
    DateTime? atualizadaEm,
  }) {
    return BannerLoja(
      id: id ?? this.id,
      titulo: titulo ?? this.titulo,
      texto: texto ?? this.texto,
      ativo: ativo ?? this.ativo,
      imagem: imagem ?? this.imagem,
      excluido: excluido ?? this.excluido,
      atualizadaEm: atualizadaEm ?? this.atualizadaEm,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'titulo': titulo,
        'texto': texto,
        'ativo': ativo,
        'imagem': imagem,
        'excluido': excluido,
        if (atualizadaEm != null) 'atualizadaEm': atualizadaEm!.toIso8601String(),
      };

  factory BannerLoja.fromJson(Map<String, dynamic> json) {
    return BannerLoja(
      id: json['id'] as String? ?? '',
      titulo: json['titulo'] as String? ?? '',
      texto: json['texto'] as String? ?? '',
      ativo: json['ativo'] as bool? ?? true,
      imagem: json['imagem'] as String? ?? '',
      excluido: json['excluido'] as bool? ?? false,
      atualizadaEm: json['atualizadaEm'] is String
          ? DateTime.tryParse(json['atualizadaEm'] as String)
          : null,
    );
  }
}
