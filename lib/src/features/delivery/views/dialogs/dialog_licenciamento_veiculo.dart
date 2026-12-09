import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/utils/validadores_documentos_br.dart';
import 'package:nous/src/core/widgets/themed_text_field.dart';
import 'package:nous/src/features/delivery/models/registros_veiculo.dart';
import 'package:nous/src/features/pdv/views/widgets/estado_vazio_container.dart';

class ResultadoLicenciamentoVeiculo {
  final String ultimoLicenciamento;
  final List<PendenciaVeiculo> pendencias;

  const ResultadoLicenciamentoVeiculo({
    required this.ultimoLicenciamento,
    required this.pendencias,
  });
}

/// Modal para efetuar licenciamento e gerenciar pendências do veículo.
class DialogLicenciamentoVeiculo {
  const DialogLicenciamentoVeiculo._();

  static Future<ResultadoLicenciamentoVeiculo?> mostrar(
    BuildContext context, {
    required AppTheme theme,
    required String ultimoLicenciamentoInicial,
    required List<PendenciaVeiculo> pendenciasIniciais,
    bool somenteLeitura = false,
  }) async {
    var exercicioAtual = ultimoLicenciamentoInicial;
    var lista = List<PendenciaVeiculo>.from(pendenciasIniciais);
    var alterou = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final ativas = lista.where((p) => !p.excluido).toList();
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
                          Icons.verified_outlined,
                          size: 20,
                          color: theme.textColor,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Licenciamento e Pendências',
                            style: theme.getTextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: theme.textColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: theme.backgroundColor.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: theme.borderColor.withValues(alpha: 0.6),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Último Licenciamento',
                                  style: theme.getTextStyle(
                                    fontSize: 11,
                                    color: theme.secondaryTextColor,
                                  ),
                                ),
                                Text(
                                  exercicioAtual.isNotEmpty
                                      ? 'Exercício $exercicioAtual'
                                      : 'Não informado',
                                  style: theme.getTextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    color: theme.textColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (!somenteLeitura)
                            OutlinedButton(
                              onPressed: () async {
                                final novoAno = await _efetuarLicenciamento(
                                  ctx,
                                  theme,
                                  exercicioAtual,
                                );
                                if (novoAno != null) {
                                  final agora = DateTime.now().toUtc();
                                  final dataHoje =
                                      '${agora.day.toString().padLeft(2, '0')}/${agora.month.toString().padLeft(2, '0')}/${agora.year}';
                                  setModalState(() {
                                    exercicioAtual = novoAno;
                                    lista = [
                                      ...lista,
                                      PendenciaVeiculo(
                                        id: 'lic_${agora.millisecondsSinceEpoch}',
                                        tipo: 'licenciamento',
                                        exercicio: novoAno,
                                        descricao:
                                            'Licenciamento anual $novoAno efetuado',
                                        resolvida: true,
                                        dataResolucao: dataHoje,
                                        atualizadaEm: agora,
                                      ),
                                    ];
                                    alterou = true;
                                  });
                                }
                              },
                              style: OutlinedButton.styleFrom(
                                backgroundColor: theme.buttonColor,
                                foregroundColor: theme.buttonTextColor,
                              ),
                              child: Text(
                                'Efetuar Licenciamento',
                                style: theme.getTextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: theme.buttonTextColor,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Outras Pendências (${ativas.length})',
                          style: theme.getTextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: theme.textColor,
                          ),
                        ),
                        if (!somenteLeitura)
                          OutlinedButton.icon(
                            onPressed: () async {
                              final nova =
                                  await _abrirFormPendencia(ctx, theme);
                              if (nova != null) {
                                setModalState(() {
                                  lista = [nova, ...lista];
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
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Flexible(
                      child: ativas.isEmpty
                          ? SingleChildScrollView(
                              child: EstadoVazioContainer(
                                theme: theme,
                                mensagem:
                                    'Nenhuma pendência registrada para este veículo.',
                              ),
                            )
                          : ListView.separated(
                              shrinkWrap: true,
                              itemCount: ativas.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 8),
                              itemBuilder: (_, i) {
                                final p = ativas[i];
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
                                              p.descricao,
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
                                                color: p.resolvida
                                                    ? theme.borderColor
                                                    : theme.dangerColor,
                                              ),
                                            ),
                                            child: Text(
                                              p.resolvida
                                                  ? 'Resolvida'
                                                  : 'Pendente',
                                              style: theme.getTextStyle(
                                                fontSize: 10,
                                                fontWeight: FontWeight.bold,
                                                color: p.resolvida
                                                    ? theme.secondaryTextColor
                                                    : theme.dangerColor,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      if (p.exercicio.isNotEmpty ||
                                          p.valor > 0) ...[
                                        const SizedBox(height: 4),
                                        Text(
                                          '${p.exercicio.isNotEmpty ? 'Exercício ${p.exercicio}' : ''}'
                                          '${p.exercicio.isNotEmpty && p.valor > 0 ? ' • ' : ''}'
                                          '${p.valor > 0 ? 'R\$ ${p.valor.toStringAsFixed(2).replaceAll('.', ',')}' : ''}',
                                          style: theme.getTextStyle(
                                            fontSize: 11,
                                            color: theme.secondaryTextColor,
                                          ),
                                        ),
                                      ],
                                      if (!somenteLeitura) ...[
                                        const SizedBox(height: 6),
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
                                                        resolvida:
                                                            !item.resolvida,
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
                                                p.resolvida
                                                    ? 'Reabrir'
                                                    : 'Marcar resolvida',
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

    if (!alterou) return null;
    return ResultadoLicenciamentoVeiculo(
      ultimoLicenciamento: exercicioAtual,
      pendencias: lista,
    );
  }

  static Future<String?> _efetuarLicenciamento(
    BuildContext context,
    AppTheme theme,
    String atual,
  ) async {
    final ctrl = TextEditingController(
      text: atual.isNotEmpty ? atual : DateTime.now().year.toString(),
    );
    final res = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: theme.cardBackgroundColor,
        title: Text(
          'Efetuar Licenciamento',
          style: theme.getTextStyle(color: theme.textColor),
        ),
        content: ThemedTextField(
          theme: theme,
          controller: ctrl,
          label: 'Ano do Exercício (ex.: 2026)',
          tipoDeTeclado: TextInputType.number,
          formatadores: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(4),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              'Cancelar',
              style: theme.getTextStyle(color: theme.secondaryTextColor),
            ),
          ),
          TextButton(
            onPressed: () {
              final ano = ctrl.text.trim();
              if (!ValidadoresDocumentosBr.validarAnoExercicio(ano)) return;
              Navigator.pop(ctx, ano);
            },
            child: Text(
              'Confirmar',
              style: theme.getTextStyle(
                color: theme.textColor,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
    ctrl.dispose();
    return res;
  }

  static Future<PendenciaVeiculo?> _abrirFormPendencia(
    BuildContext context,
    AppTheme theme,
  ) async {
    final descCtrl = TextEditingController();
    final anoCtrl = TextEditingController();
    final valorCtrl = TextEditingController();

    final res = await showDialog<PendenciaVeiculo>(
      context: context,
      builder: (ctx) => Dialog(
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
                  'Registrar Pendência',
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
                  label: 'Descrição (ex.: IPVA, DPVAT, Vistoria)',
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: ThemedTextField(
                        theme: theme,
                        controller: anoCtrl,
                        label: 'Exercício (Ano)',
                        tipoDeTeclado: TextInputType.number,
                        formatadores: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(4),
                        ],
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
                const SizedBox(height: 14),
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
                          final agora = DateTime.now().toUtc();
                          Navigator.pop(
                            ctx,
                            PendenciaVeiculo(
                              id: 'pend_${agora.millisecondsSinceEpoch}',
                              tipo: 'outro',
                              exercicio: anoCtrl.text.trim(),
                              descricao: desc,
                              valor: valor,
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
    );

    descCtrl.dispose();
    anoCtrl.dispose();
    valorCtrl.dispose();
    return res;
  }
}
