import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/pdv/models/categoria_loja.dart';
import 'package:nous/src/features/pdv/models/cliente.dart';
import 'package:nous/src/features/pdv/models/grupo_componentes_loja.dart';
import 'package:nous/src/features/pdv/models/item_loja.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/models/pedido_programado.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/services/helpers/item_comanda_montagem_helper.dart';
import 'package:nous/src/features/pdv/views/dialogs/dialog_comentario_comanda.dart';
import 'package:nous/src/features/pdv/views/widgets/nova_venda/campos_cliente_comanda_checkbox_widget.dart';
import 'package:nous/src/features/pdv/views/widgets/programar_pedido/bloco_frequencia_horario_widget.dart';
import 'package:nous/src/features/pdv/views/widgets/programar_pedido/bloco_selecao_item_programado_widget.dart';
import 'package:nous/src/features/pdv/views/widgets/programar_pedido/bloco_comanda_programada_widget.dart';
import 'package:nous/src/features/pdv/views/widgets/programar_pedido/bloco_servico_fretes_programado_widget.dart';
import 'package:nous/src/features/pdv/views/widgets/programar_pedido/programar_pedido_helper.dart';

double _precoComoNumero(String texto) =>
    ItemComandaMontagemHelper.parsePreco(texto);

String _valorFormatado(double valor) =>
    ItemComandaMontagemHelper.formatarMoeda(valor);

class ProgramarPedidoDialog extends StatefulWidget {
  final String lojaId;
  final Cliente cliente;
  final PedidoProgramado? pedidoExistente;

  const ProgramarPedidoDialog({
    super.key,
    required this.lojaId,
    required this.cliente,
    this.pedidoExistente,
  });

  static Future<bool?> mostrar(
    BuildContext context, {
    required String lojaId,
    required Cliente cliente,
    PedidoProgramado? pedidoExistente,
  }) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (_) => ProgramarPedidoDialog(
        lojaId: lojaId,
        cliente: cliente,
        pedidoExistente: pedidoExistente,
      ),
    );
  }

  @override
  State<ProgramarPedidoDialog> createState() => _ProgramarPedidoDialogState();
}

class _ProgramarPedidoDialogState extends State<ProgramarPedidoDialog> {
  // Modo de Programação: 'dias_semana' (contratos/semanal) ou 'calendario' (datas específicas)
  String _modoProgramacao = 'dias_semana';

  // Dias da Semana (1 = Seg, 2 = Ter, 3 = Qua, 4 = Qui, 5 = Sex, 6 = Sáb, 7 = Dom)
  final Set<int> _diasSemanaSelecionados = {1, 2, 3, 4, 5}; // Padrão Dias Úteis

