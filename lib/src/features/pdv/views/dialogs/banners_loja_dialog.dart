import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:nous/src/core/services/gerador_id.dart';
import 'package:nous/src/core/services/relogio_rede_service.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/estado_vazio_container.dart';
import 'package:nous/src/core/widgets/themed_switch.dart';
import 'package:nous/src/features/pdv/models/banner_loja.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/views/dialogs/compartilhar_banner_dialog.dart';

/// Diálogo para gerenciar múltiplos banners/anúncios da loja exibidos na
/// Vitrine da Loja e no Catálogo Web (ex.: Prato do Dia, Alta Demanda, Avisos).
class BannersLojaDialog extends StatelessWidget {
  final String lojaId;

  const BannersLojaDialog({super.key, required this.lojaId});

  static const List<String> _sugestoesTitulo = [
    'Prato do Dia',
    'Alta Demanda',
    'Promoção',
    'Aviso Importante',
  ];

  static Future<void> mostrar(BuildContext context, {required String lojaId}) {
    return showDialog<void>(
      context: context,
      builder: (_) => BannersLojaDialog(lojaId: lojaId),
    );
  }

  Future<void> _abrirEditor(
    BuildContext context,
    AppTheme theme,
    List<BannerLoja> todosBanners, {
    BannerLoja? existente,
  }) async {
    final tituloCtrl = TextEditingController(text: existente?.titulo ?? '');
    final textoCtrl = TextEditingController(text: existente?.texto ?? '');
    var ativo = existente?.ativo ?? true;

    final salvo = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          return AlertDialog(
            backgroundColor: theme.cardBackgroundColor,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: theme.borderColor),
            ),
            title: Text(
              existente == null ? 'Novo Banner' : 'Editar Banner',
              textAlign: TextAlign.center,
              style: theme.getTextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
                color: theme.textColor,
              ),
            ),
            content: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 420,
                maxHeight: MediaQuery.sizeOf(ctx).height * 0.90,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Sugestões rápidas de título',
                      style: theme.getTextStyle(
                        fontSize: 11.5,
                        color: theme.secondaryTextColor,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: _sugestoesTitulo
                          .map(
                            (s) => ActionChip(
                              backgroundColor: theme.backgroundColor,
                              side: BorderSide(color: theme.borderColor),
                              label: Text(
                                s,
                                style: theme.getTextStyle(
                                  fontSize: 11.5,
                                  color: theme.textColor,
                                ),
                              ),
                              onPressed: () {
                                tituloCtrl.text = s;
                                tituloCtrl.selection =
                                    TextSelection.fromPosition(
                                  TextPosition(offset: s.length),
                                );
                              },
                            ),
                          )
                          .toList(),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: tituloCtrl,
                      style: theme.getTextStyle(color: theme.textColor),
                      decoration: InputDecoration(
                        labelText: 'Título do banner',
                        hintText: 'Ex.: Prato do Dia',
                        labelStyle: theme.getTextStyle(
                          color: theme.secondaryTextColor,
                        ),
                        hintStyle: theme.getTextStyle(
                          color: theme.secondaryTextColor,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(color: theme.borderColor),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(color: theme.textColor),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: textoCtrl,
                      maxLines: 4,
                      minLines: 2,
                      style: theme.getTextStyle(color: theme.textColor),
                      decoration: InputDecoration(
                        labelText: 'Texto do anúncio',
                        hintText:
                            'Ex.: Arroz, feijão, bife acebolado, farofa e salada.',
                        labelStyle: theme.getTextStyle(
                          color: theme.secondaryTextColor,
                        ),
                        hintStyle: theme.getTextStyle(
                          color: theme.secondaryTextColor,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(color: theme.borderColor),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(color: theme.textColor),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Exibir agora na Vitrine e no Catálogo Web',
                            style: theme.getTextStyle(
                              fontSize: 12.5,
                              color: theme.textColor,
                            ),
                          ),
                        ),
                        ThemedSwitch(
                          theme: theme,
                          value: ativo,
                          onChanged: (v) => setLocal(() => ativo = v),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            actionsAlignment: MainAxisAlignment.center,
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: Text(
                  'Cancelar',
                  style: theme.getTextStyle(color: theme.secondaryTextColor),
                ),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.buttonColor,
                  foregroundColor: theme.textColor,
                  elevation: 0,
                ),
                onPressed: () {
                  if (tituloCtrl.text.trim().isEmpty &&
                      textoCtrl.text.trim().isEmpty) {
                    return;
                  }
                  Navigator.of(ctx).pop(true);
                },
                child: Text(
                  'Salvar',
                  style: theme.getTextStyle(
                    fontWeight: FontWeight.bold,
                    color: theme.textColor,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );

    final tituloFinal = tituloCtrl.text.trim();
    final textoFinal = textoCtrl.text.trim();
    tituloCtrl.dispose();
    textoCtrl.dispose();

    if (salvo != true || !context.mounted) return;
    final agora = RelogioRedeService.agora().toUtc();
    final lista = List<BannerLoja>.from(todosBanners);
    if (existente == null) {
      lista.insert(
        0,
        BannerLoja(
          id: 'bnr_${gerarIdUnico()}',
          titulo: tituloFinal,
          texto: textoFinal,
          ativo: ativo,
          atualizadaEm: agora,
        ),
      );
    } else {
      final idx = lista.indexWhere((b) => b.id == existente.id);
      if (idx != -1) {
        lista[idx] = existente.copyWith(
          titulo: tituloFinal,
          texto: textoFinal,
          ativo: ativo,
          atualizadaEm: agora,
        );
      }
    }
    await context.read<PdvProvider>().atualizarBannersLoja(lojaId, lista);
  }

  Future<void> _confirmarExclusao(
    BuildContext context,
    AppTheme theme,
    List<BannerLoja> todosBanners,
    BannerLoja banner,
  ) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: theme.cardBackgroundColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: theme.borderColor),
        ),
        title: Text(
          'Excluir Banner',
          textAlign: TextAlign.center,
          style: theme.getTextStyle(
            fontSize: 17,
            fontWeight: FontWeight.bold,
            color: theme.textColor,
          ),
        ),
        content: Text(
          'Deseja remover o banner "${banner.titulo.isNotEmpty ? banner.titulo : 'Sem título'}"?',
          textAlign: TextAlign.center,
          style: theme.getTextStyle(color: theme.secondaryTextColor),
        ),
        actionsAlignment: MainAxisAlignment.center,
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
              'Excluir',
              style: theme.getTextStyle(
                color: theme.dangerColor,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
    if (confirmar != true || !context.mounted) return;
    final agora = RelogioRedeService.agora().toUtc();
    final atualizada = todosBanners
        .map(
          (b) => b.id == banner.id
              ? b.copyWith(excluido: true, ativo: false, atualizadaEm: agora)
              : b,
        )
        .toList();
    await context.read<PdvProvider>().atualizarBannersLoja(lojaId, atualizada);
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppTheme>(
      valueListenable: ThemeController.currentTheme,
      builder: (context, theme, _) {
        final pdv = context.watch<PdvProvider>();
        final loja = pdv.buscarPorId(lojaId);
        final todosBanners = loja?.bannersLoja ?? const <BannerLoja>[];
        final visiveis = todosBanners.where((b) => !b.excluido).toList();

        return Dialog(
          backgroundColor: theme.cardBackgroundColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: theme.borderColor),
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 460,
              maxHeight: MediaQuery.sizeOf(context).height * 0.90,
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
                        Icons.campaign_outlined,
                        color: theme.textColor,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Banners da Loja',
                          style: theme.getTextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: theme.textColor,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: Icon(Icons.close, color: theme.secondaryTextColor),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                  Text(
                    'Exibidos acima dos Destaques na Vitrine e no Catálogo Web.',
                    style: theme.getTextStyle(
                      fontSize: 12,
                      color: theme.secondaryTextColor,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Flexible(
                    child: visiveis.isEmpty
                        ? EstadoVazioContainer(
                            theme: theme,
                            mensagem:
                                'Nenhum banner cadastrado.\nAdicione o prato do dia, avisos de alta demanda ou promoções.',
                          )
                        : SingleChildScrollView(
                            child: Column(
                              children: visiveis
                                  .map(
                                    (b) => Container(
                                      margin: const EdgeInsets.only(bottom: 10),
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: theme.backgroundColor
                                            .withValues(alpha: 0.45),
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: b.ativo
                                              ? theme.textColor
                                                  .withValues(alpha: 0.45)
                                              : theme.borderColor
                                                  .withValues(alpha: 0.5),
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
                                                  b.titulo.isNotEmpty
                                                      ? b.titulo
                                                      : 'Anúncio',
                                                  style: theme.getTextStyle(
                                                    fontSize: 13.5,
                                                    fontWeight: FontWeight.bold,
                                                    color: b.ativo
                                                        ? theme.textColor
                                                        : theme
                                                            .secondaryTextColor,
                                                  ),
                                                ),
                                              ),
                                              ThemedSwitch(
                                                theme: theme,
                                                value: b.ativo,
                                                onChanged: (v) async {
                                                  final agora =
                                                      RelogioRedeService.agora()
                                                          .toUtc();
                                                  final novaLista = todosBanners
                                                      .map(
                                                        (item) => item.id == b.id
                                                            ? item.copyWith(
                                                                ativo: v,
                                                                atualizadaEm:
                                                                    agora,
                                                              )
                                                            : item,
                                                      )
                                                      .toList();
                                                  await pdv
                                                      .atualizarBannersLoja(
                                                    lojaId,
                                                    novaLista,
                                                  );
                                                },
                                              ),
                                            ],
                                          ),
                                          if (b.texto.trim().isNotEmpty) ...[
                                            const SizedBox(height: 4),
                                            Text(
                                              b.texto,
                                              style: theme.getTextStyle(
                                                fontSize: 12.5,
                                                color: theme.secondaryTextColor,
                                              ),
                                            ),
                                          ],
                                          const SizedBox(height: 8),
                                          Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.end,
                                            children: [
                                              TextButton.icon(
                                                onPressed: loja == null
                                                    ? null
                                                    : () =>
                                                        CompartilharBannerDialog
                                                            .mostrar(
                                                          context,
                                                          loja: loja,
                                                          banner: b,
                                                        ),
                                                icon: Icon(
                                                  Icons.share_outlined,
                                                  size: 16,
                                                  color: theme.textColor,
                                                ),
                                                label: Text(
                                                  'Compartilhar',
                                                  style: theme.getTextStyle(
                                                    fontSize: 12,
                                                    color: theme.textColor,
                                                  ),
                                                ),
                                              ),
                                              TextButton.icon(
                                                onPressed: () => _abrirEditor(
                                                  context,
                                                  theme,
                                                  todosBanners,
                                                  existente: b,
                                                ),
                                                icon: Icon(
                                                  Icons.edit_outlined,
                                                  size: 16,
                                                  color: theme.textColor,
                                                ),
                                                label: Text(
                                                  'Editar',
                                                  style: theme.getTextStyle(
                                                    fontSize: 12,
                                                    color: theme.textColor,
                                                  ),
                                                ),
                                              ),
                                              TextButton.icon(
                                                onPressed: () =>
                                                    _confirmarExclusao(
                                                  context,
                                                  theme,
                                                  todosBanners,
                                                  b,
                                                ),
                                                icon: Icon(
                                                  Icons.delete_outline,
                                                  size: 16,
                                                  color: theme.dangerColor,
                                                ),
                                                label: Text(
                                                  'Excluir',
                                                  style: theme.getTextStyle(
                                                    fontSize: 12,
                                                    color: theme.dangerColor,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  )
                                  .toList(),
                            ),
                          ),
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: theme.buttonColor,
                      foregroundColor: theme.textColor,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      elevation: 0,
                    ),
                    icon: const Icon(Icons.add, size: 18),
                    label: Text(
                      'Novo Banner',
                      style: theme.getTextStyle(
                        fontWeight: FontWeight.bold,
                        color: theme.textColor,
                      ),
                    ),
                    onPressed: () =>
                        _abrirEditor(context, theme, todosBanners),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
