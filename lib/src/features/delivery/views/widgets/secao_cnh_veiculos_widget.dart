import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/utils/data_input_formatter.dart';
import 'package:nous/src/core/utils/validadores_documentos_br.dart';
import 'package:nous/src/core/widgets/themed_text_field.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/delivery/models/configuracao_motorista.dart';
import 'package:nous/src/features/delivery/models/veiculo_motorista.dart';
import 'package:nous/src/features/delivery/views/dialogs/dialog_editar_veiculo.dart';
import 'package:nous/src/features/pdv/services/imagem_service.dart';
import 'package:nous/src/features/pdv/views/widgets/estado_vazio_container.dart';

/// Seção reutilizável para cadastro e edição de CNH e veículos do motorista
/// (usada tanto em CadastrarLojaView quanto na aba Dados da loja Fretes e Viagens).
class SecaoCnhVeiculosWidget extends StatelessWidget {
  final AppTheme theme;
  final TextEditingController cnhNumeroController;
  final TextEditingController cnhCategoriaController;
  final TextEditingController cnhValidadeController;
  final TextEditingController? cnhPrimeiraHabilitacaoController;
  final TextEditingController? cnhOrgaoEmissorController;
  final TextEditingController? cnhUfEmissaoController;
  final TextEditingController? cnhDataEmissaoController;
  final TextEditingController? cnhNumeroSegurancaController;
  final TextEditingController? sexoCondutorController;
  final ConfiguracaoMotorista configuracao;
  final ValueChanged<ConfiguracaoMotorista> onAlterouConfiguracao;
  final bool habilitado;

  const SecaoCnhVeiculosWidget({
    super.key,
    required this.theme,
    required this.cnhNumeroController,
    required this.cnhCategoriaController,
    required this.cnhValidadeController,
    this.cnhPrimeiraHabilitacaoController,
    this.cnhOrgaoEmissorController,
    this.cnhUfEmissaoController,
    this.cnhDataEmissaoController,
    this.cnhNumeroSegurancaController,
    this.sexoCondutorController,
    required this.configuracao,
    required this.onAlterouConfiguracao,
    this.habilitado = true,
  });

  static Future<String?> selecionarPdfLocal() async {
    const grupo = XTypeGroup(label: 'Documentos PDF', extensions: ['pdf']);
    final arquivo = await openFile(acceptedTypeGroups: const [grupo]);
    if (arquivo == null) return null;
    return ImagemService.salvarAnexoLocal(arquivo.path, 'documentos_motorista');
  }

