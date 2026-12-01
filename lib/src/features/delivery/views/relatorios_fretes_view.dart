import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/custom_app_bar.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/delivery/models/corrida_frete.dart';
import 'package:nous/src/features/delivery/services/corridas_repositorio.dart';
import 'package:nous/src/features/pdv/views/widgets/estado_vazio_container.dart';

class RelatoriosFretesView extends StatefulWidget {
  final String nomeLoja;

  const RelatoriosFretesView({super.key, required this.nomeLoja});

  @override
  State<RelatoriosFretesView> createState() => _RelatoriosFretesViewState();
}

class _RelatoriosFretesViewState extends State<RelatoriosFretesView> {
  List<CorridaFrete> _corridas = const [];
  bool _carregando = true;
  StatusCorridaFrete? _filtroStatus;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    setState(() => _carregando = true);
    final cpf = context.read<AuthProvider>().cpf;
    final lista = await CorridasRepositorio.listarPaginado(
      motoristaCpf: cpf,
      limit: 100,
    );
    if (!mounted) return;
    setState(() {
      _corridas = lista;
      _carregando = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final concluidas =
        _corridas.where((c) => c.status == StatusCorridaFrete.concluida);
    final canceladas =
        _corridas.where((c) => c.status == StatusCorridaFrete.cancelada);
    final totalKm = concluidas.fold<double>(0, (s, c) => s + c.distanciaKm);
    final totalGanho = concluidas.fold<double>(0, (s, c) => s + c.valorEfetivo);

    final filtradas = _filtroStatus == null
        ? _corridas
        : _corridas.where((c) => c.status == _filtroStatus).toList();

    return ValueListenableBuilder<AppTheme>(
      valueListenable: ThemeController.currentTheme,
      builder: (context, theme, _) {
        return Scaffold(
          backgroundColor: theme.backgroundColor,
          appBar: CustomAppBar(title: 'Relatórios • ${widget.nomeLoja}'),
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 700),
                child: _carregando
                    ? const Center(child: CircularProgressIndicator())
                    : ListView(
                        padding: const EdgeInsets.all(16),
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: _cardResumo(
                                  theme,
                                  titulo: 'Concluídas',
                                  valor: '${concluidas.length}',
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _cardResumo(
                                  theme,
                                  titulo: 'Canceladas',
                                  valor: '${canceladas.length}',
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: _cardResumo(
                                  theme,
                                  titulo: 'Km Rodados',
                                  valor: '${totalKm.toStringAsFixed(1)} km',
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _cardResumo(
                                  theme,
                                  titulo: 'Faturamento',
                                  valor:
                                      'R\$ ${totalGanho.toStringAsFixed(2).replaceAll('.', ',')}',
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Wrap(
                            spacing: 8,
                            children: [
                              ChoiceChip(
                                label: Text(
                                  'Todas',
                                  style: theme.getTextStyle(fontSize: 12),
                                ),
                                selected: _filtroStatus == null,
                                onSelected: (_) =>
                                    setState(() => _filtroStatus = null),
                              ),
                              ChoiceChip(
                                label: Text(
                                  'Concluídas',
                                  style: theme.getTextStyle(fontSize: 12),
                                ),
                                selected: _filtroStatus ==
                                    StatusCorridaFrete.concluida,
                                onSelected: (_) => setState(
                                  () => _filtroStatus =
                                      StatusCorridaFrete.concluida,
                                ),
                              ),
                              ChoiceChip(
                                label: Text(
                                  'Canceladas',
                                  style: theme.getTextStyle(fontSize: 12),
                                ),
                                selected: _filtroStatus ==
                                    StatusCorridaFrete.cancelada,
                                onSelected: (_) => setState(
                                  () => _filtroStatus =
                                      StatusCorridaFrete.cancelada,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          if (filtradas.isEmpty)
                            EstadoVazioContainer(
                              theme: theme,
                              mensagem: 'Nenhuma corrida registrada ainda.',
                            )
                          else
                            ...filtradas.map((c) {
                              final d = c.criadaEm.toLocal();
                              final dataStr =
                                  '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
                              return Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: theme.cardBackgroundColor,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: theme.borderColor),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            '${c.codigoExibicao} • $dataStr • ${c.status.rotulo}',
                                            style: theme.getTextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.bold,
                                              color: theme.textColor,
                                            ),
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            '${c.origemEndereco} → ${c.destinoEndereco}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: theme.getTextStyle(
                                              fontSize: 11,
                                              color: theme.secondaryTextColor,
                                            ),
                                          ),
                                          if (c.veiculoResumo.isNotEmpty)
                                            Text(
                                              '${c.veiculoResumo} • ${c.distanciaKm.toStringAsFixed(1)} km',
                                              style: theme.getTextStyle(
                                                fontSize: 11,
                                                color: theme.secondaryTextColor,
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                    Text(
                                      'R\$ ${c.valorEfetivo.toStringAsFixed(2).replaceAll('.', ',')}',
                                      style: theme.getTextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                        color: theme.textColor,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }),
                        ],
                      ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _cardResumo(
    AppTheme theme, {
    required String titulo,
    required String valor,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.cardBackgroundColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            titulo,
            style: theme.getTextStyle(
              fontSize: 11,
              color: theme.secondaryTextColor,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            valor,
            style: theme.getTextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: theme.textColor,
            ),
          ),
        ],
      ),
    );
  }
}
