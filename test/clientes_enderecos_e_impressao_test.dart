import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nous/src/features/pdv/models/cliente.dart';
import 'package:nous/src/features/pdv/models/configuracoes_impressora.dart';
import 'package:nous/src/features/pdv/models/faixa_frete_km.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/models/pedido_programado.dart';
import 'package:nous/src/features/pdv/services/helpers/normalizador_endereco_cliente_helper.dart';
import 'package:nous/src/features/pdv/services/rede_local/handlers/helpers/cardapio_web_frete_cliente_helper.dart';
import 'package:nous/src/features/pdv/views/widgets/loja/helpers/pedidos_programados_fila_helper.dart';

void main() {
  test('Cliente gerencia múltiplos endereços sem sobrescrever o principal', () {
    const base = Cliente(
      id: 'c1',
      nome: 'Maria Marmita',
      cnpj: '11.222.333/0001-81',
      endereco: 'Rua das Flores',
      numero: '100',
    );

    // Endereço equivalente (acentos/CEP/case) não duplica.
    final semDup = base.adicionarEnderecoSeNovo(
      endereco: 'rua das flores (CEP 15000-000)',
      numero: '100',
    );
    expect(semDup.enderecosAdicionais, isEmpty);

    // Endereço novo é adicionado preservando o principal.
    final comDois = base.adicionarEnderecoSeNovo(
      endereco: 'Avenida Brasil',
      numero: '250',
      complemento: 'Sala 4',
      cep: '15010-000',
    );
    expect(comDois.endereco, 'Rua das Flores');
    expect(comDois.numero, '100');
    expect(comDois.enderecosAdicionais.length, 1);
    expect(comDois.enderecosAdicionais.first.endereco, 'Avenida Brasil');
    expect(comDois.enderecosAdicionais.first.numero, '250');
    expect(comDois.enderecosAdicionais.first.complemento, 'Sala 4');
    expect(comDois.enderecosAdicionais.first.cep, '15010-000');
    expect(comDois.todosEnderecos.length, 2);
    expect(comDois.correspondeABusca('avenida brasil'), isTrue);

    // Serialização preserva endereços adicionais.
    final restaurado = Cliente.fromJson(comDois.toJson());
    expect(restaurado.enderecosAdicionais.length, 1);
    expect(restaurado.enderecosAdicionais.first.endereco, 'Avenida Brasil');
    expect(restaurado.enderecosAdicionais.first.numero, '250');
  });

  test('Cliente sem endereço principal preenche o principal primeiro', () {
    const vazio = Cliente(id: 'c2', nome: 'João');
    final preenchido = vazio.adicionarEnderecoSeNovo(
      endereco: 'Rua A',
      numero: '12',
    );
    expect(preenchido.endereco, 'Rua A');
    expect(preenchido.numero, '12');
    expect(preenchido.enderecosAdicionais, isEmpty);
  });

  test('Precedência de camposClienteComanda: pedido > cliente > loja', () {
    const configLoja = ConfiguracoesImpressora(
      camposClienteComanda: ['telefone', 'endereco'],
    );

    expect(
      configLoja.resolverCamposClienteComanda(),
      ['telefone', 'endereco'],
    );
    expect(
      configLoja.resolverCamposClienteComanda(
        camposCliente: ['cnpj', 'divida'],
      ),
      ['cnpj', 'divida'],
    );
    // Lista vazia explícita do cliente deve prevalecer sobre a loja.
    expect(
      configLoja.resolverCamposClienteComanda(
        camposCliente: const [],
      ),
      isEmpty,
    );
    // Configuração específica do pedido prevalece sobre a do cliente.
    expect(
      configLoja.resolverCamposClienteComanda(
        camposPedido: ['email'],
        camposCliente: ['cnpj', 'divida'],
      ),
      ['email'],
    );
  });

  test('PedidoProgramado e PedidoLoja persistem e propagam camposClienteComanda', () {
    final prog = PedidoProgramado.novo(
      lojaId: 'l1',
      clienteId: 'c1',
      clienteNome: 'Maria',
      itens: const [
        ItemVendido(
          itemId: 'i1',
          nomeItem: 'Marmita G',
          precoItem: 25.0,
          quantidade: 1,
        ),
      ],
      valorTotal: 25.0,
      horario: '12:00',
      camposClienteComanda: const ['telefone', 'divida'],
    );
    final progRestaurado = PedidoProgramado.fromJson(prog.toJson());
    expect(progRestaurado.camposClienteComanda, ['telefone', 'divida']);

    final pedido = progRestaurado.toPedidoLoja(numero: 7);
    expect(pedido.camposClienteComanda, ['telefone', 'divida']);

    final pedidoRestaurado = PedidoLoja.fromJson(pedido.toJson());
    expect(pedidoRestaurado.camposClienteComanda, ['telefone', 'divida']);

    final limpo = pedidoRestaurado.copyWith(limparCamposClienteComanda: true);
    expect(limpo.camposClienteComanda, isNull);
  });

  test('Catálogo Web valida CNPJ e retorna todos os endereços do cliente', () async {
    expect(CardapioWebFreteClienteHelper.validarCpfOuCnpj('11.222.333/0001-81'), isTrue);
    expect(CardapioWebFreteClienteHelper.validarCpfOuCnpj('11.222.333/0001-82'), isFalse);

    final cliente = const Cliente(
      id: 'c_cnpj',
      nome: 'Empresa Alpha',
      cnpj: '11.222.333/0001-81',
      telefone: '17999990000',
      endereco: 'Rua Principal',
      numero: '10',
      enderecosAdicionais: [
        EnderecoCliente(
          id: 'e2',
          endereco: 'Rua Filial',
          numero: '20',
          complemento: 'Galpão B',
          cep: '15020-000',
        ),
      ],
    );
    final loja = Loja(
      id: 'l_web',
      nome: 'Providence',
      cnpj: '00.000.000/0001-00',
      telefone: '17999991111',
      endereco: 'Av Central',
      numero: '1',
      email: 'a@b.com',
      categorias: 'Restaurante',
      tags: 'marmita',
      clientesLoja: [cliente],
    );

    final perfilProtegido =
        await CardapioWebFreteClienteHelper.buscarPerfilAutopreenchimentoPorCpf(
      loja: loja,
      todasLojas: [loja],
      cpfBruto: '11.222.333/0001-81',
    );
    expect(perfilProtegido, isNotNull);
    expect(perfilProtegido!['encontrado'], isTrue);
    expect(perfilProtegido['requerConfirmacao'], isTrue);
    expect(perfilProtegido.containsKey('nome'), isFalse);
    expect(perfilProtegido.containsKey('enderecos'), isFalse);

    final perfil = await CardapioWebFreteClienteHelper.buscarPerfilAutopreenchimentoPorCpf(
      loja: loja,
      todasLojas: [loja],
      cpfBruto: '11.222.333/0001-81',
      confirmacaoUltimosDigitos: '0000',
    );
    expect(perfil, isNotNull);
    expect(perfil!['encontrado'], isTrue);
    expect(perfil['ehCnpj'], isTrue);
    expect(perfil['nome'], 'Empresa Alpha');
    expect(perfil['endereco'], 'Rua Principal');
    expect(perfil['numero'], '10');
    final enderecos = perfil['enderecos'] as List<dynamic>;
    expect(enderecos.length, 2);
    expect((enderecos[1] as Map<String, dynamic>)['endereco'], 'Rua Filial');
  });

  testWidgets('verificarPedidosTempoConclusao ignora pedidos aceitos de dias passados', (tester) async {
    late BuildContext ctx;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            ctx = context;
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    final ontem = DateTime.now().subtract(const Duration(days: 2));
    final pedidoAntigo = PedidoLoja(
      id: 'ped_antigo_providence',
      numero: 42,
      clienteNome: 'Cliente Antigo',
      produtoNome: 'Marmita',
      dataHora: ontem,
      valor: 25.0,
      status: StatusPedido.aceito,
    );

    final perguntados = <String>{};
    final helper = PedidosProgramadosFilaHelper(
      obterContext: () => ctx,
      estaMontado: () => true,
      lojaId: 'loja_providence_teste',
      obterPedidos: () => [pedidoAntigo],
      obterTempoConclusaoMinutos: () => 30,
      aoSincronizarComPdv: () {},
      aoAlterarStatusPedido: (_, _) {},
      aoCancelarPedidoSilencioso: (_, {motivo = ''}) {},
      aoRecusarPedido: (_) {},
      formatarNumeroPedido: (n) => '#$n',
      pedidosPerguntados: perguntados,
      avisosMostradosNaSessao: <String>{},
    );

    helper.verificarPedidosTempoConclusao();
    expect(perguntados, isEmpty);
  });

  test('Cliente gerencia múltiplos telefones e e-mails sem duplicar', () {
    const base = Cliente(
      id: 'c_contatos',
      nome: 'Ana',
      telefone: '(17) 99999-1111',
      email: 'ana@exemplo.com',
    );

    final semDupTel = base.adicionarTelefoneSeNovo('17999991111');
    expect(semDupTel.telefonesAdicionais, isEmpty);

    final comTel = semDupTel.adicionarTelefoneSeNovo('(17) 98888-2222');
    expect(comTel.telefone, '(17) 99999-1111');
    expect(comTel.telefonesAdicionais, ['(17) 98888-2222']);
    expect(comTel.todosTelefones.length, 2);
    expect(comTel.correspondeABusca('988882222'), isTrue);

    final semDupEmail = comTel.adicionarEmailSeNovo('ANA@EXEMPLO.COM');
    expect(semDupEmail.emailsAdicionais, isEmpty);

    final comEmail = semDupEmail.adicionarEmailSeNovo('financeiro@ana.com');
    expect(comEmail.email, 'ana@exemplo.com');
    expect(comEmail.emailsAdicionais, ['financeiro@ana.com']);
    expect(comEmail.todosEmails.length, 2);
    expect(comEmail.correspondeABusca('financeiro@ana'), isTrue);

    final restaurado = Cliente.fromJson(comEmail.toJson());
    expect(restaurado.telefonesAdicionais, ['(17) 98888-2222']);
    expect(restaurado.emailsAdicionais, ['financeiro@ana.com']);
  });

  test('Frete por endereço prevalece sobre frete da ficha e tabela km', () {
    const endIsento = EnderecoCliente(
      id: 'e_isento',
      rotulo: 'Filial Centro',
      endereco: 'Rua A',
      numero: '10',
      freteFixo: 0.0,
    );
    const endFixo = EnderecoCliente(
      id: 'e_obra',
      rotulo: 'Obra',
      endereco: 'Estrada B',
      numero: '99',
      freteFixo: 18.0,
    );
    const endHerda = EnderecoCliente(
      id: 'e_casa',
      rotulo: 'Casa',
      endereco: 'Rua C',
      numero: '5',
    );
    const cli = Cliente(
      id: 'c_frete',
      nome: 'Construtora',
      fretePadrao: 12.0,
      enderecosAdicionais: [endIsento, endFixo, endHerda],
    );
    final loja = Loja(
      id: 'l_frete',
      nome: 'Marmitaria',
      cnpj: '00.000.000/0001-00',
      telefone: '17999990000',
      endereco: 'Rua Central',
      numero: '1',
      email: 'a@b.com',
      categorias: 'Restaurante',
      tags: 'marmita',
      faixasFreteKm: const [FaixaFreteKm(kmMin: 0, kmMax: 5, valor: 7.0)],
    );

    final rIsento = CardapioWebFreteClienteHelper.calcularFrete(
      loja: loja,
      clienteNaLoja: cli,
      enderecoSelecionado: endIsento,
      tipoEntrega: 'entrega',
    );
    expect(rIsento.origem, 'isento_endereco');
    expect(rIsento.valor, 0.0);

    final rFixo = CardapioWebFreteClienteHelper.calcularFrete(
      loja: loja,
      clienteNaLoja: cli,
      enderecoSelecionado: endFixo,
      tipoEntrega: 'entrega',
    );
    expect(rFixo.origem, 'ficha_endereco');
    expect(rFixo.valor, 18.0);

    final rHerda = CardapioWebFreteClienteHelper.calcularFrete(
      loja: loja,
      clienteNaLoja: cli,
      enderecoSelecionado: endHerda,
      tipoEntrega: 'entrega',
    );
    expect(rHerda.origem, 'ficha_cliente');
    expect(rHerda.valor, 12.0);
  });

  test('NormalizadorEnderecoClienteHelper separa rua, número, complemento e CEP', () {
    final sep = NormalizadorEnderecoClienteHelper.analisar(
      endereco: 'Rua das Flores, 123 (Apto 4) (CEP 15000-000)',
    );
    expect(sep, isNotNull);
    expect(sep!.enderecoLimpo, 'Rua das Flores');
    expect(sep.numero, '123');
    expect(sep.complemento, 'Apto 4');
    expect(sep.cep, '15000-000');

    final limpo = NormalizadorEnderecoClienteHelper.analisar(
      endereco: 'Rua das Flores',
      numeroAtual: '123',
    );
    expect(limpo, isNull);
  });

  test('Confirmação de 4 últimos dígitos valida qualquer telefone cadastrado', () {
    const cli = Cliente(
      id: 'c_seg',
      nome: 'Carlos',
      telefone: '(17) 99999-1234',
      telefonesAdicionais: ['(17) 98888-5678'],
    );
    expect(CardapioWebFreteClienteHelper.ultimos4DigitosBatem(cli, '1234'), isTrue);
    expect(CardapioWebFreteClienteHelper.ultimos4DigitosBatem(cli, '5678'), isTrue);
    expect(CardapioWebFreteClienteHelper.ultimos4DigitosBatem(cli, '0000'), isFalse);
    expect(
      CardapioWebFreteClienteHelper.mascararTelefone('(17) 99999-1234'),
      '(17) •••••-••34',
    );
  });
}
