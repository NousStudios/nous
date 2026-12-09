import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/utils/data_input_formatter.dart';
import 'package:nous/src/core/widgets/themed_text_field.dart';
import 'package:nous/src/features/delivery/models/registros_veiculo.dart';
import 'package:nous/src/features/pdv/views/widgets/estado_vazio_container.dart';

/// Modal para visualizar, registrar e quitar multas recebidas do veículo.
class DialogMultasVeiculo {
  const DialogMultasVeiculo._();

  static Future<List<MultaVeiculo>?> mostrar(
    BuildContext context, {
    required AppTheme theme,
    required List<MultaVeiculo> multasIniciais,
    bool somenteLeitura = false,
  }) async {
    var lista = List<MultaVeiculo>.from(multasIniciais);
    var alterou = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final ativas = lista.where((m) => !m.excluido).toList();
          return Dialog(
            backgroundColor: theme.cardBackgroundColor,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: theme.borderColor),
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 460,
                maxHeight: MediaQuery.sizeOf(ctx).height * 0.90,
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.receipt_long_rounded,
                          size: 20,
                          color: theme.textColor,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Multas Recebidas (${ativas.length})',
                            style: theme.getTextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: theme.textColor,
                            ),
                          ),
                        ),
                        if (!somenteLeitura)
                          OutlinedButton.icon(
                            onPressed: () async {
                              final nova = await _abrirFormMulta(ctx, theme);
                              if (nova != null) {
                                setModalState(() {
                                  lista = [...lista, nova];
                                  alterou = true;
                                });
                              }
                            },
                            icon: Icon(
                              Icons.add_rounded,
                              size: 16,
                              color: theme.textColor,
                            ),
                            label: Text(
                              'Adicionar',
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
                      ],
                    ),
                    const SizedBox(height: 12),
                    Flexible(
                      child: ativas.isEmpty
                          ? SingleChildScrollView(
                              child: EstadoVazioContainer(
                                theme: theme,
                                mensagem:
                                    'Nenhuma multa registrada para este veículo.',
                              ),
                            )
                          : ListView.separated(
                              shrinkWrap: true,
                              itemCount: ativas.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 8),
                              itemBuilder: (_, i) {
                                final m = ativas[i];
                                return Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: theme.backgroundColor
                                        .withValues(alpha: 0.45),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: theme.borderColor
                                          .withValues(alpha: 0.6),
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              m.descricao,
                                              style: theme.getTextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.bold,
                                                color: theme.textColor,
                                              ),
                                            ),
                                          ),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 3,
                                            ),
                                            decoration: BoxDecoration(
                                              color: theme.backgroundColor,
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                              border: Border.all(
                                                color: m.paga
                                                    ? theme.borderColor
                                                    : theme.dangerColor,
                                              ),
                                            ),
                                            child: Text(
                                              m.paga ? 'Paga' : 'Pendente',
                                              style: theme.getTextStyle(
                                                fontSize: 10,
                                                fontWeight: FontWeight.bold,
                                                color: m.paga
                                                    ? theme.secondaryTextColor
                                                    : theme.dangerColor,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '${m.data.isNotEmpty ? m.data : 'Sem data'}'
                                        '${m.orgao.isNotEmpty ? ' • ${m.orgao}' : ''}'
                                        '${m.pontos > 0 ? ' • ${m.pontos} pts' : ''}'
                                        ' • R\$ ${m.valor.toStringAsFixed(2).replaceAll('.', ',')}',
                                        style: theme.getTextStyle(
                                          fontSize: 11,
                                          color: theme.secondaryTextColor,
                                        ),
                                      ),
                                      if (!somenteLeitura) ...[
                                        const SizedBox(height: 8),
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.end,
                                          children: [
                                            TextButton(
                                              onPressed: () {
                                                setModalState(() {
                                                  lista = lista.map((item) {
                                                    if (item.id == m.id) {
                                                      return item.copyWith(
                                                        paga: !item.paga,
                                                        atualizadaEm:
                                                            DateTime.now()
                                                                .toUtc(),
                                                      );
                                                    }
                                                    return item;
                                                  }).toList();
                                                  alterou = true;
                                                });
                                              },
                                              child: Text(
                                                m.paga
                                                    ? 'Marcar pendente'
                                                    : 'Marcar paga',
                                                style: theme.getTextStyle(
                                                  fontSize: 11,
                                                  color: theme.textColor,
                                                ),
                                              ),
                                            ),
                                            TextButton(
                                              onPressed: () async {
                                                final ok =
                                                    await _confirmarExclusao(
                                                  ctx,
                                                  theme,
                                                  m.descricao,
                                                );
                                                if (ok == true) {
                                                  setModalState(() {
                                                    lista = lista.map((item) {
                                                      if (item.id == m.id) {
                                                        return item.copyWith(
                                                          excluido: true,
                                                          atualizadaEm:
                                                              DateTime.now()
                                                                  .toUtc(),
                                                        );
                                                      }
                                                      return item;
                                                    }).toList();
                                                    alterou = true;
                                                  });
                                                }
                                              },
                                              child: Text(
                                                'Remover',
                                                style: theme.getTextStyle(
                                                  fontSize: 11,
                                                  color: theme.dangerColor,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ],
                                  ),
                                );
                              },
                            ),
                    ),
                    const SizedBox(height: 12),
                    TextButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      child: Text(
                        'Fechar',
                        style:
                            theme.getTextStyle(color: theme.secondaryTextColor),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );

    return alterou ? lista : null;
  }

  static Future<bool?> _confirmarExclusao(
    BuildContext context,
    AppTheme theme,
    String titulo,
  ) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: theme.cardBackgroundColor,
        title: Text(
          'Remover Multa',
          style: theme.getTextStyle(color: theme.textColor),
        ),
        content: Text(
          'Deseja remover "$titulo" do histórico?',
          style: theme.getTextStyle(color: theme.secondaryTextColor),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              'Cancelar',
              style: theme.getTextStyle(color: theme.secondaryTextColor),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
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
  }

  static Future<MultaVeiculo?> _abrirFormMulta(
    BuildContext context,
    AppTheme theme,
  ) async {
    final descCtrl = TextEditingController();
    final dataCtrl = TextEditingController();
    final orgaoCtrl = TextEditingController();
    final pontosCtrl = TextEditingController();
    final valorCtrl = TextEditingController();
    var paga = false;

    final res = await showDialog<MultaVeiculo>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setFormState) => Dialog(
          backgroundColor: theme.cardBackgroundColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: theme.borderColor),
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 400,
              maxHeight: MediaQuery.sizeOf(ctx).height * 0.90,
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Registrar Multa',
                    textAlign: TextAlign.center,
                    style: theme.getTextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: theme.textColor,
                    ),
                  ),
                  const SizedBox(height: 12),
                  ThemedTextField(
                    theme: theme,
                    controller: descCtrl,
                    label: 'Infração / Descrição',
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: ThemedTextField(
                          theme: theme,
                          controller: dataCtrl,
                          label: 'Data (dd/mm/aaaa)',
                          tipoDeTeclado: TextInputType.number,
                          formatadores: [DataInputFormatterBR()],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ThemedTextField(
                          theme: theme,
                          controller: pontosCtrl,
                          label: 'Pontos',
                          tipoDeTeclado: TextInputType.number,
                          formatadores: [FilteringTextInputFormatter.digitsOnly],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: ThemedTextField(
                          theme: theme,
                          controller: orgaoCtrl,
                          label: 'Órgão Autuador',
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ThemedTextField(
                          theme: theme,
                          controller: valorCtrl,
                          label: 'Valor (R\$)',
                          tipoDeTeclado: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  CheckboxListTile(
                    value: paga,
                    onChanged: (v) => setFormState(() => paga = v ?? false),
                    title: Text(
                      'Multa já paga',
                      style: theme.getTextStyle(
                        fontSize: 12,
                        color: theme.textColor,
                      ),
                    ),
                    controlAffinity: ListTileControlAffinity.leading,
                    contentPadding: EdgeInsets.zero,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: Text(
                            'Cancelar',
                            style: theme.getTextStyle(
                              color: theme.secondaryTextColor,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () {
                            final desc = descCtrl.text.trim();
                            if (desc.isEmpty) return;
                            final valor = double.tryParse(
                                  valorCtrl.text.trim().replaceAll(',', '.'),
                                ) ??
                                0.0;
                            final pontos =
                                int.tryParse(pontosCtrl.text.trim()) ?? 0;
                            final agora = DateTime.now().toUtc();
                            Navigator.pop(
                              ctx,
                              MultaVeiculo(
                                id: 'multa_${agora.millisecondsSinceEpoch}',
                                data: dataCtrl.text.trim(),
                                descricao: desc,
                                orgao: orgaoCtrl.text.trim(),
                                pontos: pontos,
                                valor: valor,
                                paga: paga,
                                atualizadaEm: agora,
                              ),
                            );
                          },
                          style: OutlinedButton.styleFrom(
                            backgroundColor: theme.buttonColor,
                            foregroundColor: theme.buttonTextColor,
                          ),
                          child: Text(
                            'Salvar',
                            style: theme.getTextStyle(
                              color: theme.buttonTextColor,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    descCtrl.dispose();
    dataCtrl.dispose();
    orgaoCtrl.dispose();
    pontosCtrl.dispose();
    valorCtrl.dispose();
    return res;
  }
}
