import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';
import 'package:nous/src/features/chat/models/mensagem_chat.dart';
import 'package:nous/src/features/chat/services/chat_service.dart';
import 'package:nous/src/features/delivery/models/corrida_frete.dart';
import 'package:nous/src/features/delivery/models/veiculo_motorista.dart';
import 'package:nous/src/features/delivery/services/corridas_repositorio.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/services/rede_local/cliente_rede_local.dart';
import 'package:nous/src/features/pdv/services/rede_local/servidor_rede_local.dart';

/// Serviço central de orquestração do módulo Fretes e Viagens.
/// Implementa os 4 elos: SQLite -> Rede Local (WS) -> Chat -> Reatividade UI.
class DeliveryService {
  DeliveryService._();

  static final ValueNotifier<CorridaFrete?> corridaAtivaNotifier =
      ValueNotifier<CorridaFrete?>(null);

  static final ValueNotifier<CorridaFrete?> corridaSolicitadaAtivaNotifier =
      ValueNotifier<CorridaFrete?>(null);

  static final ValueNotifier<int> atualizacoesCorridasNotifier =
      ValueNotifier<int>(0);

  static final ValueNotifier<CorridaFrete?> novaOfertaNotifier =
      ValueNotifier<CorridaFrete?>(null);

  static final ValueNotifier<
      Map<
          String,
          ({
            LatLng? coord,
            TipoVeiculo tipoVeiculo,
            String nome,
            String lojaId,
            String veiculoResumo,
            double valorPorKm,
            double valorMinimoCorrida,
            bool temBag,
            bool temCapaceteExtra,
            bool online,
          })>> motoristasOnlineGpsNotifier = ValueNotifier({});

  static void transmitirStatusMotorista({
    required String cpf,
    required String nome,
    required Loja loja,
    LatLng? coord,
  }) {
    final cfg = loja.configuracaoMotorista;
    final veiculo = cfg?.veiculoAtivo;
    if (cfg == null || veiculo == null) return;
    final cpfNorm = cpf.replaceAll(RegExp(r'\D'), '');
    if (cpfNorm.isEmpty) return;

    final payload = {
      'cpf': cpfNorm,
      'nome': nome,
      'lojaId': loja.id,
      'tipoVeiculo': veiculo.tipo.name,
      'veiculoResumo': veiculo.resumoExibicao,
      'valorPorKm': cfg.valorPorKm,
      'valorMinimoCorrida': cfg.valorMinimoCorrida,
      'temBag': cfg.temBag,
      'temCapaceteExtra': cfg.temCapaceteExtra,
      'online': cfg.online,
      if (coord != null) 'latitude': coord.latitude,
      if (coord != null) 'longitude': coord.longitude,
    };
    receberPosicaoMotoristaRede(payload);
    _despacharEventoRede('motorista_gps_ao_vivo', payload);
  }

  static void transmitirPosicaoMotorista({
    required String cpf,
    required String nome,
    required String lojaId,
    required TipoVeiculo tipoVeiculo,
    required double latitude,
    required double longitude,
  }) {
    final cpfNorm = cpf.replaceAll(RegExp(r'\D'), '');
    if (cpfNorm.isEmpty) return;
    final anterior = motoristasOnlineGpsNotifier.value[cpfNorm];
    final payload = {
      'cpf': cpfNorm,
      'nome': nome,
      'lojaId': lojaId,
      'tipoVeiculo': tipoVeiculo.name,
      'veiculoResumo': anterior?.veiculoResumo ?? '',
      'valorPorKm': anterior?.valorPorKm ?? 0.0,
      'valorMinimoCorrida': anterior?.valorMinimoCorrida ?? 0.0,
      'temBag': anterior?.temBag ?? false,
      'temCapaceteExtra': anterior?.temCapaceteExtra ?? false,
      'online': anterior?.online ?? true,
      'latitude': latitude,
      'longitude': longitude,
    };
    receberPosicaoMotoristaRede(payload);
    _despacharEventoRede('motorista_gps_ao_vivo', payload);
  }

