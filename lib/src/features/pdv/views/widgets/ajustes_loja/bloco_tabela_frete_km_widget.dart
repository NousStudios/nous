import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/pdv/models/faixa_frete_km.dart';

/// Bloco de configuração da tabela de fretes por faixa de quilometragem da loja.
class BlocoTabelaFreteKmWidget extends StatelessWidget {
  final AppTheme theme;
  final BoxDecoration decoracaoBloco;
  final bool podeEditar;
  final List<FaixaFreteKm> faixas;
  final ValueChanged<List<FaixaFreteKm>> onSalvarFaixas;

  const BlocoTabelaFreteKmWidget({
    super.key,
    required this.theme,
    required this.decoracaoBloco,
    required this.podeEditar,
    required this.faixas,
    required this.onSalvarFaixas,
  });

  String _fmtKm(double v) {
    if (v == v.roundToDouble()) return v.toInt().toString();
    return v.toStringAsFixed(1).replaceAll('.', ',');
  }

  String _fmtValor(double v) {
    if (v <= 0) return 'Grátis';
    return 'R\$ ${v.toStringAsFixed(2).replaceAll('.', ',')}';
  }

  double? _parseNum(String txt) {
    var limpo = txt.trim().replaceAll(RegExp(r'[^0-9,.]'), '');
    if (limpo.isEmpty) return null;
    if (limpo.contains(',')) {
      limpo = limpo.replaceAll('.', '').replaceAll(',', '.');
    }
    return double.tryParse(limpo);
  }

