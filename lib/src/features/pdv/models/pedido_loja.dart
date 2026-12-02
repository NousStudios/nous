enum StatusPedido { novo, aceito, concluido, cancelado }

class DadosComentario {
  final String texto;
  final String cpfAutor;
  final String nomeAutor;
  final String emailAutor;
  final DateTime dataHora;

  const DadosComentario({
    required this.texto,
    required this.cpfAutor,
    required this.nomeAutor,
    required this.emailAutor,
    required this.dataHora,
  });
}

class PagamentoParcial {
  final String forma;
  final double valor;

  const PagamentoParcial({
    required this.forma,
    required this.valor,
  });

  PagamentoParcial copyWith({String? forma, double? valor}) {
    return PagamentoParcial(
      forma: forma ?? this.forma,
      valor: valor ?? this.valor,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'forma': forma,
      'valor': valor,
    };
  }

  factory PagamentoParcial.fromJson(Map<String, dynamic> json) {
    return PagamentoParcial(
      forma: json['forma'] as String? ?? '',
      valor: (json['valor'] as num?)?.toDouble() ?? 0,
    );
  }
}

class AcompanhamentoEscolhido {
  final String itemId;
  final String nomeItem;
  final double precoItem;
  final int quantidadePorUnidade;

  const AcompanhamentoEscolhido({
    required this.itemId,
    required this.nomeItem,
    required this.precoItem,
    required this.quantidadePorUnidade,
  });

  Map<String, dynamic> toJson() {
    return {
      'itemId': itemId,
      'nomeItem': nomeItem,
      'precoItem': precoItem,
      'quantidadePorUnidade': quantidadePorUnidade,
    };
  }

  factory AcompanhamentoEscolhido.fromJson(Map<String, dynamic> json) {
    return AcompanhamentoEscolhido(
      itemId: json['itemId'] as String,
      nomeItem: json['nomeItem'] as String,
      precoItem: (json['precoItem'] as num).toDouble(),
      quantidadePorUnidade: json['quantidadePorUnidade'] as int,
    );
  }
}

class ItemVendido {
  final String itemId;
  final String nomeItem;
  final String foto;
  final String? categoriaId;
  final String? nomeCategoria;
  final String varianteNome;
  final double precoItem;
  final double precoCategoria;
  final int quantidade;
  final List<AcompanhamentoEscolhido> acompanhamentos;
  final String observacao;

  const ItemVendido({
    required this.itemId,
    required this.nomeItem,
    this.foto = '',
    this.categoriaId,
    this.nomeCategoria,
    this.varianteNome = '',
    required this.precoItem,
    this.precoCategoria = 0,
    required this.quantidade,
    this.acompanhamentos = const [],
    this.observacao = '',
  });

  ItemVendido copyWith({
    String? itemId,
    String? nomeItem,
    String? foto,
    String? categoriaId,
    String? nomeCategoria,
    String? varianteNome,
    double? precoItem,
    double? precoCategoria,
    int? quantidade,
    List<AcompanhamentoEscolhido>? acompanhamentos,
    String? observacao,
  }) {
    return ItemVendido(
      itemId: itemId ?? this.itemId,
      nomeItem: nomeItem ?? this.nomeItem,
      foto: foto ?? this.foto,
      categoriaId: categoriaId ?? this.categoriaId,
      nomeCategoria: nomeCategoria ?? this.nomeCategoria,
      varianteNome: varianteNome ?? this.varianteNome,
      precoItem: precoItem ?? this.precoItem,
      precoCategoria: precoCategoria ?? this.precoCategoria,
      quantidade: quantidade ?? this.quantidade,
      acompanhamentos: acompanhamentos ?? this.acompanhamentos,
      observacao: observacao ?? this.observacao,
    );
  }

  double get totalDosAcompanhamentosPorUnidade => acompanhamentos.fold<double>(
        0,
        (soma, a) => soma + (a.precoItem * a.quantidadePorUnidade),
      );

  double get precoBase => precoItem + precoCategoria;

  double get subtotalBase => precoBase * quantidade;

  double get precoUnitario =>
      precoBase + totalDosAcompanhamentosPorUnidade;

