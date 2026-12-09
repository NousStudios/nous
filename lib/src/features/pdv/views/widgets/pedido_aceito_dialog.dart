import 'dart:io';

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/delivery/models/corrida_frete.dart';
import 'package:nous/src/features/delivery/views/dialogs/dialog_solicitar_motorista_mapa.dart';
import 'package:nous/src/features/pdv/models/cliente.dart';
import 'package:nous/src/features/pdv/models/configuracoes_impressora.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/services/imagem_service.dart';
import 'package:nous/src/features/pdv/services/impressao_service.dart';

String _doisDigitos(int n) => n.toString().padLeft(2, '0');

String _dataHora(DateTime d) =>
    '${_doisDigitos(d.day)}/${_doisDigitos(d.month)}/${d.year} '
    '${_doisDigitos(d.hour)}:${_doisDigitos(d.minute)}';

String _valor(double v) => 'R\$ ${v.toStringAsFixed(2).replaceAll('.', ',')}';

String _numero(int n) => '#${n.toString().padLeft(4, '0')}';

class PedidoAceitoDialog {
  static Future<void> mostrar(
    BuildContext context, {
    required AppTheme theme,
    required PedidoLoja pedido,
    String? lojaId,
    required VoidCallback aoConcluir,
    VoidCallback? aoCancelar,
  }) {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: theme.cardBackgroundColor,
          insetPadding: const EdgeInsets.all(16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: theme.borderColor),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 500),
            child: _PedidoAceitoConteudo(
              theme: theme,
              pedido: pedido,
              lojaId: lojaId,
              aoConcluir: () {
                Navigator.of(dialogContext).pop();
                aoConcluir();
              },
              aoCancelar: aoCancelar == null
                  ? null
                  : () {
                      Navigator.of(dialogContext).pop();
                      aoCancelar();
                    },
            ),
          ),
        );
      },
    );
  }
}

class _PedidoAceitoConteudo extends StatelessWidget {
  final AppTheme theme;
  final PedidoLoja pedido;
  final String? lojaId;
  final VoidCallback aoConcluir;
  final VoidCallback? aoCancelar;

  const _PedidoAceitoConteudo({
    required this.theme,
    required this.pedido,
    this.lojaId,
    required this.aoConcluir,
    this.aoCancelar,
  });

