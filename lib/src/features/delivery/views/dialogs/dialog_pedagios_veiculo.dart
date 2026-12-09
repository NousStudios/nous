import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/utils/data_input_formatter.dart';
import 'package:nous/src/core/widgets/themed_text_field.dart';
import 'package:nous/src/features/delivery/models/registros_veiculo.dart';
import 'package:nous/src/features/pdv/views/widgets/estado_vazio_container.dart';

/// Modal para visualizar e registrar passagens em pedágios eletrônicos (Free Flow / TAG).
class DialogPedagiosVeiculo {
  const DialogPedagiosVeiculo._();

  static Future<List<PedagioVeiculo>?> mostrar(
    BuildContext context, {
    required AppTheme theme,
    required List<PedagioVeiculo> pedagiosIniciais,
    bool somenteLeitura = false,
  }) async {
    var lista = List<PedagioVeiculo>.from(pedagiosIniciais);
    var alterou = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final ativos = lista.where((p) => !p.excluido).toList();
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
                          Icons.toll_rounded,
                          size: 20,
                          color: theme.textColor,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Pedágios Eletrônicos (${ativos.length})',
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
                              final novo = await _abrirFormPedagio(ctx, theme);
                              if (novo != null) {
                                setModalState(() {
                                  lista = [...lista, novo];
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
                      child: ativos.isEmpty
                          ? SingleChildScrollView(
                              child: EstadoVazioContainer(
                                theme: theme,
                                mensagem:
                                    'Nenhum pedágio eletrônico registrado para este veículo.',
                              ),
                            )
                          : ListView.separated(
                              shrinkWrap: true,
                              itemCount: ativos.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 8),
                              itemBuilder: (_, i) {
                                final p = ativos[i];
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
                                              p.pracaRodovia,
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
                                                color: p.pago
                                                    ? theme.borderColor
                                                    : theme.dangerColor,
                                              ),
                                            ),
                                            child: Text(
                                              p.pago ? 'Pago' : 'Em aberto',
                                              style: theme.getTextStyle(
                                                fontSize: 10,
                                                fontWeight: FontWeight.bold,
                                                color: p.pago
                                                    ? theme.secondaryTextColor
                                                    : theme.dangerColor,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '${p.data.isNotEmpty ? p.data : 'Sem data'}'
                                        '${p.tagOuPlaca.isNotEmpty ? ' • ${p.tagOuPlaca}' : ''}'
                                        ' • R\$ ${p.valor.toStringAsFixed(2).replaceAll('.', ',')}',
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
                                                    if (item.id == p.id) {
                                                      return item.copyWith(
                                                        pago: !item.pago,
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
                                                p.pago
                                                    ? 'Marcar em aberto'
                                                    : 'Marcar pago',
                                                style: theme.getTextStyle(
                                                  fontSize: 11,
                                                  color: theme.textColor,
                                                ),
                                              ),
                                            ),
                                            TextButton(
                                              onPressed: () {
                                                setModalState(() {
                                                  lista = lista.map((item) {
                                                    if (item.id == p.id) {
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

  static Future<PedagioVeiculo?> _abrirFormPedagio(
    BuildContext context,
    AppTheme theme,
  ) async {
    final pracaCtrl = TextEditingController();
    final dataCtrl = TextEditingController();
    final tagCtrl = TextEditingController();
    final valorCtrl = TextEditingController();
    var pago = false;

    final res = await showDialog<PedagioVeiculo>(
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
                    'Registrar Pedágio',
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
                    controller: pracaCtrl,
                    label: 'Praça / Rodovia / Pórtico',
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
                          controller: valorCtrl,
                          label: 'Valor (R\$)',
                          tipoDeTeclado: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ThemedTextField(
                    theme: theme,
                    controller: tagCtrl,
                    label: 'TAG / Concessionária (opcional)',
                  ),
                  const SizedBox(height: 8),
                  CheckboxListTile(
                    value: pago,
                    onChanged: (v) => setFormState(() => pago = v ?? false),
                    title: Text(
                      'Pedágio já pago',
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
                            final praca = pracaCtrl.text.trim();
                            if (praca.isEmpty) return;
                            final valor = double.tryParse(
                                  valorCtrl.text.trim().replaceAll(',', '.'),
                                ) ??
                                0.0;
                            final agora = DateTime.now().toUtc();
                            Navigator.pop(
                              ctx,
                              PedagioVeiculo(
                                id: 'ped_${agora.millisecondsSinceEpoch}',
                                data: dataCtrl.text.trim(),
                                pracaRodovia: praca,
                                valor: valor,
                                pago: pago,
                                tagOuPlaca: tagCtrl.text.trim(),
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

    pracaCtrl.dispose();
    dataCtrl.dispose();
    tagCtrl.dispose();
    valorCtrl.dispose();
    return res;
  }
}