  double get subtotal => precoUnitario * quantidade;

  double get subtotalDosAcompanhamentos =>
      totalDosAcompanhamentosPorUnidade * quantidade;

  String get nomeExibicao {
    final base = (nomeCategoria != null && nomeCategoria!.isNotEmpty)
        ? '$nomeCategoria $nomeItem'
        : nomeItem;
    if (varianteNome.isNotEmpty) {
      return '$base ($varianteNome)';
    }
    return base;
  }

  Map<String, dynamic> toJson() {
    return {
      'itemId': itemId,
      'nomeItem': nomeItem,
      'foto': foto,
      'categoriaId': categoriaId,
      'nomeCategoria': nomeCategoria,
      'varianteNome': varianteNome,
      'precoItem': precoItem,
      'precoCategoria': precoCategoria,
      'quantidade': quantidade,
      'acompanhamentos': acompanhamentos.map((a) => a.toJson()).toList(),
      'observacao': observacao,
    };
  }

  factory ItemVendido.fromJson(Map<String, dynamic> json) {
    return ItemVendido(
      itemId: json['itemId'] as String,
      nomeItem: json['nomeItem'] as String,
      foto: json['foto'] as String? ?? '',
      categoriaId: json['categoriaId'] as String?,
      nomeCategoria: json['nomeCategoria'] as String?,
      varianteNome: json['varianteNome'] as String? ?? '',
      precoItem: (json['precoItem'] as num).toDouble(),
      precoCategoria: (json['precoCategoria'] as num?)?.toDouble() ?? 0,
      quantidade: json['quantidade'] as int,
      acompanhamentos: (json['acompanhamentos'] as List<dynamic>? ?? const [])
          .map((a) =>
              AcompanhamentoEscolhido.fromJson(a as Map<String, dynamic>))
          .toList(),
      observacao: json['observacao'] as String? ?? '',
    );
  }
}

class PedidoLoja {
  final String id;
  final int numero;
  final String? clienteId;
  final String clienteNome;
  final String produtoNome;
  final DateTime dataHora;
  final double valor;
  final bool temMensagem;
  final StatusPedido status;
  final String comanda;
  final String formaPagamento;
  final List<PagamentoParcial> pagamentosExtras;
  final bool quitado;
  final double valorPago;
  final double valorRecebido;
  final double troco;
  final List<ItemVendido> itens;
  final double frete;
  final double desconto;
  final double acrescimo;
  final String nomeVendedor;
  final String cnpjVendedor;
  final String comentario;
  final String comentarioAutorCpf;
  final String comentarioAutorNome;
  final String comentarioAutorEmail;
  final DateTime? comentarioDataHora;
  final String motivoCancelamento;
  final DateTime? dataHoraCancelamento;
  final String canceladoPorCpf;
  final String canceladoPorNome;
  final bool estoqueEstornado;
  final String lojaId;
  final String modalidadeEntrega;
  final String enderecoEntrega;
  final String corridaFreteId;
  final String entregadorNome;
  final DateTime? atualizadaEm;
  final bool excluido;

  const PedidoLoja({
    required this.id,
    required this.numero,
    this.clienteId,
    required this.clienteNome,
    required this.produtoNome,
    required this.dataHora,
    required this.valor,
    this.temMensagem = false,
    this.status = StatusPedido.novo,
    this.comanda = '',
    this.formaPagamento = '',
    this.pagamentosExtras = const [],
    this.quitado = false,
    this.valorPago = 0,
    this.valorRecebido = 0,
    this.troco = 0,
    this.itens = const [],
    this.frete = 0,
    this.desconto = 0,
    this.acrescimo = 0,
    this.nomeVendedor = '',
    this.cnpjVendedor = '',
    this.comentario = '',
    this.comentarioAutorCpf = '',
    this.comentarioAutorNome = '',
    this.comentarioAutorEmail = '',
    this.comentarioDataHora,
    this.motivoCancelamento = '',
    this.dataHoraCancelamento,
    this.canceladoPorCpf = '',
    this.canceladoPorNome = '',
    this.estoqueEstornado = false,
    this.lojaId = '',
    this.modalidadeEntrega = '',
    this.enderecoEntrega = '',
    this.corridaFreteId = '',
    this.entregadorNome = '',
    this.atualizadaEm,
    this.excluido = false,
  });

