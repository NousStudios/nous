import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:url_launcher/url_launcher.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/themed_text_field.dart';
import 'package:nous/src/features/delivery/models/configuracao_motorista.dart';
import 'package:nous/src/features/delivery/models/veiculo_motorista.dart';
import 'package:nous/src/features/pdv/services/imagem_service.dart';
import 'package:nous/src/features/pdv/views/widgets/estado_vazio_container.dart';

/// Seção reutilizável para cadastro e edição de CNH e veículos do motorista
/// (usada tanto em CadastrarLojaView quanto na aba Dados da loja Fretes e Viagens).
class SecaoCnhVeiculosWidget extends StatelessWidget {
  final AppTheme theme;
  final TextEditingController cnhNumeroController;
  final TextEditingController cnhCategoriaController;
  final TextEditingController cnhValidadeController;
  final ConfiguracaoMotorista configuracao;
  final ValueChanged<ConfiguracaoMotorista> onAlterouConfiguracao;
  final bool habilitado;

  const SecaoCnhVeiculosWidget({
    super.key,
    required this.theme,
    required this.cnhNumeroController,
    required this.cnhCategoriaController,
    required this.cnhValidadeController,
    required this.configuracao,
    required this.onAlterouConfiguracao,
    this.habilitado = true,
  });

  Future<String?> _selecionarPdfLocal() async {
    const grupo = XTypeGroup(label: 'Documentos PDF', extensions: ['pdf']);
    final arquivo = await openFile(acceptedTypeGroups: const [grupo]);
    if (arquivo == null) return null;
    return ImagemService.salvarAnexoLocal(arquivo.path, 'documentos_motorista');
  }

