import 'package:nous/src/core/services/gerador_id.dart';
import 'package:nous/src/core/services/relogio_rede_service.dart';
import 'package:nous/src/features/pdv/models/agendamento_funcionamento.dart';

enum TipoItemLoja { produto, servico }

enum UnidadeItemLoja {
  un,
  g,
  ml;

  String formatar(num quantidade) =>
      formatarQuantidadeComUnidade(quantidade.toDouble(), this);
}

String formatarQuantidadeComUnidade(double quantidade, UnidadeItemLoja unidade) {
  final absQtd = quantidade.abs();
  if (unidade == UnidadeItemLoja.g && absQtd >= 1000) {
    final kg = quantidade / 1000;
    final formatado = (kg == kg.roundToDouble())
        ? kg.toInt().toString()
        : kg
            .toStringAsFixed(kg.abs() >= 10 ? 1 : 2)
            .replaceAll(RegExp(r'0+$'), '')
            .replaceAll(RegExp(r'\.$'), '')
            .replaceAll('.', ',');
    return '$formatado kg';
  }
  if (unidade == UnidadeItemLoja.ml && absQtd >= 1000) {
    final l = quantidade / 1000;
    final formatado = (l == l.roundToDouble())
        ? l.toInt().toString()
        : l
            .toStringAsFixed(l.abs() >= 10 ? 1 : 2)
            .replaceAll(RegExp(r'0+$'), '')
            .replaceAll(RegExp(r'\.$'), '')
            .replaceAll('.', ',');
    return '$formatado L';
  }
  final formatado = (quantidade == quantidade.roundToDouble())
      ? quantidade.toInt().toString()
      : quantidade
          .toStringAsFixed(2)
          .replaceAll(RegExp(r'0+$'), '')
          .replaceAll(RegExp(r'\.$'), '')
          .replaceAll('.', ',');
  return '$formatado ${unidade.name}';
}

class VarianteItem {
  final String nome;
  final String preco;

  const VarianteItem({
    required this.nome,
    this.preco = '',
  });

  VarianteItem copyWith({
    String? nome,
    String? preco,
  }) {
    return VarianteItem(
      nome: nome ?? this.nome,
      preco: preco ?? this.preco,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'nome': nome,
      'preco': preco,
    };
  }

  factory VarianteItem.fromJson(dynamic json) {
    if (json is String) {
      return VarianteItem(nome: json);
    }
    if (json is Map<String, dynamic>) {
      return VarianteItem(
        nome: json['nome'] as String? ?? '',
        preco: json['preco'] as String? ?? '',
      );
    }
    return const VarianteItem(nome: '');
  }
}

class ItemLoja {
  final String id;
  final String nome;
  final TipoItemLoja? tipo;
  final String preco;
  final String precoCusto;
  final String codigoBarras;
  final List<VarianteItem> variantes;
  final List<String> imagens;
  final String descricao;
  final bool possuiDelivery;
  final String freteGratisAte;
  final String valorPorKm;
  final String estoqueMinimo;
  final UnidadeItemLoja unidadeBase;
  final double consumoPorVenda;
  final bool ativo;
  final bool oculto;
  final bool destaque;
  final AgendamentoFuncionamento agendamento;
  final DateTime? atualizadaEm;
  final bool excluido;

  /// Retorna `true` se o item está disponível agora (considerando agendamento automático).
  bool get ativoEfetivo => !excluido &&
      (agendamento.ativo
          ? agendamento.estaNoPeriodoAtivo(RelogioRedeService.agora())
          : ativo);

  const ItemLoja({
    required this.id,
    required this.nome,
    this.tipo,
    this.preco = '',
    this.precoCusto = '',
    this.codigoBarras = '',
    this.variantes = const [],
    this.imagens = const [],
    this.descricao = '',
    this.possuiDelivery = false,
    this.freteGratisAte = '',
    this.valorPorKm = '',
    this.estoqueMinimo = '',
    this.unidadeBase = UnidadeItemLoja.un,
    this.consumoPorVenda = 1.0,
    this.ativo = true,
    this.oculto = false,
    this.destaque = false,
    this.agendamento = const AgendamentoFuncionamento(),
    this.atualizadaEm,
    this.excluido = false,
  });

  factory ItemLoja.novo({
    required String nome,
    TipoItemLoja? tipo,
    String preco = '',
    String precoCusto = '',
    String codigoBarras = '',
    List<VarianteItem> variantes = const [],
    List<String> imagens = const [],
    String descricao = '',
    bool possuiDelivery = false,
    String freteGratisAte = '',
    String valorPorKm = '',
    String estoqueMinimo = '',
    UnidadeItemLoja unidadeBase = UnidadeItemLoja.un,
    double consumoPorVenda = 1.0,
    bool ativo = true,
    bool oculto = false,
    bool destaque = false,
    AgendamentoFuncionamento agendamento = const AgendamentoFuncionamento(),
  }) {
    return ItemLoja(
      id: gerarIdUnico(),
      nome: nome,
      tipo: tipo,
      preco: preco,
      precoCusto: precoCusto,
      codigoBarras: codigoBarras,
      variantes: variantes,
      imagens: imagens,
      descricao: descricao,
      possuiDelivery: possuiDelivery,
      freteGratisAte: freteGratisAte,
      valorPorKm: valorPorKm,
      estoqueMinimo: estoqueMinimo,
      unidadeBase: unidadeBase,
      consumoPorVenda: consumoPorVenda,
      ativo: ativo,
      oculto: oculto,
      destaque: destaque,
      agendamento: agendamento,
      atualizadaEm: RelogioRedeService.agora().toUtc(),
    );
  }

