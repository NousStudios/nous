import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nous/src/core/services/assinatura_http_helper.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/core/services/criptografia_service.dart';
import 'package:nous/src/core/services/preferencias_soberanas_service.dart';
import 'package:nous/src/features/auth/models/usuario_nous.dart';
import 'package:nous/src/features/auth/services/contas_nous_service.dart';
import 'package:nous/src/features/autogestao/saude/models/consulta_saude.dart';
import 'package:nous/src/features/autogestao/saude/services/saude_service.dart';
import 'package:nous/src/features/banco/services/banco_moedas_service.dart';
import 'package:nous/src/features/busca/controllers/helpers/busca_mapa_historico_helper.dart';
import 'package:nous/src/features/chat/models/filtro_chat_personalizado.dart';
import 'package:nous/src/features/chat/services/chat_conversas_hidratador_service.dart';
import 'package:nous/src/features/chat/services/chat_recursos_extras_service.dart';
import 'package:nous/src/features/chat/services/chat_repositorio_sqlite.dart';
import 'package:nous/src/features/chat/services/helpers/chat_identidade_helper.dart';
import 'package:nous/src/features/compras/services/carrinho_compras_service.dart';
import 'package:nous/src/features/delivery/models/corrida_frete.dart';
import 'package:nous/src/features/delivery/services/corridas_repositorio.dart';
import 'package:nous/src/features/pdv/models/item_loja.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/membro_loja.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/services/compras_usuario_service.dart';
import 'package:nous/src/features/pdv/services/lojas_service.dart';
import 'package:nous/src/features/pdv/services/outbox_pdv_service.dart';
import 'package:nous/src/features/timeline/models/notificacao_social.dart';
import 'package:nous/src/features/timeline/models/publicacao_social.dart';
import 'package:nous/src/features/timeline/models/salvos_denuncia_social.dart';
import 'package:nous/src/features/timeline/services/leitor_pdf_rsvp_service.dart';
import 'package:nous/src/features/timeline/services/outbox_midia_service.dart';
import 'package:nous/src/features/timeline/services/timeline_repositorio_sqlite.dart';
import 'package:nous/src/features/timeline/services/timeline_sync_repositorio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const cpfA = '52998224725';
  const cpfB = '11144477735';
  const lojaId = 'loja_iso_teste_1';
  late Directory tempDir;

  setUpAll(() async {
    HttpOverrides.global = null;
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    tempDir = Directory.systemTemp.createTempSync('nous_isolamento_cpf_test_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (MethodCall call) async => tempDir.path,
    );
    SharedPreferences.setMockInitialValues({});
    BancoDadosService.resetDbInstanciaParaTestes();
    final db = await BancoDadosService.db;
    await TimelineRepositorioSqlite.garantirTabelas(db);
    await ChatRepositorioSqlite.obterDb();
  });

  tearDownAll(() async {
    ChatIdentidadeHelper.resetarSessaoParaTestes();
    try {
      await (await BancoDadosService.db).close();
    } catch (_) {}
    BancoDadosService.resetDbInstanciaParaTestes();
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  test('Carrinho isola itens entre Conta A, Conta B, visitante e ignora chave legada', () async {
    final loja = Loja(
      id: lojaId,
      cpfDonoOriginal: cpfA,
      nome: 'Loja Isolada',
      cnpj: '12345678000190',
      telefone: '11999990000',
      endereco: 'Rua A',
      numero: '10',
      email: 'a@nous.local',
      categorias: 'Geral',
      tags: 'geral',
      itensLoja: const [
        ItemLoja(id: 'item_cafe', nome: 'Café Especial', preco: '15,00'),
      ],
      membros: [
        MembroLoja(
          cpf: cpfA,
          nome: 'Pessoa A',
          papel: PapelMembro.dono,
          desde: DateTime(2026, 1, 1),
        ),
      ],
    );
    await LojasService.salvar(cpfA, [loja]);

    // Chave legada sem CPF não deve aparecer em nenhuma conta
    await PreferenciasSoberanasService.salvarTexto(
      'vitrine_carrinho_pendente_$lojaId',
      jsonEncode([
        const ItemVendido(
          itemId: 'item_legado',
          nomeItem: 'Item Legado',
          precoItem: 50,
          quantidade: 1,
        ).toJson(),
      ]),
    );

    final pdvA = PdvProvider();
    await pdvA.entrarComCpf(cpfA);
    await CarrinhoComprasService.adicionarProduto(
      pdv: pdvA,
      loja: loja,
      item: loja.itensLoja.first,
      cpfUsuario: cpfA,
      quantidade: 2,
    );
    expect(CarrinhoComprasService.totalItensNoCarrinho.value, 2);

    // Troca para Conta B (nova conta)
    CarrinhoComprasService.resetarEstadoEmMemoria();
    final pdvB = PdvProvider();
    await pdvB.entrarComCpf(cpfB);
    final carrinhosB = await ComprasUsuarioService.carregarCarrinhosPendentes(
      pdvB,
      cpfUsuario: cpfB,
    );
    expect(carrinhosB, isEmpty);
    await CarrinhoComprasService.sincronizarContagemTotal(pdvB, cpfUsuario: cpfB);
    expect(CarrinhoComprasService.totalItensNoCarrinho.value, 0);

    // Visitante também não vê o carrinho de A nem o legado
    final carrinhosVisitante =
        await ComprasUsuarioService.carregarCarrinhosPendentes(
      pdvB,
      cpfUsuario: null,
    );
    expect(carrinhosVisitante, isEmpty);

    // Conta A ainda vê apenas seus próprios itens
    final carrinhosA = await ComprasUsuarioService.carregarCarrinhosPendentes(
      pdvA,
      cpfUsuario: cpfA,
    );
    expect(carrinhosA, hasLength(1));
    expect(carrinhosA.first.itens.single.itemId, 'item_cafe');
    expect(carrinhosA.first.quantidadeTotal, 2);

    pdvA.dispose();
    pdvB.dispose();
  });

  test('TimelineSyncRepositorio filtra publicações somenteSeguidores, listas privadas, denúncias e notificações', () async {
    final agora = DateTime(2026, 12, 31, 12);
    await TimelineRepositorioSqlite.salvarPublicacao(
      PublicacaoSocial(
        id: 'pub_publica_iso',
        autorCpf: cpfA,
        autorNome: 'A',
        tipo: TipoFeedSocial.fotos,
        somenteSeguidores: false,
        criadaEm: agora,
        atualizadaEm: agora,
      ),
    );
    await TimelineRepositorioSqlite.salvarPublicacao(
      PublicacaoSocial(
        id: 'pub_privada_iso',
        autorCpf: cpfA,
        autorNome: 'A',
        tipo: TipoFeedSocial.fotos,
        somenteSeguidores: true,
        criadaEm: agora,
        atualizadaEm: agora,
      ),
    );
    await TimelineRepositorioSqlite.salvarListaSalvos(
      ListaSalvosSocial(
        id: 'lista_priv_a',
        donoCpf: cpfA,
        nome: 'Privada A',
        visibilidade: VisibilidadeListaSalvos.privada,
        criadaEm: agora,
      ),
    );
    await TimelineRepositorioSqlite.salvarItemSalvo(
      ItemSalvoSocial(
        id: 'item_salvo_priv_a',
        listaId: 'lista_priv_a',
        usuarioCpf: cpfA,
        publicacaoId: 'pub_publica_iso',
        salvoEm: agora,
      ),
    );
    await TimelineRepositorioSqlite.salvarDenuncia(
      DenunciaSocial(
        id: 'den_a',
        denuncianteCpf: cpfA,
        denuncianteNome: 'A',
        alvoCpf: '99988877766',
        alvoNome: 'Terceiro',
        motivo: 'Spam',
        criadaEm: agora,
      ),
    );
    await TimelineRepositorioSqlite.salvarNotificacaoSocial(
      NotificacaoSocial(
        id: 'notif_a',
        destinatarioCpf: cpfA,
        autorCpf: '99988877766',
        autorNome: 'Terceiro',
        tipo: TipoNotificacaoSocial.mencao,
        resumo: 'Privado de A',
        criadaEm: agora,
      ),
    );

    final snapParaB = await TimelineSyncRepositorio.exportarSnapshotSocial(
      cpfDestinatario: cpfB,
      filtrarPrivacidadeParaDestinatario: true,
    );
    final pubIdsB = (snapParaB['publicacoes'] as List)
        .map((e) => (e as Map)['id'])
        .toSet();
    expect(pubIdsB, contains('pub_publica_iso'));
    expect(pubIdsB, isNot(contains('pub_privada_iso')));
    expect(
      (snapParaB['listasSalvos'] as List)
          .where((e) => (e as Map)['id'] == 'lista_priv_a'),
      isEmpty,
    );
    expect(
      (snapParaB['itensSalvos'] as List)
          .where((e) => (e as Map)['id'] == 'item_salvo_priv_a'),
      isEmpty,
    );
    expect(
      (snapParaB['denuncias'] as List)
          .where((e) => (e as Map)['id'] == 'den_a'),
      isEmpty,
    );
    expect(
      (snapParaB['notificacoes'] as List)
          .where((e) => (e as Map)['id'] == 'notif_a'),
      isEmpty,
    );

    // O próprio CPF A recebe tudo
    final snapParaA = await TimelineSyncRepositorio.exportarSnapshotSocial(
      cpfDestinatario: cpfA,
      filtrarPrivacidadeParaDestinatario: true,
    );
    final pubIdsA = (snapParaA['publicacoes'] as List)
        .map((e) => (e as Map)['id'])
        .toSet();
    expect(pubIdsA, containsAll(['pub_publica_iso', 'pub_privada_iso']));
    expect(
      (snapParaA['listasSalvos'] as List)
          .any((e) => (e as Map)['id'] == 'lista_priv_a'),
      isTrue,
    );
    expect(
      (snapParaA['notificacoes'] as List)
          .any((e) => (e as Map)['id'] == 'notif_a'),
      isTrue,
    );
  });

  test('Chat isola grupos privados, badge de não lidas, filtros e visitante', () async {
    final db = await ChatRepositorioSqlite.obterDb();
    await db.insert('conversas_chat', {
      'id': 'grupo_privado_a',
      'titulo': 'Grupo Só A',
      'identificador': 'grupo_privado_a',
      'participantes_json': jsonEncode([cpfA]),
      'eh_grupo': 1,
      'arquivada': 0,
      'fixada': 0,
      'criado_em': DateTime(2026, 12, 31).toIso8601String(),
    });
    await db.insert('mensagens_chat', {
      'id': 'msg_grupo_a_1',
      'conversa_id': 'grupo_privado_a',
      'remetente_id': '99988877766',
      'remetente_nome': 'Outro',
      'destinatario_id': '',
      'texto': 'Segredo do grupo',
      'tipo': 'texto',
      'data_hora': DateTime(2026, 12, 31).toIso8601String(),
      'lida': 0,
      'excluido': 0,
    });

    final convsB = await ChatConversasHidratadorService.obterTodasConversas(
      cpfUsuario: cpfB,
      obterTitulosCustomizados: ([_]) async => {},
    );
    expect(convsB.any((c) => c.id == 'grupo_privado_a'), isFalse);

    final convsVisitante =
        await ChatConversasHidratadorService.obterTodasConversas(
      cpfUsuario: '',
      obterTitulosCustomizados: ([_]) async => {},
    );
    expect(convsVisitante, isEmpty);

    expect(
      await ChatRepositorioSqlite.temMensagensNaoLidasNoUsuario(cpfB, null),
      isFalse,
    );

    await ChatRecursosExtrasService.salvarFiltro(
      FiltroChatPersonalizado(
        id: 'filtro_a',
        nome: 'VIP A',
        conversasIds: const ['grupo_privado_a'],
        criadoEm: DateTime(2026, 12, 31),
      ),
      donoCpf: cpfA,
    );
    expect(
      await ChatRecursosExtrasService.listarFiltros(donoCpf: cpfB),
      isEmpty,
    );
    expect(
      await ChatRecursosExtrasService.listarFiltros(donoCpf: cpfA),
      hasLength(1),
    );
  });

  test('Outbox PDV e Outbox Mídia isolam pendências por CPF de origem', () async {
    await OutboxPdvService.enfileirarEvento(
      id: 'evt_pdv_a',
      entidadeTipo: 'pedido',
      entidadeId: 'p1',
      lojaId: lojaId,
      tipoEvento: 'pedido_atualizado',
      payload: {'id': 'p1'},
      cpfOrigem: cpfA,
    );
    final pendB = await OutboxPdvService.listarPendentes(cpfOrigem: cpfB);
    expect(pendB.any((e) => e['id'] == 'evt_pdv_a'), isFalse);
    final pendA = await OutboxPdvService.listarPendentes(cpfOrigem: cpfA);
    expect(pendA.any((e) => e['id'] == 'evt_pdv_a'), isTrue);

    final arq = File('${tempDir.path}/midia_a.jpg')..writeAsBytesSync([1, 2, 3]);
    await OutboxMidiaService.enfileirar(
      entidadeTipo: 'publicacao',
      entidadeId: 'pub_m_a',
      caminhoLocal: arq.path,
      autorCpf: cpfA,
    );
    final server = await HttpServer.bind('127.0.0.1', 0);
    addTearDown(() => server.close(force: true));
    server.listen((req) async {
      await req.drain<void>();
      req.response
        ..statusCode = HttpStatus.ok
        ..write(jsonEncode({'caminho': 'midias/ok.jpg'}));
      await req.response.close();
    });
    final enviadasB = await OutboxMidiaService.drenarFila(
      ip: '127.0.0.1',
      porta: server.port,
      cpfLogado: cpfB,
    );
    expect(enviadasB, 0);
  });

  test('Delivery, Saúde E2EE, PDF RSVP, BancoMoedas e Identidade não vazam entre contas', () async {
    final agora = DateTime(2026, 12, 31, 10).toUtc();
    await CorridasRepositorio.salvar(
      CorridaFrete(
        id: 'corrida_priv_a',
        solicitanteCpf: cpfA,
        solicitanteNome: 'A',
        motoristaCpf: '99988877766',
        motoristaNome: 'Motorista',
        origemEndereco: 'Rua A',
        origemLat: -23.5,
        origemLng: -46.6,
        destinoEndereco: 'Rua B',
        destinoLat: -23.51,
        destinoLng: -46.61,
        distanciaKm: 2,
        valorProposto: 15,
        status: StatusCorridaFrete.concluida,
        criadaEm: agora,
        atualizadaEm: agora,
      ),
    );
    final syncB = await CorridasRepositorio.listarParaSync(
      cpfDestinatario: cpfB,
      filtrarParaDestinatario: true,
    );
    expect(syncB.any((c) => c.id == 'corrida_priv_a'), isFalse);

    // Saúde: listarConsultasBrutasDoUsuario preserva ciphertext E2EE
    final pubA = await CriptografiaService.obterOuGerarChaveTroca(cpfA);
    final pubB = await CriptografiaService.obterOuGerarChaveTroca(cpfB);
    await ContasNousService.salvar(
      UsuarioNous(
        cpf: cpfA,
        nome: 'Dra A',
        dataNascimento: '1985-01-01',
        chaveTrocaPublica: pubA,
      ),
    );
    await ContasNousService.salvar(
      UsuarioNous(
        cpf: cpfB,
        nome: 'Paciente B',
        dataNascimento: '1992-01-01',
        chaveTrocaPublica: pubB,
      ),
    );
    final agenda = AgendaDisponibilidadeSaude(
      id: 'ag_iso',
      medicoCpf: cpfA,
      medicoNome: 'Dra A',
      especialidade: 'Geral',
      crmRegistro: 'CRM/SP 11111',
      diasHorariosResumo: 'Seg 09h',
      criadaEm: agora,
      atualizadaEm: agora,
    );
    await SaudeService.salvarAgenda(agenda);
    await SaudeService.agendarConsulta(
      agenda: agenda,
      pacienteCpf: cpfB,
      pacienteNome: 'Paciente B',
      dataHoraAgendada: agora.add(const Duration(days: 1)),
      modalidade: ModalidadeAtendimentoSaude.teleconsulta,
      motivoQueixa: 'Sintoma ultra sigiloso',
    );
    final brutasB = await SaudeService.listarConsultasBrutasDoUsuario(cpfB);
    expect(brutasB, isNotEmpty);
    expect(
      CriptografiaService.ehTextoCifrado(
        brutasB.first.dadosClinicos.motivoQueixa,
      ),
      isTrue,
    );

    // PDF RSVP isolado por CPF
    LeitorPdfRsvpService.definirCpfAtivo(cpfA);
    await LeitorPdfRsvpService.salvarProgresso(
      'pub_1',
      indicePalavra: 42,
      pps: 4.5,
    );
    LeitorPdfRsvpService.definirCpfAtivo(cpfB);
    final progB = await LeitorPdfRsvpService.carregarProgresso('pub_1');
    expect(progB.indicePalavra, 0);

    // BancoMoedas isolado por CPF
    BancoMoedasService.definirCpfAtivo(cpfA);
    await BancoMoedasService.adicionar(
      const MoedaCarteiraConfig(
        codigo: 'ARS',
        nome: 'Peso',
        simbolo: '\$',
        ativa: true,
      ),
    );
    BancoMoedasService.definirCpfAtivo(cpfB);
    await BancoMoedasService.garantirCarregado();
    expect(BancoMoedasService.moedasNotifier.value.any((m) => m.codigo == 'ARS'), isFalse);

    // Histórico de mapa visitante não usa chave global sem sufixo
    await BuscaMapaHistoricoHelper.salvarExibirLocalUsuario(true, cpf: '');
    final doCpfA = await PreferenciasSoberanasService.exportarDoCpf(cpfA);
    expect(
      doCpfA.any((e) => (e['chave'] as String).startsWith('mapa_exibir_local')),
      isFalse,
    );

    // Fallback de identidade bloqueado após logout/visitante
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('ultimo_cpf_login', cpfA);
    ChatIdentidadeHelper.definirCpfAtivoSessao('');
    expect(await ChatIdentidadeHelper.obterCpfLogadoLocal(), '');
  });

  test('AssinaturaHttpHelper autentica, bloqueia spoofing/replay e toJsonPublico omite dados civis', () async {
    AssinaturaHttpHelper.limparNoncesParaTestes();
    final pubA = await CriptografiaService.obterOuGerarChavePublica(cpfA);
    final contaA = UsuarioNous(
      cpf: cpfA,
      nome: 'João Silva Completo',
      nomePublico: 'João',
      dataNascimento: '1990-05-10',
      emails: const ['joao@privado.com'],
      telefone: '11999998888',
      enderecoResidencial: 'Rua Secreta',
      nomeMae: 'Maria Secreta',
      chavePublica: pubA,
    );
    await ContasNousService.salvar(contaA);

    final pubJson = contaA.toJsonPublico();
    expect(pubJson['nomePublico'], 'João');
    expect(pubJson['chavePublica'], pubA);
    expect(pubJson['dataNascimento'], '');
    expect(pubJson.containsKey('emails'), isFalse);
    expect(pubJson.containsKey('telefone'), isFalse);
    expect(pubJson.containsKey('enderecoResidencial'), isFalse);
    expect(pubJson.containsKey('nomeMae'), isFalse);

    final server = await HttpServer.bind('127.0.0.1', 0);
    addTearDown(() => server.close(force: true));
    final resultados = <ResultadoAuthHttp>[];
    server.listen((req) async {
      final body = await utf8.decodeStream(req);
      final res = await AssinaturaHttpHelper.verificarRequisicao(
        req,
        corpo: body,
        exigirAssinatura: true,
        exigirChavePublica: true,
      );
      resultados.add(res);
      req.response
        ..statusCode = res.autorizado ? HttpStatus.ok : res.statusErro
        ..close();
    });

    final client = HttpClient();
    addTearDown(() => client.close(force: true));

    // 1. Requisição assinada válida => 200
    final reqOk = await client.post('127.0.0.1', server.port, '/api/teste');
    final bodyOk = jsonEncode({'oi': 1});
    await AssinaturaHttpHelper.assinarRequisicao(reqOk, cpf: cpfA, corpo: bodyOk);
    final sigOk = reqOk.headers.value(AssinaturaHttpHelper.headerAssinatura)!;
    final dataOk = reqOk.headers.value(AssinaturaHttpHelper.headerAssinadoEm)!;
    final nonceOk = reqOk.headers.value(AssinaturaHttpHelper.headerNonce)!;
    reqOk.write(bodyOk);
    final respOk = await reqOk.close();
    await respOk.drain<void>();
    expect(respOk.statusCode, HttpStatus.ok);
    expect(resultados.last.autenticadoComChave, isTrue);

    // 2. Replay do mesmo nonce => 401
    final reqReplay = await client.post('127.0.0.1', server.port, '/api/teste');
    reqReplay.headers.set(AssinaturaHttpHelper.headerCpf, cpfA);
    reqReplay.headers.set(AssinaturaHttpHelper.headerAssinatura, sigOk);
    reqReplay.headers.set(AssinaturaHttpHelper.headerAssinadoEm, dataOk);
    reqReplay.headers.set(AssinaturaHttpHelper.headerNonce, nonceOk);
    reqReplay.write(bodyOk);
    final respReplay = await reqReplay.close();
    await respReplay.drain<void>();
    expect(respReplay.statusCode, HttpStatus.unauthorized);

    // 3. Corpo adulterado após assinatura => 401
    final reqTamper = await client.post('127.0.0.1', server.port, '/api/teste');
    await AssinaturaHttpHelper.assinarRequisicao(
      reqTamper,
      cpf: cpfA,
      corpo: '{"oi":1}',
    );
    reqTamper.write('{"oi":999}');
    final respTamper = await reqTamper.close();
    await respTamper.drain<void>();
    expect(respTamper.statusCode, HttpStatus.unauthorized);

    // 4. Sem headers de assinatura => 401
    final reqSem = await client.post('127.0.0.1', server.port, '/api/teste');
    reqSem.write('{}');
    final respSem = await reqSem.close();
    await respSem.drain<void>();
    expect(respSem.statusCode, HttpStatus.unauthorized);
  });
}
