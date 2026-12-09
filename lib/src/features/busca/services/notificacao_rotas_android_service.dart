import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:nous/src/features/chat/services/notificacao_android_service.dart';
import 'package:nous/src/features/delivery/models/corrida_frete.dart';

/// Gerencia duas barras de notificação Android dedicadas e persistentes (`ongoing`):
/// 1. Corrida ou entrega solicitada pelo usuário (`idNotificacaoCorridaSolicitada`).
/// 2. Rota própria em navegação iniciada pelo próprio usuário (`idNotificacaoRotaPropria`).
class NotificacaoRotasAndroidService {
  NotificacaoRotasAndroidService._();

  static const String canalCorridaId = 'nous_corrida_solicitada_v1';
  static const String canalCorridaNome = 'Corrida ou Entrega Solicitada';
  static const String canalCorridaDesc =
      'Acompanhamento em tempo real da viagem ou entrega solicitada no Nous';

  static const String canalRotaId = 'nous_rota_propria_v1';
  static const String canalRotaNome = 'Rota em Navegação';
  static const String canalRotaDesc =
      'Progresso e próxima instrução da rota iniciada no mapa do Nous';

  static const int idNotificacaoCorridaSolicitada = 9001;
  static const int idNotificacaoRotaPropria = 9002;
  static bool _canaisCriados = false;

  static Future<void> _garantirCanais() async {
    if (_canaisCriados || kIsWeb || !Platform.isAndroid) return;
    await NotificacaoAndroidService.inicializar();
    final androidImpl = NotificacaoAndroidService.plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await androidImpl?.createNotificationChannel(
      const AndroidNotificationChannel(
        canalCorridaId,
        canalCorridaNome,
        description: canalCorridaDesc,
        importance: Importance.high,
        playSound: true,
        enableVibration: true,
      ),
    );
    await androidImpl?.createNotificationChannel(
      const AndroidNotificationChannel(
        canalRotaId,
        canalRotaNome,
        description: canalRotaDesc,
        importance: Importance.defaultImportance,
        playSound: false,
        enableVibration: false,
      ),
    );
    _canaisCriados = true;
  }

  /// Atualiza ou remove a barra de notificação Android da corrida/entrega solicitada.
  static Future<void> atualizarCorridaSolicitada(CorridaFrete? corrida) async {
    if (kIsWeb || !Platform.isAndroid) return;
    try {
      await _garantirCanais();
      if (corrida == null ||
          corrida.status == StatusCorridaFrete.concluida ||
          corrida.status == StatusCorridaFrete.cancelada) {
        await NotificacaoAndroidService.plugin
            .cancel(id: idNotificacaoCorridaSolicitada);
        return;
      }

      final codigo = corrida.codigoExibicao.isNotEmpty
          ? corrida.codigoExibicao
          : 'Rota';
      final titulo = '${corrida.ehTransportePassageiros ? 'Viagem' : 'Entrega'} $codigo • ${corrida.status.rotulo}';

      final partesCorpo = <String>[
        if (corrida.motoristaNome.isNotEmpty)
          '${corrida.motoristaNome}${corrida.veiculoResumo.isNotEmpty ? ' (${corrida.veiculoResumo})' : ''}',
        if (corrida.destinoEndereco.isNotEmpty)
          'Destino: ${corrida.destinoEndereco}',
        if (corrida.codigoConfirmacaoEntrega.isNotEmpty)
          'Código: ${corrida.codigoConfirmacaoEntrega}',
        if (corrida.valorEfetivo > 0)
          'Total: R\$ ${corrida.valorEfetivo.toStringAsFixed(2).replaceAll('.', ',')}',
      ];
      final corpo = partesCorpo.isNotEmpty
          ? partesCorpo.join(' • ')
          : 'Acompanhe no mapa do Nous.';

      final details = AndroidNotificationDetails(
        canalCorridaId,
        canalCorridaNome,
        channelDescription: canalCorridaDesc,
        importance: Importance.high,
        priority: Priority.high,
        icon: 'ic_notification',
        ongoing: true,
        autoCancel: false,
        onlyAlertOnce: true,
        showProgress: corrida.status == StatusCorridaFrete.aguardando,
        indeterminate: corrida.status == StatusCorridaFrete.aguardando,
        styleInformation: BigTextStyleInformation(corpo),
      );

      await NotificacaoAndroidService.plugin.show(
        id: idNotificacaoCorridaSolicitada,
        title: titulo,
        body: corpo,
        notificationDetails: NotificationDetails(android: details),
        payload: jsonEncode({
          'tipo': 'abrir_mapa_corrida',
          'corridaId': corrida.id,
        }),
      );
    } catch (e) {
      debugPrint('[NotificacaoRotasAndroidService] Erro corrida: $e');
    }
  }

  /// Atualiza ou remove a barra de notificação Android da rota própria gerada pelo usuário.
  static Future<void> atualizarRotaPropria({
    required bool ativa,
    String destinoLabel = '',
    String instrucaoAtual = '',
    String duracaoFormatada = '',
    String distanciaFormatada = '',
    String horarioChegada = '',
  }) async {
    if (kIsWeb || !Platform.isAndroid) return;
    try {
      await _garantirCanais();
      if (!ativa) {
        await NotificacaoAndroidService.plugin
            .cancel(id: idNotificacaoRotaPropria);
        return;
      }

      final titulo = destinoLabel.isNotEmpty
          ? 'Em rota até $destinoLabel'
          : 'Navegação ativa no Nous';

      final partesCorpo = <String>[
        if (instrucaoAtual.isNotEmpty) instrucaoAtual,
        if (duracaoFormatada.isNotEmpty && distanciaFormatada.isNotEmpty)
          '$duracaoFormatada ($distanciaFormatada)',
        if (horarioChegada.isNotEmpty) 'Chegada prevista às $horarioChegada',
      ];
      final corpo = partesCorpo.isNotEmpty
          ? partesCorpo.join(' • ')
          : 'Toque para voltar ao mapa.';

      final details = AndroidNotificationDetails(
        canalRotaId,
        canalRotaNome,
        channelDescription: canalRotaDesc,
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
        icon: 'ic_notification',
        ongoing: true,
        autoCancel: false,
        onlyAlertOnce: true,
        styleInformation: BigTextStyleInformation(corpo),
      );

      await NotificacaoAndroidService.plugin.show(
        id: idNotificacaoRotaPropria,
        title: titulo,
        body: corpo,
        notificationDetails: NotificationDetails(android: details),
        payload: jsonEncode({'tipo': 'abrir_mapa_rota'}),
      );
    } catch (e) {
      debugPrint('[NotificacaoRotasAndroidService] Erro rota: $e');
    }
  }
}
