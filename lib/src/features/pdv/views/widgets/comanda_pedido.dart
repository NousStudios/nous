import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/fontes_app.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/pdv/models/cliente.dart';
import 'package:nous/src/features/pdv/models/configuracoes_impressora.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';

String _doisDigitos(int n) => n.toString().padLeft(2, '0');

String _dataHora(DateTime d) =>
    '${_doisDigitos(d.day)}/${_doisDigitos(d.month)}/${d.year} '
    '${_doisDigitos(d.hour)}:${_doisDigitos(d.minute)}';

String _valor(double v) => 'R\$ ${v.toStringAsFixed(2).replaceAll('.', ',')}';

String _numero(int n) => '#${n.toString().padLeft(4, '0')}';

class ComandaPedido extends StatelessWidget {
  final AppTheme theme;
  final PedidoLoja pedido;
  final double largura;
  final bool mostrarTitulo;
  final Cliente? cliente;
  final List<String> camposClienteComanda;
  final double? dividaCliente;
  final ConfiguracoesImpressora? configuracoesImpressora;
  final String? rodape;
  final EdgeInsets? paddingConteudo;

  const ComandaPedido({
    super.key,
    required this.theme,
    required this.pedido,
    this.largura = 320,
    this.mostrarTitulo = true,
    this.cliente,
    this.camposClienteComanda = kCamposClienteComandaPadrao,
    this.dividaCliente,
    this.configuracoesImpressora,
    this.rodape,
    this.paddingConteudo,
  });

  List<String> get _camposEfetivos =>
      configuracoesImpressora?.camposClienteComanda ?? camposClienteComanda;

  String get _rodapeEfetivo =>
      rodape ?? configuracoesImpressora?.rodape ?? 'linktr.ee/nous72';

  double get _escalaFonte {
    final tamanho = configuracoesImpressora?.tamanhoFonte ?? 'normal';
    if (tamanho == 'pequena') return 0.88;
    if (tamanho == 'grande') return 1.15;
    return 1.0;
  }

  TextStyle _estilo({
    required double fontSize,
    Color? color,
    FontWeight fontWeight = FontWeight.normal,
  }) {
    final config = configuracoesImpressora;
    if (config == null) {
      return theme.getTextStyle(
        fontSize: fontSize,
        color: color,
        fontWeight: fontWeight,
      );
    }
    final opcaoFonte = FontesApp.obterPorIdOuNome(config.modeloFonte);
    return FontesApp.criarTextStyle(
      fontName: opcaoFonte.familiaFlutter,
      fontSize: fontSize * _escalaFonte,
      color: color ?? theme.textColor,
      fontWeight: fontWeight,
    );
  }

