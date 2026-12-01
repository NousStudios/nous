import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/delivery/models/configuracao_motorista.dart';
import 'package:nous/src/features/delivery/models/corrida_frete.dart';
import 'package:nous/src/features/delivery/models/veiculo_motorista.dart';
import 'package:nous/src/features/delivery/services/corridas_repositorio.dart';
import 'package:nous/src/features/delivery/services/delivery_service.dart';
import 'package:nous/src/features/delivery/views/gestao_fretes_view.dart';
import 'package:nous/src/features/pdv/models/cliente.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/models/registro_acao.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    tempDir = await Directory.systemTemp.createTemp('nous_delivery_test_');

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (MethodCall methodCall) async => tempDir.path,
    );
    SharedPreferences.setMockInitialValues({});
    BancoDadosService.resetDbInstanciaParaTestes();
  });

  tearDownAll(() async {
    try {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    } catch (_) {}
  });

  test('Modelos: serialização de RENAVAM, PDFs e blindagem em toVisaoPublica', () {
    final veiculo = VeiculoMotorista(
      id: 'v1',
      tipo: TipoVeiculo.moto,
      modelo: 'Honda CG 160',
      placa: 'ABC1D23',
      renavam: '00123456789',
      cor: 'Preta',
      ano: '2024',
      documentoPdf: 'anexos/documentos_motorista/crlv.pdf',
    );

    final config = ConfiguracaoMotorista(
      cnhNumero: '99887766554',
      cnhCategoria: 'AB',
      cnhValidade: '12/2030',
      cnhDocumentoPdf: 'anexos/documentos_motorista/cnh.pdf',
      veiculos: [veiculo],
      veiculoAtivoId: 'v1',
      online: true,
      temBag: true,
      temCapaceteExtra: true,
      valorPorKm: 2.5,
      taxasCondominios: const [
        TaxaCondominio(id: 'c1', nomeCondominio: 'Residencial Sol', valor: 5.0),
      ],
      bairrosPreferenciais: const ['Centro', 'Jardins'],
    );

    final loja = Loja(
      id: 'loja_frete_1',
      cpfDonoOriginal: '12345678901',
      nome: 'Moto Express',
      cnpj: '00.000.000/0001-00',
      telefone: '11999999999',
      endereco: 'Rua A',
      numero: '10',
      email: 'moto@nous.app',
      categorias: 'Fretes e Viagens',
      tags: 'frete',
      configuracaoMotorista: config,
    );

    final lojaRecriada = Loja.fromJson(loja.toJson());
    expect(lojaRecriada.ehFretesEViagens, isTrue);
    expect(
      lojaRecriada.configuracaoMotorista?.veiculoAtivo?.renavam,
      '00123456789',
    );
    expect(
      lojaRecriada.configuracaoMotorista?.cnhDocumentoPdf,
      'anexos/documentos_motorista/cnh.pdf',
    );

    final publica = lojaRecriada.toVisaoPublica();
    expect(publica.configuracaoMotorista?.cnhNumero, isEmpty);
    expect(publica.configuracaoMotorista?.cnhDocumentoPdf, isEmpty);
    expect(publica.configuracaoMotorista?.veiculoAtivo?.placa, isEmpty);
    expect(publica.configuracaoMotorista?.veiculoAtivo?.renavam, isEmpty);
    expect(publica.configuracaoMotorista?.veiculoAtivo?.documentoPdf, isEmpty);
    expect(publica.configuracaoMotorista?.valorPorKm, 2.5);
    expect(publica.configuracaoMotorista?.temBag, isTrue);
  });

  test('Código de 4 dígitos, ciclo SQLite e expiração automática após 12h', () async {
    final codigo = CorridaFrete.gerarCodigo4Digitos();
    expect(codigo.length, 4);
    expect(int.tryParse(codigo), isNotNull);

    final agora = DateTime.now().toUtc();
    final entrega = await DeliveryService.criarSolicitacao(
      CorridaFrete(
        id: 'corr_entrega_1',
        codigoExibicao: '#1001',
        tipo: TipoCorridaFrete.entregaLoja,
        solicitanteCpf: '11122233344',
        solicitanteNome: 'Cliente Teste',
        origemEndereco: 'Rua Loja, 10',
        destinoEndereco: 'Rua Cliente, 20',
        distanciaKm: 3.5,
        valorProposto: 12.0,
        criadaEm: agora,
        atualizadaEm: agora,
      ),
    );
    expect(entrega.codigoConfirmacaoEntrega.length, 4);

    final viagem = await DeliveryService.criarSolicitacao(
      CorridaFrete(
        id: 'corr_viagem_1',
        codigoExibicao: '#1002',
        tipo: TipoCorridaFrete.viagemPassageiro,
        solicitanteCpf: '11122233344',
        solicitanteNome: 'Passageiro Teste',
        origemEndereco: 'Praça Central',
        destinoEndereco: 'Terminal',
        distanciaKm: 5.0,
        valorProposto: 15.0,
        criadaEm: agora,
        atualizadaEm: agora,
      ),
    );
    expect(viagem.codigoConfirmacaoEntrega, isEmpty);

    // Solicitação antiga (> 12h) deve expirar ao listarAbertas
    final antiga = CorridaFrete(
      id: 'corr_antiga_1',
      codigoExibicao: '#0999',
      tipo: TipoCorridaFrete.freteAvulso,
      status: StatusCorridaFrete.aguardando,
      criadaEm: agora.subtract(const Duration(hours: 13)),
      atualizadaEm: agora.subtract(const Duration(hours: 13)),
    );
    await CorridasRepositorio.salvar(antiga);

    final abertas = await CorridasRepositorio.listarAbertas();
    expect(abertas.any((c) => c.id == 'corr_antiga_1'), isFalse);
    final antigaAtualizada = await CorridasRepositorio.buscarPorId('corr_antiga_1');
    expect(antigaAtualizada?.status, StatusCorridaFrete.cancelada);

    // Negociação -> Aceite -> Retirada -> Conclusão
    final lojaMotoboy = Loja(
      id: 'loja_moto_1',
      cpfDonoOriginal: '55566677788',
      nome: 'Motoboy João',
      cnpj: '',
      telefone: '',
      endereco: '',
      numero: '',
      email: '',
      categorias: 'Fretes e Viagens',
      tags: '',
      configuracaoMotorista: const ConfiguracaoMotorista(
        veiculos: [VeiculoMotorista(id: 'v1', modelo: 'CG 160')],
        veiculoAtivoId: 'v1',
      ),
    );

    final negociada = await DeliveryService.proporNovoValor(
      corrida: entrega,
      novoValor: 16.0,
      lojaMotorista: lojaMotoboy,
      motoristaCpf: '55566677788',
      motoristaNome: 'João',
    );
    expect(negociada.status, StatusCorridaFrete.negociando);
    expect(negociada.valorNegociado, 16.0);

    final aceita = await DeliveryService.responderNegociacao(
      corrida: negociada,
      aceitar: true,
    );
    expect(aceita.status, StatusCorridaFrete.coletando);
    expect(aceita.valorFinal, 16.0);

    final emRota = await DeliveryService.marcarRetirada(aceita);
    expect(emRota.status, StatusCorridaFrete.emRota);

    final concluida = await DeliveryService.concluirEntrega(emRota);
    expect(concluida.status, StatusCorridaFrete.concluida);
  });

  test('PdvProvider: apenas 1 perfil Fretes e Viagens online por vez e vínculo em PedidoLoja', () async {
    final pdv = PdvProvider();
    await pdv.entrarComCpf('12345678901');

    pdv.salvarLoja(
      nome: 'Moto 1',
      cnpj: '',
      telefone: '',
      endereco: 'Rua 1',
      numero: '1',
      email: '',
      categorias: 'Fretes e Viagens',
      tags: '',
      configuracaoMotorista: const ConfiguracaoMotorista(
        veiculos: [VeiculoMotorista(id: 'v1', modelo: 'Factor 150')],
        veiculoAtivoId: 'v1',
      ),
    );
    pdv.salvarLoja(
      nome: 'Carro 2',
      cnpj: '',
      telefone: '',
      endereco: 'Rua 2',
      numero: '2',
      email: '',
      categorias: 'Fretes e Viagens',
      tags: '',
      configuracaoMotorista: const ConfiguracaoMotorista(
        veiculos: [VeiculoMotorista(id: 'v2', tipo: TipoVeiculo.carro, modelo: 'Uno')],
        veiculoAtivoId: 'v2',
      ),
    );

    final l1 = pdv.lojas.firstWhere((l) => l.nome == 'Moto 1');
    final l2 = pdv.lojas.firstWhere((l) => l.nome == 'Carro 2');

    await pdv.atualizarConfiguracaoMotorista(
      l1.id,
      l1.configuracaoMotorista!.copyWith(online: true),
    );
    expect(pdv.buscarPorId(l1.id)?.configuracaoMotorista?.online, isTrue);

    await pdv.atualizarConfiguracaoMotorista(
      l2.id,
      l2.configuracaoMotorista!.copyWith(online: true),
    );
    expect(pdv.buscarPorId(l2.id)?.configuracaoMotorista?.online, isTrue);
    expect(pdv.buscarPorId(l1.id)?.configuracaoMotorista?.online, isFalse);
    expect(pdv.lojaFretesOnlineAtiva?.id, l2.id);

    // Teste de vínculo em PedidoLoja
    final pedido = PedidoLoja(
      id: 'ped_1',
      numero: 1,
      clienteNome: 'Maria',
      produtoNome: 'Pizza',
      dataHora: DateTime.now(),
      valor: 45.0,
      status: StatusPedido.aceito,
    );
    await pdv.adicionarOuAtualizarLoja(l1.copyWith(pedidosLoja: [pedido]));
    await pdv.vincularCorridaAoPedido(
      l1.id,
      'ped_1',
      corridaFreteId: 'corr_99',
      entregadorNome: 'João',
    );
    final pedAtualizado = pdv.buscarPorId(l1.id)!.pedidosLoja.first;
    expect(pedAtualizado.corridaFreteId, 'corr_99');
    expect(pedAtualizado.entregadorNome, 'João');
    expect(pedAtualizado.modalidadeEntrega, 'entrega');

    // Teste de Registrar Rota Externa (ex: Loja Providence como cliente da moto Berenice)
    const clienteProvidence = Cliente(
      id: 'cli_prov_1',
      nome: 'Loja Providence',
      endereco: 'Av. Principal',
      numero: '500',
      fretePadrao: 14.0,
    );
    await pdv.adicionarOuAtualizarLoja(
      pdv.buscarPorId(l1.id)!.copyWith(clientesLoja: [clienteProvidence]),
    );
    final rotaExt = await DeliveryService.registrarRotaExterna(
      pdv: pdv,
      lojaMotorista: pdv.buscarPorId(l1.id)!,
      motoristaCpf: '12345678901',
      motoristaNome: 'Motoboy',
      tipo: TipoCorridaFrete.freteAvulso,
      canalOrigem: 'Particular',
      clienteSelecionado: clienteProvidence,
      origemEndereco: 'Av. Principal, 500',
      destinoEndereco: 'Rua das Flores, 42',
      distanciaKm: 4.2,
      valor: 14.0,
      formaPagamento: 'À prazo',
    );
    expect(rotaExt.status, StatusCorridaFrete.concluida);
    final lojaPosExt = pdv.buscarPorId(l1.id)!;
    expect(
      lojaPosExt.pedidosLoja.any(
        (p) =>
            p.corridaFreteId == rotaExt.id &&
            p.clienteId == 'cli_prov_1' &&
            !p.quitado &&
            p.valor == 14.0,
      ),
      isTrue,
    );
    expect(
      lojaPosExt.acoes.any((a) => a.tipo == TipoAcao.novaVenda),
      isTrue,
    );
  });

  testWidgets('GestaoFretesView renderiza todos os blocos do motorista', (tester) async {
    late PdvProvider pdv;
    late AuthProvider auth;
    late Loja loja;

    await tester.runAsync(() async {
      pdv = PdvProvider();
      auth = AuthProvider();
      await pdv.entrarComCpf('12345678901');
      pdv.salvarLoja(
        nome: 'Entregas Rapidas',
        cnpj: '',
        telefone: '',
        endereco: 'Rua 1',
        numero: '10',
        email: '',
        categorias: 'Fretes e Viagens',
        tags: '',
        configuracaoMotorista: const ConfiguracaoMotorista(
          cnhNumero: '123456789',
          cnhValidade: '12/2030',
          veiculos: [VeiculoMotorista(id: 'v1', modelo: 'CG 160')],
          veiculoAtivoId: 'v1',
          valorPorKm: 3.0,
        ),
      );
      loja = pdv.lojas.last;
    });

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: pdv),
          ChangeNotifierProvider.value(value: auth),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: GestaoFretesView(
                theme: ThemeController.currentTheme.value,
                lojaId: loja.id,
                onMensagens: () {},
                temNovasMensagens: false,
                onRelatorios: () {},
                onFinanceiro: () {},
                onPerfilPublico: () {},
                onIrParaDados: () {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 200)));
    await tester.pump();

    expect(find.text('Rota atual'), findsOneWidget);
    expect(find.text('Registrar Rota'), findsOneWidget);
    expect(find.text('Relatórios'), findsOneWidget);
    expect(find.text('Mensagens'), findsOneWidget);
    expect(find.text('Ficar Online'), findsOneWidget);
    expect(find.text('Equipamento'), findsOneWidget);
    expect(find.text('Estou com bag de entregas'), findsOneWidget);
    expect(find.text('Carrego capacete extra (passageiros)'), findsOneWidget);
    expect(find.text('R\$ por Km'), findsOneWidget);
    expect(find.text('Taxa para Condomínios'), findsOneWidget);
    expect(find.text('Bairros Preferenciais'), findsOneWidget);
  });
}
