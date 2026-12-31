import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/busca/controllers/busca_mapa_controller.dart';
import 'package:nous/src/features/busca/services/mapa_espelhamento_service.dart';
import 'package:nous/src/features/busca/services/mapa_geo_service.dart';
import 'package:nous/src/features/delivery/services/delivery_service.dart';
import 'package:nous/src/features/delivery/views/dialogs/dialog_nova_rota_motorista.dart';
import 'package:nous/src/features/delivery/models/corrida_frete.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';

/// Helper para animação de câmera, sincronização por espelhamento de mapa,
/// broadcast de GPS de motorista online e diálogo de nova oferta de corrida.
class BuscaMapaCameraEEspelhamentoHelper {
  BuscaMapaCameraEEspelhamentoHelper._();

  static void aplicarEspelhamento(BuscaMapaController controller) {
    final esp = MapaEspelhamentoService.instancia;
    final estado = esp.estadoRemoto;
    if (estado != null) {
      controller.aplicarEstadoEspelhado(estado);
      if (estado.ativo) return;
      esp.limparEstadoRemoto();
    }
    final posGpsRede = esp.ultimaPosicaoGpsRede;
    if (posGpsRede != null) {
      final mudou = controller.posicaoUsuario == null ||
          MapaGeoService.distanciaMetros(controller.posicaoUsuario!, posGpsRede) >
              20;
      if (mudou) {
        controller.posicaoUsuario = posGpsRede;
        controller.origemRota = posGpsRede;
        controller.origemRotaLabel = 'Seu local';
        if (esp.resumoGpsRede.isNotEmpty) {
          controller.enderecoUsuarioResumo = esp.resumoGpsRede;
        }
        if (controller.modoRota &&
            controller.destinoRota != null &&
            controller.rotaAtual == null) {
          controller.tracarRotaPara(
            destino: controller.destinoRota!,
            destinoLabel: controller.destinoRotaLabel,
          );
        } else {
          controller.atualizarPosicaoTempoReal(posGpsRede);
        }
      }
    }
  }

  static DateTime? transmitirGpsSeMotoristaOnline({
    required BuildContext context,
    required BuscaMapaController controller,
    required PdvProvider? pdvProvider,
    required DateTime? ultimoBroadcast,
  }) {
    final pos = controller.posicaoUsuario;
    if (pos == null) return ultimoBroadcast;
    final lojaOnline = pdvProvider?.lojaFretesOnlineAtiva;
    final veiculo = lojaOnline?.configuracaoMotorista?.veiculoAtivo;
    if (lojaOnline == null || veiculo == null) return ultimoBroadcast;

    final agora = DateTime.now();
    if (ultimoBroadcast != null &&
        agora.difference(ultimoBroadcast).inSeconds < 5) {
      return ultimoBroadcast;
    }
    final auth = context.read<AuthProvider>();
    DeliveryService.transmitirPosicaoMotorista(
      cpf: auth.cpf,
      nome: auth.contaAtual?.nome ?? lojaOnline.nome,
      lojaId: lojaOnline.id,
      tipoVeiculo: veiculo.tipo,
      latitude: pos.latitude,
      longitude: pos.longitude,
    );
    return agora;
  }

  static Future<void> tratarNovaOfertaNoMapa({
    required BuildContext context,
    required PdvProvider? pdvProvider,
    required bool Function() estaMontado,
    required void Function(CorridaFrete) onTracarRotaCorridaAtiva,
  }) async {
    final oferta = DeliveryService.novaOfertaNotifier.value;
    if (oferta == null || !estaMontado()) return;
    final lojaOnline = pdvProvider?.lojaFretesOnlineAtiva;
    if (lojaOnline == null) return;
    final auth = context.read<AuthProvider>();
    final meuCpf = auth.cpf.replaceAll(RegExp(r'\D'), '');
    final solCpf = oferta.solicitanteCpf.replaceAll(RegExp(r'\D'), '');
    if (meuCpf.isNotEmpty && solCpf == meuCpf) {
      return;
    }
    if (oferta.motoristaLojaId.isNotEmpty &&
        oferta.motoristaLojaId != lojaOnline.id) {
      return;
    }
    if (oferta.motoristaCpf.isNotEmpty) {
      final ofertaCpf = oferta.motoristaCpf.replaceAll(RegExp(r'\D'), '');
      if (ofertaCpf.isNotEmpty && meuCpf.isNotEmpty && ofertaCpf != meuCpf) {
        return;
      }
    }
    DeliveryService.novaOfertaNotifier.value = null;

    final theme = ThemeController.currentTheme.value;
    final res = await DialogNovaRotaMotorista.mostrar(
      context,
      theme: theme,
      corrida: oferta,
    );
    if (res == null || !estaMontado()) return;
    if (res.acao == AcaoOfertaRota.aceitar) {
      final aceita = await DeliveryService.aceitarCorrida(
        corrida: oferta,
        lojaMotorista: lojaOnline,
        motoristaCpf: auth.cpf,
        motoristaNome: auth.contaAtual?.nome ?? lojaOnline.nome,
      );
      if (estaMontado()) onTracarRotaCorridaAtiva(aceita);
    } else if (res.acao == AcaoOfertaRota.negociar &&
        res.valorNegociado != null) {
      await DeliveryService.proporNovoValor(
        corrida: oferta,
        novoValor: res.valorNegociado!,
        lojaMotorista: lojaOnline,
        motoristaCpf: auth.cpf,
        motoristaNome: auth.contaAtual?.nome ?? lojaOnline.nome,
      );
    }
  }

  static AnimationController? animarCameraPara({
    required TickerProvider vsync,
    required BuscaMapaController controller,
    required AnimationController? anterior,
    required LatLng destino,
    required double zoomAlvo,
    required bool Function() estaMontado,
    required void Function(AnimationController?) onControllerAtualizado,
    double? rotacaoGraus,
  }) {
    if (!estaMontado()) return anterior;
    anterior?.dispose();
    final ctrl = AnimationController(
      vsync: vsync,
      duration: const Duration(milliseconds: 550),
    );
    onControllerAtualizado(ctrl);

    late final LatLng inicio;
    late final double zoomInicio;
    late final double rotInicio;
    try {
      inicio = controller.mapController.camera.center;
      zoomInicio = controller.mapController.camera.zoom;
      rotInicio = controller.mapController.camera.rotation;
    } catch (_) {
      return null;
    }

    final rotAlvo = rotacaoGraus ?? rotInicio;
    final diffRot = ((rotAlvo - rotInicio + 540) % 360) - 180;
    final latTween = Tween<double>(begin: inicio.latitude, end: destino.latitude);
    final lngTween =
        Tween<double>(begin: inicio.longitude, end: destino.longitude);
    final zoomTween = Tween<double>(begin: zoomInicio, end: zoomAlvo);
    final rotTween = Tween<double>(begin: rotInicio, end: rotInicio + diffRot);
    final curva = CurvedAnimation(parent: ctrl, curve: Curves.easeInOutCubic);

    ctrl.addListener(() {
      if (!estaMontado()) return;
      try {
        controller.mapController.moveAndRotate(
          LatLng(latTween.evaluate(curva), lngTween.evaluate(curva)),
          zoomTween.evaluate(curva),
          rotTween.evaluate(curva),
        );
      } catch (_) {}
    });
    ctrl.addStatusListener((status) {
      if (status == AnimationStatus.completed ||
          status == AnimationStatus.dismissed) {
        onControllerAtualizado(null);
        ctrl.dispose();
      }
    });
    ctrl.forward();
    return ctrl;
  }
}
