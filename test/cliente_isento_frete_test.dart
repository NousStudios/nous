import 'package:flutter_test/flutter_test.dart';
import 'package:nous/src/features/pdv/models/cliente.dart';
import 'package:nous/src/features/pdv/models/faixa_frete_km.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/services/rede_local/handlers/helpers/cardapio_web_comanda_builder_helper.dart';
import 'package:nous/src/features/pdv/services/rede_local/handlers/helpers/cardapio_web_frete_cliente_helper.dart';

void main() {
  test('Cliente persiste isentoFrete com fallback false', () {
    final base = Cliente.fromJson({'id': 'c1', 'nome': 'Empresa X'});
    expect(base.isentoFrete, isFalse);

    final isento = base.copyWith(isentoFrete: true, fretePadrao: 0.0);
    final json = isento.toJson();
    expect(json['isentoFrete'], isTrue);

    final restaurado = Cliente.fromJson(json);
    expect(restaurado.isentoFrete, isTrue);
    expect(restaurado.fretePadrao, 0.0);
  });

  test('Cliente isento nao paga frete e nao fica fora da area no web', () {
    final loja = Loja(
      id: 'loja_1',
      nome: 'Marmitaria',
      cnpj: '00.000.000/0001-00',
      telefone: '11999999999',
      endereco: 'Rua Central',
      numero: '10',
      email: 'contato@marmitaria.com',
      categorias: 'Restaurante',
      tags: 'marmita',
      latitude: -23.5505,
      longitude: -46.6333,
      faixasFreteKm: const [
        FaixaFreteKm(kmMin: 0.0, kmMax: 5.0, valor: 10.0),
      ],
    );

    final clienteNormal = Cliente(id: 'c_norm', nome: 'Comum');
    final clienteIsento = Cliente(
      id: 'c_isento',
      nome: 'Pacotao Empresa',
      isentoFrete: true,
    );

    // ~20 km de distancia (fora da faixa de 5 km)
    final resNormal = CardapioWebFreteClienteHelper.calcularFrete(
      loja: loja,
      clienteNaLoja: clienteNormal,
      tipoEntrega: 'entrega',
      latitudeCliente: -23.7000,
      longitudeCliente: -46.6333,
    );
    expect(resNormal.foraDaArea, isTrue);
    expect(resNormal.origem, 'fora_da_area');

    final resIsento = CardapioWebFreteClienteHelper.calcularFrete(
      loja: loja,
      clienteNaLoja: clienteIsento,
      tipoEntrega: 'entrega',
      latitudeCliente: -23.7000,
      longitudeCliente: -46.6333,
    );
    expect(resIsento.foraDaArea, isFalse);
    expect(resIsento.origem, 'isento_cliente');
    expect(resIsento.valor, 0.0);
    expect(resIsento.clienteReconhecido, isTrue);

    final comanda = CardapioWebComandaBuilderHelper.montarComanda(
      loja: loja,
      proximoNumero: 1,
      agora: DateTime(2026, 12, 24, 12, 0),
      ehAgendado: false,
      agendadoPara: null,
      nomeCli: 'Pacotao Empresa',
      cpfCli: '',
      telefoneCli: '',
      tipoEntrega: 'entrega',
      enderecoCompleto: 'Rua Distante, 100',
      textoItens: '1x Marmita\n',
      subtotal: 25.0,
      origemFrete: resIsento.origem,
      valorFrete: resIsento.valor,
      totalFinal: 25.0,
      formaPag: 'Pix',
      valorRecebido: 0.0,
      troco: 0.0,
      comentarioComAgendamento: '',
    );
    expect(comanda, contains('Isento (0,00)'));
  });
}