  List<PagamentoParcial> get todosPagamentos {
    if (pagamentosExtras.isNotEmpty) return pagamentosExtras;
    if (formaPagamento.isEmpty) return const [];
    return [PagamentoParcial(forma: formaPagamento, valor: valor)];
  }

  bool get temAPrazo => todosPagamentos.any((p) {
        final f = p.forma.trim().toLowerCase();
        return f == 'à prazo' || f == 'a prazo' || f.contains('prazo');
      });

  /// Compara uma forma de pagamento salva no pedido com um filtro selecionado,
  /// normalizando maiúsculas, acentos e abreviações ('Cartão de Crédito' <-> 'Crédito',
  /// 'À prazo' <-> 'À Prazo', 'PIX' <-> 'Pix').
  static bool mesmaFormaPagamento(String formaPedido, String filtro) {
    String norm(String s) => s
        .trim()
        .toLowerCase()
        .replaceAll('á', 'a')
        .replaceAll('à', 'a')
        .replaceAll('ã', 'a')
        .replaceAll('é', 'e')
        .replaceAll('ê', 'e')
        .replaceAll('í', 'i')
        .replaceAll('ó', 'o')
        .replaceAll('ô', 'o')
        .replaceAll('ú', 'u');

    final p = norm(formaPedido);
    final f = norm(filtro);
    if (p.isEmpty || f.isEmpty) return false;
    if (p == f) return true;
    if (f == 'credito' && p.contains('credito')) return true;
    if (f == 'debito' && p.contains('debito')) return true;
    if (f == 'a prazo' && (p.contains('prazo') || p.contains('fiado'))) {
      return true;
    }
    return p.contains(f) || f.contains(p);
  }

  bool get aPrazoEmAberto =>
      status != StatusPedido.cancelado && temAPrazo && !quitado;

  double get valorRestante {
    final restante = valor - valorPago;
    return restante < 0 ? 0 : restante;
  }