  Future<void> _abrirPdfLocal(BuildContext context, String caminho) async {
    final resolvido = ImagemService.resolverCaminhoExistente(caminho);
    if (resolvido == null) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: theme.cardBackgroundColor,
            content: Text(
              'Arquivo PDF não encontrado neste aparelho.',
              style: theme.getTextStyle(color: theme.dangerColor),
            ),
          ),
        );
      }
      return;
    }
    if (Platform.isWindows) {
      await Process.run('cmd', ['/c', 'start', '', resolvido]);
    } else {
      await launchUrl(
        Uri.file(resolvido),
        mode: LaunchMode.externalApplication,
      );
    }
  }

  Future<void> _abrirDialogVeiculo(
    BuildContext context, {
    VeiculoMotorista? existente,
  }) async {
    final modeloCtrl = TextEditingController(text: existente?.modelo ?? '');
    final placaCtrl = TextEditingController(text: existente?.placa ?? '');
    final renavamCtrl = TextEditingController(text: existente?.renavam ?? '');
    final corCtrl = TextEditingController(text: existente?.cor ?? '');
    final anoCtrl = TextEditingController(text: existente?.ano ?? '');
    var tipoSelecionado = existente?.tipo ?? TipoVeiculo.moto;
    var documentoPdf = existente?.documentoPdf ?? '';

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
                      existente == null ? 'Adicionar Veículo' : 'Editar Veículo',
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
                    ThemedTextField(
                      theme: theme,
                      controller: modeloCtrl,
                      label: 'Modelo (ex.: Honda CG 160, Onix)',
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
                            controller: anoCtrl,
                            label: 'Ano',
                            tipoDeTeclado: TextInputType.number,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    ThemedTextField(
                      theme: theme,
                      controller: renavamCtrl,
                      label: 'RENAVAM',
                      tipoDeTeclado: TextInputType.number,
                    ),
                    const SizedBox(height: 10),
                    ThemedTextField(
                      theme: theme,
                      controller: corCtrl,
                      label: 'Cor',
                    ),
                    const SizedBox(height: 12),
                    _blocoAnexoPdf(
                      titulo: 'Documento do Veículo (PDF)',
                      caminhoPdf: documentoPdf,
                      onSelecionar: () async {
                        final salvo = await _selecionarPdfLocal();
                        if (salvo != null) {
                          setModalState(() => documentoPdf = salvo);
                        }
                      },
                      onRemover: () => setModalState(() => documentoPdf = ''),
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
                              final modelo = modeloCtrl.text.trim();
                              if (modelo.isEmpty) {
                                ScaffoldMessenger.of(ctx).showSnackBar(
                                  SnackBar(
                                    backgroundColor: theme.cardBackgroundColor,
                                    content: Text(
                                      'Informe o modelo do veículo.',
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
                                renavam: renavamCtrl.text.trim(),
                                cor: corCtrl.text.trim(),
                                ano: anoCtrl.text.trim(),
                                foto: existente?.foto ?? '',
                                documentoPdf: documentoPdf,
                                atualizadaEm: agora,
                              );
                              Navigator.of(ctx).pop(veiculo);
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
          );
        },
      ),
    );

    modeloCtrl.dispose();
    placaCtrl.dispose();
    renavamCtrl.dispose();
    corCtrl.dispose();
    anoCtrl.dispose();

    if (salvo == null) return;

    final lista = List<VeiculoMotorista>.from(configuracao.veiculos);
    final idx = lista.indexWhere((v) => v.id == salvo.id);
    if (idx != -1) {
      lista[idx] = salvo;
    } else {
      lista.add(salvo);
    }
    final ativoId = configuracao.veiculoAtivoId.isEmpty
        ? salvo.id
        : configuracao.veiculoAtivoId;

    onAlterouConfiguracao(
      configuracao.copyWith(
        veiculos: lista,
        veiculoAtivoId: ativoId,
        atualizadaEm: DateTime.now().toUtc(),
      ),
    );
  }

  Future<void> _confirmarExclusaoVeiculo(
    BuildContext context,
    VeiculoMotorista veiculo,
  ) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: theme.cardBackgroundColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: theme.borderColor),
        ),
        title: Text(
          'Remover Veículo',
          style: theme.getTextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: theme.textColor,
          ),
        ),
        content: Text(
          'Deseja remover "${veiculo.resumoExibicao}" da lista de veículos?',
          style: theme.getTextStyle(
            fontSize: 13,
            color: theme.secondaryTextColor,
          ),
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

    if (confirmar != true) return;
    final agora = DateTime.now().toUtc();
    final novaLista = configuracao.veiculos.map((v) {
      if (v.id == veiculo.id) {
        return v.copyWith(excluido: true, atualizadaEm: agora);
      }
      return v;
    }).toList();

    var novoAtivo = configuracao.veiculoAtivoId;
    if (novoAtivo == veiculo.id) {
      final primeiroRestante =
          novaLista.where((v) => !v.excluido).firstOrNull;
      novoAtivo = primeiroRestante?.id ?? '';
    }

    onAlterouConfiguracao(
      configuracao.copyWith(
        veiculos: novaLista,
        veiculoAtivoId: novoAtivo,
        atualizadaEm: agora,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final veiculosAtivos = configuracao.veiculosAtivos;
    final ativoId = configuracao.veiculoAtivo?.id ?? '';

    return AbsorbPointer(
      absorbing: !habilitado,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Divider(color: theme.borderColor.withValues(alpha: 0.4), height: 28),
          Text(
            'Habilitação (CNH)',
            style: theme.getTextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: theme.textColor,
            ),
          ),
          const SizedBox(height: 10),
          ThemedTextField(
            theme: theme,
            controller: cnhNumeroController,
            label: 'Número da CNH',
            tipoDeTeclado: TextInputType.number,
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: ThemedTextField(
                  theme: theme,
                  controller: cnhCategoriaController,
                  label: 'Categoria (ex.: A, B, AB)',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ThemedTextField(
                  theme: theme,
                  controller: cnhValidadeController,
                  label: 'Validade (MM/AAAA)',
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _blocoAnexoPdf(
            titulo: 'Documento Oficial da CNH (PDF)',
            caminhoPdf: configuracao.cnhDocumentoPdf,
            onSelecionar: () async {
              final salvo = await _selecionarPdfLocal();
              if (salvo != null) {
                onAlterouConfiguracao(
                  configuracao.copyWith(
                    cnhDocumentoPdf: salvo,
                    atualizadaEm: DateTime.now().toUtc(),
                  ),
                );
              }
            },
            onRemover: () {
              onAlterouConfiguracao(
                configuracao.copyWith(
                  cnhDocumentoPdf: '',
                  atualizadaEm: DateTime.now().toUtc(),
                ),
              );
            },
          ),
          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Veículos (${veiculosAtivos.length})',
                style: theme.getTextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: theme.textColor,
                ),
              ),
              OutlinedButton.icon(
                onPressed: () => _abrirDialogVeiculo(context),
                icon: Icon(
                  Icons.add_rounded,
                  size: 16,
                  color: theme.textColor,
                ),
                label: Text(
                  'Adicionar Veículo',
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
          const SizedBox(height: 10),
          if (veiculosAtivos.isEmpty)
            EstadoVazioContainer(
              theme: theme,
              mensagem:
                  'Nenhum veículo cadastrado ainda. Adicione pelo menos um veículo.',
            )
          else
            ...veiculosAtivos.map((veiculo) {
              final emUso = veiculo.id == ativoId;
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: theme.cardBackgroundColor.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: emUso
                        ? theme.textColor
                        : theme.borderColor.withValues(alpha: 0.6),
                    width: emUso ? 1.4 : 1,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      veiculo.tipo.icone,
                      size: 24,
                      color: theme.textColor,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            veiculo.resumoExibicao,
                            style: theme.getTextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: theme.textColor,
                            ),
                          ),
                          Text(
                            '${veiculo.tipo.rotulo}${veiculo.ano.isNotEmpty ? ' • ${veiculo.ano}' : ''}${emUso ? ' • Em uso' : ''}',
                            style: theme.getTextStyle(
                              fontSize: 11,
                              color: theme.secondaryTextColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (!emUso)
                      TextButton(
                        onPressed: () {
                          onAlterouConfiguracao(
                            configuracao.copyWith(
                              veiculoAtivoId: veiculo.id,
                              atualizadaEm: DateTime.now().toUtc(),
                            ),
                          );
                        },
                        child: Text(
                          'Usar',
                          style: theme.getTextStyle(
                            fontSize: 12,
                            color: theme.textColor,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    IconButton(
                      tooltip: 'Editar veículo',
                      onPressed: () =>
                          _abrirDialogVeiculo(context, existente: veiculo),
                      icon: Icon(
                        Icons.edit_outlined,
                        size: 18,
                        color: theme.secondaryTextColor,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Remover veículo',
                      onPressed: () =>
                          _confirmarExclusaoVeiculo(context, veiculo),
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
        ],
      ),
    );
  }

  Widget _blocoAnexoPdf({
    required String titulo,
    required String caminhoPdf,
    required VoidCallback onSelecionar,
    required VoidCallback onRemover,
  }) {
    final anexado = caminhoPdf.trim().isNotEmpty;
    final nomeArquivo = anexado ? p.basename(caminhoPdf) : '';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: theme.backgroundColor.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: theme.borderColor.withValues(alpha: 0.7)),
      ),
      child: Row(
        children: [
          Icon(
            Icons.picture_as_pdf_rounded,
            size: 20,
            color: anexado ? theme.textColor : theme.secondaryTextColor,
          ),
          const SizedBox(width: 10),
          Expanded(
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
                Text(
                  anexado ? nomeArquivo : 'Nenhum PDF anexado',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.getTextStyle(
                    fontSize: 12,
                    fontWeight: anexado ? FontWeight.w600 : FontWeight.normal,
                    color: anexado ? theme.textColor : theme.secondaryTextColor,
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: onSelecionar,
            child: Text(
              anexado ? 'Trocar' : 'Enviar PDF',
              style: theme.getTextStyle(
                fontSize: 12,
                color: theme.textColor,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (anexado) ...[
            Builder(
              builder: (ctx) => IconButton(
                tooltip: 'Visualizar PDF',
                onPressed: () => _abrirPdfLocal(ctx, caminhoPdf),
                icon: Icon(
                  Icons.open_in_new_rounded,
                  size: 16,
                  color: theme.textColor,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Remover PDF',
              onPressed: onRemover,
              icon: Icon(
                Icons.close_rounded,
                size: 16,
                color: theme.dangerColor,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
