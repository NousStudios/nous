import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/card_hover_nous.dart';
import 'package:nous/src/core/widgets/dialog_padrao_nous.dart';
import 'package:nous/src/core/widgets/estado_vazio_container.dart';
import 'package:nous/src/features/banco/services/dinheiro_centavos_helper.dart';
import 'package:nous/src/features/chat/services/chat_service.dart';
import 'package:nous/src/features/chat/views/mensageria_view.dart';
import 'package:nous/src/features/compras/views/acompanhamento_pedido_view.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/services/compras_usuario_service.dart';
import 'package:provider/provider.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';

enum _AbaHistoricoCompras {
  todas,
  emAndamento,
  concluidas,
  devolucoes,
  redeNous,
  ajuda,
}

/// Seção "Histórico de Compras" com abas humanas e claras:
/// Todas, Em andamento, Concluídas, Devoluções e Ajuda — todas com hover oficial (`CardHoverNous`).
class SecaoHistoricoComprasWidget extends StatefulWidget {
  final AppTheme theme;
  final bool modoVisitante;
  final List<RegistroCompraUsuario> historico;
  final void Function(RegistroCompraUsuario reg) onAbrirDetalhes;

  const SecaoHistoricoComprasWidget({
    super.key,
    required this.theme,
    required this.modoVisitante,
    required this.historico,
    required this.onAbrirDetalhes,
  });

  @override
  State<SecaoHistoricoComprasWidget> createState() =>
      _SecaoHistoricoComprasWidgetState();
}

