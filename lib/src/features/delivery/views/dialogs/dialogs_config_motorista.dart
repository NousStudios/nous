import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/themed_text_field.dart';
import 'package:nous/src/features/delivery/models/configuracao_motorista.dart';
import 'package:nous/src/features/delivery/models/veiculo_motorista.dart';
import 'package:nous/src/features/pdv/views/widgets/estado_vazio_container.dart';

class DialogsConfigMotorista {
  DialogsConfigMotorista._();

  static Future<ConfiguracaoMotorista?> editarValorKm(
    BuildContext context, {
    required AppTheme theme,
    required ConfiguracaoMotorista atual,
  }) async {
    final kmCtrl = TextEditingController(
      text: atual.valorPorKm > 0
          ? atual.valorPorKm.toStringAsFixed(2).replaceAll('.', ',')
          : '',
    );
    final minCtrl = TextEditingController(
      text: atual.valorMinimoCorrida > 0
          ? atual.valorMinimoCorrida.toStringAsFixed(2).replaceAll('.', ',')
          : '',
    );

    final salvo = await showDialog<ConfiguracaoMotorista>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: theme.cardBackgroundColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: theme.borderColor),
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 380,
            maxHeight: MediaQuery.sizeOf(ctx).height * 0.85,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Definir Valor do Trabalho',
                  textAlign: TextAlign.center,
                  style: theme.getTextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: theme.textColor,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Você decide quanto vale cada quilômetro rodado.',
                  textAlign: TextAlign.center,
                  style: theme.getTextStyle(
                    fontSize: 12,
                    color: theme.secondaryTextColor,
                  ),
                ),
                const SizedBox(height: 16),
                ThemedTextField(
                  theme: theme,
                  controller: kmCtrl,
                  label: 'R\$ por Km (ex.: 2,50)',
                  tipoDeTeclado:
                      const TextInputType.numberWithOptions(decimal: true),
                ),
                const SizedBox(height: 12),
                ThemedTextField(
                  theme: theme,
                  controller: minCtrl,
                  label: 'Valor mínimo da corrida (opcional)',
                  tipoDeTeclado:
                      const TextInputType.numberWithOptions(decimal: true),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(color: theme.borderColor),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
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
                          final km = double.tryParse(
                                kmCtrl.text.trim().replaceAll(',', '.'),
                              ) ??
                              0.0;
                          final min = double.tryParse(
                                minCtrl.text.trim().replaceAll(',', '.'),
                              ) ??
                              0.0;
                          Navigator.of(ctx).pop(
                            atual.copyWith(
                              valorPorKm: km < 0 ? 0.0 : km,
                              valorMinimoCorrida: min < 0 ? 0.0 : min,
                              atualizadaEm: DateTime.now().toUtc(),
                            ),
                          );
                        },
                        style: OutlinedButton.styleFrom(
                          backgroundColor: theme.buttonColor,
                          foregroundColor: theme.buttonTextColor,
                          side: BorderSide(color: theme.borderColor),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        child: Text(
                          'Salvar',
                          style: theme.getTextStyle(
                            color: theme.buttonTextColor,
                            fontWeight: FontWeight.w600,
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
    );

    kmCtrl.dispose();
    minCtrl.dispose();
    return salvo;
  }

  static Future<ConfiguracaoMotorista?> editarTaxasCondominios(
    BuildContext context, {
    required AppTheme theme,
    required ConfiguracaoMotorista atual,
  }) async {
    final nomeCtrl = TextEditingController();
    final valorCtrl = TextEditingController();
    var lista = List<TaxaCondominio>.from(atual.taxasCondominios);

    final salvo = await showDialog<ConfiguracaoMotorista>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          return Dialog(
            backgroundColor: theme.cardBackgroundColor,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: theme.borderColor),
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 420,
                maxHeight: MediaQuery.sizeOf(ctx).height * 0.90,
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Taxas para Condomínios',
                      textAlign: TextAlign.center,
                      style: theme.getTextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: theme.textColor,
                      ),
                    ),
                    const SizedBox(height: 14),
                    ThemedTextField(
                      theme: theme,
                      controller: nomeCtrl,
                      label: 'Nome do condomínio',
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: ThemedTextField(
                            theme: theme,
                            controller: valorCtrl,
                            label: 'Taxa adicional (R\$)',
                            tipoDeTeclado:
                                const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        OutlinedButton.icon(
                          onPressed: () {
                            final nome = nomeCtrl.text.trim();
                            final valor = double.tryParse(
                                  valorCtrl.text.trim().replaceAll(',', '.'),
                                ) ??
                                0.0;
                            if (nome.isEmpty) return;
                            setModalState(() {
                              lista.add(
                                TaxaCondominio(
                                  id: 'cond_${DateTime.now().millisecondsSinceEpoch}',
                                  nomeCondominio: nome,
                                  valor: valor < 0 ? 0.0 : valor,
                                ),
                              );
                              nomeCtrl.clear();
                              valorCtrl.clear();
                            });
                          },
                          icon: Icon(
                            Icons.add_rounded,
                            size: 16,
                            color: theme.textColor,
                          ),
                          label: Text(
                            'Incluir',
                            style: theme.getTextStyle(
                              fontSize: 12,
                              color: theme.textColor,
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(color: theme.borderColor),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 14,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    if (lista.isEmpty)
                      EstadoVazioContainer(
                        theme: theme,
                        mensagem: 'Nenhum condomínio com taxa adicional.',
                      )
                    else
                      ...lista.map((item) {
                        return Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: theme.backgroundColor.withValues(alpha: 0.5),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: theme.borderColor),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  item.nomeCondominio,
                                  style: theme.getTextStyle(
                                    fontSize: 13,
                                    color: theme.textColor,
                                  ),
                                ),
                              ),
                              Text(
                                'R\$ ${item.valor.toStringAsFixed(2).replaceAll('.', ',')}',
                                style: theme.getTextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: theme.textColor,
                                ),
                              ),
                              IconButton(
                                onPressed: () => setModalState(() {
                                  lista.removeWhere((e) => e.id == item.id);
                                }),
                                icon: Icon(
                                  Icons.delete_outline,
                                  size: 18,
                                  color: theme.dangerColor,
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.of(ctx).pop(),
                            style: OutlinedButton.styleFrom(
                              side: BorderSide(color: theme.borderColor),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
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
                            onPressed: () => Navigator.of(ctx).pop(
                              atual.copyWith(
                                taxasCondominios: lista,
                                atualizadaEm: DateTime.now().toUtc(),
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              backgroundColor: theme.buttonColor,
                              foregroundColor: theme.buttonTextColor,
                              side: BorderSide(color: theme.borderColor),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                            child: Text(
                              'Salvar',
                              style: theme.getTextStyle(
                                color: theme.buttonTextColor,
                                fontWeight: FontWeight.w600,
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
          );
        },
      ),
    );

    nomeCtrl.dispose();
    valorCtrl.dispose();
    return salvo;
  }

  static Future<ConfiguracaoMotorista?> editarBairrosPreferenciais(
    BuildContext context, {
    required AppTheme theme,
    required ConfiguracaoMotorista atual,
  }) async {
    final bairroCtrl = TextEditingController();
    var lista = List<String>.from(atual.bairrosPreferenciais);

    final salvo = await showDialog<ConfiguracaoMotorista>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          return Dialog(
            backgroundColor: theme.cardBackgroundColor,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: theme.borderColor),
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 420,
                maxHeight: MediaQuery.sizeOf(ctx).height * 0.90,
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Bairros Preferenciais',
                      textAlign: TextAlign.center,
                      style: theme.getTextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: theme.textColor,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: ThemedTextField(
                            theme: theme,
                            controller: bairroCtrl,
                            label: 'Nome do bairro',
                          ),
                        ),
                        const SizedBox(width: 10),
                        OutlinedButton.icon(
                          onPressed: () {
                            final nome = bairroCtrl.text.trim();
                            if (nome.isEmpty) return;
                            if (!lista.any(
                              (b) => b.toLowerCase() == nome.toLowerCase(),
                            )) {
                              setModalState(() {
                                lista.add(nome);
                                bairroCtrl.clear();
                              });
                            }
                          },
                          icon: Icon(
                            Icons.add_rounded,
                            size: 16,
                            color: theme.textColor,
                          ),
                          label: Text(
                            'Incluir',
                            style: theme.getTextStyle(
                              fontSize: 12,
                              color: theme.textColor,
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(color: theme.borderColor),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 14,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    if (lista.isEmpty)
                      EstadoVazioContainer(
                        theme: theme,
                        mensagem: 'Nenhum bairro preferencial definido.',
                      )
                    else
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: lista.map((bairro) {
                          return Chip(
                            backgroundColor: theme.backgroundColor,
                            side: BorderSide(color: theme.borderColor),
                            label: Text(
                              bairro,
                              style: theme.getTextStyle(
                                fontSize: 12,
                                color: theme.textColor,
                              ),
                            ),
                            deleteIcon: Icon(
                              Icons.close_rounded,
                              size: 16,
                              color: theme.dangerColor,
                            ),
                            onDeleted: () => setModalState(() {
                              lista.remove(bairro);
                            }),
                          );
                        }).toList(),
                      ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.of(ctx).pop(),
                            style: OutlinedButton.styleFrom(
                              side: BorderSide(color: theme.borderColor),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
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
                            onPressed: () => Navigator.of(ctx).pop(
                              atual.copyWith(
                                bairrosPreferenciais: lista,
                                atualizadaEm: DateTime.now().toUtc(),
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              backgroundColor: theme.buttonColor,
                              foregroundColor: theme.buttonTextColor,
                              side: BorderSide(color: theme.borderColor),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                            child: Text(
                              'Salvar',
                              style: theme.getTextStyle(
                                color: theme.buttonTextColor,
                                fontWeight: FontWeight.w600,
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
          );
        },
      ),
    );

    bairroCtrl.dispose();
    return salvo;
  }

  static Future<String?> selecionarVeiculoAtivo(
    BuildContext context, {
    required AppTheme theme,
    required List<VeiculoMotorista> veiculos,
    required String ativoId,
  }) async {
    return showDialog<String>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: theme.cardBackgroundColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: theme.borderColor),
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 400,
            maxHeight: MediaQuery.sizeOf(ctx).height * 0.85,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Alternar Veículo em Uso',
                  textAlign: TextAlign.center,
                  style: theme.getTextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: theme.textColor,
                  ),
                ),
                const SizedBox(height: 14),
                ...veiculos.map((v) {
                  final selecionado = v.id == ativoId;
                  return ListTile(
                    leading: Icon(
                      v.tipo.icone,
                      color: theme.textColor,
                    ),
                    title: Text(
                      v.resumoExibicao,
                      style: theme.getTextStyle(
                        fontSize: 13,
                        fontWeight: selecionado
                            ? FontWeight.bold
                            : FontWeight.normal,
                        color: theme.textColor,
                      ),
                    ),
                    subtitle: Text(
                      v.tipo.rotulo,
                      style: theme.getTextStyle(
                        fontSize: 11,
                        color: theme.secondaryTextColor,
                      ),
                    ),
                    trailing: selecionado
                        ? Icon(
                            Icons.check_circle_rounded,
                            color: theme.textColor,
                          )
                        : null,
                    onTap: () => Navigator.of(ctx).pop(v.id),
                  );
                }),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
