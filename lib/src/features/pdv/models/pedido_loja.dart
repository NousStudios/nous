import 'package:nous/src/core/services/relogio_rede_service.dart';
import 'package:nous/src/core/utils/texto_utils.dart';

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

/// Registro estruturado e imutável de um recebimento/abatimento de fiado
/// vinculado a um [PedidoLoja] vendido à prazo.
class PagamentoFiado {
  final String id;
  final DateTime dataHora;
  final double valor;
  final String formaPagamento;
  final String autorCpf;
  final String autorNome;
  final String comentario;

  const PagamentoFiado({
    required this.id,
    required this.dataHora,
    required this.valor,
    required this.formaPagamento,
    this.autorCpf = '',
    this.autorNome = '',
    this.comentario = '',
  });

  PagamentoFiado copyWith({
    String? id,
    DateTime? dataHora,
    double? valor,
    String? formaPagamento,
    String? autorCpf,
    String? autorNome,
    String? comentario,
  }) {
    return PagamentoFiado(
      id: id ?? this.id,
      dataHora: dataHora ?? this.dataHora,
      valor: valor ?? this.valor,
      formaPagamento: formaPagamento ?? this.formaPagamento,
      autorCpf: autorCpf ?? this.autorCpf,
      autorNome: autorNome ?? this.autorNome,
      comentario: comentario ?? this.comentario,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'dataHora': dataHora.toIso8601String(),
      'valor': valor,
      'formaPagamento': formaPagamento,
      'autorCpf': autorCpf,
      'autorNome': autorNome,
      'comentario': comentario,
    };
  }

