import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/delivery/models/corrida_frete.dart';
import 'package:nous/src/features/delivery/services/corridas_repositorio.dart';
import 'package:nous/src/features/delivery/views/relatorios_fretes_view.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';

/// Bloco compacto de resumo de corridas (Km rodados, concluídas, canceladas, faturamento e gastos)
/// exibido dentro do [RelatoriosDialog] para perfis Fretes e Viagens.
class ResumoFretesRelatorioWidget extends StatefulWidget {
  final AppTheme theme;
  final String lojaId;
  final String nomeLoja;
  final DateTime? dataInicial;

  const ResumoFretesRelatorioWidget({
    super.key,
    required this.theme,
    required this.lojaId,
    required this.nomeLoja,
    required this.dataInicial,
  });

  @override
  State<ResumoFretesRelatorioWidget> createState() =>
      _ResumoFretesRelatorioWidgetState();
}

class _ResumoFretesRelatorioWidgetState
    extends State<ResumoFretesRelatorioWidget> {
  List<CorridaFrete> _corridas = const [];
  bool _carregando = true;

  @override
  void initState() {
    super.initState();
    _carregando = true;
    _carregar(notificarInicio: false);
  }

  @override
  void didUpdateWidget(covariant ResumoFretesRelatorioWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.dataInicial != widget.dataInicial) {
      _carregando = true;
      _carregar(notificarInicio: false);
    }
  }

  Future<void> _carregar({bool notificarInicio = true}) async {
    if (notificarInicio) setState(() => _carregando = true);
    try {
      final cpf = context.read<AuthProvider>().cpf;
      final lista = await CorridasRepositorio.listarPaginado(
        motoristaCpf: cpf,
        dataInicio: widget.dataInicial,
        limit: 500,
      );
      if (!mounted) return;
      setState(() {
        _corridas = lista;
        _carregando = false;
      });
    } catch (_) {
      if (mounted) setState(() => _carregando = false);
    }
  }

  Widget _celula(String titulo, String valor) {
    final theme = widget.theme;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: theme.cardBackgroundColor.withValues(alpha: 0.7),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: theme.borderColor.withValues(alpha: 0.6)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              titulo,
              style: theme.getTextStyle(
                fontSize: 10,
                color: theme.secondaryTextColor,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              valor,
              style: theme.getTextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: theme.textColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final loja = context.watch<PdvProvider>().buscarPorId(widget.lojaId);
    final concluidas =
        _corridas.where((c) => c.status == StatusCorridaFrete.concluida);
    final canceladas =
        _corridas.where((c) => c.status == StatusCorridaFrete.cancelada);
    final totalKm = concluidas.fold<double>(0, (s, c) => s + c.distanciaKm);
    final totalGanho = concluidas.fold<double>(0, (s, c) => s + c.valorEfetivo);
    final desde = widget.dataInicial;
    final totalGastos = (loja?.gastosDiarios ?? const [])
        .where((g) => desde == null || !g.dataHora.isBefore(desde))
        .fold<double>(0.0, (s, g) => s + g.valor);
    final saldoLiquido = totalGanho - totalGastos;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.backgroundColor.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.borderColor.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Resumo de Fretes e Viagens',
            textAlign: TextAlign.center,
            style: theme.getTextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: theme.textColor,
            ),
          ),
          const SizedBox(height: 10),
          if (_carregando)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Center(child: CircularProgressIndicator()),
            )
          else ...[
            Row(
              children: [
                _celula('Concluídas', '${concluidas.length}'),
                const SizedBox(width: 8),
                _celula('Canceladas', '${canceladas.length}'),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                _celula('Km Rodados', '${totalKm.toStringAsFixed(1)} km'),
                const SizedBox(width: 8),
                _celula(
                  'Faturamento',
                  'R\$ ${totalGanho.toStringAsFixed(2).replaceAll('.', ',')}',
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                _celula(
                  'Gastos',
                  'R\$ ${totalGastos.toStringAsFixed(2).replaceAll('.', ',')}',
                ),
                const SizedBox(width: 8),
                _celula(
                  'Saldo Líquido',
                  'R\$ ${saldoLiquido.toStringAsFixed(2).replaceAll('.', ',')}',
                ),
              ],
            ),
          ],
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => RelatoriosFretesView(
                    nomeLoja: widget.nomeLoja,
                    dataInicial: widget.dataInicial,
                  ),
                ),
              );
            },
            icon: Icon(Icons.route_rounded, size: 16, color: theme.textColor),
            label: Text(
              'Ver histórico detalhado de corridas (Km / Mapa)',
              style: theme.getTextStyle(fontSize: 12, color: theme.textColor),
            ),
          ),
        ],
      ),
    );
  }
}