  Future<void> _abrirDialogoFaixa(
    BuildContext context, {
    int? indiceEdicao,
  }) async {
    final existente = indiceEdicao != null ? faixas[indiceEdicao] : null;
    final sugestaoMin = faixas.isEmpty
        ? 0.0
        : (faixas.map((f) => f.kmMax).reduce((a, b) => a > b ? a : b));
    final minCtrl = TextEditingController(
      text: _fmtKm(existente?.kmMin ?? sugestaoMin),
    );
    final maxCtrl = TextEditingController(
      text: existente != null ? _fmtKm(existente.kmMax) : _fmtKm(sugestaoMin + 2),
    );
    final valCtrl = TextEditingController(
      text: existente != null
          ? existente.valor.toStringAsFixed(2).replaceAll('.', ',')
          : '0,00',
    );
    String? erro;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDlg) => AlertDialog(
          backgroundColor: theme.cardBackgroundColor,
          title: Text(
            existente == null ? 'Nova faixa de frete' : 'Editar faixa de frete',
            style: theme.getTextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: theme.textColor,
            ),
          ),
          content: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(ctx).height * 0.9,
              maxWidth: 360,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: minCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          style: theme.getTextStyle(color: theme.textColor),
                          decoration: InputDecoration(
                            labelText: 'De (km)',
                            labelStyle: theme.getTextStyle(
                              color: theme.secondaryTextColor,
                              fontSize: 12,
                            ),
                            border: const OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: maxCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          style: theme.getTextStyle(color: theme.textColor),
                          decoration: InputDecoration(
                            labelText: 'Até (km)',
                            labelStyle: theme.getTextStyle(
                              color: theme.secondaryTextColor,
                              fontSize: 12,
                            ),
                            border: const OutlineInputBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: valCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    style: theme.getTextStyle(color: theme.textColor),
                    decoration: InputDecoration(
                      labelText: 'Valor do frete (R\$) — 0 = Grátis',
                      labelStyle: theme.getTextStyle(
                        color: theme.secondaryTextColor,
                        fontSize: 12,
                      ),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  if (erro != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      erro!,
                      style: theme.getTextStyle(
                        fontSize: 12,
                        color: theme.dangerColor,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(
                'Cancelar',
                style: theme.getTextStyle(color: theme.secondaryTextColor),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: theme.buttonColor,
                foregroundColor: theme.buttonTextColor,
              ),
              onPressed: () {
                final kmMin = _parseNum(minCtrl.text);
                final kmMax = _parseNum(maxCtrl.text);
                final valor = _parseNum(valCtrl.text) ?? 0.0;
                if (kmMin == null || kmMax == null || kmMin < 0 || kmMax <= kmMin) {
                  setStateDlg(() {
                    erro = 'Informe uma faixa válida (Até deve ser maior que De).';
                  });
                  return;
                }
                if (valor < 0) {
                  setStateDlg(() {
                    erro = 'O valor não pode ser negativo.';
                  });
                  return;
                }
                final novaLista = List<FaixaFreteKm>.from(faixas);
                final novaFaixa = FaixaFreteKm(
                  kmMin: kmMin,
                  kmMax: kmMax,
                  valor: valor,
                );
                if (indiceEdicao != null) {
                  novaLista[indiceEdicao] = novaFaixa;
                } else {
                  novaLista.add(novaFaixa);
                }
                novaLista.sort((a, b) => a.kmMin.compareTo(b.kmMin));
                onSalvarFaixas(novaLista);
                Navigator.of(ctx).pop();
              },
              child: const Text('Salvar'),
            ),
          ],
        ),
      ),
    );
    minCtrl.dispose();
    maxCtrl.dispose();
    valCtrl.dispose();
  }

  Future<void> _confirmarExclusao(BuildContext context, int index) async {
    final f = faixas[index];
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: theme.cardBackgroundColor,
        title: Text(
          'Remover faixa de frete?',
          style: theme.getTextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: theme.textColor,
          ),
        ),
        content: Text(
          'De ${_fmtKm(f.kmMin)} a ${_fmtKm(f.kmMax)} km (${_fmtValor(f.valor)}).',
          style: theme.getTextStyle(color: theme.secondaryTextColor),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              'Cancelar',
              style: theme.getTextStyle(color: theme.secondaryTextColor),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              'Remover',
              style: theme.getTextStyle(
                color: theme.dangerColor,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
    if (confirmado == true) {
      final novaLista = List<FaixaFreteKm>.from(faixas)..removeAt(index);
      onSalvarFaixas(novaLista);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ordenadas = List<FaixaFreteKm>.from(faixas)
      ..sort((a, b) => a.kmMin.compareTo(b.kmMin));

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: decoracaoBloco,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.local_shipping_outlined,
                  color: theme.buttonColor,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'Tabela de Frete por Distância (km)',
                    textAlign: TextAlign.center,
                    style: theme.getTextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: theme.textColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Center(
            child: Text(
              'Define o valor de entrega no catálogo web por faixa de km (ex.: 0 a 3 km grátis, 3 a 5 km R\$ 7,00). Se o cliente já tiver frete pré-programado na ficha, o valor da ficha tem prioridade.',
              textAlign: TextAlign.center,
              style: theme.getTextStyle(
                fontSize: 12,
                color: theme.secondaryTextColor,
              ),
            ),
          ),
          const SizedBox(height: 14),
          if (ordenadas.isEmpty)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: theme.backgroundColor.withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: theme.borderColor.withValues(alpha: 0.4),
                ),
              ),
              child: Text(
                'Nenhuma faixa cadastrada. Entregas sem frete fixo na ficha aparecerão como "A combinar".',
                textAlign: TextAlign.center,
                style: theme.getTextStyle(
                  fontSize: 12,
                  color: theme.secondaryTextColor,
                ),
              ),
            )
          else
            ...List.generate(ordenadas.length, (i) {
              final f = ordenadas[i];
              final idxReal = faixas.indexOf(f);
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: theme.backgroundColor.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: theme.borderColor.withValues(alpha: 0.4),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${_fmtKm(f.kmMin)} a ${_fmtKm(f.kmMax)} km',
                        style: theme.getTextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: theme.textColor,
                        ),
                      ),
                    ),
                    Text(
                      _fmtValor(f.valor),
                      style: theme.getTextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: theme.textColor,
                      ),
                    ),
                    if (podeEditar) ...[
                      const SizedBox(width: 4),
                      IconButton(
                        tooltip: 'Editar faixa',
                        icon: Icon(
                          Icons.edit_outlined,
                          size: 18,
                          color: theme.secondaryTextColor,
                        ),
                        onPressed: () => _abrirDialogoFaixa(
                          context,
                          indiceEdicao: idxReal >= 0 ? idxReal : i,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Remover faixa',
                        icon: Icon(
                          Icons.delete_outline,
                          size: 18,
                          color: theme.dangerColor,
                        ),
                        onPressed: () => _confirmarExclusao(
                          context,
                          idxReal >= 0 ? idxReal : i,
                        ),
                      ),
                    ],
                  ],
                ),
              );
            }),
          if (podeEditar) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.center,
              child: OutlinedButton.icon(
                onPressed: () => _abrirDialogoFaixa(context),
                icon: Icon(Icons.add, size: 18, color: theme.textColor),
                label: Text(
                  'Adicionar faixa de km',
                  style: theme.getTextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: theme.textColor,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: theme.borderColor),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