  PedidoLoja copyWith({
    String? clienteId,
    String? clienteNome,
    String? produtoNome,
    DateTime? dataHora,
    double? valor,
    bool? temMensagem,
    StatusPedido? status,
    String? comanda,
    String? formaPagamento,
    List<PagamentoParcial>? pagamentosExtras,
    bool? quitado,
    double? valorPago,
    double? valorRecebido,
    double? troco,
    List<ItemVendido>? itens,
    double? frete,
    double? desconto,
    double? acrescimo,
    String? comentario,
    String? comentarioAutorCpf,
    String? comentarioAutorNome,
    String? comentarioAutorEmail,
    DateTime? comentarioDataHora,
    bool limparComentario = false,
    String? motivoCancelamento,
    DateTime? dataHoraCancelamento,
    String? canceladoPorCpf,
    String? canceladoPorNome,
    bool? estoqueEstornado,
    String? nomeVendedor,
    String? cnpjVendedor,
    String? lojaId,
    String? modalidadeEntrega,
    String? enderecoEntrega,
    String? corridaFreteId,
    String? entregadorNome,
    DateTime? atualizadaEm,
    bool? excluido,
  }) {
    return PedidoLoja(
      id: id,
      numero: numero,
      clienteId: clienteId ?? this.clienteId,
      clienteNome: clienteNome ?? this.clienteNome,
      produtoNome: produtoNome ?? this.produtoNome,
      dataHora: dataHora ?? this.dataHora,
      valor: valor ?? this.valor,
      temMensagem: temMensagem ?? this.temMensagem,
      status: status ?? this.status,
      comanda: comanda ?? this.comanda,
      formaPagamento: formaPagamento ?? this.formaPagamento,
      pagamentosExtras: pagamentosExtras ?? this.pagamentosExtras,
      quitado: quitado ?? this.quitado,
      valorPago: valorPago ?? this.valorPago,
      valorRecebido: valorRecebido ?? this.valorRecebido,
      troco: troco ?? this.troco,
      itens: itens ?? this.itens,
      frete: frete ?? this.frete,
      desconto: desconto ?? this.desconto,
      acrescimo: acrescimo ?? this.acrescimo,
      nomeVendedor: nomeVendedor ?? this.nomeVendedor,
      cnpjVendedor: cnpjVendedor ?? this.cnpjVendedor,
      comentario: limparComentario ? '' : (comentario ?? this.comentario),
      comentarioAutorCpf: limparComentario
          ? ''
          : (comentarioAutorCpf ?? this.comentarioAutorCpf),
      comentarioAutorNome: limparComentario
          ? ''
          : (comentarioAutorNome ?? this.comentarioAutorNome),
      comentarioAutorEmail: limparComentario
          ? ''
          : (comentarioAutorEmail ?? this.comentarioAutorEmail),
      comentarioDataHora: limparComentario
          ? null
          : (comentarioDataHora ?? this.comentarioDataHora),
      motivoCancelamento: motivoCancelamento ?? this.motivoCancelamento,
      dataHoraCancelamento: dataHoraCancelamento ?? this.dataHoraCancelamento,
      canceladoPorCpf: canceladoPorCpf ?? this.canceladoPorCpf,
      canceladoPorNome: canceladoPorNome ?? this.canceladoPorNome,
      estoqueEstornado: estoqueEstornado ?? this.estoqueEstornado,
      lojaId: lojaId ?? this.lojaId,
      modalidadeEntrega: modalidadeEntrega ?? this.modalidadeEntrega,
      enderecoEntrega: enderecoEntrega ?? this.enderecoEntrega,
      corridaFreteId: corridaFreteId ?? this.corridaFreteId,
      entregadorNome: entregadorNome ?? this.entregadorNome,
      atualizadaEm: atualizadaEm ?? this.atualizadaEm,
      excluido: excluido ?? this.excluido,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'numero': numero,
      'clienteId': clienteId,
      'clienteNome': clienteNome,
      'produtoNome': produtoNome,
      'dataHora': dataHora.toIso8601String(),
      'valor': valor,
      'temMensagem': temMensagem,
      'status': status.name,
      'comanda': comanda,
      'formaPagamento': formaPagamento,
      'pagamentosExtras': pagamentosExtras.map((p) => p.toJson()).toList(),
      'quitado': quitado,
      'valorPago': valorPago,
      'valorRecebido': valorRecebido,
      'troco': troco,
      'itens': itens.map((i) => i.toJson()).toList(),
      'frete': frete,
      'desconto': desconto,
      'acrescimo': acrescimo,
      'nomeVendedor': nomeVendedor,
      'cnpjVendedor': cnpjVendedor,
      'comentario': comentario,
      'comentarioAutorCpf': comentarioAutorCpf,
      'comentarioAutorNome': comentarioAutorNome,
      'comentarioAutorEmail': comentarioAutorEmail,
      'comentarioDataHora': comentarioDataHora?.toIso8601String(),
      'motivoCancelamento': motivoCancelamento,
      'dataHoraCancelamento': dataHoraCancelamento?.toIso8601String(),
      'canceladoPorCpf': canceladoPorCpf,
      'canceladoPorNome': canceladoPorNome,
      'estoqueEstornado': estoqueEstornado,
      'lojaId': lojaId,
      'modalidadeEntrega': modalidadeEntrega,
      'enderecoEntrega': enderecoEntrega,
      'corridaFreteId': corridaFreteId,
      'entregadorNome': entregadorNome,
      if (atualizadaEm != null)
        'atualizadaEm': atualizadaEm!.toIso8601String(),
      'excluido': excluido,
    };
  }