  static void receberPosicaoMotoristaRede(Map<String, dynamic> dados) {
    final cpf = (dados['cpf'] as String? ?? '').replaceAll(RegExp(r'\D'), '');
    if (cpf.isEmpty) return;
    final online = dados['online'] as bool? ?? true;
    final mapa = Map.of(motoristasOnlineGpsNotifier.value);
    if (!online) {
      mapa.remove(cpf);
      motoristasOnlineGpsNotifier.value = mapa;
      return;
    }
    final lat = (dados['latitude'] as num?)?.toDouble();
    final lng = (dados['longitude'] as num?)?.toDouble();
    final anterior = mapa[cpf];
    final coord = (lat != null && lng != null)
        ? LatLng(lat, lng)
        : anterior?.coord;
    final tipo = TipoVeiculo.values.firstWhere(
      (e) => e.name == dados['tipoVeiculo'],
      orElse: () => anterior?.tipoVeiculo ?? TipoVeiculo.moto,
    );
    mapa[cpf] = (
      coord: coord,
      tipoVeiculo: tipo,
      nome: dados['nome'] as String? ?? anterior?.nome ?? '',
      lojaId: dados['lojaId'] as String? ?? anterior?.lojaId ?? '',
      veiculoResumo:
          dados['veiculoResumo'] as String? ?? anterior?.veiculoResumo ?? '',
      valorPorKm:
          (dados['valorPorKm'] as num?)?.toDouble() ?? anterior?.valorPorKm ?? 0.0,
      valorMinimoCorrida: (dados['valorMinimoCorrida'] as num?)?.toDouble() ??
          anterior?.valorMinimoCorrida ??
          0.0,
      temBag: dados['temBag'] as bool? ?? anterior?.temBag ?? false,
      temCapaceteExtra: dados['temCapaceteExtra'] as bool? ??
          anterior?.temCapaceteExtra ??
          false,
      online: true,
    );
    motoristasOnlineGpsNotifier.value = mapa;
  }

  static void solicitarSincronizacaoCorridasRede() {
    if (ClienteRedeLocal().estaConectado.value) {
      ClienteRedeLocal().enviarEventoWs({'tipo': 'solicitar_corridas_abertas'});
    }
  }

  static void notificarMudanca() {
    atualizacoesCorridasNotifier.value++;
  }

  static Future<void> carregarCorridaAtivaDoMotorista(String cpf) async {
    final ativas = await CorridasRepositorio.listarPaginado(
      motoristaCpf: cpf,
      statusIn: const [
        StatusCorridaFrete.aceita,
        StatusCorridaFrete.coletando,
        StatusCorridaFrete.emRota,
      ],
      limit: 1,
    );
    corridaAtivaNotifier.value = ativas.firstOrNull;
  }

  static Future<void> carregarCorridaSolicitadaDoUsuario(String cpf) async {
    final solicitadas = await CorridasRepositorio.listarPaginado(
      solicitanteCpf: cpf,
      statusIn: const [
        StatusCorridaFrete.aguardando,
        StatusCorridaFrete.negociando,
        StatusCorridaFrete.aceita,
        StatusCorridaFrete.coletando,
        StatusCorridaFrete.emRota,
      ],
      limit: 1,
    );
    corridaSolicitadaAtivaNotifier.value = solicitadas.firstOrNull;
  }

  static Future<CorridaFrete> criarSolicitacao(CorridaFrete corrida) async {
    final agora = DateTime.now().toUtc();
    final precisaCodigo = corrida.tipo != TipoCorridaFrete.viagemPassageiro &&
        corrida.codigoConfirmacaoEntrega.isEmpty;
    final pronta = corrida.copyWith(
      codigoConfirmacaoEntrega: precisaCodigo
          ? CorridaFrete.gerarCodigo4Digitos()
          : corrida.codigoConfirmacaoEntrega,
      atualizadaEm: agora,
    );
    await CorridasRepositorio.salvar(pronta);
    corridaSolicitadaAtivaNotifier.value = pronta;
    _despacharEventoRede('corrida_frete_atualizada', pronta.toJson());
    notificarMudanca();
    return pronta;
  }