  BoxDecoration get _decoracaoDoBloco => BoxDecoration(
        color: theme.backgroundColor.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.borderColor.withValues(alpha: 0.6)),
      );

  double get _subtotalDosItens {
    var soma = 0.0;
    for (final item in pedido.itens) {
      soma += item.subtotal;
    }
    return soma;
  }

  bool _deveMostrar(String chave) => _camposEfetivos.contains(chave);

  Widget _linhaDadoCliente(String rotulo, String valor) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Flexible(
            child: Text(
              '$rotulo: ',
              softWrap: true,
              style: _estilo(
                fontSize: 12,
                color: theme.secondaryTextColor,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            flex: 2,
            child: Text(
              valor,
              textAlign: TextAlign.right,
              softWrap: true,
              style: _estilo(
                fontSize: 12,
                color: theme.textColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _linhaComanda(String esquerda, String direita,
      {bool destaque = false}) {
    final ehPreco = direita.trim().startsWith('R\$');

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (ehPreco)
            Expanded(
              child: Text(
                esquerda,
                softWrap: true,
                style: _estilo(
                  fontSize: 12,
                  color: destaque ? theme.textColor : theme.secondaryTextColor,
                  fontWeight: destaque ? FontWeight.bold : FontWeight.normal,
                ),
              ),
            )
          else
            Flexible(
              child: Text(
                esquerda,
                softWrap: true,
                style: _estilo(
                  fontSize: 12,
                  color: destaque ? theme.textColor : theme.secondaryTextColor,
                  fontWeight: destaque ? FontWeight.bold : FontWeight.normal,
                ),
              ),
            ),
          const SizedBox(width: 8),
          if (ehPreco)
            Text(
              direita,
              textAlign: TextAlign.right,
              softWrap: false,
              style: _estilo(
                fontSize: 12,
                color: destaque ? theme.textColor : theme.secondaryTextColor,
                fontWeight: destaque ? FontWeight.bold : FontWeight.normal,
              ),
            )
          else
            Expanded(
              flex: 2,
              child: Text(
                direita,
                textAlign: TextAlign.right,
                softWrap: true,
                style: _estilo(
                  fontSize: 12,
                  color: destaque ? theme.textColor : theme.secondaryTextColor,
                  fontWeight: destaque ? FontWeight.bold : FontWeight.normal,
                ),
              ),
            ),
        ],
      ),
    );
  }

  List<Widget> _linhasCliente() {
    final linhas = <Widget>[];

    linhas.add(_linhaDadoCliente('Cliente', pedido.clienteNome));

    if (cliente != null) {
      if (_deveMostrar('cnpj') && cliente!.cnpj.trim().isNotEmpty) {
        linhas.add(_linhaDadoCliente('CNPJ', cliente!.cnpj.trim()));
      }
      if (_deveMostrar('telefone') && cliente!.todosTelefones.isNotEmpty) {
        linhas.add(
          _linhaDadoCliente('Telefone', cliente!.todosTelefones.join(' / ')),
        );
      }
      if (_deveMostrar('endereco')) {
        if (pedido.enderecoEntrega.trim().isNotEmpty) {
          linhas.add(
            _linhaDadoCliente('Endereço', pedido.enderecoEntrega.trim()),
          );
        } else {
          final endereco = cliente!.endereco.trim();
          final numero = cliente!.numero.trim();
          if (endereco.isNotEmpty) {
            final completo = numero.isEmpty ? endereco : '$endereco, $numero';
            linhas.add(_linhaDadoCliente('Endereço', completo));
          } else if (numero.isNotEmpty) {
            linhas.add(_linhaDadoCliente('Número', numero));
          }
        }
      }
      if (_deveMostrar('email') && cliente!.todosEmails.isNotEmpty) {
        linhas.add(
          _linhaDadoCliente('Email', cliente!.todosEmails.join(' / ')),
        );
      }
      if (_deveMostrar('redesSociais') &&
          cliente!.redesSociais.trim().isNotEmpty) {
        linhas.add(
            _linhaDadoCliente('Redes sociais', cliente!.redesSociais.trim()));
      }
      if (_deveMostrar('descricao') && cliente!.descricao.trim().isNotEmpty) {
        linhas.add(_linhaDadoCliente('Descrição', cliente!.descricao.trim()));
      }
    } else if (_deveMostrar('endereco') &&
        pedido.enderecoEntrega.trim().isNotEmpty) {
      linhas.add(_linhaDadoCliente('Endereço', pedido.enderecoEntrega.trim()));
    }
    if (_deveMostrar('divida') &&
        dividaCliente != null &&
        dividaCliente! > 0.005) {
      linhas.add(_linhaDadoCliente('Saldo devedor', _valor(dividaCliente!)));
    }

    return linhas;
  }

  @override
  Widget build(BuildContext context) {
    final totalLinhas = pedido.itens.length;
    final pagamentos = pedido.todosPagamentos;

    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: largura),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: _decoracaoDoBloco,
          child: Column(
            children: [
              if (mostrarTitulo)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(
                    'Pedido',
                    textAlign: TextAlign.center,
                    style: theme.getTextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: theme.textColor,
                    ),
                  ),
                ),
              Center(
                child: Container(
                  width: double.infinity,
                  padding: paddingConteudo ??
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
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
                            style: _estilo(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: theme.textColor,
                            ),
                          ),
                        ),
                      if (pedido.cnpjVendedor.isNotEmpty)
                        Center(
                          child: Text(
                            'CNPJ: ${pedido.cnpjVendedor}',
                            textAlign: TextAlign.center,
                            style: _estilo(
                              fontSize: 11,
                              color: theme.secondaryTextColor,
                            ),
                          ),
                        ),
                      const SizedBox(height: 8),
                      Center(
                        child: Text(
                          'Pedido ${_numero(pedido.numero)}',
                          textAlign: TextAlign.center,
                          style: _estilo(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: theme.textColor,
                          ),
                        ),
                      ),
                      Center(
                        child: Text(
                          'Data: ${_dataHora(pedido.dataHora)}',
                          textAlign: TextAlign.center,
                          style: _estilo(
                            fontSize: 11,
                            color: theme.secondaryTextColor,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      for (final linha in _linhasCliente()) linha,
                      const SizedBox(height: 8),
                      Center(
                        child: Text(
                          'ITENS',
                          style: _estilo(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: theme.textColor,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      if (totalLinhas == 0)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Text(
                            'Nenhum item registrado.',
                            textAlign: TextAlign.center,
                            style: _estilo(
                              fontSize: 11,
                              color: theme.secondaryTextColor,
                            ),
                          ),
                        )
                      else
                        for (final item in pedido.itens)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _linhaComanda(
                                  '${item.quantidade}x ${item.nomeExibicao}',
                                  _valor(item.subtotalBase),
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
                                    padding: const EdgeInsets.only(top: 3),
                                    child: Text(
                                      'Obs: ${item.observacao.trim()}',
                                      style: _estilo(
                                        fontSize: 11,
                                        color: theme.secondaryTextColor,
                                      ),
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
                      if (pagamentos.isEmpty)
                        _linhaComanda('Pagamento', '-')
                      else
                        for (final p in pagamentos)
                          _linhaComanda(p.forma, _valor(p.valor)),
                      if (pedido.troco > 0)
                        _linhaComanda('Troco', _valor(pedido.troco),
                            destaque: true),
                      if (pedido.comentario.trim().isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Divider(color: theme.borderColor.withValues(alpha: 0.6)),
                        Padding(
                          padding: const EdgeInsets.only(top: 2, bottom: 2),
                          child: Text(
                            'Obs Pedido: ${pedido.comentario.trim()}',
                            style: _estilo(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: theme.textColor,
                            ),
                          ),
                        ),
                      ],
                      if (_rodapeEfetivo.trim().isNotEmpty) ...[
                        const SizedBox(height: 12),
                        for (final linhaRodape
                            in _rodapeEfetivo.trim().split('\n'))
                          Center(
                            child: Text(
                              linhaRodape.trim(),
                              textAlign: TextAlign.center,
                              style: _estilo(
                                fontSize: 11,
                                color: theme.secondaryTextColor,
                              ),
                            ),
                          ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}