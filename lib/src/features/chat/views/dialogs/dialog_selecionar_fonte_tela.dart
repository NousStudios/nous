import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:nous/src/core/theme/theme_controller.dart';

/// Diálogo para escolha da tela ou janela a ser transmitida na chamada.
class DialogSelecionarFonteTela {
  static Future<String?> mostrar(
    BuildContext context, {
    required List<DesktopCapturerSource> fontes,
  }) {
    return showDialog<String>(
      context: context,
      builder: (ctx) => ValueListenableBuilder<AppTheme>(
        valueListenable: ThemeController.currentTheme,
        builder: (_, theme, _) => Dialog(
          backgroundColor: theme.cardBackgroundColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: theme.borderColor),
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 460,
              maxHeight: MediaQuery.sizeOf(ctx).height * 0.80,
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Escolha a tela ou janela para transmitir',
                    style: theme.getTextStyle(
                      color: theme.textColor,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Flexible(
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: fontes.length,
                      itemBuilder: (_, i) {
                        final fonte = fontes[i];
                        return ListTile(
                          leading: Icon(
                            fonte.type == SourceType.Screen
                                ? Icons.desktop_windows_rounded
                                : Icons.web_asset_rounded,
                            color: theme.secondaryTextColor,
                          ),
                          title: Text(
                            fonte.name,
                            style: theme.getTextStyle(color: theme.textColor),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          onTap: () => Navigator.pop(ctx, fonte.id),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
