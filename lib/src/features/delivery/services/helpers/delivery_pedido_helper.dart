import 'package:nous/src/features/delivery/models/corrida_frete.dart';
import 'package:nous/src/features/pdv/models/cliente.dart';
import 'package:nous/src/features/pdv/models/gasto_diario.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/models/registro_acao.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';

/// Helper para gravar PedidoLoja, GastoDiario opcional e RegistroAcao a partir de uma corrida.
class DeliveryPedidoHelper {
  DeliveryPedidoHelper._();

  static Future<void> registrarPedidoDaCorrida({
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
    required void Function(String tipo, Map<String, dynamic> dados)
        despacharEventoRede,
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
    despacharEventoRede('pedido_adicionado', {
      'lojaId': loja.id,
      'pedido': pedido.toJson(),
    });
  }
}