  static Future<void> cancelarSolicitacao(CorridaFrete corrida) async {
    final agora = DateTime.now().toUtc();
    final cancelada = corrida.copyWith(
      status: StatusCorridaFrete.cancelada,
      atualizadaEm: agora,
    );
    await CorridasRepositorio.salvar(cancelada);
    if (corridaSolicitadaAtivaNotifier.value?.id == cancelada.id) {
      corridaSolicitadaAtivaNotifier.value = null;
    }
    _despacharEventoRede('corrida_frete_atualizada', cancelada.toJson());
    notificarMudanca();
  }

  static Future<CorridaFrete> aceitarCorrida({
    required CorridaFrete corrida,
    required Loja lojaMotorista,
    required String motoristaCpf,
    required String motoristaNome,
  }) async {
    final agora = DateTime.now().toUtc();
    final veiculo = lojaMotorista.configuracaoMotorista?.veiculoAtivo;
    final atualizada = corrida.copyWith(
      status: StatusCorridaFrete.coletando,
      motoristaLojaId: lojaMotorista.id,
      motoristaCpf: motoristaCpf,
      motoristaNome: motoristaNome,
      veiculoResumo: veiculo?.resumoExibicao ?? '',
      valorFinal: corrida.valorEfetivo,
      aceitaEm: agora,
      atualizadaEm: agora,
    );
    await CorridasRepositorio.salvar(atualizada);
    corridaAtivaNotifier.value = atualizada;
    _despacharEventoRede('corrida_frete_atualizada', atualizada.toJson());
    unawaited(
      _enviarMensagemChat(
        corrida: atualizada,
        remetenteCpf: motoristaCpf,
        remetenteNome: motoristaNome,
        texto:
            'Rota ${atualizada.codigoExibicao} aceita por $motoristaNome (${atualizada.veiculoResumo}). Valor: R\$ ${atualizada.valorEfetivo.toStringAsFixed(2).replaceAll('.', ',')}.',
      ),
    );
    notificarMudanca();
    return atualizada;
  }

  static Future<CorridaFrete> proporNovoValor({
    required CorridaFrete corrida,
    required double novoValor,
    required Loja lojaMotorista,
    required String motoristaCpf,
    required String motoristaNome,
  }) async {
    final agora = DateTime.now().toUtc();
    final atualizada = corrida.copyWith(
      status: StatusCorridaFrete.negociando,
      valorNegociado: novoValor,
      motoristaLojaId: lojaMotorista.id,
      motoristaCpf: motoristaCpf,
      motoristaNome: motoristaNome,
      atualizadaEm: agora,
    );
    await CorridasRepositorio.salvar(atualizada);
    _despacharEventoRede('corrida_frete_atualizada', atualizada.toJson());
    unawaited(
      _enviarMensagemChat(
        corrida: atualizada,
        remetenteCpf: motoristaCpf,
        remetenteNome: motoristaNome,
        texto:
            'Proposta de valor para a rota ${atualizada.codigoExibicao}: R\$ ${novoValor.toStringAsFixed(2).replaceAll('.', ',')}.',
      ),
    );
    notificarMudanca();
    return atualizada;
  }

  static Future<CorridaFrete> marcarRetirada(CorridaFrete corrida) async {
    final agora = DateTime.now().toUtc();
    final atualizada = corrida.copyWith(
      status: StatusCorridaFrete.emRota,
      retiradaEm: agora,
      atualizadaEm: agora,
    );
    await CorridasRepositorio.salvar(atualizada);
    corridaAtivaNotifier.value = atualizada;
    _despacharEventoRede('corrida_frete_atualizada', atualizada.toJson());
    notificarMudanca();
    return atualizada;
  }

  static Future<CorridaFrete> concluirEntrega(CorridaFrete corrida) async {
    final agora = DateTime.now().toUtc();
    final atualizada = corrida.copyWith(
      status: StatusCorridaFrete.concluida,
      concluidaEm: agora,
      atualizadaEm: agora,
    );
    await CorridasRepositorio.salvar(atualizada);
    if (corridaAtivaNotifier.value?.id == atualizada.id) {
      corridaAtivaNotifier.value = null;
    }
    _despacharEventoRede('corrida_frete_atualizada', atualizada.toJson());
    notificarMudanca();
    return atualizada;
  }

