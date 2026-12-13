import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/utils/validadores_documentos_br.dart';
import 'package:nous/src/features/auth/models/usuario_nous.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/auth/views/widgets/ficha_usuario/bloco_documentos_posses_usuario.dart';
import 'package:nous/src/features/delivery/models/configuracao_motorista.dart';
import 'package:nous/src/features/delivery/models/corrida_frete.dart';
import 'package:nous/src/features/delivery/models/veiculo_motorista.dart';
import 'package:nous/src/features/delivery/services/corridas_repositorio.dart';
import 'package:nous/src/features/delivery/services/delivery_service.dart';
import 'package:nous/src/features/delivery/views/gestao_fretes_view.dart';
import 'package:nous/src/features/notificacoes/providers/notificacoes_provider.dart';
import 'package:nous/src/features/pdv/models/cliente.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/models/pedido_programado.dart';
import 'package:nous/src/features/pdv/models/registro_acao.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/services/lojas_service.dart';
import 'package:nous/src/features/pdv/views/financeiro_view.dart';
import 'package:nous/src/features/pdv/views/widgets/clientes/historico_compras_cliente_widget.dart';
import 'package:nous/src/features/pdv/views/widgets/clientes/pedidos_programados_cliente_widget.dart';
import 'package:nous/src/features/pdv/views/widgets/relatorios/pendencias_relatorio_widget.dart';
import 'package:nous/src/features/pdv/views/widgets/relatorios_dialog.dart';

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

    // Teste de conclusão pelo mapa gerando PedidoLoja sem duplicar
    final agoraMapa = DateTime.now().toUtc();
    final corridaMapa = await DeliveryService.criarSolicitacao(
      CorridaFrete(
        id: 'corr_mapa_1',
        codigoExibicao: '#2001',
        tipo: TipoCorridaFrete.entregaLoja,
        solicitanteCpf: '99988877766',
        solicitanteNome: 'Loja Providence',
        lojaSolicitanteId: 'loja_prov',
        lojaSolicitanteNome: 'Loja Providence',
        origemEndereco: 'Av. Principal, 500',
        destinoEndereco: 'Rua B, 10',
        distanciaKm: 2.5,
        valorProposto: 18.0,
        criadaEm: agoraMapa,
        atualizadaEm: agoraMapa,
      ),
    );
    final aceitaMapa = await DeliveryService.aceitarCorrida(
      corrida: corridaMapa,
      lojaMotorista: pdv.buscarPorId(l1.id)!,
      motoristaCpf: '12345678901',
      motoristaNome: 'Motoboy',
    );
    await DeliveryService.concluirEntrega(aceitaMapa, pdv: pdv);
    await DeliveryService.concluirEntrega(aceitaMapa, pdv: pdv);
    final pedidosDaCorrida = pdv
        .buscarPorId(l1.id)!
        .pedidosLoja
        .where((p) => p.corridaFreteId == aceitaMapa.id)
        .toList();
    expect(pedidosDaCorrida.length, 1);
    expect(pedidosDaCorrida.first.clienteId, 'cli_prov_1');
    expect(pedidosDaCorrida.first.valor, 18.0);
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

  testWidgets(
      'RelatoriosDialog em Fretes e Viagens exibe resumo, filtro À Prazo e quem está devendo',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    late PdvProvider pdv;
    late AuthProvider auth;
    late Loja loja;
    String? clienteAberto;

    await tester.runAsync(() async {
      pdv = PdvProvider();
      auth = AuthProvider();
      await pdv.entrarComCpf('12345678901');
      const clienteProvidence = Cliente(
        id: 'cli_prov_rel',
        nome: 'Loja Providence',
        endereco: 'Av. Principal',
        numero: '500',
      );
      pdv.salvarLoja(
        nome: 'Berenice',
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
        ),
      );
      final base = pdv.lojas.last.copyWith(clientesLoja: [clienteProvidence]);
      await pdv.adicionarOuAtualizarLoja(base);
      await DeliveryService.registrarRotaExterna(
        pdv: pdv,
        lojaMotorista: pdv.buscarPorId(base.id)!,
        motoristaCpf: '12345678901',
        motoristaNome: 'Motoboy',
        tipo: TipoCorridaFrete.freteAvulso,
        canalOrigem: 'Particular',
        clienteSelecionado: clienteProvidence,
        origemEndereco: 'Av. Principal, 500',
        destinoEndereco: 'Rua das Flores, 42',
        distanciaKm: 3.5,
        valor: 22.0,
        formaPagamento: 'À prazo',
      );
      loja = pdv.buscarPorId(base.id)!;
    });

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: pdv),
          ChangeNotifierProvider.value(value: auth),
        ],
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () {
                  RelatoriosDialog.mostrar(
                    context,
                    theme: ThemeController.currentTheme.value,
                    lojaId: loja.id,
                    pedidos: loja.pedidosLoja,
                    aoAbrirClientes: (id) => clienteAberto = id,
                  );
                },
                child: const Text('Abrir'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Abrir'));
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 250)));
    await tester.pump();

    expect(find.text('Resumo de Fretes e Viagens'), findsOneWidget);
    expect(find.text('Pendências'), findsOneWidget);
    expect(find.textContaining('Loja Providence'), findsWidgets);

    final filtroPrazo = find.text('À Prazo');
    await tester.ensureVisible(filtroPrazo);
    await tester.tap(filtroPrazo);
    await tester.pump();
    expect(find.text('Nenhuma rota encontrada.'), findsNothing);

    final cardCliente = find
        .descendant(
          of: find.byType(PendenciasRelatorioWidget),
          matching: find.textContaining('Loja Providence'),
        )
        .first;
    await tester.ensureVisible(cardCliente);
    await tester.tap(cardCliente);
    await tester.pump();
    expect(clienteAberto, 'cli_prov_rel');

    // Desmonta a árvore e drena timers pendentes (TextoRolante / sqflite)
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 11));
  });

  test('Validadores CNH Digital, CRV, Licenciamento e Documentos/Posses em UsuarioNous', () {
    // CNH brasileira válida pelo algoritmo oficial SENATRAN (02650806773)
    expect(ValidadoresDocumentosBr.validarCnh('02650806773'), isTrue);
    expect(ValidadoresDocumentosBr.validarCnh('02650806774'), isFalse);
    expect(ValidadoresDocumentosBr.validarCnh('11111111111'), isFalse);
    expect(ValidadoresDocumentosBr.validarCnh('12345'), isFalse);

    expect(ValidadoresDocumentosBr.validarCodigoSegurancaCrv('49182736450'), isTrue);
    expect(ValidadoresDocumentosBr.validarCodigoSegurancaCrv('22222222222'), isFalse);
    expect(ValidadoresDocumentosBr.validarRenavam('639884962'), isTrue);
    expect(ValidadoresDocumentosBr.validarRenavam('12345678901'), isFalse);
    expect(ValidadoresDocumentosBr.validarDataBr('31/12/2030'), isTrue);
    expect(ValidadoresDocumentosBr.validarDataBr('31/02/2030'), isFalse);
    expect(ValidadoresDocumentosBr.validarAnoExercicio('2025'), isTrue);

    const veiculo = VeiculoMotorista(
      id: 'v_crv',
      modelo: 'Factor 150',
      placa: 'ABC1D23',
      renavam: '00639884962',
      ultimoLicenciamento: '2025',
      numeroSegurancaCrv: '49182736450',
      proprietarioNome: 'João Silva',
      proprietarioCpfCnpj: '123.456.789-01',
    );
    final cfg = const ConfiguracaoMotorista(
      cnhNumero: '02650806730',
      cnhCategoria: 'AB',
      cnhValidade: '31/12/2030',
      cnhPrimeiraHabilitacao: '10/05/2018',
      cnhOrgaoEmissor: 'DETRAN/SP',
      veiculos: [veiculo],
    );
    final cfgRestaurada = ConfiguracaoMotorista.fromJson(cfg.toJson());
    expect(cfgRestaurada.cnhPrimeiraHabilitacao, '10/05/2018');
    expect(cfgRestaurada.cnhOrgaoEmissor, 'DETRAN/SP');
    expect(cfgRestaurada.veiculos.first.ultimoLicenciamento, '2025');
    expect(cfgRestaurada.veiculos.first.numeroSegurancaCrv, '49182736450');
    expect(cfgRestaurada.veiculos.first.proprietarioNome, 'João Silva');
    expect(
      cfgRestaurada.veiculos.first.proprietarioCpfCnpj,
      '123.456.789-01',
    );

    final pub = cfgRestaurada.toVisaoPublica();
    expect(pub.cnhNumero, isEmpty);
    expect(pub.cnhPrimeiraHabilitacao, isEmpty);
    expect(pub.veiculos.first.numeroSegurancaCrv, isEmpty);
    expect(pub.veiculos.first.ultimoLicenciamento, isEmpty);
    expect(pub.veiculos.first.proprietarioNome, isEmpty);
    expect(pub.veiculos.first.proprietarioCpfCnpj, isEmpty);

    const u = UsuarioNous(
      cpf: '12345678901',
      nome: 'João Silva',
      dataNascimento: '01/01/1990',
      possesExtras: ['Imóvel Próprio'],
      documentosExtras: ['RG 12.345.678-9'],
    );
    final uRest = UsuarioNous.fromJson(u.toJson());
    expect(uRest.possesExtras, ['Imóvel Próprio']);
    expect(uRest.documentosExtras, ['RG 12.345.678-9']);
  });

  test('excluirPedidoHistorico remove rota à prazo e faz soft-delete da corrida',
      () async {
    final pdv = PdvProvider();
    await pdv.entrarComCpf('12345678901');
    const cliente = Cliente(id: 'cli_exc_1', nome: 'Loja Providence');
    pdv.salvarLoja(
      nome: 'Berenice Excl',
      cnpj: '',
      telefone: '',
      endereco: 'Rua 1',
      numero: '10',
      email: '',
      categorias: 'Fretes e Viagens',
      tags: '',
      configuracaoMotorista: const ConfiguracaoMotorista(),
    );
    final loja = pdv.lojas.last.copyWith(clientesLoja: [cliente]);
    await pdv.adicionarOuAtualizarLoja(loja);

    final rota = await DeliveryService.registrarRotaExterna(
      pdv: pdv,
      lojaMotorista: pdv.buscarPorId(loja.id)!,
      motoristaCpf: '12345678901',
      motoristaNome: 'Motoboy',
      tipo: TipoCorridaFrete.freteAvulso,
      canalOrigem: 'Particular',
      clienteSelecionado: cliente,
      valor: 30.0,
      formaPagamento: 'À Prazo',
      gastoValor: 8.50,
      gastoCategoria: 'Combustível',
      gastoDescricao: 'Gasolina',
    );
    final lojaAposRota = pdv.buscarPorId(loja.id)!;
    expect(lojaAposRota.gastosDiarios.length, 1);
    expect(lojaAposRota.gastosDiarios.first.valor, 8.50);
    expect(
      lojaAposRota.gastosDiarios.first.descricao,
      contains('Combustível • Gasolina'),
    );

    // Verifica persistência SQLite dedicada em gastos_diarios_loja
    final gastosBanco = await LojasService.carregarGastosDiariosPaginados(
      lojaId: loja.id,
    );
    expect(gastosBanco.length, 1);
    expect(gastosBanco.first.valor, 8.50);

    final pedidoRota = lojaAposRota.pedidosLoja
        .firstWhere((p) => p.corridaFreteId == rota.id);

    await pdv.excluirPedidoHistorico(loja.id, pedidoRota);

    final lojaPos = pdv.buscarPorId(loja.id)!;
    expect(lojaPos.pedidosLoja.any((p) => p.id == pedidoRota.id), isFalse);
    expect(
      lojaPos.acoes.any((a) => a.tipo == TipoAcao.pedidoExcluido),
      isTrue,
    );
    final corridaPos = await CorridasRepositorio.buscarPorId(rota.id);
    expect(corridaPos, isNull);
  });

  test('PedidoProgramado de serviço Fretes e Viagens converte corretamente para PedidoLoja',
      () {
    final prog = PedidoProgramado.novo(
      lojaId: 'loja_fretes_1',
      clienteId: 'cli_prov',
      clienteNome: 'Loja Providence',
      clienteEndereco: 'Rua Destino, 100',
      itens: const [
        ItemVendido(
          itemId: 'srv_fretes_entrega',
          nomeItem: 'Entrega de Itens • Rua Destino, 100',
          precoItem: 25.0,
          quantidade: 1,
          observacao: 'Origem: Av. Principal, 500 | Destino: Rua Destino, 100 | 4.0 km',
        ),
      ],
      valorTotal: 25.0,
      formaPagamento: 'À Prazo',
      horario: '14:30',
      observacao: 'Levar máquina de cartão',
    );
    final pedido = prog.toPedidoLoja(numero: 12);
    expect(pedido.modalidadeEntrega, 'entrega');
    expect(pedido.enderecoEntrega, 'Rua Destino, 100');
    expect(pedido.frete, 25.0);
    expect(pedido.valor, 25.0);
    expect(pedido.formaPagamento, 'À Prazo');
    expect(pedido.comentario, isEmpty);
    expect(pedido.itens.first.observacao, contains('Levar máquina de cartão'));
  });

  testWidgets(
      'Clientes, Financeiro e Identidade adaptados para Fretes e Viagens renderizam sem erros',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    late PdvProvider pdv;
    late AuthProvider auth;
    late Loja loja;
    const cliente = Cliente(id: 'cli_ui_1', nome: 'Loja Providence');

    await tester.runAsync(() async {
      pdv = PdvProvider();
      auth = AuthProvider();
      await pdv.entrarComCpf('12345678901');
      pdv.salvarLoja(
        nome: 'Berenice UI',
        cnpj: '',
        telefone: '',
        endereco: 'Rua 1',
        numero: '10',
        email: '',
        categorias: 'Fretes e Viagens',
        tags: '',
        configuracaoMotorista: const ConfiguracaoMotorista(
          cnhNumero: '02650806773',
          cnhCategoria: 'AB',
          cnhValidade: '31/12/2030',
          veiculos: [
            VeiculoMotorista(
              id: 'v_ui_1',
              modelo: 'Factor 150',
              ano: '2023',
              placa: 'ABC1D23',
            ),
          ],
          veiculoAtivoId: 'v_ui_1',
        ),
      );
      final base = pdv.lojas.last.copyWith(clientesLoja: [cliente]);
      await pdv.adicionarOuAtualizarLoja(base);
      await DeliveryService.registrarRotaExterna(
        pdv: pdv,
        lojaMotorista: pdv.buscarPorId(base.id)!,
        motoristaCpf: '12345678901',
        motoristaNome: 'Motoboy',
        tipo: TipoCorridaFrete.freteAvulso,
        canalOrigem: 'Particular',
        clienteSelecionado: cliente,
        valor: 40.0,
        formaPagamento: 'Pix',
        gastoValor: 10.0,
        gastoCategoria: 'Combustível',
      );
      loja = pdv.buscarPorId(base.id)!;
    });

    final theme = ThemeController.currentTheme.value;
    const usuario = UsuarioNous(
      cpf: '12345678901',
      nome: 'Motoboy Teste',
      dataNascimento: '01/01/1990',
      possesExtras: ['Baú Térmico'],
      documentosExtras: ['RG 123456'],
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: pdv),
          ChangeNotifierProvider.value(value: auth),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  PedidosProgramadosClienteWidget(
                    theme: theme,
                    lojaId: loja.id,
                    cliente: cliente,
                  ),
                  HistoricoComprasClienteWidget(
                    theme: theme,
                    lojaId: loja.id,
                    cliente: cliente,
                    historico: loja.pedidosLoja,
                  ),
                  BlocoDocumentosPossesUsuario(
                    theme: theme,
                    usuario: usuario,
                    ehProprioUsuario: true,
                    ocultarDados: false,
                    lojasDoUsuario: [loja],
                    decoracao: BoxDecoration(
                      border: Border.all(color: theme.borderColor),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 200)));
    await tester.pump();

    expect(find.text('Serviços Programados'), findsOneWidget);
    expect(find.text('Programar um Serviço'), findsOneWidget);
    expect(find.text('Histórico de Serviços'), findsOneWidget);
    expect(find.text('Documentos e Posses'), findsOneWidget);
    expect(find.textContaining('Factor 150'), findsOneWidget);
    expect(find.textContaining('Baú Térmico'), findsOneWidget);

    // FinanceiroView contextualizado
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: pdv),
          ChangeNotifierProvider.value(value: auth),
          ChangeNotifierProvider(create: (_) => NotificacoesProvider()),
        ],
        child: MaterialApp(
          home: FinanceiroView(
            lojaId: loja.id,
            pedidos: loja.pedidosLoja,
          ),
        ),
      ),
    );
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 250)));
    await tester.pump();

    expect(find.text('Rotas Hoje'), findsOneWidget);
    expect(find.text('Média por Rota'), findsOneWidget);
    expect(find.text('Gastos Operacionais'), findsOneWidget);
    expect(find.text('Rotas e Serviços do período'), findsOneWidget);
    expect(find.text('Saídas (estoque)'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 11));
  });
}
