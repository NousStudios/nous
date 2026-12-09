import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/utils/data_input_formatter.dart';
import 'package:nous/src/core/widgets/themed_text_field.dart';
import 'package:nous/src/features/delivery/models/registros_veiculo.dart';
import 'package:nous/src/features/pdv/services/imagem_service.dart';
import 'package:nous/src/features/pdv/views/widgets/estado_vazio_container.dart';

/// Modal com histórico de revisões, responsável (mecânico/oficina) e galeria de fotos.
class DialogRevisoesVeiculo {
  const DialogRevisoesVeiculo._();

  static Future<List<RevisaoVeiculo>?> mostrar(
    BuildContext context, {
    required AppTheme theme,
    required List<RevisaoVeiculo> revisoesIniciais,
    bool somenteLeitura = false,
  }) async {
    var lista = List<RevisaoVeiculo>.from(revisoesIniciais);
    var alterou = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final ativas = lista.where((r) => !r.excluido).toList();
          return Dialog(
            backgroundColor: theme.cardBackgroundColor,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: theme.borderColor),
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 480,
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
                          Icons.build_circle_outlined,
                          size: 20,
                          color: theme.textColor,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Revisões e Fotos (${ativas.length})',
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
                              final nova = await _abrirFormRevisao(ctx, theme);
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
                              'Nova Revisão',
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
                                    'Nenhuma revisão registrada ainda. Mecânicos e proprietários podem registrar revisões e fotos aqui.',
                              ),
                            )
                          : ListView.separated(
                              shrinkWrap: true,
                              itemCount: ativas.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 10),
                              itemBuilder: (_, i) {
                                final r = ativas[i];
                                return _cardRevisao(
                                  ctx,
                                  theme: theme,
                                  revisao: r,
                                  somenteLeitura: somenteLeitura,
                                  onAdicionarFoto: () async {
                                    final foto = await _selecionarFotoLocal();
                                    if (foto != null) {
                                      setModalState(() {
                                        lista = lista.map((item) {
                                          if (item.id == r.id) {
                                            return item.copyWith(
                                              fotos: [...item.fotos, foto],
                                              atualizadaEm:
                                                  DateTime.now().toUtc(),
                                            );
                                          }
                                          return item;
                                        }).toList();
                                        alterou = true;
                                      });
                                    }
                                  },
                                  onRemover: () {
                                    setModalState(() {
                                      lista = lista.map((item) {
                                        if (item.id == r.id) {
                                          return item.copyWith(
                                            excluido: true,
                                            atualizadaEm:
                                                DateTime.now().toUtc(),
                                          );
                                        }
                                        return item;
                                      }).toList();
                                      alterou = true;
                                    });
                                  },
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

  static Widget _cardRevisao(
    BuildContext context, {
    required AppTheme theme,
    required RevisaoVeiculo revisao,
    required bool somenteLeitura,
    required VoidCallback onAdicionarFoto,
    required VoidCallback onRemover,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.backgroundColor.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: theme.borderColor.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  revisao.titulo,
                  style: theme.getTextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: theme.textColor,
                  ),
                ),
              ),
              if (revisao.data.isNotEmpty)
                Text(
                  revisao.data,
                  style: theme.getTextStyle(
                    fontSize: 11,
                    color: theme.secondaryTextColor,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Responsável: ${revisao.responsavelExibicao}',
            style: theme.getTextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: theme.textColor,
            ),
          ),
          if (revisao.quilometragem.isNotEmpty || revisao.valor > 0) ...[
            const SizedBox(height: 2),
            Text(
              '${revisao.quilometragem.isNotEmpty ? '${revisao.quilometragem} km' : ''}'
              '${revisao.quilometragem.isNotEmpty && revisao.valor > 0 ? ' • ' : ''}'
              '${revisao.valor > 0 ? 'R\$ ${revisao.valor.toStringAsFixed(2).replaceAll('.', ',')}' : ''}',
              style: theme.getTextStyle(
                fontSize: 11,
                color: theme.secondaryTextColor,
              ),
            ),
          ],
          if (revisao.descricao.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              revisao.descricao,
              style: theme.getTextStyle(
                fontSize: 12,
                color: theme.secondaryTextColor,
              ),
            ),
          ],
          if (revisao.fotos.isNotEmpty) ...[
            const SizedBox(height: 8),
            SizedBox(
              height: 68,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: revisao.fotos.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (_, idx) {
                  final caminho = ImagemService.resolverCaminhoExistente(
                    revisao.fotos[idx],
                  );
                  return InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: caminho == null
                        ? null
                        : () => _abrirFotoTelaCheia(context, theme, caminho),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        width: 68,
                        height: 68,
                        color: theme.backgroundColor,
                        child: caminho != null
                            ? Image.file(File(caminho), fit: BoxFit.cover)
                            : Icon(
                                Icons.broken_image_outlined,
                                color: theme.secondaryTextColor,
                              ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
          if (!somenteLeitura) ...[
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton.icon(
                  onPressed: onAdicionarFoto,
                  icon: Icon(
                    Icons.add_a_photo_outlined,
                    size: 14,
                    color: theme.textColor,
                  ),
                  label: Text(
                    'Adicionar foto',
                    style: theme.getTextStyle(
                      fontSize: 11,
                      color: theme.textColor,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: onRemover,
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
  }

  static Future<String?> _selecionarFotoLocal() async {
    const grupo = XTypeGroup(
      label: 'Imagens',
      extensions: ['jpg', 'jpeg', 'png', 'webp'],
    );
    final arquivo = await openFile(acceptedTypeGroups: const [grupo]);
    if (arquivo == null) return null;
    return ImagemService.salvarImagemLocal(arquivo.path);
  }

  static void _abrirFotoTelaCheia(
    BuildContext context,
    AppTheme theme,
    String caminho,
  ) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: theme.cardBackgroundColor,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 700,
            maxHeight: MediaQuery.sizeOf(ctx).height * 0.90,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: InteractiveViewer(
                  child: Image.file(File(caminho), fit: BoxFit.contain),
                ),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(
                  'Fechar',
                  style: theme.getTextStyle(color: theme.textColor),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static Future<RevisaoVeiculo?> _abrirFormRevisao(
    BuildContext context,
    AppTheme theme,
  ) async {
    final tituloCtrl = TextEditingController();
    final dataCtrl = TextEditingController();
    final kmCtrl = TextEditingController();
    final oficinaCtrl = TextEditingController();
    final mecanicoCtrl = TextEditingController();
    final valorCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    var fotos = <String>[];

    final res = await showDialog<RevisaoVeiculo>(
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
              maxWidth: 420,
              maxHeight: MediaQuery.sizeOf(ctx).height * 0.90,
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Registrar Revisão / Manutenção',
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
                    controller: tituloCtrl,
                    label: 'Serviço realizado (ex.: Troca de óleo)',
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
                          controller: kmCtrl,
                          label: 'Quilometragem',
                          tipoDeTeclado: TextInputType.number,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ThemedTextField(
                    theme: theme,
                    controller: oficinaCtrl,
                    label: 'Oficina / Coletivo',
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: ThemedTextField(
                          theme: theme,
                          controller: mecanicoCtrl,
                          label: 'Mecânico responsável',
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
                    controller: descCtrl,
                    label: 'Observações / Peças trocadas',
                    linhas: 3,
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final f = await _selecionarFotoLocal();
                      if (f != null) {
                        setFormState(() => fotos = [...fotos, f]);
                      }
                    },
                    icon: Icon(
                      Icons.add_a_photo_outlined,
                      size: 16,
                      color: theme.textColor,
                    ),
                    label: Text(
                      fotos.isEmpty
                          ? 'Anexar foto da revisão'
                          : 'Anexar mais fotos (${fotos.length})',
                      style: theme.getTextStyle(
                        fontSize: 12,
                        color: theme.textColor,
                      ),
                    ),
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
                            final titulo = tituloCtrl.text.trim();
                            if (titulo.isEmpty) return;
                            final valor = double.tryParse(
                                  valorCtrl.text.trim().replaceAll(',', '.'),
                                ) ??
                                0.0;
                            final agora = DateTime.now().toUtc();
                            Navigator.pop(
                              ctx,
                              RevisaoVeiculo(
                                id: 'rev_${agora.millisecondsSinceEpoch}',
                                data: dataCtrl.text.trim(),
                                titulo: titulo,
                                descricao: descCtrl.text.trim(),
                                quilometragem: kmCtrl.text.trim(),
                                mecanicoNome: mecanicoCtrl.text.trim(),
                                oficinaNome: oficinaCtrl.text.trim(),
                                valor: valor,
                                fotos: fotos,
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

    tituloCtrl.dispose();
    dataCtrl.dispose();
    kmCtrl.dispose();
    oficinaCtrl.dispose();
    mecanicoCtrl.dispose();
    valorCtrl.dispose();
    descCtrl.dispose();
    return res;
  }
}