  static Future<void> abrirPdfLocal(
    BuildContext context,
    AppTheme theme,
    String caminho,
  ) async {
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

  static Widget construirBlocoAnexoPdf(
    BuildContext context, {
    required AppTheme theme,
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
            IconButton(
              tooltip: 'Visualizar PDF',
              onPressed: () => abrirPdfLocal(context, theme, caminhoPdf),
              icon: Icon(
                Icons.open_in_new_rounded,
                size: 16,
                color: theme.textColor,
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

  Future<void> _abrirDialogVeiculo(
    BuildContext context, {
    VeiculoMotorista? existente,
  }) async {
    final salvo = await DialogEditarVeiculo.mostrar(
      context,
      theme: theme,
      existente: existente,
      onSelecionarPdf: selecionarPdfLocal,
      blocoAnexoPdf: ({
        required String titulo,
        required String caminhoPdf,
        required VoidCallback onSelecionar,
        required VoidCallback onRemover,
      }) =>
          construirBlocoAnexoPdf(
        context,
        theme: theme,
        titulo: titulo,
        caminhoPdf: caminhoPdf,
        onSelecionar: onSelecionar,
        onRemover: onRemover,
      ),
    );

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
    final auth = context.watch<AuthProvider>();
    final nomeCondutor = (auth.contaAtual?.nome ?? '').trim();
    final cpfCondutor = ValidadoresDocumentosBr.formatarCpf(auth.cpf);

    return AbsorbPointer(
      absorbing: !habilitado,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Divider(color: theme.borderColor.withValues(alpha: 0.4), height: 28),
          Text(
            'Habilitação (CNH Digital)',
            style: theme.getTextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: theme.textColor,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: theme.backgroundColor.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: theme.borderColor.withValues(alpha: 0.6)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Condutor: ${nomeCondutor.isNotEmpty ? nomeCondutor : 'Não informado na Identidade'}',
                  style: theme.getTextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: theme.textColor,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'CPF: ${cpfCondutor.isNotEmpty ? cpfCondutor : 'Não informado'}',
                  style: theme.getTextStyle(
                    fontSize: 11,
                    color: theme.secondaryTextColor,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          ThemedTextField(
            theme: theme,
            controller: cnhNumeroController,
            label: 'Número da CNH (11 dígitos)',
            tipoDeTeclado: TextInputType.number,
            formatadores: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(11),
            ],
          ),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: cnhNumeroController,
            builder: (context, value, _) {
              final texto = ValidadoresDocumentosBr.apenasDigitos(value.text);
              if (texto.isEmpty) return const SizedBox.shrink();
              final valida = ValidadoresDocumentosBr.validarCnh(texto);
              return Padding(
                padding: const EdgeInsets.only(top: 4, left: 4),
                child: Text(
                  valida
                      ? 'CNH válida (padrão SENATRAN)'
                      : (texto.length < 11
                          ? 'Digite os 11 dígitos da CNH (${texto.length}/11)'
                          : 'Número de CNH inválido pelos dígitos verificadores'),
                  style: theme.getTextStyle(
                    fontSize: 11,
                    color: valida
                        ? theme.secondaryTextColor
                        : theme.dangerColor,
                  ),
                ),
              );
            },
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
                  label: 'Validade (dd/mm/aaaa)',
                  tipoDeTeclado: TextInputType.number,
                  formatadores: [DataInputFormatterBR()],
                ),
              ),
            ],
          ),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: cnhValidadeController,
            builder: (context, value, _) {
              final texto = value.text.trim();
              if (texto.length < 10) return const SizedBox.shrink();
              if (ValidadoresDocumentosBr.validarDataBr(texto)) {
                return const SizedBox.shrink();
              }
              return Padding(
                padding: const EdgeInsets.only(top: 4, left: 4),
                child: Text(
                  'Data de validade inválida. Use o formato dd/mm/aaaa.',
                  style: theme.getTextStyle(
                    fontSize: 11,
                    color: theme.dangerColor,
                  ),
                ),
              );
            },
          ),
          if (cnhUfEmissaoController != null ||
              cnhDataEmissaoController != null) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                if (cnhUfEmissaoController != null)
                  Expanded(
                    child: ThemedTextField(
                      theme: theme,
                      controller: cnhUfEmissaoController!,
                      label: 'UF de Emissão (ex.: SP)',
                      formatadores: [LengthLimitingTextInputFormatter(2)],
                    ),
                  ),
                if (cnhUfEmissaoController != null &&
                    cnhDataEmissaoController != null)
                  const SizedBox(width: 10),
                if (cnhDataEmissaoController != null)
                  Expanded(
                    child: ThemedTextField(
                      theme: theme,
                      controller: cnhDataEmissaoController!,
                      label: 'Data de Emissão (dd/mm/aaaa)',
                      tipoDeTeclado: TextInputType.number,
                      formatadores: [DataInputFormatterBR()],
                    ),
                  ),
              ],
            ),
          ],
          if (cnhNumeroSegurancaController != null ||
              sexoCondutorController != null) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                if (cnhNumeroSegurancaController != null)
                  Expanded(
                    flex: 3,
                    child: ThemedTextField(
                      theme: theme,
                      controller: cnhNumeroSegurancaController!,
                      label: 'Nº de Segurança CNH',
                      tipoDeTeclado: TextInputType.number,
                      formatadores: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(11),
                      ],
                    ),
                  ),
                if (cnhNumeroSegurancaController != null &&
                    sexoCondutorController != null)
                  const SizedBox(width: 10),
                if (sexoCondutorController != null)
                  Expanded(
                    flex: 2,
                    child: ThemedTextField(
                      theme: theme,
                      controller: sexoCondutorController!,
                      label: 'Sexo (M / F / Outro)',
                    ),
                  ),
              ],
            ),
          ],
          if (cnhPrimeiraHabilitacaoController != null ||
              cnhOrgaoEmissorController != null) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                if (cnhPrimeiraHabilitacaoController != null)
                  Expanded(
                    child: ThemedTextField(
                      theme: theme,
                      controller: cnhPrimeiraHabilitacaoController!,
                      label: '1ª Habilitação (dd/mm/aaaa)',
                      tipoDeTeclado: TextInputType.number,
                      formatadores: [DataInputFormatterBR()],
                    ),
                  ),
                if (cnhPrimeiraHabilitacaoController != null &&
                    cnhOrgaoEmissorController != null)
                  const SizedBox(width: 10),
                if (cnhOrgaoEmissorController != null)
                  Expanded(
                    child: ThemedTextField(
                      theme: theme,
                      controller: cnhOrgaoEmissorController!,
                      label: 'Órgão Emissor',
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 10),
          construirBlocoAnexoPdf(
            context,
            theme: theme,
            titulo: 'Documento Oficial da CNH (PDF)',
            caminhoPdf: configuracao.cnhDocumentoPdf,
            onSelecionar: () async {
              final salvo = await selecionarPdfLocal();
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
                            '${veiculo.tipo.rotulo}${veiculo.anoFabricacaoModeloExibicao.isNotEmpty ? ' • ${veiculo.anoFabricacaoModeloExibicao}' : ''}${emUso ? ' • Em uso' : ''}',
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
}
