import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/pdv/models/cliente.dart';
import 'package:nous/src/features/pdv/models/configuracoes_impressora.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/views/widgets/comanda_pedido.dart';
import 'package:nous/src/features/pdv/views/widgets/impressora/dados_teste_impressora.dart';

class PreviewComandaTermicaWidget extends StatelessWidget {
  final AppTheme theme;
  final String modeloFonte;
  final String tamanhoFonte;
  final double margemEsquerdaMm;
  final double margemDireitaMm;
  final List<String> camposClienteComanda;
  final PerfilHistoricoAnarquista perfilHistorico;
  final String rodape;
  final bool imprimindo;
  final VoidCallback onImprimirExemplo;

  const PreviewComandaTermicaWidget({
    super.key,
    required this.theme,
    required this.modeloFonte,
    required this.tamanhoFonte,
    required this.margemEsquerdaMm,
    required this.margemDireitaMm,
    required this.camposClienteComanda,
    required this.perfilHistorico,
    required this.rodape,
    required this.imprimindo,
    required this.onImprimirExemplo,
  });

  PedidoLoja _pedidoDeExemplo() {
    final itens = <ItemVendido>[];
    var soma = 0.0;
    for (var i = 0; i < perfilHistorico.itens.length; i++) {
      final entry = perfilHistorico.itens[i];
      soma += entry.value;
      itens.add(
        ItemVendido(
          itemId: 'exemplo-$i',
          nomeItem: entry.key,
          precoItem: entry.value,
          quantidade: 1,
        ),
      );
    }
    return PedidoLoja(
      id: 'exemplo-0042',
      numero: 42,
      clienteId: 'cli-exemplo',
      clienteNome: perfilHistorico.cliente,
      produtoNome: itens.isNotEmpty ? itens.first.nomeItem : 'Item Exemplo',
      dataHora: DateTime(2026, 10, 8, 14, 30),
      valor: soma,
      formaPagamento: 'Crédito Mútuo / Autogestão',
      itens: itens,
      nomeVendedor: 'NOUS COMÉRCIO & SERVIÇOS',
      cnpjVendedor: '12.345.678/0001-90',
    );
  }

  Cliente _clienteDeExemplo() {
    return Cliente(
      id: 'cli-exemplo',
      nome: perfilHistorico.cliente,
      cnpj: perfilHistorico.cnpj,
      telefone: perfilHistorico.telefone,
      endereco: perfilHistorico.endereco,
      email: 'nousstudios72@gmail.com',
      redesSociais: '@nous.studios72',
      descricao: perfilHistorico.descricao,
    );
  }

  @override
  Widget build(BuildContext context) {
    final double padEsq = 14.0 + (margemEsquerdaMm * 1.5);
    final double padDir = 14.0 + (margemDireitaMm * 1.5);
    final configPreview = ConfiguracoesImpressora(
      modeloFonte: modeloFonte,
      tamanhoFonte: tamanhoFonte,
      margemEsquerdaMm: margemEsquerdaMm,
      margemDireitaMm: margemDireitaMm,
      camposClienteComanda: camposClienteComanda,
      rodape: rodape,
    );

    return Column(
      children: [
        Divider(color: theme.borderColor.withValues(alpha: 0.4)),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.receipt_long_outlined,
              size: 15,
              color: theme.secondaryTextColor,
            ),
            const SizedBox(width: 6),
            Text(
              'Prévia do Pedido',
              style: theme.getTextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: theme.textColor,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        ComandaPedido(
          theme: theme,
          pedido: _pedidoDeExemplo(),
          largura: (320.0 * theme.fontScale).clamp(320.0, 440.0),
          mostrarTitulo: false,
          cliente: _clienteDeExemplo(),
          camposClienteComanda: camposClienteComanda,
          dividaCliente: 45.0,
          configuracoesImpressora: configPreview,
          paddingConteudo: EdgeInsets.fromLTRB(padEsq, 14, padDir, 16),
        ),
        const SizedBox(height: 8),
        Center(
          child: Tooltip(
            message: 'Imprimir este exemplo de pedido',
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: imprimindo ? null : onImprimirExemplo,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: theme.backgroundColor.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: theme.borderColor.withValues(alpha: 0.6),
                  ),
                ),
                child: imprimindo
                    ? SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: theme.textColor,
                        ),
                      )
                    : Icon(
                        Icons.print_outlined,
                        size: 18,
                        color: theme.textColor,
                      ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
