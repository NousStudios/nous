import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/features/busca/services/notificacao_rotas_android_service.dart';
import 'package:nous/src/features/chat/models/mensagem_chat.dart';
import 'package:nous/src/features/chat/services/chat_service.dart';
import 'package:nous/src/features/delivery/models/corrida_frete.dart';
import 'package:nous/src/features/delivery/models/veiculo_motorista.dart';
import 'package:nous/src/features/delivery/services/calculo_tarifa_frete_helper.dart';
import 'package:nous/src/features/delivery/services/corridas_repositorio.dart';
import 'package:nous/src/features/pdv/models/cliente.dart';
import 'package:nous/src/features/pdv/models/gasto_diario.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/models/registro_acao.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/services/outbox_pdv_service.dart';
import 'package:nous/src/features/pdv/services/rede_local/cliente_rede_local.dart';
import 'package:nous/src/features/pdv/services/rede_local/servidor_rede_local.dart';

/// Serviço central de orquestração do módulo Fretes e Viagens.
/// Implementa os 4 elos: SQLite -> Rede Local (WS) -> Chat -> Reatividade UI.
class DeliveryService {
  DeliveryService._();

  static final Set<String> cpfsMotoristasOfflineRecentes = <String>{};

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
      cpfsMotoristasOfflineRecentes.add(cpf);
      mapa.remove(cpf);
      motoristasOnlineGpsNotifier.value = mapa;
      return;
    }
    cpfsMotoristasOfflineRecentes.remove(cpf);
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
      unawaited(sincronizarCorridasViaRest());
    }
  }

  static Future<void> sincronizarCorridasViaRest({DateTime? desde}) async {
    if (!ClienteRedeLocal().estaConectado.value) return;
    await drenarOutboxCorridas();
    final resposta =
        await ClienteRedeLocal().sincronizarCorridasDelivery(desde: desde);
    if (resposta == null) return;
    final corridas = resposta['corridas'] as List<dynamic>? ?? const [];
    for (final c in corridas) {
      if (c is Map<String, dynamic>) {
        await processarRecepcaoRede(c);
      }
    }
    final motoristas =
        resposta['motoristasOnline'] as List<dynamic>? ?? const [];
    for (final m in motoristas) {
      if (m is Map<String, dynamic>) {
        receberPosicaoMotoristaRede(m);
      }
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

  static void _definirCorridaSolicitadaAtiva(CorridaFrete? corrida) {
    corridaSolicitadaAtivaNotifier.value = corrida;
    unawaited(NotificacaoRotasAndroidService.atualizarCorridaSolicitada(corrida));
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
    _definirCorridaSolicitadaAtiva(solicitadas.firstOrNull);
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
    _definirCorridaSolicitadaAtiva(pronta);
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
      _definirCorridaSolicitadaAtiva(null);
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
    final valorEfetivo = corrida.valorEfetivo;
    final decomposicao = (corrida.valorMotoristaLiquido > 0 &&
            corrida.taxaPlataformaValor > 0)
        ? null
        : CalculoTarifaFreteHelper.decomporValorTotal(
            valorTotalCliente: valorEfetivo,
            distanciaViagemKm: corrida.distanciaKm,
            distanciaDeslocamentoKm: corrida.distanciaDeslocamentoKm,
          );
    final atualizada = corrida.copyWith(
      status: StatusCorridaFrete.coletando,
      motoristaLojaId: lojaMotorista.id,
      motoristaCpf: motoristaCpf,
      motoristaNome: motoristaNome,
      veiculoResumo: veiculo?.resumoExibicao ?? '',
      valorFinal: valorEfetivo,
      taxaPlataformaPercentual: decomposicao?.taxaPlataformaPercentual ??
          corrida.taxaPlataformaPercentual,
      taxaPlataformaValor:
          decomposicao?.taxaPlataformaValor ?? corrida.taxaPlataformaValor,
      valorMotoristaLiquido:
          decomposicao?.valorMotoristaLiquido ?? corrida.valorMotoristaLiquido,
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
    final decomposicao = CalculoTarifaFreteHelper.decomporValorTotal(
      valorTotalCliente: novoValor,
      distanciaViagemKm: corrida.distanciaKm,
      distanciaDeslocamentoKm: corrida.distanciaDeslocamentoKm,
    );
    final atualizada = corrida.copyWith(
      status: StatusCorridaFrete.negociando,
      valorNegociado: novoValor,
      taxaPlataformaPercentual: decomposicao.taxaPlataformaPercentual,
      taxaPlataformaValor: decomposicao.taxaPlataformaValor,
      valorMotoristaLiquido: decomposicao.valorMotoristaLiquido,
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

  static Future<CorridaFrete> concluirEntrega(
    CorridaFrete corrida, {
    PdvProvider? pdv,
  }) async {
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

    if (pdv != null && atualizada.motoristaLojaId.isNotEmpty) {
      final loja = pdv.buscarPorId(atualizada.motoristaLojaId);
      if (loja != null &&
          !loja.pedidosLoja.any((p) => p.corridaFreteId == atualizada.id)) {
        final nomeContratante = atualizada.lojaSolicitanteNome.isNotEmpty
            ? atualizada.lojaSolicitanteNome
            : (atualizada.solicitanteNome.isNotEmpty
                ? atualizada.solicitanteNome
                : 'Solicitante');
        final nomeLower = nomeContratante.trim().toLowerCase();
        Cliente? clienteVinculado;
        for (final c in loja.clientesLoja) {
          if (c.nome.trim().toLowerCase() == nomeLower) {
            clienteVinculado = c;
            break;
          }
        }
        final tipoRotulo = atualizada.tipo == TipoCorridaFrete.viagemPassageiro
            ? 'Viagem'
            : 'Entrega';
        final forma = atualizada.formaPagamento.isNotEmpty
            ? atualizada.formaPagamento
            : 'Pix';
        await _registrarPedidoDaCorrida(
          pdv: pdv,
          loja: loja,
          corrida: atualizada,
          agora: agora,
          clienteVinculado: clienteVinculado,
          nomeContratante: nomeContratante,
          resumoProduto: '$tipoRotulo (Nous) • ${atualizada.destinoEndereco}',
          formaPagamento: forma,
          descricaoAcao:
              'Corrida ${atualizada.codigoExibicao} para $nomeContratante — R\$ ${atualizada.valorEfetivo.toStringAsFixed(2).replaceAll('.', ',')} ($forma)',
          motoristaCpf: atualizada.motoristaCpf,
          motoristaNome: atualizada.motoristaNome,
          observacoes: atualizada.observacoes,
        );
      }
    }

    notificarMudanca();
    return atualizada;
  }

  /// Faz soft-delete da corrida no SQLite e propaga o tombstone na rede local.
  static Future<void> excluirCorridaLogicamente(String corridaId) async {
    if (corridaId.trim().isEmpty) return;
    final atual = await CorridasRepositorio.buscarPorId(corridaId);
    await CorridasRepositorio.excluirLogicamente(corridaId);
    if (corridaAtivaNotifier.value?.id == corridaId) {
      corridaAtivaNotifier.value = null;
    }
    if (atual != null) {
      final tombstone = atual.copyWith(
        excluido: true,
        atualizadaEm: DateTime.now().toUtc(),
      );
      _despacharEventoRede('corrida_frete_atualizada', tombstone.toJson());
    }
    notificarMudanca();
  }

  /// Helper compartilhado para gravar [PedidoLoja], [GastoDiario] opcional,
  /// [RegistroAcao] e evento de rede a partir de uma corrida concluída/registrada.
  static Future<void> _registrarPedidoDaCorrida({
    required PdvProvider pdv,
    required Loja loja,
    required CorridaFrete corrida,
    required DateTime agora,
    Cliente? clienteVinculado,
    required String nomeContratante,
    required String resumoProduto,
    required String formaPagamento,
    required String descricaoAcao,
    required String motoristaCpf,
    required String motoristaNome,
    String observacoes = '',
    double gastoValor = 0.0,
    String gastoCategoria = 'Combustível',
    String gastoDescricao = '',
  }) async {
    final proximoNumero = loja.pedidosLoja.fold<int>(
          0,
          (maior, p) => p.numero > maior ? p.numero : maior,
        ) +
        1;
    final ehAPrazo = formaPagamento.toLowerCase().contains('prazo');
    final valor = corrida.valorEfetivo;

    final pedido = PedidoLoja(
      id: 'ped_${corrida.id}',
      numero: proximoNumero,
      clienteId: clienteVinculado?.id,
      clienteNome: clienteVinculado?.nome ?? nomeContratante,
      produtoNome: resumoProduto,
      dataHora: DateTime.now(),
      valor: valor,
      status: StatusPedido.concluido,
      formaPagamento: formaPagamento,
      quitado: !ehAPrazo,
      valorPago: ehAPrazo ? 0.0 : valor,
      frete: valor,
      comentario: observacoes,
      nomeVendedor: motoristaNome,
      lojaId: loja.id,
      modalidadeEntrega: 'entrega',
      enderecoEntrega: corrida.destinoEndereco,
      corridaFreteId: corrida.id,
      entregadorNome: motoristaNome,
      atualizadaEm: agora,
    );

    final acao = RegistroAcao.criarEncadeada(
      id: 'acao_${corrida.id}',
      cpfAutor: motoristaCpf,
      nomeAutor: motoristaNome,
      emailAutor: '',
      tipo: TipoAcao.novaVenda,
      descricao: descricaoAcao,
      dataHora: DateTime.now(),
      acoesExistentes: loja.acoes,
    );

    final acoesNovas = <RegistroAcao>[acao, ...loja.acoes];
    final gastosAtualizados = List<GastoDiario>.from(loja.gastosDiarios);
    if (gastoValor > 0) {
      final descGasto = gastoDescricao.trim().isNotEmpty
          ? '$gastoCategoria • ${gastoDescricao.trim()} (Rota ${corrida.codigoExibicao})'
          : '$gastoCategoria (Rota ${corrida.codigoExibicao})';
      gastosAtualizados.add(
        GastoDiario.novo(
          valor: gastoValor,
          descricao: descGasto,
          autorNome: motoristaNome,
          autorCpf: motoristaCpf,
          formaPagamento: 'Dinheiro',
          pago: true,
        ),
      );
      acoesNovas.insert(
        0,
        RegistroAcao.criarEncadeada(
          id: 'acao_gasto_${corrida.id}',
          cpfAutor: motoristaCpf,
          nomeAutor: motoristaNome,
          emailAutor: '',
          tipo: TipoAcao.sangriaRegistrada,
          descricao:
              'Gasto na rota ${corrida.codigoExibicao}: $descGasto — R\$ ${gastoValor.toStringAsFixed(2).replaceAll('.', ',')}',
          dataHora: DateTime.now(),
          acoesExistentes: acoesNovas,
        ),
      );
    }

    await pdv.adicionarOuAtualizarLoja(
      loja.copyWith(
        pedidosLoja: [...loja.pedidosLoja, pedido],
        gastosDiarios: gastosAtualizados,
        acoes: acoesNovas,
        atualizadaEm: agora,
      ),
    );
    _despacharEventoRede('pedido_adicionado', {
      'lojaId': loja.id,
      'pedido': pedido.toJson(),
    });
  }

  /// Registra uma rota realizada por fora do Nous (equivalente ao "Nova Venda"),
  /// gravando a CorridaFrete (Relatórios) e um PedidoLoja concluído + RegistroAcao (Financeiro e Transparência).
  static Future<CorridaFrete> registrarRotaExterna({
    required PdvProvider pdv,
    required Loja lojaMotorista,
    required String motoristaCpf,
    required String motoristaNome,
    required TipoCorridaFrete tipo,
    required String canalOrigem,
    Cliente? clienteSelecionado,
    String clienteNomeAvulso = '',
    String origemEndereco = '',
    String destinoEndereco = '',
    double distanciaKm = 0.0,
    required double valor,
    required String formaPagamento,
    VeiculoMotorista? veiculo,
    String observacoes = '',
    double gastoValor = 0.0,
    String gastoCategoria = 'Combustível',
    String gastoDescricao = '',
  }) async {
    final agora = DateTime.now().toUtc();
    final nomeContratante = clienteSelecionado?.nome.isNotEmpty == true
        ? clienteSelecionado!.nome
        : (clienteNomeAvulso.isNotEmpty ? clienteNomeAvulso : canalOrigem);

    final corrida = CorridaFrete(
      id: 'corr_ext_${agora.millisecondsSinceEpoch}',
      codigoExibicao: '#EXT${agora.millisecondsSinceEpoch % 10000}',
      tipo: tipo,
      status: StatusCorridaFrete.concluida,
      modalidadeSolicitada: veiculo?.tipo,
      solicitanteNome: nomeContratante,
      lojaSolicitanteNome: canalOrigem,
      motoristaLojaId: lojaMotorista.id,
      motoristaCpf: motoristaCpf,
      motoristaNome: motoristaNome,
      veiculoResumo: veiculo?.resumoExibicao ?? '',
      origemEndereco:
          origemEndereco.isNotEmpty ? origemEndereco : 'Origem não informada',
      destinoEndereco:
          destinoEndereco.isNotEmpty ? destinoEndereco : 'Destino não informado',
      distanciaKm: distanciaKm,
      valorProposto: valor,
      valorFinal: valor,
      formaPagamento: formaPagamento,
      observacoes: observacoes,
      criadaEm: agora,
      aceitaEm: agora,
      retiradaEm: agora,
      concluidaEm: agora,
      atualizadaEm: agora,
    );

    await CorridasRepositorio.salvar(corrida);

    final lojaAtual = pdv.buscarPorId(lojaMotorista.id) ?? lojaMotorista;
    final resumoRota =
        '${tipo == TipoCorridaFrete.viagemPassageiro ? 'Viagem' : 'Entrega'} ($canalOrigem)'
        '${destinoEndereco.isNotEmpty ? ' • $destinoEndereco' : ''}';

    await _registrarPedidoDaCorrida(
      pdv: pdv,
      loja: lojaAtual,
      corrida: corrida,
      agora: agora,
      clienteVinculado: clienteSelecionado,
      nomeContratante: nomeContratante,
      resumoProduto: resumoRota,
      formaPagamento: formaPagamento,
      descricaoAcao:
          'Rota ${corrida.codigoExibicao} ($canalOrigem) para $nomeContratante — R\$ ${valor.toStringAsFixed(2).replaceAll('.', ',')} ($formaPagamento)',
      motoristaCpf: motoristaCpf,
      motoristaNome: motoristaNome,
      observacoes: observacoes,
      gastoValor: gastoValor,
      gastoCategoria: gastoCategoria,
      gastoDescricao: gastoDescricao,
    );

    notificarMudanca();
    return corrida;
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
        _definirCorridaSolicitadaAtiva(
          ativaParaSolicitante ? recebida : null,
        );
      }
      if (local == null &&
          recebida.status == StatusCorridaFrete.aguardando) {
        novaOfertaNotifier.value = recebida;
      }
      notificarMudanca();
    } catch (_) {}
  }

  static Future<void> drenarOutboxCorridas() async {
    try {
      if (ClienteRedeLocal().estaConectado.value) {
        final db = await BancoDadosService.db;
        final pendentes = await db.query(
          'outbox_eventos',
          where: 'entidade_tipo = ?',
          whereArgs: ['corrida_frete'],
          orderBy: 'criado_em ASC',
          limit: 50,
        );
        for (final row in pendentes) {
          final idEvento = row['id'] as String? ?? '';
          final payloadStr = row['payload_json'] as String? ?? '';
          if (payloadStr.isNotEmpty) {
            final payload = jsonDecode(payloadStr) as Map<String, dynamic>;
            ClienteRedeLocal().enviarEventoWs({
              'tipo': 'corrida_frete_atualizada',
              'dados': payload,
            });
          }
          if (idEvento.isNotEmpty) {
            await db.delete(
              'outbox_eventos',
              where: 'id = ?',
              whereArgs: [idEvento],
            );
          }
        }
      }
    } catch (_) {}
  }

  static void _despacharEventoRede(
    String tipo,
    Map<String, dynamic> payload,
  ) {
    final msg = {'tipo': tipo, 'dados': payload};
    var enviou = false;
    if (ServidorRedeLocal().ativo) {
      ServidorRedeLocal().notificarTodos(msg);
      enviou = true;
    }
    if (ClienteRedeLocal().estaConectado.value) {
      ClienteRedeLocal().enviarEventoWs(msg);
      enviou = true;
    }
    if (tipo == 'corrida_frete_atualizada' && !ServidorRedeLocal().ativo) {
      unawaited(ClienteRedeLocal().enviarCorridaDelivery(payload));
    }
    if (!enviou && tipo == 'corrida_frete_atualizada') {
      final idCorrida = payload['id']?.toString() ?? '';
      if (idCorrida.isNotEmpty) {
        unawaited(
          OutboxPdvService.enfileirarEvento(
            id: 'outbox_frete_${idCorrida}_${DateTime.now().millisecondsSinceEpoch}',
            entidadeTipo: 'corrida_frete',
            entidadeId: idCorrida,
            lojaId: payload['motoristaLojaId']?.toString() ?? '',
            tipoEvento: 'corrida_frete_atualizada',
            payload: payload,
          ),
        );
      }
    }
  }

  static Future<List<CorridaFrete>> listarCorridasAbertas({int limit = 20}) =>
      CorridasRepositorio.listarAbertas(limit: limit);

  static Future<List<CorridaFrete>> listarCorridasPaginado({
    String? motoristaCpf,
    String? solicitanteCpf,
    List<StatusCorridaFrete>? statusIn,
    DateTime? dataInicio,
    int limit = 50,
    int offset = 0,
  }) =>
      CorridasRepositorio.listarPaginado(
        motoristaCpf: motoristaCpf,
        solicitanteCpf: solicitanteCpf,
        statusIn: statusIn,
        dataInicio: dataInicio,
        limit: limit,
        offset: offset,
      );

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
