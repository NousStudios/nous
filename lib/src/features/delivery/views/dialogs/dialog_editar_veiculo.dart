import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/utils/validadores_documentos_br.dart';
import 'package:nous/src/core/widgets/themed_text_field.dart';
import 'package:nous/src/features/delivery/models/registros_veiculo.dart';
import 'package:nous/src/features/delivery/models/veiculo_motorista.dart';
import 'package:nous/src/features/delivery/views/dialogs/dialog_licenciamento_veiculo.dart';
import 'package:nous/src/features/delivery/views/dialogs/dialog_multas_veiculo.dart';
import 'package:nous/src/features/delivery/views/dialogs/dialog_pedagios_veiculo.dart';
import 'package:nous/src/features/delivery/views/dialogs/dialog_revisoes_veiculo.dart';
import 'package:nous/src/features/pdv/services/cnpj_ou_cpf_input_formatter.dart';

/// Modal isolado para cadastro e edição de veículos do motorista (CRLV-e / CNH Digital).
class DialogEditarVeiculo {
  const DialogEditarVeiculo._();

  static Future<VeiculoMotorista?> mostrar(
    BuildContext context, {
    required AppTheme theme,
    VeiculoMotorista? existente,
    required Future<String?> Function() onSelecionarPdf,
    required Widget Function({
      required String titulo,
      required String caminhoPdf,
      required VoidCallback onSelecionar,
      required VoidCallback onRemover,
    }) blocoAnexoPdf,
    bool somenteLeitura = false,
  }) async {
    final modeloCtrl = TextEditingController(text: existente?.modelo ?? '');
    final placaCtrl = TextEditingController(text: existente?.placa ?? '');
    final renavamCtrl = TextEditingController(text: existente?.renavam ?? '');
    final combustivelCtrl =
        TextEditingController(text: existente?.combustivel ?? '');
    final anoFabCtrl =
        TextEditingController(text: existente?.anoFabricacao ?? '');
    final anoModCtrl = TextEditingController(text: existente?.ano ?? '');
    final corCtrl = TextEditingController(text: existente?.cor ?? '');
    final licenciamentoCtrl =
        TextEditingController(text: existente?.ultimoLicenciamento ?? '');
    final crvCtrl =
        TextEditingController(text: existente?.numeroSegurancaCrv ?? '');
    final proprietarioNomeCtrl =
        TextEditingController(text: existente?.proprietarioNome ?? '');
    final proprietarioDocCtrl =
        TextEditingController(text: existente?.proprietarioCpfCnpj ?? '');
    var tipoSelecionado = existente?.tipo ?? TipoVeiculo.moto;
    var documentoPdf = existente?.documentoPdf ?? '';
    var multas = List<MultaVeiculo>.from(existente?.multas ?? const []);
    var pedagios = List<PedagioVeiculo>.from(existente?.pedagios ?? const []);
    var revisoes = List<RevisaoVeiculo>.from(existente?.revisoes ?? const []);
    var pendencias =
        List<PendenciaVeiculo>.from(existente?.pendencias ?? const []);

    final salvo = await showDialog<VeiculoMotorista>(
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
                      somenteLeitura
                          ? 'Detalhes do Veículo'
                          : (existente == null
                              ? 'Adicionar Veículo'
                              : 'Editar Veículo'),
                      textAlign: TextAlign.center,
                      style: theme.getTextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: theme.textColor,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Tipo de veículo',
                      style: theme.getTextStyle(
                        fontSize: 12,
                        color: theme.secondaryTextColor,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: TipoVeiculo.values.map((tipo) {
                        final ativo = tipo == tipoSelecionado;
                        return InkWell(
                          onTap: () =>
                              setModalState(() => tipoSelecionado = tipo),
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: ativo
                                  ? theme.buttonColor
                                  : theme.backgroundColor,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: theme.borderColor),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  tipo.icone,
                                  size: 16,
                                  color: ativo
                                      ? theme.buttonTextColor
                                      : theme.secondaryTextColor,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  tipo.rotulo,
                                  style: theme.getTextStyle(
                                    fontSize: 12,
                                    color: ativo
                                        ? theme.buttonTextColor
                                        : theme.textColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 14),
                    AbsorbPointer(
                      absorbing: somenteLeitura,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          ThemedTextField(
                            theme: theme,
                            controller: modeloCtrl,
                            label: 'Marca/Modelo (ex.: Honda CG 160, Onix)',
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: ThemedTextField(
                                  theme: theme,
                                  controller: placaCtrl,
                                  label: 'Placa',
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: ThemedTextField(
                                  theme: theme,
                                  controller: combustivelCtrl,
                                  label: 'Combustível',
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
                                  controller: anoFabCtrl,
                                  label: 'Ano Fabricação',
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
                                  controller: anoModCtrl,
                                  label: 'Ano Modelo',
                                  tipoDeTeclado: TextInputType.number,
                                  formatadores: [
                                    FilteringTextInputFormatter.digitsOnly,
                                    LengthLimitingTextInputFormatter(4),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: ThemedTextField(
                            theme: theme,
                            controller: renavamCtrl,
                            label: 'RENAVAM (11 dígitos)',
                            tipoDeTeclado: TextInputType.number,
                            formatadores: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(11),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ThemedTextField(
                            theme: theme,
                            controller: licenciamentoCtrl,
                            label: 'Último Licenc. (Ano)',
                            tipoDeTeclado: TextInputType.number,
                            formatadores: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(4),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    ThemedTextField(
                      theme: theme,
                      controller: crvCtrl,
                      label: 'Nº de Segurança CRV (11 dígitos)',
                      tipoDeTeclado: TextInputType.number,
                      formatadores: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(11),
                      ],
                    ),
                    const SizedBox(height: 10),
                    ThemedTextField(
                      theme: theme,
                      controller: corCtrl,
                      label: 'Cor',
                    ),
                    const SizedBox(height: 10),
                    ThemedTextField(
                      theme: theme,
                      controller: proprietarioNomeCtrl,
                      label: 'Nome do Proprietário (Pessoa ou Empresa)',
                    ),
                    const SizedBox(height: 10),
                    ThemedTextField(
                      theme: theme,
                      controller: proprietarioDocCtrl,
                      label: 'CPF ou CNPJ do Proprietário',
                      tipoDeTeclado: TextInputType.number,
                      formatadores: [CpfOuCnpjInputFormatter()],
                    ),
                    const SizedBox(height: 12),
                    blocoAnexoPdf(
                      titulo: 'Documento do Veículo (PDF)',
                      caminhoPdf: documentoPdf,
                      onSelecionar: () async {
                        if (somenteLeitura) return;
                        final pathSalvo = await onSelecionarPdf();
                        if (pathSalvo != null) {
                          setModalState(() => documentoPdf = pathSalvo);
                        }
                      },
                      onRemover: () {
                        if (somenteLeitura) return;
                        setModalState(() => documentoPdf = '');
                      },
                    ),
                    const SizedBox(height: 12),
                    _botaoRetangularAcao(
                      theme: theme,
                      icone: Icons.receipt_long_rounded,
                      titulo: 'Multas recebidas',
                      subtitulo: () {
                        final ativas =
                            multas.where((m) => !m.excluido).toList();
                        if (ativas.isEmpty) return 'Nenhuma registrada';
                        final pend = ativas.where((m) => !m.paga).length;
                        return '${ativas.length} registrada(s) • $pend pendente(s)';
                      }(),
                      onTap: () async {
                        final res = await DialogMultasVeiculo.mostrar(
                          ctx,
                          theme: theme,
                          multasIniciais: multas,
                          somenteLeitura: somenteLeitura,
                        );
                        if (res != null) setModalState(() => multas = res);
                      },
                    ),
                    const SizedBox(height: 8),
                    _botaoRetangularAcao(
                      theme: theme,
                      icone: Icons.toll_rounded,
                      titulo: 'Pedágios eletrônicos',
                      subtitulo: () {
                        final ativos =
                            pedagios.where((p) => !p.excluido).toList();
                        if (ativos.isEmpty) return 'Nenhuma passagem';
                        final abertos = ativos.where((p) => !p.pago).length;
                        return '${ativos.length} passagem(ns) • $abertos em aberto';
                      }(),
                      onTap: () async {
                        final res = await DialogPedagiosVeiculo.mostrar(
                          ctx,
                          theme: theme,
                          pedagiosIniciais: pedagios,
                          somenteLeitura: somenteLeitura,
                        );
                        if (res != null) setModalState(() => pedagios = res);
                      },
                    ),
                    const SizedBox(height: 8),
                    _botaoRetangularAcao(
                      theme: theme,
                      icone: Icons.build_circle_outlined,
                      titulo: 'Revisões e fotos',
                      subtitulo: () {
                        final ativas =
                            revisoes.where((r) => !r.excluido).toList();
                        if (ativas.isEmpty) return 'Sem histórico de revisões';
                        return '${ativas.length} revisão(ões) • última por ${ativas.first.responsavelExibicao}';
                      }(),
                      onTap: () async {
                        final res = await DialogRevisoesVeiculo.mostrar(
                          ctx,
                          theme: theme,
                          revisoesIniciais: revisoes,
                          somenteLeitura: somenteLeitura,
                        );
                        if (res != null) setModalState(() => revisoes = res);
                      },
                    ),
                    const SizedBox(height: 8),
                    _botaoRetangularAcao(
                      theme: theme,
                      icone: Icons.verified_outlined,
                      titulo: 'Efetuar licenciamento e pendências',
                      subtitulo: () {
                        final ativas = pendencias
                            .where((p) => !p.excluido && !p.resolvida)
                            .length;
                        final lic = licenciamentoCtrl.text.trim();
                        return '${lic.isNotEmpty ? 'Lic. $lic' : 'Lic. pendente'} • $ativas pendência(s) aberta(s)';
                      }(),
                      onTap: () async {
                        final res = await DialogLicenciamentoVeiculo.mostrar(
                          ctx,
                          theme: theme,
                          ultimoLicenciamentoInicial:
                              licenciamentoCtrl.text.trim(),
                          pendenciasIniciais: pendencias,
                          somenteLeitura: somenteLeitura,
                        );
                        if (res != null) {
                          setModalState(() {
                            licenciamentoCtrl.text = res.ultimoLicenciamento;
                            pendencias = res.pendencias;
                          });
                        }
                      },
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
                              somenteLeitura ? 'Fechar' : 'Cancelar',
                              style: theme.getTextStyle(
                                color: theme.secondaryTextColor,
                              ),
                            ),
                          ),
                        ),
                        if (!somenteLeitura) ...[
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () {
                                final modelo = modeloCtrl.text.trim();
                                final renavam = renavamCtrl.text.trim();
                                final licenciamento =
                                    licenciamentoCtrl.text.trim();
                                final crv = crvCtrl.text.trim();

                                String? erro;
                                if (modelo.isEmpty) {
                                  erro = 'Informe a marca/modelo do veículo.';
                                } else if (renavam.isNotEmpty &&
                                    !ValidadoresDocumentosBr.validarRenavam(
                                        renavam)) {
                                  erro =
                                      'RENAVAM inválido. Informe os 11 dígitos oficiais do veículo.';
                                } else if (licenciamento.isNotEmpty &&
                                    !ValidadoresDocumentosBr
                                        .validarAnoExercicio(licenciamento)) {
                                  erro =
                                      'Ano do último licenciamento inválido (ex.: 2025).';
                                } else if (crv.isNotEmpty &&
                                    !ValidadoresDocumentosBr
                                        .validarCodigoSegurancaCrv(crv)) {
                                  erro =
                                      'Número de Segurança CRV inválido. Deve ter 11 dígitos numéricos legítimos.';
                                }

                                if (erro != null) {
                                  ScaffoldMessenger.of(ctx).showSnackBar(
                                    SnackBar(
                                      backgroundColor: theme.cardBackgroundColor,
                                      content: Text(
                                        erro,
                                        style: theme.getTextStyle(
                                          color: theme.dangerColor,
                                        ),
                                      ),
                                    ),
                                  );
                                  return;
                                }
                                final agora = DateTime.now().toUtc();
                                final veiculo = VeiculoMotorista(
                                  id: existente?.id ??
                                      'veic_${agora.millisecondsSinceEpoch}',
                                  tipo: tipoSelecionado,
                                  modelo: modelo,
                                  placa: placaCtrl.text.trim().toUpperCase(),
                                  renavam: renavam,
                                  cor: corCtrl.text.trim(),
                                  anoFabricacao: anoFabCtrl.text.trim(),
                                  ano: anoModCtrl.text.trim(),
                                  combustivel: combustivelCtrl.text.trim(),
                                  ultimoLicenciamento: licenciamento,
                                  numeroSegurancaCrv: crv,
                                  proprietarioNome:
                                      proprietarioNomeCtrl.text.trim(),
                                  proprietarioCpfCnpj:
                                      proprietarioDocCtrl.text.trim(),
                                  foto: existente?.foto ?? '',
                                  documentoPdf: documentoPdf,
                                  multas: multas,
                                  pedagios: pedagios,
                                  revisoes: revisoes,
                                  pendencias: pendencias,
                                  atualizadaEm: agora,
                                );
                                Navigator.of(ctx).pop(veiculo);
                              },
                              style: OutlinedButton.styleFrom(
                                backgroundColor: theme.buttonColor,
                                foregroundColor: theme.buttonTextColor,
                                side: BorderSide(color: theme.borderColor),
                                padding:
                                    const EdgeInsets.symmetric(vertical: 12),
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

    modeloCtrl.dispose();
    placaCtrl.dispose();
    renavamCtrl.dispose();
    combustivelCtrl.dispose();
    anoFabCtrl.dispose();
    anoModCtrl.dispose();
    corCtrl.dispose();
    licenciamentoCtrl.dispose();
    crvCtrl.dispose();
    proprietarioNomeCtrl.dispose();
    proprietarioDocCtrl.dispose();

    return salvo;
  }

  static Widget _botaoRetangularAcao({
    required AppTheme theme,
    required IconData icone,
    required String titulo,
    required String subtitulo,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: theme.backgroundColor.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: theme.borderColor.withValues(alpha: 0.7)),
        ),
        child: Row(
          children: [
            Icon(icone, size: 18, color: theme.textColor),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    titulo,
                    style: theme.getTextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: theme.textColor,
                    ),
                  ),
                  Text(
                    subtitulo,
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
    );
  }
}