  factory PagamentoFiado.fromJson(Map<String, dynamic> json) {
    return PagamentoFiado(
      id: json['id'] as String? ?? '',
      dataHora: DateTime.tryParse(json['dataHora'] as String? ?? '') ??
          DateTime.now(),
      valor: (json['valor'] as num?)?.toDouble() ?? 0,
      formaPagamento: json['formaPagamento'] as String? ?? 'Dinheiro',
      autorCpf: json['autorCpf'] as String? ?? '',
      autorNome: json['autorNome'] as String? ?? '',
      comentario: json['comentario'] as String? ?? '',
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
  final List<PagamentoFiado> pagamentosFiado;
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
    this.pagamentosFiado = const [],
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

  /// Retorna os pagamentos descontando o [troco] (priorizando parcelas em
  /// Dinheiro) para que vendas mistas com troco não inflem o faturamento.
  List<PagamentoParcial> get pagamentosLiquidos {
    final brutos = todosPagamentos;
    if (brutos.isEmpty) return const [];
    if (pagamentosExtras.isEmpty || troco <= 0.0001) {
      return brutos;
    }

    var trocoRestante = troco;
    final resultado = brutos
        .map((p) => PagamentoParcial(forma: p.forma, valor: p.valor))
        .toList();

    // 1. Desconta troco prioritariamente de parcelas em Dinheiro
    for (var i = 0; i < resultado.length && trocoRestante > 0.0001; i++) {
      if (mesmaFormaPagamento(resultado[i].forma, 'Dinheiro')) {
        final abate = resultado[i].valor < trocoRestante
            ? resultado[i].valor
            : trocoRestante;
        resultado[i] = PagamentoParcial(
          forma: resultado[i].forma,
          valor: resultado[i].valor - abate,
        );
        trocoRestante -= abate;
      }
    }

    // 2. Se ainda restar troco, desconta das demais parcelas não-prazo
    for (var i = 0; i < resultado.length && trocoRestante > 0.0001; i++) {
      if (!mesmaFormaPagamento(resultado[i].forma, 'À Prazo')) {
        final abate = resultado[i].valor < trocoRestante
            ? resultado[i].valor
            : trocoRestante;
        resultado[i] = PagamentoParcial(
          forma: resultado[i].forma,
          valor: resultado[i].valor - abate,
        );
        trocoRestante -= abate;
      }
    }

    return resultado;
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

  double get totalAbatimentosFiado =>
      pagamentosFiado.fold<double>(0.0, (s, p) => s + p.valor);

  double get valorPagoEfetivo {
    final somaAbates = totalAbatimentosFiado;
    final maiorPago = valorPago >= somaAbates ? valorPago : somaAbates;
    if (quitado && valor > 0 && maiorPago < valor) {
      return valor;
    }
    if (valor > 0 && maiorPago > valor) {
      return valor;
    }
    return maiorPago;
  }

  bool get estaQuitado {
    if (quitado) return true;
    if (!temAPrazo || valor <= 0) return false;
    return valorPagoEfetivo >= valor - 0.005;
  }

  bool get aPrazoEmAberto =>
      !excluido && status != StatusPedido.cancelado && temAPrazo && !estaQuitado;

  double get valorRestante {
    if (estaQuitado) return 0.0;
    final restante = valor - valorPagoEfetivo;
    return restante <= 0.005 ? 0.0 : restante;
  }

  /// Verifica se este pedido pertence ao cliente informado.
  /// Quando o pedido possui `clienteId`, exige correspondência exata de ID
  /// para evitar misturar dívidas de clientes homônimos; só recorre ao nome
  /// normalizado em pedidos legados/avulsos sem `clienteId`.
  bool pertenceAoCliente(String clienteIdAlvo, {String? clienteNomeAlvo}) {
    if (clienteId != null && clienteId!.isNotEmpty) {
      return clienteId == clienteIdAlvo;
    }
    if (clienteNomeAlvo == null || clienteNomeAlvo.trim().isEmpty) {
      return false;
    }
    return TextoUtils.normalizarParaBusca(clienteNome) ==
        TextoUtils.normalizarParaBusca(clienteNomeAlvo);
  }

  /// Soma o saldo devedor à prazo em aberto de um cliente específico.
  /// Se [pedidoAtual] for informado, considera seu estado mais recente caso
  /// seja um pedido à prazo em aberto do cliente (mesmo antes de ser salvo).
  static double calcularDividaCliente(
    List<PedidoLoja> pedidos, {
    required String clienteId,
    String? clienteNome,
    PedidoLoja? pedidoAtual,
  }) {
    if (pedidos.isEmpty && pedidoAtual == null) return 0.0;
    var total = 0.0;
    var pedidoAtualContado = false;
    for (final p in pedidos) {
      final alvo = (pedidoAtual != null && p.id == pedidoAtual.id)
          ? pedidoAtual
          : p;
      if (pedidoAtual != null && p.id == pedidoAtual.id) {
        pedidoAtualContado = true;
      }
      if (alvo.aPrazoEmAberto &&
          alvo.pertenceAoCliente(clienteId, clienteNomeAlvo: clienteNome)) {
        total += alvo.valorRestante;
      }
    }
    if (pedidoAtual != null &&
        !pedidoAtualContado &&
        pedidoAtual.aPrazoEmAberto &&
        pedidoAtual.pertenceAoCliente(clienteId, clienteNomeAlvo: clienteNome)) {
      total += pedidoAtual.valorRestante;
    }
    return total;
  }

  PedidoLoja copyWith({
    int? numero,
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
    List<PagamentoFiado>? pagamentosFiado,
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
      numero: numero ?? this.numero,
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
      pagamentosFiado: pagamentosFiado ?? this.pagamentosFiado,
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
      if (pagamentosFiado.isNotEmpty)
        'pagamentosFiado': pagamentosFiado.map((p) => p.toJson()).toList(),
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
    final valorPedido = (json['valor'] as num).toDouble();
    final formaPgto = json['formaPagamento'] as String? ?? '';
    final extras = (json['pagamentosExtras'] as List<dynamic>? ?? const [])
        .map((p) => PagamentoParcial.fromJson(p as Map<String, dynamic>))
        .toList();
    final fiadoList = (json['pagamentosFiado'] as List<dynamic>? ?? const [])
        .map((p) => PagamentoFiado.fromJson(p as Map<String, dynamic>))
        .toList();
    final somaAbates = fiadoList.fold<double>(0.0, (s, p) => s + p.valor);
    final valorPagoRaw = (json['valorPago'] as num?)?.toDouble() ?? 0;
    final valorPagoBase = valorPagoRaw >= somaAbates
        ? valorPagoRaw
        : (valorPedido > 0 && somaAbates > valorPedido
            ? valorPedido
            : somaAbates);
    final temPrazo = extras.isNotEmpty
        ? extras.any((p) => p.forma.toLowerCase().contains('prazo'))
        : formaPgto.toLowerCase().contains('prazo');
    final quitadoNormalizado = (json['quitado'] as bool? ?? false) ||
        (temPrazo && valorPedido > 0 && valorPagoBase >= valorPedido - 0.005);
    final valorPagoNormalizado =
        quitadoNormalizado && valorPedido > 0 && valorPagoBase < valorPedido
            ? valorPedido
            : valorPagoBase;

    return PedidoLoja(
      id: json['id'] as String,
      numero: json['numero'] as int,
      clienteId: json['clienteId'] as String?,
      clienteNome: json['clienteNome'] as String,
      produtoNome: json['produtoNome'] as String,
      dataHora: DateTime.parse(json['dataHora'] as String),
      valor: valorPedido,
      temMensagem: json['temMensagem'] as bool? ?? false,
      status: StatusPedido.values.firstWhere(
        (s) => s.name == json['status'],
        orElse: () => StatusPedido.novo,
      ),
      comanda: json['comanda'] as String? ?? '',
      formaPagamento: formaPgto,
      pagamentosExtras: extras,
      pagamentosFiado: fiadoList,
      quitado: quitadoNormalizado,
      valorPago: valorPagoNormalizado,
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
  String formaPagamento = 'Dinheiro',
  String autorCpf = '',
  String autorNome = '',
  String comentario = '',
  DateTime? dataPagamento,
}) {
  final abertos = pedidos
      .where(
        (p) =>
            !p.excluido &&
            p.status != StatusPedido.cancelado &&
            p.temAPrazo &&
            !p.quitado &&
            p.pertenceAoCliente(clienteId, clienteNomeAlvo: clienteNome),
      )
      .toList();
  abertos.sort((a, b) => a.dataHora.compareTo(b.dataHora));

  var restante = valor;
  final agora = dataPagamento ?? DateTime.now();
  final atualizadaEmUtc = RelogioRedeService.agora().toUtc();
  final atualizados = <String, PedidoLoja>{};

  for (var i = 0; i < abertos.length; i++) {
    final pedido = abertos[i];
    if (restante <= 0.0001) break;
    final falta = pedido.valorRestante;
    if (falta <= 0.005) {
      if (!pedido.quitado) {
        atualizados[pedido.id] = pedido.copyWith(
          quitado: true,
          valorPago: pedido.valor,
          atualizadaEm: atualizadaEmUtc,
        );
      }
      continue;
    }
    final quitaIntegral = restante >= falta - 0.005;
    final valorAplicado = quitaIntegral ? falta : restante;
    final novoRegistro = PagamentoFiado(
      id: 'pgto_${pedido.id}_${agora.microsecondsSinceEpoch}_$i',
      dataHora: agora,
      valor: valorAplicado,
      formaPagamento: formaPagamento,
      autorCpf: autorCpf,
      autorNome: autorNome,
      comentario: comentario,
    );
    final novosPagamentosFiado = [...pedido.pagamentosFiado, novoRegistro];

    if (quitaIntegral) {
      atualizados[pedido.id] = pedido.copyWith(
        quitado: true,
        valorPago: pedido.valor,
        pagamentosFiado: novosPagamentosFiado,
        atualizadaEm: atualizadaEmUtc,
      );
      restante -= falta;
    } else {
      atualizados[pedido.id] = pedido.copyWith(
        valorPago: pedido.valorPagoEfetivo + restante,
        pagamentosFiado: novosPagamentosFiado,
        atualizadaEm: atualizadaEmUtc,
      );
      restante = 0;
    }
  }

  return pedidos.map((p) => atualizados[p.id] ?? p).toList();
}