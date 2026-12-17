import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nous/src/core/services/log_diagnostico_service.dart';
import 'package:nous/src/core/services/navigator_key_service.dart';
import 'package:nous/src/core/theme/theme_controller.dart';

/// Exibe alertas visuais imediatos quando uma gravação local no SQLite falha,
/// evitando perda silenciosa de vendas que permanecem apenas na memória RAM.
class PdvPersistenciaAlertaHelper {
  PdvPersistenciaAlertaHelper._();

  static DateTime? _ultimoAlertaEm;
  static bool _dialogoAberto = false;

  static void notificarFalhaTotal(
    String nomeLoja,
    Object erro,
    StackTrace stackTrace,
  ) {
    unawaited(
      LogDiagnosticoService.registrar(
        'DB_PERSISTENCIA',
        'Falha crítica ao salvar loja "$nomeLoja" no SQLite: $erro | $stackTrace',
      ),
    );
    _exibirAlerta(
      titulo: 'Atenção: falha ao salvar no banco de dados',
      mensagem:
          'Não foi possível gravar as últimas alterações da loja "$nomeLoja" no disco.\n\n'
          'Não feche o aplicativo antes de exportar um Backup JSON em Ajustes da Loja.\n\n'
          'Detalhe técnico: $erro',
    );
  }

  static void notificarFalhaParcial(
    String nomeLoja,
    List<String> erros,
  ) {
    if (erros.isEmpty) return;
    _exibirAlerta(
      titulo: 'Alerta de gravação parcial no banco',
      mensagem:
          'Os pedidos de "$nomeLoja" foram salvos com segurança, mas houve falha ao gravar dados auxiliares:\n\n'
          '${erros.take(3).join('\n')}\n\n'
          'Recomendamos exportar um Backup JSON em Ajustes da Loja.',
    );
  }

  static void _exibirAlerta({
    required String titulo,
    required String mensagem,
  }) {
    final agora = DateTime.now();
    if (_dialogoAberto) return;
    if (_ultimoAlertaEm != null &&
        agora.difference(_ultimoAlertaEm!) < const Duration(seconds: 60)) {
      return;
    }

    final context = NavigatorKeyService.currentContext;
    if (context == null || !context.mounted) return;

    _ultimoAlertaEm = agora;
    _dialogoAberto = true;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = NavigatorKeyService.currentContext;
      if (ctx == null || !ctx.mounted) {
        _dialogoAberto = false;
        return;
      }
      final theme = ThemeController.currentTheme.value;
      showDialog<void>(
        context: ctx,
        builder: (dialogCtx) => AlertDialog(
          backgroundColor: theme.cardBackgroundColor,
          title: Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: theme.dangerColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  titulo,
                  style: TextStyle(color: theme.textColor, fontSize: 17),
                ),
              ),
            ],
          ),
          content: Text(
            mensagem,
            style: TextStyle(color: theme.secondaryTextColor, fontSize: 14),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(),
              child: Text(
                'Entendi',
                style: TextStyle(color: theme.textColor),
              ),
            ),
          ],
        ),
      ).whenComplete(() {
        _dialogoAberto = false;
      });
    });
  }
}