class _SecaoHistoricoComprasWidgetState
    extends State<SecaoHistoricoComprasWidget> {
  _AbaHistoricoCompras _abaAtiva = _AbaHistoricoCompras.todas;

  String _rotuloStatus(StatusPedido status) {
    switch (status) {
      case StatusPedido.novo:
        return 'Novo • Aguardando';
      case StatusPedido.aceito:
        return 'Aceito • Em Preparo';
      case StatusPedido.concluido:
        return 'Concluído';
      case StatusPedido.cancelado:
        return 'Cancelado / Devolução';
    }
  }

  String _formatarDataHora(DateTime dt) {
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final h = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    return '$d/$m/${dt.year} às $h:$min';
  }

  List<RegistroCompraUsuario> _filtrarPorAba() {
    switch (_abaAtiva) {
      case _AbaHistoricoCompras.todas:
        return widget.historico;
      case _AbaHistoricoCompras.emAndamento:
        return widget.historico
            .where((r) =>
                r.pedido.status == StatusPedido.novo ||
                r.pedido.status == StatusPedido.aceito)
            .toList();
      case _AbaHistoricoCompras.concluidas:
        return widget.historico
            .where((r) => r.pedido.status == StatusPedido.concluido)
            .toList();
      case _AbaHistoricoCompras.devolucoes:
        return widget.historico
            .where((r) => r.pedido.status == StatusPedido.cancelado)
            .toList();
      case _AbaHistoricoCompras.redeNous:
        return const [];
      case _AbaHistoricoCompras.ajuda:
        return widget.historico;
    }
  }

  void _abrirChatLoja(RegistroCompraUsuario reg) {
    final auth = context.read<AuthProvider>();
    final cpf = auth.contaAtual?.cpf ?? auth.cpf;
    final convId = ChatService.conversaIdLojaUsuario(reg.lojaId, cpf);
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => MensageriaView(
          modoLoja: false,
          conversaInicialId: convId,
          mostrarBotaoVoltar: true,
        ),
      ),
    );
  }

  void _abrirAjudaHumana(RegistroCompraUsuario reg) {
    final theme = widget.theme;
    final opcoes = <(IconData, String, String)>[
      (
        Icons.local_shipping_outlined,
        'Não recebi meu pedido',
        'Avisamos a loja diretamente no chat para confirmar o envio e o prazo.',
      ),
      (
        Icons.report_problem_outlined,
        'Veio diferente ou com defeito',
        'Envie uma foto direto no chat da loja para troca ou reembolso sem burocracia.',
      ),
      (
        Icons.assignment_return_outlined,
        'Quero devolver e pedir reembolso',
        'Fale com a loja para combinar a devolução. Quando o Banco Digital estiver ativo, o estorno será automático na Carteira.',
      ),
      (
        Icons.chat_bubble_outline_rounded,
        'Conversar direto com a loja',
        'Sem robôs nem protocolos confusos: fale com quem preparou seu pedido.',
      ),
    ];

    showDialog<void>(
      context: context,
      builder: (ctx) => DialogPadraoNous(
        theme: theme,
        maxWidth: 460,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Ajuda com o pedido #${reg.pedido.numero}',
              style: theme.getTextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.bold,
                color: theme.textColor,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${reg.nomeLoja} • Escolha o que aconteceu:',
              style: theme.getTextStyle(
                fontSize: 12,
                color: theme.secondaryTextColor,
              ),
            ),
            const SizedBox(height: 12),
            ...opcoes.map(
              (op) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: CardHoverNous(
                  theme: theme,
                  destaqueInterno: true,
                  padding: const EdgeInsets.all(11),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _abrirChatLoja(reg);
                  },
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(op.$1, size: 19, color: theme.textColor),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              op.$2,
                              style: theme.getTextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.bold,
                                color: theme.textColor,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              op.$3,
                              style: theme.getTextStyle(
                                fontSize: 11,
                                color: theme.secondaryTextColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: theme.secondaryTextColor,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: Text(
                  'Fechar',
                  style: theme.getTextStyle(color: theme.secondaryTextColor),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _chipAba(_AbaHistoricoCompras aba, String rotulo, int quantidade) {
    final theme = widget.theme;
    final ativo = _abaAtiva == aba;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ZonaBloqueioHoverPai(
        child: InkWell(
          onTap: () => setState(() => _abaAtiva = aba),
          borderRadius: BorderRadius.circular(20),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
            decoration: BoxDecoration(
              color: ativo
                  ? theme.buttonColor
                  : theme.backgroundColor,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: ativo
                    ? theme.buttonColor
                    : theme.borderColor.withValues(alpha: 0.65),
              ),
            ),
            child: Text(
              quantidade > 0 &&
                      aba != _AbaHistoricoCompras.ajuda &&
                      aba != _AbaHistoricoCompras.redeNous
                  ? '$rotulo ($quantidade)'
                  : rotulo,
              style: theme.getTextStyle(
                fontSize: 11.5,
                fontWeight: ativo ? FontWeight.bold : FontWeight.w500,
                color: ativo ? theme.buttonTextColor : theme.secondaryTextColor,
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _mensagemVazia() {
    switch (_abaAtiva) {
      case _AbaHistoricoCompras.todas:
        return 'Nenhuma compra registrada ainda.';
      case _AbaHistoricoCompras.emAndamento:
        return 'Nenhuma compra em andamento no momento.';
      case _AbaHistoricoCompras.concluidas:
        return 'Nenhuma compra concluída ainda.';
      case _AbaHistoricoCompras.devolucoes:
        return 'Nenhuma devolução ou pedido cancelado.';
      case _AbaHistoricoCompras.redeNous:
        return 'Nenhuma viagem, doação em projeto ou outra transação na rede Nous registrada ainda.';
      case _AbaHistoricoCompras.ajuda:
        return 'Nenhuma compra para solicitar ajuda ainda.';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    if (widget.modoVisitante) {
      return EstadoVazioContainer(
        theme: theme,
        mensagem: 'Entre com seu CPF para ver seu histórico de compras.',
      );
    }

    final qtdAndamento = widget.historico
        .where((r) =>
            r.pedido.status == StatusPedido.novo ||
            r.pedido.status == StatusPedido.aceito)
        .length;
    final qtdConcluidas = widget.historico
        .where((r) => r.pedido.status == StatusPedido.concluido)
        .length;
    final qtdDevolucoes = widget.historico
        .where((r) => r.pedido.status == StatusPedido.cancelado)
        .length;
    final lista = _filtrarPorAba();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Abas horizontais limpas
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _chipAba(
                _AbaHistoricoCompras.todas,
                'Todas',
                widget.historico.length,
              ),
              _chipAba(
                _AbaHistoricoCompras.emAndamento,
                'Em andamento',
                qtdAndamento,
              ),
              _chipAba(
                _AbaHistoricoCompras.concluidas,
                'Concluídas',
                qtdConcluidas,
              ),
              _chipAba(
                _AbaHistoricoCompras.devolucoes,
                'Devoluções',
                qtdDevolucoes,
              ),
              _chipAba(
                _AbaHistoricoCompras.redeNous,
                'Rede Nous',
                0,
              ),
              _chipAba(
                _AbaHistoricoCompras.ajuda,
                'Ajuda',
                0,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        if (_abaAtiva == _AbaHistoricoCompras.ajuda)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.backgroundColor.withValues(alpha: 0.4),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: theme.borderColor.withValues(alpha: 0.6),
              ),
            ),
            child: Text(
              'Aqui não tem robô nem formulário interminável. Toque em qualquer compra abaixo para falar direto com a loja, pedir troca ou solicitar devolução.',
              style: theme.getTextStyle(
                fontSize: 12,
                color: theme.secondaryTextColor,
              ),
            ),
          ),

        if (lista.isEmpty)
          EstadoVazioContainer(
            theme: theme,
            mensagem: _mensagemVazia(),
          )
        else
          ...lista.map((reg) {
            final p = reg.pedido;
            final cancelado = p.status == StatusPedido.cancelado;
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: CardHoverNous(
                theme: theme,
                destaqueInterno: false,
                borderRadius: 10,
                padding: const EdgeInsets.all(12),
                onTap: () => _abaAtiva == _AbaHistoricoCompras.ajuda
                    ? _abrirAjudaHumana(reg)
                    : widget.onAbrirDetalhes(reg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Icon(
                          cancelado
                              ? Icons.assignment_return_outlined
                              : Icons.receipt_outlined,
                          size: 20,
                          color: cancelado ? theme.dangerColor : theme.textColor,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '#${p.numero} • ${reg.nomeLoja}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.getTextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  color: theme.textColor,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                p.produtoNome.isNotEmpty
                                    ? p.produtoNome
                                    : _rotuloStatus(p.status),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.getTextStyle(
                                  fontSize: 11.5,
                                  color: theme.secondaryTextColor,
                                ),
                              ),
                              Text(
                                '${_rotuloStatus(p.status)} • ${_formatarDataHora(p.dataHora)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.getTextStyle(
                                  fontSize: 10.5,
                                  color: cancelado
                                      ? theme.dangerColor
                                      : theme.secondaryTextColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          DinheiroCentavosHelper.formatarBrl(
                            DinheiroCentavosHelper.deDouble(p.valor),
                          ),
                          style: theme.getTextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.bold,
                            color: theme.textColor,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        ZonaBloqueioHoverPai(
                          child: InkWell(
                            onTap: () {
                              final pdv = context.read<PdvProvider>();
                              final loja = pdv.lojas
                                  .where((l) => l.id == reg.lojaId)
                                  .firstOrNull;
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => AcompanhamentoPedidoView(
                                    pedido: reg.pedido,
                                    nomeLoja: reg.nomeLoja,
                                    loja: loja,
                                  ),
                                ),
                              );
                            },
                            borderRadius: BorderRadius.circular(8),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.local_shipping_outlined,
                                    size: 14,
                                    color: theme.textColor,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    'Acompanhar',
                                    style: theme.getTextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: theme.textColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        ZonaBloqueioHoverPai(
                          child: InkWell(
                            onTap: () => _abrirAjudaHumana(reg),
                            borderRadius: BorderRadius.circular(8),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.support_agent_outlined,
                                    size: 14,
                                    color: theme.secondaryTextColor,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    'Ajuda / Devolver',
                                    style: theme.getTextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: theme.secondaryTextColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }
}
