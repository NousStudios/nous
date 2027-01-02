import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:nous/src/core/services/assinatura_http_helper.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/core/services/criptografia_service.dart';
import 'package:nous/src/core/services/preferencias_soberanas_service.dart';
import 'package:nous/src/features/auth/models/usuario_nous.dart';
import 'package:nous/src/features/auth/services/contas_nous_service.dart';
import 'package:nous/src/features/banco/models/transacao_pagamento.dart';
import 'package:nous/src/features/banco/services/carteira_ledger_service.dart';
import 'package:nous/src/features/pdv/models/grupo_componentes_loja.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/services/loja/consolidador/consolidador_pedidos_e_turnos.dart';
import 'package:nous/src/features/pdv/services/loja/consolidador_loja_local.dart';
import 'package:nous/src/features/pdv/services/outbox_pdv_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory dirTemp;
  const channelPath = MethodChannel('plugins.flutter.io/path_provider');

  setUpAll(() async {
    HttpOverrides.global = null;
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    dirTemp = await Directory.systemTemp.createTemp('nous_audit_v1226_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channelPath, (call) async => dirTemp.path);
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    AssinaturaHttpHelper.limparNoncesParaTestes();
    final dbPath = p.join(dirTemp.path, 'Nous', 'nous.db');
    final dbFile = File(dbPath);
    if (await dbFile.exists()) {
      try {
        await (await BancoDadosService.db).close();
      } catch (_) {}
      BancoDadosService.resetDbInstanciaParaTestes();
      try {
        await dbFile.delete();
      } catch (_) {}
    } else {
      BancoDadosService.resetDbInstanciaParaTestes();
    }
    await BancoDadosService.inicializar();
  });

  tearDownAll(() async {
    try {
      await (await BancoDadosService.db).close();
    } catch (_) {}
    BancoDadosService.resetDbInstanciaParaTestes();
    if (await dirTemp.exists()) {
      await dirTemp.delete(recursive: true);
    }
  });

  test('AssinaturaHttpHelper cobre query string, cpfEsperado e janela de tempo', () async {
    const cpfA = '52998224725';
    const cpfB = '11144477735';
    final pubA = await CriptografiaService.obterOuGerarChavePublica(cpfA);
    await ContasNousService.salvar(
      UsuarioNous(
        cpf: cpfA,
        nome: 'Alice',
        dataNascimento: '',
        chavePublica: pubA,
      ),
    );

    final servidor = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => servidor.close(force: true));

    final resultados = <ResultadoAuthHttp>[];
    servidor.listen((req) async {
      final cpfEsp = req.uri.queryParameters['cpfEsperado'];
      final res = await AssinaturaHttpHelper.verificarRequisicao(
        req,
        exigirAssinatura: true,
        exigirChavePublica: true,
        cpfEsperado: cpfEsp,
      );
      resultados.add(res);
      req.response.statusCode = res.autorizado ? 200 : res.statusErro;
      await req.response.close();
    });

    final client = HttpClient();
    addTearDown(() => client.close(force: true));

    // 1. Requisição GET válida
    final reqOk = await client.getUrl(
      Uri.parse('http://127.0.0.1:${servidor.port}/api/loja?lojaId=A'),
    );
    await AssinaturaHttpHelper.assinarRequisicao(reqOk, cpf: cpfA);
    await (await reqOk.close()).drain<void>();
    expect(resultados.last.autorizado, isTrue);

    // 2. Divergência de cpfEsperado -> 403
    final reqCpfErrado = await client.getUrl(
      Uri.parse(
        'http://127.0.0.1:${servidor.port}/api/loja?cpfEsperado=$cpfB',
      ),
    );
    await AssinaturaHttpHelper.assinarRequisicao(reqCpfErrado, cpf: cpfA);
    await (await reqCpfErrado.close()).drain<void>();
    expect(resultados.last.autorizado, isFalse);
    expect(resultados.last.statusErro, HttpStatus.forbidden);

    // 3. Timestamp futuro (> +5 min) -> rejeitado
    final reqFuturo = await client.getUrl(
      Uri.parse('http://127.0.0.1:${servidor.port}/api/loja'),
    );
    reqFuturo.headers.set(AssinaturaHttpHelper.headerCpf, cpfA);
    reqFuturo.headers.set(AssinaturaHttpHelper.headerAssinatura, 'deadbeef');
    reqFuturo.headers.set(
      AssinaturaHttpHelper.headerAssinadoEm,
      DateTime.now().toUtc().add(const Duration(minutes: 15)).toIso8601String(),
    );
    reqFuturo.headers.set(AssinaturaHttpHelper.headerNonce, 'n_futuro');
    await (await reqFuturo.close()).drain<void>();
    expect(resultados.last.autorizado, isFalse);

    // 4. Timestamp expirado (> 30 min) -> rejeitado
    final reqExpirado = await client.getUrl(
      Uri.parse('http://127.0.0.1:${servidor.port}/api/loja'),
    );
    reqExpirado.headers.set(AssinaturaHttpHelper.headerCpf, cpfA);
    reqExpirado.headers.set(AssinaturaHttpHelper.headerAssinatura, 'deadbeef');
    reqExpirado.headers.set(
      AssinaturaHttpHelper.headerAssinadoEm,
      DateTime.now()
          .toUtc()
          .subtract(const Duration(minutes: 45))
          .toIso8601String(),
    );
    reqExpirado.headers.set(AssinaturaHttpHelper.headerNonce, 'n_exp');
    await (await reqExpirado.close()).drain<void>();
    expect(resultados.last.autorizado, isFalse);

    // 5. Cabeçalhos parciais -> rejeitado
    final reqParcial = await client.getUrl(
      Uri.parse('http://127.0.0.1:${servidor.port}/api/loja'),
    );
    reqParcial.headers.set(AssinaturaHttpHelper.headerCpf, cpfA);
    reqParcial.headers.set(AssinaturaHttpHelper.headerNonce, 'n_parcial');
    await (await reqParcial.close()).drain<void>();
    expect(resultados.last.autorizado, isFalse);
  });

  test('UsuarioNous.toJsonPublico omite foto privada quando fotoPublica esta vazia', () {
    final u = UsuarioNous(
      cpf: '52998224725',
      nome: 'Maria Civil',
      dataNascimento: '01/01/1990',
      foto: 'imagens/foto_privada_documento.jpg',
      fotoPublica: '',
    );
    final pub = u.toJsonPublico();
    expect(pub['foto'], '');
  });

  test('ConsolidadorLojaLocal preserva gruposComponentesLoja e LWW em comanda', () {
    const grupoLocal = GrupoComponentesLoja(
      id: 'grp_adicionais',
      nome: 'Adicionais',
      itemIds: [],
    );
    final lojaLocal = Loja(
      id: 'loja_1',
      nome: 'Loja 1',
      logo: '',
      categorias: 'Restaurante',
      tags: '',
      cnpj: '',
      email: '',
      telefone: '',
      endereco: '',
      numero: '',
      gruposComponentesLoja: const [grupoLocal],
    );
    final lojaNova = Loja(
      id: 'loja_1',
      nome: 'Loja 1 Atualizada',
      logo: '',
      categorias: 'Restaurante',
      tags: '',
      cnpj: '',
      email: '',
      telefone: '',
      endereco: '',
      numero: '',
      dadosAtualizadosEm: DateTime.now().toUtc().add(const Duration(minutes: 1)),
    );
    final consolidada = ConsolidadorLojaLocal.consolidar(
      lojaNova,
      lojaLocal,
      manterItensAusentes: true,
      mesclarColecoesRemotas: true,
    );
    expect(
      consolidada.gruposComponentesLoja.map((g) => g.id),
      contains('grp_adicionais'),
    );

    final base = PedidoLoja(
      id: 'ped_1',
      numero: 1,
      lojaId: 'loja_1',
      clienteNome: 'Cliente',
      produtoNome: 'Prato Teste',
      valor: 10,
      formaPagamento: 'Pix',
      dataHora: DateTime(2026, 12, 31, 12),
      comanda: 'COM-10',
      atualizadaEm: DateTime(2026, 12, 31, 12),
      itens: const [],
    );
    final maisNovoSemComanda = base.copyWith(
      comanda: '',
      atualizadaEm: DateTime(2026, 12, 31, 12, 5),
    );
    final mesclado = ConsolidadorPedidosETurnos.mesclarDoisPedidos(
      base,
      maisNovoSemComanda,
    );
    expect(mesclado.comanda, '');
  });

  test('OutboxPdvService nao entrega eventos sem cpfOrigem ou de outro CPF', () async {
    await OutboxPdvService.enfileirarEvento(
      id: 'evt_sem_cpf',
      entidadeTipo: 'pedido',
      entidadeId: 'p1',
      lojaId: 'l1',
      tipoEvento: 'pedido_atualizado',
      payload: {'id': 'p1'},
    );
    await OutboxPdvService.enfileirarEvento(
      id: 'evt_cpf_a',
      entidadeTipo: 'pedido',
      entidadeId: 'p2',
      lojaId: 'l1',
      tipoEvento: 'pedido_atualizado',
      payload: {'id': 'p2'},
      cpfOrigem: '52998224725',
    );
    final pendentesB = await OutboxPdvService.listarPendentes(
      cpfOrigem: '11144477735',
    );
    expect(pendentesB, isEmpty);
    final pendentesA = await OutboxPdvService.listarPendentes(
      cpfOrigem: '52998224725',
    );
    expect(pendentesA.map((e) => e['id']), ['evt_cpf_a']);
  });

  test('CarteiraLedgerService.estornarTransacao bloqueia estorno acima do liquido', () async {
    const cpf = '52998224725';
    final agora = DateTime.now().toUtc();
    await CarteiraLedgerService.salvarTransacao(
      TransacaoPagamento(
        id: 'tx_1',
        checkoutId: 'chk_1',
        cpfPagador: cpf,
        metodo: MetodoPagamentoCheckout.carteiraNous,
        status: StatusTransacaoPagamento.confirmado,
        valorCentavos: 1000,
        chaveIdempotencia: 'k_tx_1',
        criadaEm: agora,
        atualizadaEm: agora,
      ),
    );
    final r1 = await CarteiraLedgerService.estornarTransacao(
      transacaoId: 'tx_1',
      valorEstornoCentavos: 700,
      chaveIdempotencia: 'k_est_1',
    );
    expect(r1.sucesso, isTrue);
    final r2 = await CarteiraLedgerService.estornarTransacao(
      transacaoId: 'tx_1',
      valorEstornoCentavos: 400,
      chaveIdempotencia: 'k_est_2',
    );
    expect(r2.sucesso, isFalse);
    final txAtualizada = await CarteiraLedgerService.buscarTransacaoPorId('tx_1');
    expect(txAtualizada?.valorEstornadoCentavos, 700);
    expect(txAtualizada?.status, StatusTransacaoPagamento.estornadoParcial);
  });

  test('PreferenciasSoberanasService espelha string simples sem erro de JSON', () async {
    await PreferenciasSoberanasService.mesclarRemotas([
      {
        'chave': 'pref_tema_52998224725',
        'valor': 'claro',
        'atualizada_em': DateTime.now().toIso8601String(),
      },
    ]);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('pref_tema_52998224725'), 'claro');
    expect(
      jsonEncode(await PreferenciasSoberanasService.obterTexto('pref_tema_52998224725')),
      '"claro"',
    );
  });
}
