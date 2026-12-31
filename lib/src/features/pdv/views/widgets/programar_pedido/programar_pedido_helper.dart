import 'package:nous/src/core/services/relogio_rede_service.dart';
import 'package:nous/src/features/pdv/models/cliente.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/models/pedido_programado.dart';

/// Helper puro para montagem de itens e agendamentos em [ProgramarPedidoDialog].
class ProgramarPedidoHelper {
  const ProgramarPedidoHelper._();

  static ItemVendido montarItemServicoFretes({
    required String tipoServico,
    required String origem,
    required String destino,
    required double km,
    required double valor,
  }) {
    final rotulo = tipoServico == 'viagem'
        ? 'Viagem de Passageiro'
        : 'Entrega de Itens';
    final obsPartes = [
      if (origem.isNotEmpty) 'Origem: $origem',
      if (destino.isNotEmpty) 'Destino: $destino',
      if (km > 0) '${km.toStringAsFixed(1)} km',
    ].join(' | ');
    return ItemVendido(
      itemId: 'srv_fretes_$tipoServico',
      nomeItem: '$rotulo${destino.isNotEmpty ? ' • $destino' : ''}',
      precoItem: valor,
      quantidade: 1,
      observacao: obsPartes,
    );
  }

  static PedidoProgramado criarOuAtualizar({
    PedidoProgramado? existente,
    required String lojaId,
    required Cliente cliente,
    required String enderecoParaSalvar,
    required List<ItemVendido> itensParaSalvar,
    required bool ehFretes,
    required double frete,
    required double desconto,
    required double acrescimo,
    required double valorParaSalvar,
    required String formaPagamento,
    required String horario,
    required String modoProgramacao,
    required List<int> diasSemana,
    required List<DateTime> datasEspecificas,
    required String observacao,
    List<String>? camposClienteComanda,
  }) {
    if (existente != null) {
      return existente.copyWith(
        clienteId: cliente.id,
        clienteNome: cliente.nome,
        clienteTelefone: cliente.telefone.trim().isNotEmpty
            ? cliente.telefone
            : existente.clienteTelefone,
        clienteEndereco: enderecoParaSalvar.isNotEmpty
            ? enderecoParaSalvar
            : existente.clienteEndereco,
        itens: itensParaSalvar,
        frete: ehFretes ? 0.0 : frete,
        desconto: ehFretes ? 0.0 : desconto,
        acrescimo: ehFretes ? 0.0 : acrescimo,
        valorTotal: valorParaSalvar,
        formaPagamento: formaPagamento,
        horario: horario,
        recorrente: modoProgramacao == 'dias_semana',
        modoProgramacao: modoProgramacao,
        diasSemana: diasSemana,
        datasEspecificas: datasEspecificas,
        dataProgramada: datasEspecificas.isNotEmpty ? datasEspecificas.first : null,
        observacao: observacao,
        camposClienteComanda: camposClienteComanda,
        limparCamposClienteComanda: camposClienteComanda == null,
        atualizadaEm: RelogioRedeService.agora().toUtc(),
      );
    }

    return PedidoProgramado.novo(
      lojaId: lojaId,
      clienteId: cliente.id,
      clienteNome: cliente.nome,
      clienteTelefone: cliente.telefone,
      clienteEndereco: enderecoParaSalvar,
      itens: itensParaSalvar,
      frete: ehFretes ? 0.0 : frete,
      desconto: ehFretes ? 0.0 : desconto,
      acrescimo: ehFretes ? 0.0 : acrescimo,
      valorTotal: valorParaSalvar,
      formaPagamento: formaPagamento,
      horario: horario,
      recorrente: modoProgramacao == 'dias_semana',
      modoProgramacao: modoProgramacao,
      diasSemana: diasSemana,
      datasEspecificas: datasEspecificas,
      dataProgramada: datasEspecificas.isNotEmpty ? datasEspecificas.first : null,
      observacao: observacao,
      camposClienteComanda: camposClienteComanda,
    );
  }
}