  factory PedidoLoja.fromJson(Map<String, dynamic> json) {
    final dataHoraComentario = json['comentarioDataHora'] as String?;
    final dataHoraCancelamentoStr = json['dataHoraCancelamento'] as String?;
    final atualizadaEmStr = json['atualizadaEm'] as String?;
    return PedidoLoja(
      id: json['id'] as String,
      numero: json['numero'] as int,
      clienteId: json['clienteId'] as String?,
      clienteNome: json['clienteNome'] as String,
      produtoNome: json['produtoNome'] as String,
      dataHora: DateTime.parse(json['dataHora'] as String),
      valor: (json['valor'] as num).toDouble(),
      temMensagem: json['temMensagem'] as bool? ?? false,
      status: StatusPedido.values.firstWhere(
        (s) => s.name == json['status'],
        orElse: () => StatusPedido.novo,
      ),
      comanda: json['comanda'] as String? ?? '',
      formaPagamento: json['formaPagamento'] as String? ?? '',
      pagamentosExtras:
          (json['pagamentosExtras'] as List<dynamic>? ?? const [])
              .map((p) => PagamentoParcial.fromJson(p as Map<String, dynamic>))
              .toList(),
      quitado: json['quitado'] as bool? ?? false,
      valorPago: (json['valorPago'] as num?)?.toDouble() ?? 0,
      valorRecebido: (json['valorRecebido'] as num?)?.toDouble() ?? 0,
      troco: (json['troco'] as num?)?.toDouble() ?? 0,
      itens: (json['itens'] as List<dynamic>? ?? const [])
          .map((i) => ItemVendido.fromJson(i as Map<String, dynamic>))
          .toList(),
      frete: (json['frete'] as num?)?.toDouble() ?? 0,
      desconto: (json['desconto'] as num?)?.toDouble() ?? 0,
      acrescimo: (json['acrescimo'] as num?)?.toDouble() ?? 0,
      nomeVendedor: json['nomeVendedor'] as String? ?? '',
      cnpjVendedor: json['cnpjVendedor'] as String? ?? '',
      comentario: json['comentario'] as String? ?? '',
      comentarioAutorCpf: json['comentarioAutorCpf'] as String? ?? '',
      comentarioAutorNome: json['comentarioAutorNome'] as String? ?? '',
      comentarioAutorEmail: json['comentarioAutorEmail'] as String? ?? '',
      comentarioDataHora: dataHoraComentario == null
          ? null
          : DateTime.tryParse(dataHoraComentario),
      motivoCancelamento: json['motivoCancelamento'] as String? ?? '',
      dataHoraCancelamento: dataHoraCancelamentoStr == null
          ? null
          : DateTime.tryParse(dataHoraCancelamentoStr),
      canceladoPorCpf: json['canceladoPorCpf'] as String? ?? '',
      canceladoPorNome: json['canceladoPorNome'] as String? ?? '',
      estoqueEstornado: json['estoqueEstornado'] as bool? ?? false,
      lojaId: json['lojaId'] as String? ?? '',
      modalidadeEntrega: json['modalidadeEntrega'] as String? ?? '',
      enderecoEntrega: json['enderecoEntrega'] as String? ?? '',
      corridaFreteId: json['corridaFreteId'] as String? ?? '',
      entregadorNome: json['entregadorNome'] as String? ?? '',
      atualizadaEm:
          atualizadaEmStr == null ? null : DateTime.tryParse(atualizadaEmStr),
      excluido: json['excluido'] as bool? ?? false,
    );
  }
}

List<PedidoLoja> aplicarPagamentoAPrazo(
  List<PedidoLoja> pedidos,
  String clienteId,
  double valor, {
  String? clienteNome,
}) {
  final nomeLimpo = clienteNome?.trim().toLowerCase();
  final abertos = pedidos.where((p) {
    if (!p.aPrazoEmAberto) return false;
    if (p.clienteId == clienteId) return true;
    if (nomeLimpo != null &&
        nomeLimpo.isNotEmpty &&
        p.clienteNome.trim().toLowerCase() == nomeLimpo) {
      return true;
    }
    return false;
  }).toList();
  abertos.sort((a, b) => a.dataHora.compareTo(b.dataHora));

  var restante = valor;
  final atualizados = <String, PedidoLoja>{};

  for (final pedido in abertos) {
    if (restante <= 0.0001) break;
    final falta = pedido.valorRestante;
    if (restante >= falta - 0.005) {
      atualizados[pedido.id] =
          pedido.copyWith(quitado: true, valorPago: pedido.valor);
      restante -= falta;
    } else {
      atualizados[pedido.id] =
          pedido.copyWith(valorPago: pedido.valorPago + restante);
      restante = 0;
    }
  }

  return pedidos.map((p) => atualizados[p.id] ?? p).toList();
}