  // Calendário interativo de datas específicas
  DateTime _mesCalendario = DateTime(DateTime.now().year, DateTime.now().month, 1);
  final Set<DateTime> _datasEspecificasSelecionadas = {
    DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day),
  };

  // Horário
  TimeOfDay _horarioSelecionado = const TimeOfDay(hour: 12, minute: 0);
  late final TextEditingController _horarioController;
  final FocusNode _horarioFocusNode = FocusNode();
  bool _mouseSobreHorario = false;

  // Lista de Itens do Pedido
  final List<ItemVendido> _itensAdicionados = [];

  // Estado do item atual em seleção
  CategoriaLoja? _categoriaSelecionada;
  bool _modoItemSolto = false;
  ItemLoja? _itemSelecionado;
  VarianteItem? _varianteSelecionada;
  int _quantidadeItem = 1;
  final Map<String, int> _acompanhamentosQuantidades = {};
  final _obsItemController = TextEditingController();

  // Pagamento e Observações do Pedido
  String _formaPagamento = 'Dinheiro';
  final _obsGeralController = TextEditingController();
  final _freteController = TextEditingController();
  final _descontoController = TextEditingController();
  final _acrescimoController = TextEditingController();

  // Campos específicos para Fretes e Viagens
  String _tipoServicoFretes = 'entrega';
  final _origemFretesCtrl = TextEditingController();
  final _destinoFretesCtrl = TextEditingController();
  final _kmFretesCtrl = TextEditingController();
  final _valorFretesCtrl = TextEditingController();
  List<String>? _camposClientePersonalizados;
  EnderecoCliente? _enderecoSelecionado;

  static const List<String> _formas = [
    'Dinheiro',
    'Pix',
    'Débito',
    'Crédito',
    'Voucher',
    'À Prazo',
  ];

  @override
  void initState() {
    super.initState();
    final existente = widget.pedidoExistente;
    if (existente != null) {
      final ehCalendario = existente.modoProgramacao == 'calendario' ||
          existente.modoProgramacao == 'datas_especificas' ||
          (!existente.recorrente && existente.datasEspecificas.isNotEmpty);
      _modoProgramacao = ehCalendario ? 'calendario' : 'dias_semana';
      if (existente.diasSemana.isNotEmpty) {
        _diasSemanaSelecionados
          ..clear()
          ..addAll(existente.diasSemana);
      }
      if (existente.datasEspecificas.isNotEmpty) {
        _datasEspecificasSelecionadas
          ..clear()
          ..addAll(existente.datasEspecificas
              .map((d) => DateTime(d.year, d.month, d.day)));
        final primeira = _datasEspecificasSelecionadas.first;
        _mesCalendario = DateTime(primeira.year, primeira.month, 1);
      } else if (existente.dataProgramada != null) {
        final d = existente.dataProgramada!;
        _datasEspecificasSelecionadas
          ..clear()
          ..add(DateTime(d.year, d.month, d.day));
        _mesCalendario = DateTime(d.year, d.month, 1);
      }
      final partes = existente.horario.trim().split(':');
      if (partes.length == 2) {
        final h = int.tryParse(partes[0]);
        final m = int.tryParse(partes[1]);
        if (h != null && h >= 0 && h < 24 && m != null && m >= 0 && m < 60) {
          _horarioSelecionado = TimeOfDay(hour: h, minute: m);
        }
      }
      _itensAdicionados.addAll(existente.itens);
      if (_formas.contains(existente.formaPagamento)) {
        _formaPagamento = existente.formaPagamento;
      }
      _obsGeralController.text = existente.observacao;
      if (existente.frete > 0) {
        _freteController.text =
            existente.frete.toStringAsFixed(2).replaceAll('.', ',');
      }
      if (existente.desconto > 0) {
        _descontoController.text =
            existente.desconto.toStringAsFixed(2).replaceAll('.', ',');
      }
      if (existente.acrescimo > 0) {
        _acrescimoController.text =
            existente.acrescimo.toStringAsFixed(2).replaceAll('.', ',');
      }
      if (existente.camposClienteComanda != null) {
        _camposClientePersonalizados = List.of(existente.camposClienteComanda!);
      }
      final enderecosCli = widget.cliente.todosEnderecos;
      if (enderecosCli.isNotEmpty) {
        final extEnd = existente.clienteEndereco.trim();
        _enderecoSelecionado = enderecosCli
                .where((e) =>
                    extEnd.isNotEmpty &&
                    (e.formatado == extEnd ||
                        EnderecoCliente.gerarChaveNormalizada(
                              endereco: e.endereco,
                              numero: e.numero,
                            ) ==
                            EnderecoCliente.gerarChaveNormalizada(
                              endereco: extEnd,
                            )))
                .firstOrNull ??
            enderecosCli.first;
      }
    } else {
      final enderecosCli = widget.cliente.todosEnderecos;
      _enderecoSelecionado =
          enderecosCli.isNotEmpty ? enderecosCli.first : null;
      final regra =
          widget.cliente.resolverFreteParaEndereco(_enderecoSelecionado);
      if (regra != null && !regra.isento && regra.valor > 0) {
        _freteController.text =
            regra.valor.toStringAsFixed(2).replaceAll('.', ',');
      }
    }

    // Pré-preenche dados de Fretes e Viagens se existentes ou pelo cliente
    if (existente != null &&
        existente.itens.any((i) => i.itemId.startsWith('srv_fretes_'))) {
      final srv =
          existente.itens.firstWhere((i) => i.itemId.startsWith('srv_fretes_'));
      _tipoServicoFretes =
          srv.itemId == 'srv_fretes_viagem' ? 'viagem' : 'entrega';
      _valorFretesCtrl.text =
          existente.valorTotal.toStringAsFixed(2).replaceAll('.', ',');
      _destinoFretesCtrl.text = existente.clienteEndereco;
      final obs = srv.observacao;
      final matchOrigem = RegExp(r'Origem:\s*([^|]+)').firstMatch(obs);
      if (matchOrigem != null) {
        _origemFretesCtrl.text = matchOrigem.group(1)?.trim() ?? '';
      }
      final matchKm = RegExp(r'(\d+(?:[.,]\d+)?)\s*km').firstMatch(obs);
      if (matchKm != null) {
        _kmFretesCtrl.text = matchKm.group(1) ?? '';
      }
    } else if (widget.cliente.endereco.trim().isNotEmpty) {
      _origemFretesCtrl.text = [
        widget.cliente.endereco,
        widget.cliente.numero,
      ].where((e) => e.trim().isNotEmpty).join(', ');
    }

    _horarioController = TextEditingController(
      text: _formatarHora(_horarioSelecionado),
    );
    _horarioFocusNode.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _horarioFocusNode.dispose();
    _horarioController.dispose();
    _obsItemController.dispose();
    _obsGeralController.dispose();
    _freteController.dispose();
    _descontoController.dispose();
    _acrescimoController.dispose();
    _origemFretesCtrl.dispose();
    _destinoFretesCtrl.dispose();
    _kmFretesCtrl.dispose();
    _valorFretesCtrl.dispose();
    super.dispose();
  }

  String _formatarHora(TimeOfDay t) {
    final h = t.hour.toString().padLeft(2, '0');
    final m = t.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  void _sincronizarHorarioDoTexto() {
    final partes = _horarioController.text.trim().split(':');
    if (partes.length == 2) {
      final h = int.tryParse(partes[0]);
      final m = int.tryParse(partes[1]);
      if (h != null && h >= 0 && h < 24 && m != null && m >= 0 && m < 60) {
        _horarioSelecionado = TimeOfDay(hour: h, minute: m);
      }
    }
  }

  void _aoDigitarHorario(String valor) {
    final partes = valor.trim().split(':');
    if (partes.length == 2 && partes[0].length == 2 && partes[1].length == 2) {
      final h = int.tryParse(partes[0]);
      final m = int.tryParse(partes[1]);
      if (h != null && h >= 0 && h < 24 && m != null && m >= 0 && m < 60) {
        setState(() {
          _horarioSelecionado = TimeOfDay(hour: h, minute: m);
        });
      }
    }
  }

  double get _subtotalItemAtual {
    if (_itemSelecionado == null) return 0.0;
    final loja = context.read<PdvProvider>().buscarPorId(widget.lojaId);
    return ItemComandaMontagemHelper.calcularSubtotalItem(
      item: _itemSelecionado!,
      variante: _varianteSelecionada,
      modoItemSolto: _modoItemSolto,
      categoria: _categoriaSelecionada,
      acompanhamentosQuantidades: _acompanhamentosQuantidades,
      itensDisponiveis: loja?.itensLoja ?? const [],
      quantidade: _quantidadeItem,
    );
  }

  double get _freteAtual => _precoComoNumero(_freteController.text);
  double get _descontoAtual => _precoComoNumero(_descontoController.text);
  double get _acrescimoAtual => _precoComoNumero(_acrescimoController.text);

  double get _totalGeralPedido {
    final subtotal = _itensAdicionados.fold<double>(0.0, (s, i) => s + i.subtotal);
    final total = subtotal + _freteAtual + _acrescimoAtual - _descontoAtual;
    return total < 0 ? 0.0 : total;
  }

  void _adicionarItemAoPedido() {
    if (_itemSelecionado == null) return;
    final loja = context.read<PdvProvider>().buscarPorId(widget.lojaId);
    final novoItemVendido = ItemComandaMontagemHelper.montarItemVendido(
      item: _itemSelecionado!,
      variante: _varianteSelecionada,
      modoItemSolto: _modoItemSolto,
      categoria: _categoriaSelecionada,
      acompanhamentosQuantidades: _acompanhamentosQuantidades,
      itensDisponiveis: loja?.itensLoja ?? const [],
      quantidade: _quantidadeItem,
      observacao: _obsItemController.text,
    );

    setState(() {
      _itensAdicionados.add(novoItemVendido);
      _itemSelecionado = null;
      _varianteSelecionada = null;
      _quantidadeItem = 1;
      _acompanhamentosQuantidades.clear();
      _obsItemController.clear();
    });
  }

  void _ajustarMinutos(int deltaMinutos) {
    _sincronizarHorarioDoTexto();
    var novoMinuto = _horarioSelecionado.minute + deltaMinutos;
    var novaHora = _horarioSelecionado.hour;
    if (novoMinuto >= 60) {
      novoMinuto = novoMinuto - 60;
      novaHora = (novaHora + 1) % 24;
    } else if (novoMinuto < 0) {
      novoMinuto = novoMinuto + 60;
      novaHora = (novaHora - 1 + 24) % 24;
    }
    final novo = TimeOfDay(hour: novaHora, minute: novoMinuto);
    setState(() {
      _horarioSelecionado = novo;
      _horarioController.text = _formatarHora(novo);
    });
  }


  Future<void> _salvarPedidoProgramado() async {
    _sincronizarHorarioDoTexto();
    final loja = context.read<PdvProvider>().buscarPorId(widget.lojaId);
    final ehFretes = loja?.ehFretesEViagens ?? false;

    final List<ItemVendido> itensParaSalvar;
    final double valorParaSalvar;
    final String enderecoParaSalvar;

    if (ehFretes) {
      final valor = _precoComoNumero(_valorFretesCtrl.text.trim());
      if (valor <= 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Informe um valor válido para o serviço programado.'),
          ),
        );
        return;
      }
      final origem = _origemFretesCtrl.text.trim();
      final destino = _destinoFretesCtrl.text.trim();
      final km = _precoComoNumero(_kmFretesCtrl.text.trim());
      itensParaSalvar = [
        ProgramarPedidoHelper.montarItemServicoFretes(
          tipoServico: _tipoServicoFretes,
          origem: origem,
          destino: destino,
          km: km,
          valor: valor,
        ),
      ];
      valorParaSalvar = valor;
      enderecoParaSalvar = destino.isNotEmpty
          ? destino
          : [widget.cliente.endereco, widget.cliente.numero]
              .where((e) => e.trim().isNotEmpty)
              .join(', ');
    } else {
      if (_itensAdicionados.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Adicione pelo menos um item ao pedido.')),
        );
        return;
      }
      final subtotalItens =
          _itensAdicionados.fold<double>(0.0, (s, i) => s + i.subtotal);
      final brutoPedido = subtotalItens + _freteAtual + _acrescimoAtual;
      if (_descontoAtual > brutoPedido + 0.005) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('O desconto não pode exceder o valor bruto do pedido.'),
          ),
        );
        return;
      }
      itensParaSalvar = _itensAdicionados;
      valorParaSalvar = _totalGeralPedido;
      enderecoParaSalvar = _enderecoSelecionado != null &&
              !_enderecoSelecionado!.vazio
          ? _enderecoSelecionado!.formatado
          : [
              widget.cliente.endereco,
              widget.cliente.numero,
            ].where((e) => e.trim().isNotEmpty).join(', ');
    }

    if (_modoProgramacao == 'dias_semana' && _diasSemanaSelecionados.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text(
                'Selecione ao menos um dia da semana para o agendamento.')),
      );
      return;
    }

    if (_modoProgramacao == 'calendario' && _datasEspecificasSelecionadas.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Selecione ao menos uma data no calendário.')),
      );
      return;
    }

    final diasSemanaList = _diasSemanaSelecionados.toList()..sort();
    final datasList = _datasEspecificasSelecionadas.toList()..sort();

    final existente = widget.pedidoExistente;
    final registro = ProgramarPedidoHelper.criarOuAtualizar(
      existente: existente,
      lojaId: widget.lojaId,
      cliente: widget.cliente,
      enderecoParaSalvar: enderecoParaSalvar,
      itensParaSalvar: itensParaSalvar,
      ehFretes: ehFretes,
      frete: _freteAtual,
      desconto: _descontoAtual,
      acrescimo: _acrescimoAtual,
      valorParaSalvar: valorParaSalvar,
      formaPagamento: _formaPagamento,
      horario: _formatarHora(_horarioSelecionado),
      modoProgramacao: _modoProgramacao,
      diasSemana: diasSemanaList,
      datasEspecificas: datasList,
      observacao: _obsGeralController.text.trim(),
      camposClienteComanda: _camposClientePersonalizados != null
          ? List.of(_camposClientePersonalizados!)
          : null,
    );
    final pdv = context.read<PdvProvider>();
    if (existente != null) {
      await pdv.atualizarPedidoProgramado(widget.lojaId, registro);
    } else {
      await pdv.adicionarPedidoProgramado(widget.lojaId, registro);
    }

    if (mounted) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppTheme>(
      valueListenable: ThemeController.currentTheme,
      builder: (context, theme, _) {
        final loja = context.watch<PdvProvider>().buscarPorId(widget.lojaId);
        final ehFretes = loja?.ehFretesEViagens ?? false;
        final categorias = loja?.categoriasLoja ?? <CategoriaLoja>[];
        final todosItens = loja?.itensLoja ?? <ItemLoja>[];
        final grupos = loja?.gruposComponentesLoja ?? <GrupoComponentesLoja>[];
        final valorTotalExibicao = ehFretes
            ? _precoComoNumero(_valorFretesCtrl.text.trim())
            : _totalGeralPedido;

        final bool travarScrollJanela =
            _mouseSobreHorario || _horarioFocusNode.hasFocus;

        return Dialog(
          backgroundColor: theme.cardBackgroundColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: theme.borderColor.withValues(alpha: 0.6)),
          ),
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: () {
              if (_horarioFocusNode.hasFocus) {
                _horarioFocusNode.unfocus();
              }
            },
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620, maxHeight: 760),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Cabeçalho
                    Row(
                      children: [
                        const SizedBox(width: 28),
                        Expanded(
                          child: Column(
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.calendar_month, color: theme.textColor, size: 20),
                                  const SizedBox(width: 8),
                                  Flexible(
                                    child: Text(
                                      widget.pedidoExistente != null
                                          ? (ehFretes
                                              ? 'Editar Serviço Programado'
                                              : 'Editar Pedido Programado')
                                          : (ehFretes
                                              ? 'Programar Serviço do Cliente'
                                              : 'Programar Pedido do Cliente'),
                                      textAlign: TextAlign.center,
                                      style: theme.getTextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                        color: theme.textColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Cliente: ${widget.cliente.nome}',
                                textAlign: TextAlign.center,
                                style: theme.getTextStyle(
                                  fontSize: 11,
                                  color: theme.secondaryTextColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: Icon(Icons.close, color: theme.secondaryTextColor, size: 20),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Flexible(
                      child: SingleChildScrollView(
                        physics: travarScrollJanela
                            ? const NeverScrollableScrollPhysics()
                            : const BouncingScrollPhysics(),
                        child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (!ehFretes &&
                              widget.cliente.todosEnderecos.length > 1) ...[
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: theme.backgroundColor
                                    .withValues(alpha: 0.35),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: theme.borderColor
                                      .withValues(alpha: 0.55),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Endereço de entrega deste agendamento',
                                    style: theme.getTextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: theme.textColor,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    children: [
                                      for (final end
                                          in widget.cliente.todosEnderecos)
                                        Builder(
                                          builder: (_) {
                                            final ativo =
                                                _enderecoSelecionado?.id ==
                                                    end.id;
                                            return ChoiceChip(
                                              label: Text(
                                                end.tituloExibicao,
                                                style: theme.getTextStyle(
                                                  fontSize: 11,
                                                  fontWeight: ativo
                                                      ? FontWeight.bold
                                                      : FontWeight.normal,
                                                  color: ativo
                                                      ? theme.buttonTextColor
                                                      : theme.textColor,
                                                ),
                                              ),
                                              selected: ativo,
                                              selectedColor: theme.buttonColor,
                                              backgroundColor:
                                                  Colors.transparent,
                                              side: BorderSide(
                                                color: ativo
                                                    ? theme.textColor
                                                    : theme.borderColor,
                                              ),
                                              visualDensity:
                                                  VisualDensity.compact,
                                              onSelected: (_) {
                                                setState(() {
                                                  _enderecoSelecionado = end;
                                                  final regra = widget.cliente
                                                      .resolverFreteParaEndereco(
                                                          end);
                                                  if (regra != null &&
                                                      !regra.isento &&
                                                      regra.valor > 0) {
                                                    _freteController.text =
                                                        regra.valor
                                                            .toStringAsFixed(2)
                                                            .replaceAll(
                                                                '.', ',');
                                                  } else {
                                                    _freteController.clear();
                                                  }
                                                });
                                              },
                                            );
                                          },
                                        ),
                                    ],
                                  ),
                                  if (_enderecoSelecionado != null) ...[
                                    const SizedBox(height: 6),
                                    Text(
                                      _enderecoSelecionado!.formatado,
                                      style: theme.getTextStyle(
                                        fontSize: 11,
                                        color: theme.secondaryTextColor,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(height: 10),
                          ],
                          // ═════════════════════════════════════════════════
                          BlocoFrequenciaHorarioWidget(
                            theme: theme,
                            modoProgramacao: _modoProgramacao,
                            onModoProgramacaoChanged: (modo) =>
                                setState(() => _modoProgramacao = modo),
                            diasSemanaSelecionados: _diasSemanaSelecionados,
                            onAlternarDiaSemana: (dia) {
                              setState(() {
                                if (_diasSemanaSelecionados.contains(dia)) {
                                  _diasSemanaSelecionados.remove(dia);
                                } else {
                                  _diasSemanaSelecionados.add(dia);
                                }
                              });
                            },
                            onDefinirDiasSemana: (dias) {
                              setState(() {
                                _diasSemanaSelecionados
                                  ..clear()
                                  ..addAll(dias);
                              });
                            },
                            mesCalendario: _mesCalendario,
                            onMesCalendarioChanged: (mes) =>
                                setState(() => _mesCalendario = mes),
                            datasEspecificasSelecionadas:
                                _datasEspecificasSelecionadas,
                            onAlternarDataEspecifica: (dataCorrente) {
                              setState(() {
                                final selecionada =
                                    _datasEspecificasSelecionadas.any((d) =>
                                        d.year == dataCorrente.year &&
                                        d.month == dataCorrente.month &&
                                        d.day == dataCorrente.day);
                                if (selecionada) {
                                  _datasEspecificasSelecionadas.removeWhere(
                                      (d) =>
                                          d.year == dataCorrente.year &&
                                          d.month == dataCorrente.month &&
                                          d.day == dataCorrente.day);
                                } else {
                                  _datasEspecificasSelecionadas
                                      .add(dataCorrente);
                                }
                              });
                            },
                            horarioSelecionado: _horarioSelecionado,
                            horarioController: _horarioController,
                            horarioFocusNode: _horarioFocusNode,
                            onMouseSobreHorarioChanged: (mouse) =>
                                setState(() => _mouseSobreHorario = mouse),
                            onDigitarHorario: _aoDigitarHorario,
                            onAjustarMinutos: _ajustarMinutos,
                            onHorarioSelecionado: (h) {
                              setState(() {
                                _horarioSelecionado = h;
                                _horarioController.text = _formatarHora(h);
                              });
                            },
                          ),
                          const SizedBox(height: 12),
                          if (ehFretes)
                            BlocoServicoFretesProgramadoWidget(
                              theme: theme,
                              tipoServico: _tipoServicoFretes,
                              onTipoChanged: (t) =>
                                  setState(() => _tipoServicoFretes = t),
                              origemController: _origemFretesCtrl,
                              destinoController: _destinoFretesCtrl,
                              kmController: _kmFretesCtrl,
                              valorController: _valorFretesCtrl,
                              formaPagamento: _formaPagamento,
                              formasDisponiveis: _formas,
                              onFormaPagamentoChanged: (val) {
                                if (val != null) {
                                  setState(() => _formaPagamento = val);
                                }
                              },
                              obsController: _obsGeralController,
                              onValorChanged: () => setState(() {}),
                            )
                          else ...[
                            BlocoSelecaoItemProgramadoWidget(
                              theme: theme,
                              categorias: categorias,
                              todosItens: todosItens,
                              grupos: grupos,
                              categoriaSelecionada: _categoriaSelecionada,
                              modoItemSolto: _modoItemSolto,
                              onCategoriaChanged: (cat) {
                                setState(() {
                                  if (cat == null) {
                                    _modoItemSolto = true;
                                    _categoriaSelecionada = null;
                                  } else {
                                    _modoItemSolto = false;
                                    _categoriaSelecionada = cat;
                                  }
                                  _itemSelecionado = null;
                                  _varianteSelecionada = null;
                                  _acompanhamentosQuantidades.clear();
                                });
                              },
                              itemSelecionado: _itemSelecionado,
                              onItemChanged: (item) {
                                setState(() {
                                  _itemSelecionado = item;
                                  _varianteSelecionada = null;
                                  _acompanhamentosQuantidades.clear();
                                });
                              },
                              varianteSelecionada: _varianteSelecionada,
                              onVarianteChanged: (v) =>
                                  setState(() => _varianteSelecionada = v),
                              acompanhamentosQuantidades:
                                  _acompanhamentosQuantidades,
                              onAlterarQuantidadeAcompanhamento: (itemId, delta) {
                                setState(() {
                                  final qtd =
                                      _acompanhamentosQuantidades[itemId] ?? 0;
                                  final nova = qtd + delta;
                                  if (nova <= 0) {
                                    _acompanhamentosQuantidades.remove(itemId);
                                  } else {
                                    _acompanhamentosQuantidades[itemId] = nova;
                                  }
                                });
                              },
                              quantidadeItem: _quantidadeItem,
                              onAlterarQuantidadeItem: (delta) {
                                setState(() {
                                  final nova = _quantidadeItem + delta;
                                  if (nova >= 1) _quantidadeItem = nova;
                                });
                              },
                              obsItemController: _obsItemController,
                              subtotalItemAtual: _subtotalItemAtual,
                              onAdicionarItem: _itemSelecionado != null
                                  ? _adicionarItemAoPedido
                                  : null,
                              valorFormatado: _valorFormatado,
                              precoComoNumero: _precoComoNumero,
                            ),
                            const SizedBox(height: 12),
                            BlocoComandaProgramadaWidget(
                              theme: theme,
                              itensAdicionados: _itensAdicionados,
                              totalGeralPedido: _totalGeralPedido,
                              onRemoverItem: (idx) => setState(
                                  () => _itensAdicionados.removeAt(idx)),
                              onEditarObsItem: (idx) async {
                                final item = _itensAdicionados[idx];
                                final novaObs =
                                    await DialogComentarioComanda.mostrar(
                                  context,
                                  theme: theme,
                                  titulo: 'Observação do item',
                                  subtitulo: item.nomeExibicao,
                                  valorInicial: item.observacao,
                                  hintText: 'Ex.: sem cebola, bem passado...',
                                  textoBotaoConfirmar: 'Salvar',
                                );
                                if (novaObs != null && mounted) {
                                  setState(() {
                                    _itensAdicionados[idx] =
                                        item.copyWith(observacao: novaObs);
                                  });
                                }
                              },
                              formaPagamento: _formaPagamento,
                              formasDisponiveis: _formas,
                              onFormaPagamentoChanged: (val) {
                                if (val != null) {
                                  setState(() => _formaPagamento = val);
                                }
                              },
                              obsGeralController: _obsGeralController,
                              freteController: _freteController,
                              descontoController: _descontoController,
                              acrescimoController: _acrescimoController,
                              onAjustesAlterados: () => setState(() {}),
                              valorFormatado: _valorFormatado,
                            ),
                            const SizedBox(height: 12),
                            Builder(
                              builder: (ctx) {
                                final camposAtuais =
                                    loja?.configuracoesImpressora
                                            .resolverCamposClienteComanda(
                                          camposPedido:
                                              _camposClientePersonalizados,
                                          camposCliente:
                                              widget.cliente.camposClienteComanda,
                                        ) ??
                                        List.of(
                                          _camposClientePersonalizados ??
                                              widget.cliente
                                                  .camposClienteComanda ??
                                              const [],
                                        );
                                return Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    CamposClienteComandaCheckboxWidget(
                                      theme: theme,
                                      cliente: widget.cliente,
                                      camposSelecionados: camposAtuais,
                                      onAlternarCampo: (chave) {
                                        setState(() {
                                          final lista = List.of(camposAtuais);
                                          if (lista.contains(chave)) {
                                            lista.remove(chave);
                                          } else {
                                            lista.add(chave);
                                          }
                                          _camposClientePersonalizados = lista;
                                        });
                                      },
                                    ),
                                    if (_camposClientePersonalizados != null)
                                      Align(
                                        alignment: Alignment.centerRight,
                                        child: TextButton(
                                          style: TextButton.styleFrom(
                                            visualDensity:
                                                VisualDensity.compact,
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                            ),
                                          ),
                                          onPressed: () {
                                            setState(() {
                                              _camposClientePersonalizados =
                                                  null;
                                            });
                                          },
                                          child: Text(
                                            widget.cliente
                                                        .camposClienteComanda !=
                                                    null
                                                ? 'Voltar ao padrão do cliente'
                                                : 'Voltar ao padrão da loja',
                                            style: theme.getTextStyle(
                                              fontSize: 11,
                                              color: theme.secondaryTextColor,
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                );
                              },
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  // Botões inferiores
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: theme.textColor,
                            side: BorderSide(color: theme.borderColor),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 12,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          onPressed: () => Navigator.of(context).pop(),
                          child: const Text(
                            'Cancelar',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 2,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: theme.buttonColor,
                            foregroundColor: theme.textColor,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 12,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          icon: const Icon(Icons.check, size: 18),
                          label: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              '${ehFretes ? 'Salvar Serviço' : 'Salvar Programação'} (${_valorFormatado(valorTotalExibicao)})',
                              maxLines: 1,
                              style: theme.getTextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: theme.textColor,
                              ),
                            ),
                          ),
                          onPressed: _salvarPedidoProgramado,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
  }
}