  ItemLoja copyWith({
    String? nome,
    TipoItemLoja? tipo,
    String? preco,
    String? precoCusto,
    String? codigoBarras,
    List<VarianteItem>? variantes,
    List<String>? imagens,
    String? descricao,
    bool? possuiDelivery,
    String? freteGratisAte,
    String? valorPorKm,
    String? estoqueMinimo,
    UnidadeItemLoja? unidadeBase,
    double? consumoPorVenda,
    bool? ativo,
    bool? oculto,
    bool? destaque,
    AgendamentoFuncionamento? agendamento,
    DateTime? atualizadaEm,
    bool? excluido,
  }) {
    return ItemLoja(
      id: id,
      nome: nome ?? this.nome,
      tipo: tipo ?? this.tipo,
      preco: preco ?? this.preco,
      precoCusto: precoCusto ?? this.precoCusto,
      codigoBarras: codigoBarras ?? this.codigoBarras,
      variantes: variantes ?? this.variantes,
      imagens: imagens ?? this.imagens,
      descricao: descricao ?? this.descricao,
      possuiDelivery: possuiDelivery ?? this.possuiDelivery,
      freteGratisAte: freteGratisAte ?? this.freteGratisAte,
      valorPorKm: valorPorKm ?? this.valorPorKm,
      estoqueMinimo: estoqueMinimo ?? this.estoqueMinimo,
      unidadeBase: unidadeBase ?? this.unidadeBase,
      consumoPorVenda: consumoPorVenda ?? this.consumoPorVenda,
      ativo: ativo ?? this.ativo,
      oculto: oculto ?? this.oculto,
      destaque: destaque ?? this.destaque,
      agendamento: agendamento ?? this.agendamento,
      atualizadaEm: atualizadaEm ?? this.atualizadaEm,
      excluido: excluido ?? this.excluido,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'nome': nome,
      'tipo': tipo?.name,
      'preco': preco,
      'precoCusto': precoCusto,
      'codigoBarras': codigoBarras,
      'variantes': variantes.map((v) => v.toJson()).toList(),
      'imagens': imagens,
      'descricao': descricao,
      'possuiDelivery': possuiDelivery,
      'freteGratisAte': freteGratisAte,
      'valorPorKm': valorPorKm,
      'estoqueMinimo': estoqueMinimo,
      'unidadeBase': unidadeBase.name,
      'consumoPorVenda': consumoPorVenda,
      'ativo': ativo,
      'oculto': oculto,
      if (destaque) 'destaque': true,
      'agendamento': agendamento.toJson(),
      if (atualizadaEm != null) 'atualizadaEm': atualizadaEm!.toIso8601String(),
      if (excluido) 'excluido': true,
    };
  }

  factory ItemLoja.fromJson(Map<String, dynamic> json) {
    final tipoTexto = json['tipo'] as String?;
    final unidadeTexto = json['unidadeBase'] as String?;
    final unidade = unidadeTexto == null
        ? UnidadeItemLoja.un
        : UnidadeItemLoja.values.firstWhere(
            (u) => u.name == unidadeTexto,
            orElse: () => UnidadeItemLoja.un,
          );
    return ItemLoja(
      id: json['id'] as String,
      nome: json['nome'] as String,
      tipo: tipoTexto == null
          ? null
          : TipoItemLoja.values.firstWhere(
              (t) => t.name == tipoTexto,
              orElse: () => TipoItemLoja.produto,
            ),
      preco: json['preco'] as String? ?? '',
      precoCusto: json['precoCusto'] as String? ?? '',
      codigoBarras: json['codigoBarras'] as String? ?? '',
      variantes: (json['variantes'] as List<dynamic>? ?? const [])
          .map((item) => VarianteItem.fromJson(item))
          .toList(),
      imagens: (json['imagens'] as List<dynamic>? ?? const [])
          .map((item) => item.toString())
          .toList(),
      descricao: json['descricao'] as String? ?? '',
      possuiDelivery: json['possuiDelivery'] as bool? ?? false,
      freteGratisAte: json['freteGratisAte'] as String? ?? '',
      valorPorKm: json['valorPorKm'] as String? ?? '',
      estoqueMinimo: json['estoqueMinimo'] as String? ?? '',
      unidadeBase: unidade,
      consumoPorVenda:
          (json['consumoPorVenda'] as num?)?.toDouble() ?? 1.0,
      ativo: json['ativo'] as bool? ?? true,
      oculto: json['oculto'] as bool? ?? false,
      destaque: json['destaque'] as bool? ?? false,
      agendamento: json['agendamento'] is Map<String, dynamic>
          ? AgendamentoFuncionamento.fromJson(
              json['agendamento'] as Map<String, dynamic>,
            )
          : const AgendamentoFuncionamento(),
      atualizadaEm: json['atualizadaEm'] != null
          ? DateTime.tryParse(json['atualizadaEm'] as String)
          : null,
      excluido: json['excluido'] as bool? ?? false,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ItemLoja && runtimeType == other.runtimeType && id == other.id;

  @override
  int get hashCode => id.hashCode;
}