  static Future<CorridaFrete> responderNegociacao({
    required CorridaFrete corrida,
    required bool aceitar,
  }) async {
    final agora = DateTime.now().toUtc();
    final atualizada = aceitar
        ? corrida.copyWith(
            status: StatusCorridaFrete.coletando,
            valorFinal: corrida.valorNegociado ?? corrida.valorProposto,
            aceitaEm: agora,
            atualizadaEm: agora,
          )
        : corrida.copyWith(
            status: StatusCorridaFrete.aguardando,
            motoristaLojaId: '',
            motoristaCpf: '',
            motoristaNome: '',
            atualizadaEm: agora,
          );
    await CorridasRepositorio.salvar(atualizada);
    _despacharEventoRede('corrida_frete_atualizada', atualizada.toJson());
    notificarMudanca();
    return atualizada;
  }

  static Future<void> processarRecepcaoRede(Map<String, dynamic> dados) async {
    try {
      final recebida = CorridaFrete.fromJson(dados);
      if (recebida.id.isEmpty) return;
      final local = await CorridasRepositorio.buscarPorId(recebida.id);
      if (local != null &&
          local.atualizadaEm.isAfter(recebida.atualizadaEm)) {
        return;
      }
      await CorridasRepositorio.salvar(recebida);
      if (corridaAtivaNotifier.value?.id == recebida.id) {
        corridaAtivaNotifier.value =
            recebida.status.estaAtiva ? recebida : null;
      }
      if (corridaSolicitadaAtivaNotifier.value?.id == recebida.id) {
        final ativaParaSolicitante =
            recebida.status != StatusCorridaFrete.concluida &&
                recebida.status != StatusCorridaFrete.cancelada;
        corridaSolicitadaAtivaNotifier.value =
            ativaParaSolicitante ? recebida : null;
      }
      if (local == null &&
          recebida.status == StatusCorridaFrete.aguardando) {
        novaOfertaNotifier.value = recebida;
      }
      notificarMudanca();
    } catch (_) {}
  }

  static void _despacharEventoRede(
    String tipo,
    Map<String, dynamic> payload,
  ) {
    final msg = {'tipo': tipo, 'dados': payload};
    if (ServidorRedeLocal().ativo) {
      ServidorRedeLocal().notificarTodos(msg);
    }
    if (ClienteRedeLocal().estaConectado.value) {
      ClienteRedeLocal().enviarEventoWs(msg);
    }
  }

  static Future<void> _enviarMensagemChat({
    required CorridaFrete corrida,
    required String remetenteCpf,
    required String remetenteNome,
    required String texto,
  }) async {
    try {
      final cpfDestino = corrida.solicitanteCpf.replaceAll(RegExp(r'\D'), '');
      final cpfOrig = remetenteCpf.replaceAll(RegExp(r'\D'), '');
      if (cpfDestino.isEmpty || cpfOrig.isEmpty || cpfDestino == cpfOrig) {
        return;
      }
      final ids = [cpfOrig, cpfDestino]..sort();
      final conversaId = 'user_${ids[0]}_user_${ids[1]}';
      final conversa = await ChatService.obterOuCriarConversa(
        id: conversaId,
        titulo: corrida.solicitanteNome.isNotEmpty
            ? corrida.solicitanteNome
            : 'Solicitante',
        identificador: cpfDestino,
        cpfUsuario: cpfDestino,
        participantesIds: ids,
      );
      final agora = DateTime.now().toUtc();
      await ChatService.enviarMensagemInstantanea(
        MensagemChat(
          id: 'msg_frete_${agora.millisecondsSinceEpoch}',
          conversaId: conversa.id,
          remetenteId: cpfOrig,
          remetenteNome: remetenteNome,
          texto: texto,
          dataHora: agora,
        ),
      );
    } catch (_) {}
  }
}
