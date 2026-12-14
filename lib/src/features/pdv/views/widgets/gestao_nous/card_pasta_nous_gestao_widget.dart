import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/autogestao/models/pasta_social.dart';
import 'package:nous/src/features/autogestao/services/pastas_sociais_service.dart';
import 'package:nous/src/features/autogestao/views/dialogs/dialog_doacao_social.dart';
import 'package:nous/src/features/autogestao/views/pasta_social_detalhe_view.dart';

/// Card destacado da Pasta Pública "Nous" dentro da Gestão Financeira do Nous.
class CardPastaNousGestaoWidget extends StatefulWidget {
  final AppTheme theme;

  const CardPastaNousGestaoWidget({
    super.key,
    required this.theme,
  });

  @override
  State<CardPastaNousGestaoWidget> createState() =>
      _CardPastaNousGestaoWidgetState();
}

class _CardPastaNousGestaoWidgetState extends State<CardPastaNousGestaoWidget> {
  PastaSocial? _pastaNous;

  @override
  void initState() {
    super.initState();
    PastasSociaisService.versaoAtualizacao.addListener(_carregar);
    _carregar();
  }

  @override
  void dispose() {
    PastasSociaisService.versaoAtualizacao.removeListener(_carregar);
    super.dispose();
  }

  Future<void> _carregar() async {
    final pasta = await PastasSociaisService.obterPorId(
      PastasSociaisService.idPastaNous,
    );
    if (mounted) {
      setState(() => _pastaNous = pasta);
    }
  }

  String _moeda(double v) => 'R\$ ${v.toStringAsFixed(2).replaceAll('.', ',')}';

  Future<void> _depositar() async {
    final pasta = _pastaNous;
    if (pasta == null) return;
    final conta = context.read<AuthProvider>().contaAtual;
    final res = await DialogDoacaoSocial.mostrar(
      context,
      theme: widget.theme,
      tituloAlvo: pasta.nome,
      permitirSaida: conta != null && conta.cpf.trim().isNotEmpty,
      saldoDisponivel: pasta.saldoPublico,
    );
    if (res == null) return;
    await PastasSociaisService.registrarMovimento(
      pasta: pasta,
      tipo: res.tipo,
      valor: res.valor,
      autorCpf: conta?.cpf ?? '',
      autorNome: conta?.nome ?? 'Cidadão Nous',
      motivo: res.motivo,
      comentario: res.comentario,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final saldo = _pastaNous?.saldoPublico ?? 0.0;
    final membros = _pastaNous?.membrosCpfs.length ?? 0;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: theme.cardBackgroundColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.borderColor.withValues(alpha: 0.75)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.folder_outlined, color: theme.textColor, size: 24),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Pasta Pública "Nous"',
                      style: theme.getTextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.bold,
                        color: theme.textColor,
                      ),
                    ),
                    Text(
                      'Livro-caixa aberto sincronizado com Autogestão ($membros membro(s))',
                      style: theme.getTextStyle(
                        fontSize: 11.5,
                        color: theme.secondaryTextColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Center(
            child: Container(
              constraints: const BoxConstraints(minWidth: 210, maxWidth: 280),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              decoration: BoxDecoration(
                color: theme.backgroundColor.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: theme.borderColor.withValues(alpha: 0.55),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Text(
                    'Saldo Atual',
                    textAlign: TextAlign.center,
                    style: theme.getTextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: theme.secondaryTextColor,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _moeda(saldo),
                    textAlign: TextAlign.center,
                    style: theme.getTextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: theme.textColor,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if ((_pastaNous?.descricao.trim() ?? '').isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              _pastaNous!.descricao.trim(),
              style: theme.getTextStyle(
                fontSize: 12.5,
                color: theme.secondaryTextColor,
              ),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const PastaSocialDetalheView(
                          pastaId: PastasSociaisService.idPastaNous,
                        ),
                      ),
                    );
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: theme.textColor,
                    side: BorderSide(color: theme.borderColor),
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  icon: const Icon(Icons.open_in_new_rounded, size: 16),
                  label: Text(
                    'Abrir Pasta "Nous"',
                    style: theme.getTextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: theme.textColor,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _pastaNous == null ? null : _depositar,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: theme.buttonColor,
                    foregroundColor: theme.buttonTextColor,
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  icon: const Icon(Icons.volunteer_activism_outlined, size: 16),
                  label: Text(
                    'Depositar',
                    style: theme.getTextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold,
                      color: theme.buttonTextColor,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