  BoxDecoration get _decoracaoDoBloco => BoxDecoration(
        color: theme.backgroundColor.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.borderColor.withValues(alpha: 0.6)),
      );

  Widget _tituloDoBloco(String texto) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(
        texto,
        textAlign: TextAlign.center,
        style: theme.getTextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: theme.textColor,
        ),
      ),
    );
  }

  double get _subtotalDosItens {
    var soma = 0.0;
    for (final item in pedido.itens) {
      soma += item.subtotal;
    }
    return soma;
  }

  Widget _linhaComanda(String esquerda, String direita,
      {bool destaque = false}) {
    final ehPreco = direita.trim().startsWith('R\$');
    final estilo = theme.getTextStyle(
      fontSize: 13,
      color: destaque ? theme.textColor : theme.secondaryTextColor,
      fontWeight: destaque ? FontWeight.bold : FontWeight.normal,
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (ehPreco)
            Expanded(
              child: Text(esquerda, style: estilo),
            )
          else
            Text(esquerda, style: estilo),
          const SizedBox(width: 12),
          if (ehPreco)
            Text(
              direita,
              textAlign: TextAlign.right,
              softWrap: false,
              style: estilo,
            )
          else
            Expanded(
              child: Text(
                direita,
                textAlign: TextAlign.right,
                softWrap: true,
                style: estilo,
              ),
            ),
        ],
      ),
    );
  }

  Widget _blocoComanda() {
    final totalLinhas = pedido.itens.length;
    final isDinheiro = pedido.formaPagamento == 'Dinheiro';

    return Center(
      child: Container(
        width: 360,
        padding: const EdgeInsets.all(16),
        decoration: _decoracaoDoBloco,
        child: Column(
          children: [
            _tituloDoBloco('Comanda'),
            Center(
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                    horizontal: 24, vertical: 20),
                decoration: BoxDecoration(
                  color: theme.backgroundColor.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: theme.borderColor.withValues(alpha: 0.6),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (pedido.nomeVendedor.isNotEmpty)
                      Center(
                        child: Text(
                          pedido.nomeVendedor,
                          textAlign: TextAlign.center,
                          style: theme.getTextStyle(
                              fontSize: 14, color: theme.textColor),
                        ),
                      ),
                    if (pedido.cnpjVendedor.isNotEmpty)
                      Center(
                        child: Text(
                          'CNPJ: ${pedido.cnpjVendedor}',
                          textAlign: TextAlign.center,
                          style: theme.getTextStyle(
                              fontSize: 12,
                              color: theme.secondaryTextColor),
                        ),
                      ),
                    const SizedBox(height: 10),
                    Center(
                      child: Text(
                        'Pedido ${_numero(pedido.numero)}',
                        textAlign: TextAlign.center,
                        style: theme.getTextStyle(
                            fontSize: 14, color: theme.textColor),
                      ),
                    ),
                    Center(
                      child: Text(
                        'Data: ${_dataHora(pedido.dataHora)}',
                        textAlign: TextAlign.center,
                        style: theme.getTextStyle(
                            fontSize: 12, color: theme.secondaryTextColor),
                      ),
                    ),
                    const SizedBox(height: 10),
                    _linhaComanda('Cliente', pedido.clienteNome),
                    const SizedBox(height: 10),
                    Center(
                      child: Text(
                        'ITENS',
                        style: theme.getTextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: theme.textColor),
                      ),
                    ),
                    const SizedBox(height: 6),
                    if (totalLinhas == 0)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Text(
                          'Nenhum item registrado.',
                          textAlign: TextAlign.center,
                          style: theme.getTextStyle(
                              fontSize: 12,
                              color: theme.secondaryTextColor),
                        ),
                      )
                    else
                      for (final item in pedido.itens)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  if (ImagemService.resolverCaminhoExistente(item.foto) != null) ...[
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(4),
                                      child: Image.file(
                                        File(ImagemService.resolverCaminhoExistente(item.foto)!),
                                        width: 20,
                                        height: 20,
                                        fit: BoxFit.cover,
                                        errorBuilder:
                                            (context, error, stackTrace) =>
                                                const SizedBox.shrink(),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                  ],
                                  Expanded(
                                    child: _linhaComanda(
                                      '${item.quantidade}x ${item.nomeExibicao}',
                                      _valor(item.subtotal),
                                    ),
                                  ),
                                ],
                              ),
                              for (final a in item.acompanhamentos)
                                _linhaComanda(
                                  '   ${a.quantidadePorUnidade}x ${a.nomeItem} por unidade',
                                  _valor(a.precoItem *
                                      a.quantidadePorUnidade *
                                      item.quantidade),
                                ),
                              if (item.observacao.trim().isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Text(
                                    'Obs: ${item.observacao.trim()}',
                                    style: theme.getTextStyle(
                                        fontSize: 12,
                                        color: theme.secondaryTextColor),
                                  ),
                                ),
                            ],
                          ),
                        ),
                    const SizedBox(height: 8),
                    Divider(color: theme.borderColor.withValues(alpha: 0.6)),
                    _linhaComanda('Subtotal', _valor(_subtotalDosItens)),
                    _linhaComanda('Frete', _valor(pedido.frete)),
                    if (pedido.desconto > 0)
                      _linhaComanda('Desconto', '-${_valor(pedido.desconto)}'),
                    if (pedido.acrescimo > 0)
                      _linhaComanda('Acréscimo', _valor(pedido.acrescimo)),
                    _linhaComanda('TOTAL', _valor(pedido.valor),
                        destaque: true),
                    const SizedBox(height: 4),
                    _linhaComanda(
                      'Pagamento',
                      pedido.formaPagamento.isEmpty
                          ? '-'
                          : pedido.formaPagamento,
                    ),
                    if (isDinheiro) ...[
                      _linhaComanda('Valor recebido', '-'),
                      _linhaComanda('Troco', '-', destaque: true),
                    ],
                    if (pedido.comentario.trim().isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Divider(color: theme.borderColor.withValues(alpha: 0.6)),
                      Padding(
                        padding: const EdgeInsets.only(top: 2, bottom: 2),
                        child: Text(
                          'Obs Pedido: ${pedido.comentario.trim()}',
                          style: theme.getTextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: theme.textColor,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    Center(
                      child: Text(
                        'linktr.ee/nous72',
                        textAlign: TextAlign.center,
                        style: theme.getTextStyle(
                            fontSize: 12,
                            color: theme.secondaryTextColor),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _imprimir(BuildContext context) async {
    final pdv = context.read<PdvProvider>();
    final loja = lojaId != null ? pdv.buscarPorId(lojaId!) : null;
    final config =
        loja?.configuracoesImpressora ?? const ConfiguracoesImpressora();
    Cliente? cliente;
    if (pedido.clienteId != null && loja != null) {
      try {
        cliente = loja.clientesLoja.firstWhere((c) => c.id == pedido.clienteId);
      } catch (_) {}
    }
    final dividaCliente = (loja != null && cliente != null)
        ? PedidoLoja.calcularDividaCliente(
            loja.pedidosLoja,
            clienteId: cliente.id,
            clienteNome: cliente.nome,
            pedidoAtual: pedido,
          )
        : null;
    try {
      await ImpressaoService.imprimirComanda(
        config: config,
        pedido: pedido,
        cliente: cliente,
        dividaCliente: dividaCliente,
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: theme.cardBackgroundColor,
            content: Text(
              'Comanda enviada para a impressora.',
              style: theme.getTextStyle(color: theme.textColor),
            ),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: theme.cardBackgroundColor,
            content: Text(
              'Falha ao imprimir: $e',
              style: theme.getTextStyle(color: theme.textColor),
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
          child: Row(
            children: [
              IconButton(
                icon: Icon(Icons.arrow_back, color: theme.textColor),
                onPressed: () => Navigator.of(context).pop(),
              ),
              Expanded(
                child: Text(
                  'Pedido Aceito',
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
            child: Column(
              children: [
                _blocoComanda(),
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerRight,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () async {
                          final pdv = context.read<PdvProvider>();
                          final loja = lojaId != null
                              ? pdv.buscarPorId(lojaId!)
                              : null;
                          final origem = loja != null
                              ? '${loja.endereco}${loja.numero.isNotEmpty ? ', ${loja.numero}' : ''}'
                              : 'Endereço da Loja';
                          final destino = pedido.enderecoEntrega.isNotEmpty
                              ? pedido.enderecoEntrega
                              : 'Endereço de ${pedido.clienteNome}';
                          final criada =
                              await DialogSolicitarMotoristaMapa.mostrar(
                            context,
                            theme: theme,
                            titulo:
                                'Solicitar Entregador (${_numero(pedido.numero)})',
                            tipoCorrida: TipoCorridaFrete.entregaLoja,
                            origemLabel: origem,
                            destinoLabel: destino,
                            origemCoord: (loja?.latitude != null &&
                                    loja?.longitude != null)
                                ? LatLng(loja!.latitude!, loja.longitude!)
                                : null,
                            lojaSolicitanteId: loja?.id ?? '',
                            lojaSolicitanteNome: loja?.nome ?? '',
                            pedidoId: pedido.id,
                          );
                          if (criada != null && context.mounted) {
                            if (loja != null) {
                              await pdv.vincularCorridaAoPedido(
                                loja.id,
                                pedido.id,
                                corridaFreteId: criada.id,
                                entregadorNome: criada.motoristaNome,
                              );
                            }
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                backgroundColor: theme.cardBackgroundColor,
                                content: Text(
                                  'Entregador solicitado (${criada.codigoExibicao})! Código: ${criada.codigoConfirmacaoEntrega}',
                                  style: theme.getTextStyle(
                                    color: theme.textColor,
                                  ),
                                ),
                              ),
                            );
                          }
                        },
                        icon: Icon(
                          Icons.two_wheeler_rounded,
                          size: 16,
                          color: theme.textColor,
                        ),
                        label: Text(
                          'Solicitar Entregador',
                          style: theme.getTextStyle(
                            fontSize: 12,
                            color: theme.textColor,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(color: theme.borderColor),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Imprimir Comanda',
                        icon: Icon(
                          Icons.print_outlined,
                          size: 20,
                          color: theme.textColor,
                        ),
                        onPressed: () => _imprimir(context),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                if (aoCancelar != null)
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: Colors.redAccent),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          onPressed: aoCancelar,
                          child: Text(
                            'Cancelar Pedido',
                            style: theme.getTextStyle(
                              fontSize: 14,
                              color: Colors.redAccent,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            backgroundColor: theme.buttonColor,
                            foregroundColor: theme.buttonTextColor,
                            side: BorderSide(color: theme.borderColor),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          onPressed: aoConcluir,
                          child: Text(
                            'Concluir',
                            style: theme.getTextStyle(
                              fontSize: 14,
                              color: theme.buttonTextColor,
                            ),
                          ),
                        ),
                      ),
                    ],
                  )
                else
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        backgroundColor: theme.buttonColor,
                        foregroundColor: theme.buttonTextColor,
                        side: BorderSide(color: theme.borderColor),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: aoConcluir,
                      child: Text(
                        'Concluir',
                        style: theme.getTextStyle(
                          fontSize: 14,
                          color: theme.buttonTextColor,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}