import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nous/src/core/services/janela_windows_service.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/texto_rolante.dart';
import 'package:nous/src/features/pdv/models/cliente.dart';
import 'package:nous/src/features/pdv/models/configuracoes_impressora.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/views/widgets/clientes/clientes_dialog_controller.dart';
import 'package:nous/src/features/pdv/views/widgets/clientes/divida_cliente_widget.dart';
import 'package:nous/src/features/pdv/views/widgets/clientes/formulario_cliente_widget.dart';
import 'package:nous/src/features/pdv/views/widgets/clientes/frete_cliente_widget.dart';
import 'package:nous/src/features/pdv/views/widgets/clientes/historico_compras_cliente_widget.dart';
import 'package:nous/src/features/pdv/views/widgets/clientes/impressao_cliente_widget.dart';
import 'package:nous/src/features/pdv/views/widgets/clientes/lista_pesquisa_clientes_widget.dart';
import 'package:nous/src/features/pdv/views/widgets/clientes/pedidos_programados_cliente_widget.dart';
import 'package:provider/provider.dart';

String _valor(double v) => 'R\$ ${v.toStringAsFixed(2).replaceAll('.', ',')}';

class ClientesDialog {
  static Future<void> mostrar(
    BuildContext context, {
    required AppTheme theme,
    required String lojaId,
    required List<Cliente> clientes,
    required List<PedidoLoja> pedidos,
    required ValueChanged<Cliente> onSalvar,
    required Future<void> Function(
      String clienteId,
      double valor,
      String formaPagamento, {
      String comentario,
    }) onPagar,
    required ValueChanged<String> onExcluir,
    String? clienteInicialId,
  }) {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return CallbackShortcuts(
          bindings: <ShortcutActivator, VoidCallback>{
            const SingleActivator(LogicalKeyboardKey.f11): () {
              JanelaWindowsService.alternarTelaCheia();
            },
          },
          child: Consumer<PdvProvider>(
            builder: (ctx, pdv, child) {
              final lojaAtual = pdv.buscarPorId(lojaId);
              final expandido = pdv.layoutDesktopAtivo(lojaId);
              final larguraTela = MediaQuery.sizeOf(ctx).width;
              final maxWidth = expandido
                  ? (larguraTela > 1150 ? 1050.0 : larguraTela * 0.92)
                  : 500.0;

              return Dialog(
                backgroundColor: theme.cardBackgroundColor,
                insetPadding: const EdgeInsets.all(16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: theme.borderColor),
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: maxWidth,
                    maxHeight: MediaQuery.sizeOf(ctx).height * 0.90,
                  ),
                  child: _ClientesConteudo(
                    theme: theme,
                    lojaId: lojaId,
                    expandido: expandido,
                    clientes: lojaAtual?.clientesLoja ?? clientes,
                    pedidos: lojaAtual?.pedidosLoja ?? pedidos,
                    onSalvar: onSalvar,
                    onPagar: onPagar,
                    onExcluir: onExcluir,
                    clienteInicialId: clienteInicialId,
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class _ClientesConteudo extends StatefulWidget {
  final AppTheme theme;
  final String lojaId;
  final bool expandido;
  final List<Cliente> clientes;
  final List<PedidoLoja> pedidos;
  final ValueChanged<Cliente> onSalvar;
  final Future<void> Function(
    String clienteId,
    double valor,
    String formaPagamento, {
    String comentario,
  }) onPagar;
  final ValueChanged<String> onExcluir;
  final String? clienteInicialId;

  const _ClientesConteudo({
    required this.theme,
    required this.lojaId,
    this.expandido = false,
    required this.clientes,
    required this.pedidos,
    required this.onSalvar,
    required this.onPagar,
    required this.onExcluir,
    this.clienteInicialId,
  });

  @override
  State<_ClientesConteudo> createState() => _ClientesConteudoState();
}

class _ClientesConteudoState extends State<_ClientesConteudo> {
  late final ClientesDialogController _ctrl;

  AppTheme get theme => widget.theme;

  @override
  void initState() {
    super.initState();
    _ctrl = ClientesDialogController(
      clientesIniciais: widget.clientes,
      pedidosIniciais: widget.pedidos,
      onSalvar: widget.onSalvar,
      onPagar: widget.onPagar,
      onExcluir: widget.onExcluir,
      clienteInicialId: widget.clienteInicialId,
      onNotificar: (msg) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: theme.cardBackgroundColor,
            content: Text(msg, style: theme.getTextStyle(color: theme.textColor)),
            duration: const Duration(seconds: 3),
          ),
        );
      },
    );
    _ctrl.addListener(_aoAtualizar);
  }

  void _aoAtualizar() {
    if (mounted) setState(() {});
  }

  @override
  void didUpdateWidget(covariant _ClientesConteudo oldWidget) {
    super.didUpdateWidget(oldWidget);
    _ctrl.sincronizarListas(
      novosClientes: widget.clientes,
      novosPedidos: widget.pedidos,
    );
  }

  @override
  void dispose() {
    _ctrl.removeListener(_aoAtualizar);
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _quitarTudo() async {
    final cliente = _ctrl.clienteAtual;
    if (cliente == null) return;
    final devido = _ctrl.devido(cliente.id, nome: cliente.nome);
    if (devido <= 0) return;

    final resultado = await DividaClienteWidget.confirmarAbateDivida(
      context: context,
      theme: theme,
      cliente: cliente,
      valorAbate: devido,
      devido: devido,
    );
    if (resultado == null) return;
    await _ctrl.aplicarPagamento(
      cliente.id,
      devido,
      resultado.forma,
      comentario: resultado.comentario,
    );
  }

  Future<void> _quitarValor() async {
    final cliente = _ctrl.clienteAtual;
    if (cliente == null) return;
    final texto = _ctrl.pagamentoController.text.trim().replaceAll(',', '.');
    final valor = double.tryParse(texto);
    if (valor == null || valor <= 0) {
      _ctrl.definirAvisoPagamento('Informe um valor válido.');
      return;
    }
    final devido = _ctrl.devido(cliente.id, nome: cliente.nome);
    if (valor > devido + 0.005) {
      _ctrl.definirAvisoPagamento('Valor maior que o devido.');
      return;
    }
    final resultado = await DividaClienteWidget.confirmarAbateDivida(
      context: context,
      theme: theme,
      cliente: cliente,
      valorAbate: valor,
      devido: devido,
    );
    if (resultado == null) return;
    await _ctrl.aplicarPagamento(
      cliente.id,
      valor,
      resultado.forma,
      comentario: resultado.comentario,
    );
  }

  Future<void> _confirmarExclusao(Cliente cliente) async {
    final devido = _ctrl.devido(cliente.id, nome: cliente.nome);
    final aviso = devido > 0
        ? 'Atenção: este cliente tem ${_valor(devido)} em aberto. '
            'Os pedidos pendentes continuarão registrados em Relatórios > Pendências, '
            'mas sem ficha de cliente vinculada. Deseja excluir o cadastro mesmo assim? '
            'Essa ação não pode ser desfeita.'
        : 'Tem certeza que deseja excluir este cliente? Essa ação não '
            'pode ser desfeita.';

    final confirmou = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: theme.cardBackgroundColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: theme.borderColor),
        ),
        title: Text(
          'Excluir Cliente',
          textAlign: TextAlign.center,
          style: theme.getTextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: theme.textColor,
          ),
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 500),
          child: Text(
            aviso,
            textAlign: TextAlign.center,
            style: theme.getTextStyle(fontSize: 14),
          ),
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(
              'Cancelar',
              style: theme.getTextStyle(color: theme.secondaryTextColor),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(
              'Excluir',
              style: theme.getTextStyle(color: theme.dangerColor),
            ),
          ),
        ],
      ),
    );
    if (confirmou == true && mounted) {
      _ctrl.removerClienteExcluido(cliente.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final editando = _ctrl.editando;
    final clienteAtual = _ctrl.clienteAtual;
    final lojaAtual = context.watch<PdvProvider>().buscarPorId(widget.lojaId);
    final ehFretes = lojaAtual?.ehFretesEViagens ?? false;
    final camposPadraoLoja =
        lojaAtual?.configuracoesImpressora.camposClienteComanda ??
            kCamposClienteComandaPadrao;

    final widgetFormulario = FormularioClienteWidget(
      theme: theme,
      editando: editando,
      foto: _ctrl.foto,
      aviso: _ctrl.aviso,
      nomeController: _ctrl.nomeController,
      cnpjController: _ctrl.cnpjController,
      telefoneController: _ctrl.telefoneController,
      telefonesAdicionais: _ctrl.telefonesAdicionais,
      onAdicionarTelefone: _ctrl.adicionarTelefoneAdicional,
      onRemoverTelefone: _ctrl.removerTelefoneAdicional,
      enderecoController: _ctrl.enderecoController,
      numeroController: _ctrl.numeroController,
      enderecosAdicionais: _ctrl.enderecosAdicionais,
      onAdicionarEndereco: _ctrl.adicionarEnderecoAdicional,
      onRemoverEndereco: _ctrl.removerEnderecoAdicional,
      sugestaoSeparacaoEndereco: _ctrl.sugestaoEnderecoLegado != null,
      onSepararEnderecoLegado: _ctrl.aplicarSeparacaoEnderecoLegado,
      emailController: _ctrl.emailController,
      emailsAdicionais: _ctrl.emailsAdicionais,
      onAdicionarEmail: _ctrl.adicionarEmailAdicional,
      onRemoverEmail: _ctrl.removerEmailAdicional,
      redesSociaisController: _ctrl.redesSociaisController,
      descricaoController: _ctrl.descricaoController,
      onFotoAlterada: _ctrl.alterarFoto,
      onSalvar: _ctrl.salvar,
      onCancelar: _ctrl.cancelarEdicao,
      onExcluir: () {
        if (editando != null) _confirmarExclusao(editando);
      },
    );

    final widgetLista = ListaPesquisaClientesWidget(
      theme: theme,
      expandido: widget.expandido,
      clientes: _ctrl.clientes,
      pesquisaController: _ctrl.pesquisaController,
      onSelecionarCliente: _ctrl.abrirEdicao,
      onPesquisaAlterada: _ctrl.atualizarPesquisa,
      obterDividaCliente: (c) => _ctrl.devido(c.id, nome: c.nome),
    );

    final widgetFrete = clienteAtual == null
        ? null
        : FreteClienteWidget(
            theme: theme,
            cliente: clienteAtual,
            onFreteAlterado: (v) => _ctrl.freteDigitado = v,
            onIsentoAlterado: (v) => _ctrl.isentoFreteDigitado = v,
            onSalvarFrete: (valor) {
              _ctrl.freteDigitado = null;
              _ctrl.isentoFreteDigitado = null;
              _ctrl.salvarFreteCliente(clienteAtual, valor);
            },
            onSalvarConfigFrete: (valor, isento) {
              _ctrl.freteDigitado = null;
              _ctrl.isentoFreteDigitado = null;
              _ctrl.salvarFreteCliente(
                clienteAtual,
                valor,
                isentoFrete: isento,
              );
            },
          );

    final widgetImpressao = clienteAtual == null
        ? null
        : ImpressaoClienteWidget(
            theme: theme,
            cliente: clienteAtual,
            camposPadraoLoja: camposPadraoLoja,
            onSalvarCampos: (campos) =>
                _ctrl.salvarCamposImpressaoCliente(clienteAtual, campos),
          );

    final widgetDivida = clienteAtual == null
        ? null
        : DividaClienteWidget(
            theme: theme,
            cliente: clienteAtual,
            devido: _ctrl.devido(clienteAtual.id, nome: clienteAtual.nome),
            pagamentoController: _ctrl.pagamentoController,
            avisoPagamento: _ctrl.avisoPagamento,
            onQuitarValor: _quitarValor,
            onQuitarTudo: _quitarTudo,
          );

    final widgetProgramados = clienteAtual == null
        ? null
        : PedidosProgramadosClienteWidget(
            theme: theme,
            lojaId: widget.lojaId,
            cliente: clienteAtual,
          );

    final widgetHistorico = clienteAtual == null
        ? null
        : HistoricoComprasClienteWidget(
            theme: theme,
            lojaId: widget.lojaId,
            cliente: clienteAtual,
            historico: _ctrl.historico(clienteAtual.id, nome: clienteAtual.nome),
          );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
          child: Row(
            children: [
              IconButton(
                tooltip: clienteAtual != null ? 'Voltar para Clientes' : 'Fechar',
                icon: Icon(Icons.arrow_back, color: theme.textColor),
                onPressed: () {
                  if (editando != null) {
                    _ctrl.cancelarEdicao();
                  } else {
                    Navigator.of(context).pop();
                  }
                },
              ),
              Expanded(
                child: TextoRolante(
                  texto: clienteAtual != null ? clienteAtual.nome : 'Clientes',
                  textAlign: TextAlign.center,
                  style: theme.getTextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: theme.textColor,
                  ),
                ),
              ),
              const SizedBox(width: 48),
            ],
          ),
        ),
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: widget.expandido
                ? (clienteAtual != null
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            flex: 5,
                            child: Column(
                              children: [
                                widgetFormulario,
                                if (!ehFretes && widgetFrete != null) ...[
                                  const SizedBox(height: 12),
                                  widgetFrete,
                                ],
                                if (widgetImpressao != null) ...[
                                  const SizedBox(height: 12),
                                  widgetImpressao,
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            flex: 5,
                            child: Column(
                              children: [
                                if (widgetDivida != null) ...[
                                  widgetDivida,
                                  const SizedBox(height: 12),
                                ],
                                if (widgetProgramados != null) ...[
                                  widgetProgramados,
                                  const SizedBox(height: 12),
                                ],
                                ?widgetHistorico,
                              ],
                            ),
                          ),
                        ],
                      )
                    : Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 5, child: widgetLista),
                          const SizedBox(width: 16),
                          Expanded(flex: 5, child: widgetFormulario),
                        ],
                      ))
                : Column(
                    children: [
                      if (clienteAtual != null) ...[
                        widgetFormulario,
                        if (!ehFretes && widgetFrete != null) ...[
                          const SizedBox(height: 12),
                          widgetFrete,
                        ],
                        if (widgetImpressao != null) ...[
                          const SizedBox(height: 12),
                          widgetImpressao,
                        ],
                        if (widgetDivida != null) ...[
                          const SizedBox(height: 12),
                          widgetDivida,
                        ],
                        if (widgetProgramados != null) ...[
                          const SizedBox(height: 12),
                          widgetProgramados,
                        ],
                        if (widgetHistorico != null) ...[
                          const SizedBox(height: 12),
                          widgetHistorico,
                        ],
                      ] else ...[
                        widgetLista,
                        const SizedBox(height: 12),
                        widgetFormulario,
                      ],
                    ],
                  ),
          ),
        ),
      ],
    );
  }
}
