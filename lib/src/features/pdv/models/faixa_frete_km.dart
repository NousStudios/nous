/// Faixa de frete por quilometragem configurada pelo lojista em Ajustes.
/// Exemplo: `kmMin: 0`, `kmMax: 3`, `valor: 0` (grátis); `kmMin: 3`, `kmMax: 5`, `valor: 7`.
class FaixaFreteKm {
  final double kmMin;
  final double kmMax;
  final double valor;

  const FaixaFreteKm({
    required this.kmMin,
    required this.kmMax,
    required this.valor,
  });

  FaixaFreteKm copyWith({
    double? kmMin,
    double? kmMax,
    double? valor,
  }) {
    return FaixaFreteKm(
      kmMin: kmMin ?? this.kmMin,
      kmMax: kmMax ?? this.kmMax,
      valor: valor ?? this.valor,
    );
  }

  /// Verifica se [distanciaKm] pertence a esta faixa.
  /// Para `kmMin == 0`, inclui `0.0` até `kmMax` inclusive.
  /// Para demais faixas, usa `(kmMin, kmMax]` (evita sobreposição exata nos limites).
  bool contemDistancia(double distanciaKm) {
    if (kmMax < kmMin) return false;
    if (kmMin <= 0.0) {
      return distanciaKm >= 0.0 && distanciaKm <= kmMax;
    }
    return distanciaKm > kmMin && distanciaKm <= kmMax;
  }

  Map<String, dynamic> toJson() => {
        'kmMin': kmMin,
        'kmMax': kmMax,
        'valor': valor,
      };

  factory FaixaFreteKm.fromJson(Map<String, dynamic> json) {
    return FaixaFreteKm(
      kmMin: (json['kmMin'] as num?)?.toDouble() ?? 0.0,
      kmMax: (json['kmMax'] as num?)?.toDouble() ?? 0.0,
      valor: (json['valor'] as num?)?.toDouble() ?? 0.0,
    );
  }

  /// Resolve a faixa aplicável para [distanciaKm] em uma lista ordenada.
  /// Retorna `null` se nenhuma faixa cobrir a distância.
  static FaixaFreteKm? resolverParaDistancia(
    List<FaixaFreteKm> faixas,
    double distanciaKm,
  ) {
    if (faixas.isEmpty || distanciaKm < 0) return null;
    final ordenadas = List<FaixaFreteKm>.from(faixas)
      ..sort((a, b) => a.kmMin.compareTo(b.kmMin));
    for (final f in ordenadas) {
      if (f.contemDistancia(distanciaKm)) return f;
    }
    return null;
  }
}
