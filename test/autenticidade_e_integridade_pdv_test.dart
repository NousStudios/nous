import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nous/src/core/services/assinatura_rede_service.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/core/services/criptografia_service.dart';
import 'package:nous/src/core/services/relogio_rede_service.dart';
import 'package:nous/src/features/auth/models/usuario_nous.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/auth/services/contas_nous_service.dart';
import 'package:nous/src/features/pdv/models/cliente.dart';
import 'package:nous/src/features/pdv/models/item_loja.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/membro_loja.dart';
import 'package:nous/src/features/pdv/models/movimento_estoque.dart';
import 'package:nous/src/features/pdv/models/pagamento_funcionario.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/models/pedido_programado.dart';
import 'package:nous/src/features/pdv/models/registro_acao.dart';
import 'package:nous/src/features/pdv/models/turno_caixa.dart';
import 'package:nous/src/features/pdv/providers/helpers/pdv_pedidos_programados_helper.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/services/backup_merge_helper.dart';
import 'package:nous/src/features/pdv/services/backup_service.dart';
import 'package:nous/src/features/pdv/services/loja/acoes_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/loja/consolidador/consolidador_lww_e_midias.dart';
import 'package:nous/src/features/pdv/services/loja/consolidador/consolidador_pedidos_e_turnos.dart';
import 'package:nous/src/features/pdv/services/loja/consolidador_loja_local.dart';
import 'package:nous/src/features/pdv/services/loja/movimentos_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/loja/pagamentos_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/lojas_service.dart';
import 'package:nous/src/features/pdv/services/rede_local/helpers/validador_integridade_pdv.dart';
import 'package:nous/src/features/pdv/services/rede_local/seguranca_servidor_relay.dart';
import 'package:nous/src/features/pdv/services/rede_local/servidor_rede_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<int> _escolherPortaLivre() async {
  final s = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
  final p = s.port;
  await s.close();
  return p;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  setUpAll(() async {
    HttpOverrides.global = null;
    SharedPreferences.setMockInitialValues({});
    tempDir = Directory.systemTemp.createTempSync('nous_auth_int_test_');
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (MethodCall methodCall) async => tempDir.path,
    );
    await BancoDadosService.db;
  });

  tearDownAll(() async {
    try {
      await (await BancoDadosService.db).close();
    } catch (_) {}
    BancoDadosService.resetDbInstanciaParaTestes();
    if (tempDir.existsSync()) {
      try {
        tempDir.deleteSync(recursive: true);
      } catch (_) {}
    }
  });

  group('Autenticidade e RBAC na Rede Local', () {
    test('AssinaturaRedeService rejeita assinatura parcial e divergência de remetente', () async {
      final parcial = {
        'assinaturaEd25519': 'abc123',
        'assinanteCpf': '',
        'assinadoEm': '',
      };
      expect(AssinaturaRedeService.temAssinaturaParcial(parcial), isTrue);
      expect(await AssinaturaRedeService.verificarPayload(parcial), isFalse);

      expect(
        AssinaturaRedeService.assinanteConfereComRemetente(
          {'assinanteCpf': '11122233344'},
          '99988877766',
        ),
        isFalse,
      );
      expect(
        AssinaturaRedeService.assinanteConfereComRemetente(
          {'assinanteCpf': '11122233344'},
          '11122233344',
        ),
        isTrue,
      );
    });

    test('Servidor bloqueia funcionário sem permissão e não-membro em pedido existente (403)', () async {
      const cpfDono = '11122233344';
      const cpfFunc = '22233344455';
      const cpfVisitante = '99988877766';
      const lojaId = 'loja_rbac_teste';

      final pedidoExistente = PedidoLoja(
        id: 'ped_rbac_1',
        lojaId: lojaId,
        numero: 1,
        clienteNome: 'Cliente',
        produtoNome: 'Lanche',
        dataHora: DateTime(2026, 12, 7, 10, 0),
        valor: 50.0,
        status: StatusPedido.novo,
      );

      final loja = Loja(
        id: lojaId,
        cpfDonoOriginal: cpfDono,
        nome: 'Loja RBAC',
        cnpj: '12345678000199',
        telefone: '11999990000',
        endereco: 'Rua A',
        numero: '10',
        email: 'rbac@nous.local',
        categorias: 'Geral',
        tags: 'geral',
        membros: [
          MembroLoja(
            cpf: cpfDono,
            nome: 'Dono',
            papel: PapelMembro.dono,
            desde: DateTime(2026, 1, 1),
          ),
          MembroLoja(
            cpf: cpfFunc,
            nome: 'Funcionário',
            papel: PapelMembro.funcionario,
            desde: DateTime(2026, 1, 2),
          ),
        ],
        pedidosLoja: [pedidoExistente],
      );

      await LojasService.salvar(cpfDono, [loja]);
      final auth = AuthProvider();
      final pdv = PdvProvider();
      await pdv.entrarComCpf(cpfDono);
      await pdv.adicionarOuAtualizarLoja(loja);

      final porta = await _escolherPortaLivre();
      final servidor = ServidorRedeLocal();
      final ok = await servidor.iniciar(
        auth: auth,
        loja: pdv.buscarPorId(lojaId),
        pdv: pdv,
        portaInicial: porta,
      );
      expect(ok, isTrue);

      final client = HttpClient();
      try {
        // 1) Funcionário comum sem editarAbaLoja tentando movimentar estoque -> 403
        final reqEst = await client.post('127.0.0.1', servidor.porta, '/api/movimento_estoque');
        reqEst.headers.contentType = ContentType.json;
        reqEst.headers.set('x-cpf-remetente', cpfFunc);
        reqEst.write(jsonEncode({
          'id': 'mov_rbac_1',
          'lojaId': lojaId,
          'itemId': 'item_1',
          'tipo': 'entrada',
          'quantidade': 5.0,
          'dataHora': DateTime(2026, 12, 7).toIso8601String(),
        }));
        final resEst = await reqEst.close();
        await resEst.drain<void>();
        expect(resEst.statusCode, HttpStatus.forbidden);

        // 2) Funcionário comum sem gerenciarMembros tentando remover dono via /api/loja/sair -> 403
        final reqSair = await client.post('127.0.0.1', servidor.porta, '/api/loja/sair');
        reqSair.headers.contentType = ContentType.json;
        reqSair.headers.set('x-cpf-remetente', cpfFunc);
        reqSair.write(jsonEncode({'cpf': cpfDono, 'lojaId': lojaId}));
        final resSair = await reqSair.close();
        await resSair.drain<void>();
        expect(resSair.statusCode, HttpStatus.forbidden);

        // 3) Não-membro tentando sobrescrever pedido já existente -> 403
        final reqPed = await client.post('127.0.0.1', servidor.porta, '/api/pedido');
        reqPed.headers.contentType = ContentType.json;
        reqPed.headers.set('x-cpf-remetente', cpfVisitante);
        reqPed.write(jsonEncode(
          pedidoExistente.copyWith(status: StatusPedido.novo, valor: 0.01).toJson(),
        ));
        final resPed = await reqPed.close();
        await resPed.drain<void>();
        expect(resPed.statusCode, HttpStatus.forbidden);
      } finally {
        client.close();
        await servidor.parar();
        pdv.dispose();
      }
    });
  });

  group('Auditoria, Coleções SQLite e Backup', () {
    test('RegistroAcao.criarEncadeada calcula hash encadeado e SQLite é imutável (ignore)', () async {
      final a1 = RegistroAcao.criarEncadeada(
        id: 'acao_im_1',
        tipo: TipoAcao.novaVenda,
        descricao: 'Venda #1',
        cpfAutor: '11122233344',
        nomeAutor: 'Operador',
        emailAutor: '',
      );
      final a2 = RegistroAcao.criarEncadeada(
        id: 'acao_im_2',
        tipo: TipoAcao.pedidoConcluido,
        descricao: 'Pedido #1 concluído',
        cpfAutor: '11122233344',
        nomeAutor: 'Operador',
        emailAutor: '',
        acoesExistentes: [a1],
      );

      expect(a1.hash, isNotEmpty);
      expect(a2.hashAnterior, equals(a1.hash));
      expect(a2.hash, equals(a2.calcularHash(a1.hash)));

      final db = await BancoDadosService.db;
      await AcoesRepositorioLoja.salvarLote(db, 'loja_aud_1', [a1]);
      // Tentativa de sobrescrever com descrição adulterada
      final adulterada = a1.copyWith(descricao: 'Adulterada');
      await AcoesRepositorioLoja.salvarLote(db, 'loja_aud_1', [adulterada]);

      final carregadas = await AcoesRepositorioLoja.carregarParaMemoria('loja_aud_1');
      final salva = carregadas.firstWhere((a) => a.id == 'acao_im_1');
      expect(salva.descricao, equals('Venda #1'));
    });

    test('Turno excluído é monotônico e MovimentoEstoque excluído grava tombstone protegido', () async {
      final turnoAbertoMaisNovo = TurnoCaixa(
        id: 'turno_1',
        dataAbertura: DateTime(2026, 12, 7, 8),
        saldoInicial: 100.0,
        abertoPorNome: 'Op',
        status: StatusTurnoCaixa.aberto,
        atualizadaEm: DateTime.utc(2026, 12, 7, 12),
      );
      final turnoExcluidoMaisAntigo = turnoAbertoMaisNovo.copyWith(
        excluido: true,
        atualizadaEm: DateTime.utc(2026, 12, 7, 10),
      );
      final mesclado = ConsolidadorLojaLocal.mesclarDoisTurnosCaixa(
        turnoAbertoMaisNovo,
        turnoExcluidoMaisAntigo,
      );
      expect(mesclado.excluido, isTrue);

      const lojaId = 'loja_mov_tomb';
      final mov = MovimentoEstoque.novo(
        itemId: 'item_1',
        tipo: TipoMovimentoEstoque.entrada,
        quantidade: 10,
      );
      expect(mov.atualizadaEm, isNotNull);

      final loja = Loja(
        id: lojaId,
        cpfDonoOriginal: '11122233344',
        nome: 'Loja Mov',
        cnpj: '',
        telefone: '',
        endereco: '',
        numero: '',
        email: '',
        categorias: '',
        tags: '',
        movimentosEstoque: [mov],
      );
      await LojasService.salvar('11122233344', [loja]);
      await LojasService.excluirMovimentoEstoqueIndividual(lojaId, mov.id);

      final doBanco = await MovimentosRepositorioLoja.buscarPorId(lojaId, mov.id);
      expect(doBanco, isNotNull);
      expect(doBanco!.excluido, isTrue);

      // Salvar uma versão antiga da loja contendo o movimento não deve ressuscitá-lo
      final lojaSalva = await LojasService.salvarLojaIndividual(loja);
      expect(
        lojaSalva!.movimentosEstoque.any((m) => m.id == mov.id),
        isFalse,
      );
    });

    test('BackupMergeHelper remapeia clienteId de pedidos ao fundir clientes duplicados', () {
      const cliLocal = Cliente(
        id: 'cli_local_1',
        nome: 'João Silva',
        cnpj: '11122233344',
      );
      const cliImportado = Cliente(
        id: 'cli_importado_99',
        nome: 'João Silva',
        cnpj: '11122233344',
      );
      final pedidoImp = PedidoLoja(
        id: 'ped_imp_1',
        lojaId: 'loja_bk',
        numero: 10,
        clienteId: 'cli_importado_99',
        clienteNome: 'João Silva',
        produtoNome: 'Produto',
        dataHora: DateTime(2026, 12, 7),
        valor: 30.0,
        formaPagamento: 'À Prazo',
      );
      final progImp = PedidoProgramado(
        id: 'prog_imp_1',
        lojaId: 'loja_bk',
        clienteId: 'cli_importado_99',
        clienteNome: 'João Silva',
        itens: const [],
        valorTotal: 30.0,
        formaPagamento: 'À Prazo',
        horario: '12:00',
        dataCriacao: DateTime(2026, 12, 1),
      );

      final lojaBase = const Loja(
        id: 'loja_bk',
        cpfDonoOriginal: '11122233344',
        nome: 'Loja BK',
        cnpj: '',
        telefone: '',
        endereco: '',
        numero: '',
        email: '',
        categorias: '',
        tags: '',
        clientesLoja: [cliLocal],
      );
      final lojaImportada = lojaBase.copyWith(
        clientesLoja: [cliImportado],
        pedidosLoja: [pedidoImp],
        pedidosProgramados: [progImp],
      );

      final mesclada = BackupMergeHelper.mesclarLojas(
        existente: lojaBase,
        importada: lojaImportada,
      );
      expect(mesclada.clientesLoja.length, equals(1));
      expect(mesclada.pedidosLoja.first.clienteId, equals('cli_local_1'));
      expect(mesclada.pedidosProgramados.first.clienteId, equals('cli_local_1'));
    });

    test('PdvPedidosProgramadosHelper reconcilia valorPago/quitado e preserva frete/desconto', () {
      final agora = DateTime.now();
      final diaStr = agora.day.toString().padLeft(2, '0');
      final mesStr = agora.month.toString().padLeft(2, '0');
      final idHoje = 'prog_p1_${agora.year}_${mesStr}_$diaStr';

      final pedidoHojeQuitado = PedidoLoja(
        id: idHoje,
        lojaId: 'loja_prog',
        numero: 1,
        clienteNome: 'Maria',
        produtoNome: '1x Marmita',
        dataHora: agora,
        valor: 20.0,
        formaPagamento: 'À Prazo',
        quitado: true,
        valorPago: 20.0,
        status: StatusPedido.novo,
        atualizadaEm: agora.subtract(const Duration(hours: 2)).toUtc(),
      );

      final progAtualizado = PedidoProgramado(
        id: 'p1',
        lojaId: 'loja_prog',
        clienteId: 'c1',
        clienteNome: 'Maria',
        itens: const [],
        valorTotal: 30.0,
        frete: 7.0,
        desconto: 2.0,
        acrescimo: 0.0,
        formaPagamento: 'À Prazo',
        horario: '12:00',
        dataCriacao: agora,
      );

      final loja = Loja(
        id: 'loja_prog',
        cpfDonoOriginal: '11122233344',
        nome: 'Loja Prog',
        cnpj: '',
        telefone: '',
        endereco: '',
        numero: '',
        email: '',
        categorias: '',
        tags: '',
        pedidosLoja: [pedidoHojeQuitado],
        pedidosProgramados: [progAtualizado],
      );

      final res = PdvPedidosProgramadosHelper.atualizarPedidoProgramado(
        loja,
        progAtualizado,
      );
      final pedAtualizado =
          res.loja.pedidosLoja.firstWhere((p) => p.id == idHoje);
      expect(pedAtualizado.valor, equals(30.0));
      expect(pedAtualizado.valorPago, equals(20.0));
      expect(pedAtualizado.quitado, isFalse);
      expect(
        pedAtualizado.atualizadaEm!.isAfter(pedidoHojeQuitado.atualizadaEm!),
        isTrue,
      );
    });
  });

  group('Hardening Adicional: Replay, Validação, Auditoria, Relógio, Caixa e Backup', () {
    test('AssinaturaRedeService bloqueia replay de nonce e timestamp futuro', () async {
      AssinaturaRedeService.limparCacheNoncesParaTestes();
      const cpf = '55544433322';
      final pub = await CriptografiaService.obterOuGerarChavePublica(cpf);
      await ContasNousService.salvar(
        UsuarioNous(
          cpf: cpf,
          nome: 'Operador Teste',
          dataNascimento: '01/01/1990',
          emails: ['op@nous.local'],
          chavePublica: pub,
        ),
      );

      final assinado = await AssinaturaRedeService.assinarPayload(
        {'tipo': 'pedido_atualizado', 'cpfRemetente': cpf},
        cpf,
      );
      expect(assinado['nonce'], isNotEmpty);
      expect(await AssinaturaRedeService.verificarPayload(assinado), isTrue);
      // Segunda tentativa com o mesmo nonce deve ser bloqueada como replay
      expect(await AssinaturaRedeService.verificarPayload(assinado), isFalse);

      // Timestamp muito no futuro deve ser rejeitado
      final futuro = {
        'tipo': 'pedido_atualizado',
        'assinanteCpf': cpf,
        'assinadoEm':
            DateTime.now().toUtc().add(const Duration(hours: 1)).toIso8601String(),
        'assinaturaEd25519': 'aa',
      };
      expect(await AssinaturaRedeService.verificarPayload(futuro), isFalse);
    });

    test('ValidadorIntegridadePdv rejeita valores negativos, desconto abusivo e preço adulterado', () {
      final loja = Loja(
        id: 'loja_val',
        cpfDonoOriginal: '11122233344',
        nome: 'Loja Val',
        cnpj: '',
        telefone: '',
        endereco: '',
        numero: '',
        email: '',
        categorias: '',
        tags: '',
        itensLoja: [
          ItemLoja(id: 'item_1', nome: 'X-Burger', preco: '30.0'),
        ],
      );

      final pedNegativo = PedidoLoja(
        id: 'p_neg',
        lojaId: 'loja_val',
        numero: 1,
        clienteNome: 'Cliente',
        produtoNome: 'X-Burger',
        dataHora: DateTime(2026, 12, 7),
        valor: -10.0,
      );
      expect(ValidadorIntegridadePdv.validarPedido(pedNegativo, loja).valido, isFalse);

      final pedAdulterado = PedidoLoja(
        id: 'p_adult',
        lojaId: 'loja_val',
        numero: 2,
        clienteNome: 'Cliente',
        produtoNome: 'X-Burger',
        dataHora: DateTime(2026, 12, 7),
        valor: 0.01,
        itens: [
          ItemVendido(
            itemId: 'item_1',
            nomeItem: 'X-Burger',
            quantidade: 1,
            precoItem: 0.01,
          ),
        ],
      );
      expect(
        ValidadorIntegridadePdv.validarPedido(
          pedAdulterado,
          loja,
          ehAutoatendimento: true,
        ).valido,
        isFalse,
      );

      final movInvalido = MovimentoEstoque(
        id: 'm_inv',
        itemId: 'item_1',
        tipo: TipoMovimentoEstoque.entrada,
        quantidade: 0,
        dataHora: DateTime(2026, 12, 7),
      );
      expect(
        ValidadorIntegridadePdv.validarMovimentoEstoque(movInvalido).valido,
        isFalse,
      );
    });

    test('RegistroAcao.verificarIntegridadeCadeia detecta adulteração e bifurcação offline', () {
      final a1 = RegistroAcao.criarEncadeada(
        id: 'a1',
        dataHora: DateTime(2026, 12, 7, 10, 0),
        tipo: TipoAcao.novaVenda,
        descricao: 'Ação 1',
        cpfAutor: '11122233344',
        nomeAutor: 'Ana',
        emailAutor: '',
      );
      final a2 = RegistroAcao.criarEncadeada(
        id: 'a2',
        dataHora: DateTime(2026, 12, 7, 10, 1),
        tipo: TipoAcao.novaVenda,
        descricao: 'Ação 2 offline T1',
        cpfAutor: '11122233344',
        nomeAutor: 'Ana',
        emailAutor: '',
        hashAnterior: a1.hash,
      );
      final a3Bifurcada = RegistroAcao.criarEncadeada(
        id: 'a3',
        dataHora: DateTime(2026, 12, 7, 10, 2),
        tipo: TipoAcao.novaVenda,
        descricao: 'Ação 3 offline T2',
        cpfAutor: '22233344455',
        nomeAutor: 'Beto',
        emailAutor: '',
        hashAnterior: a1.hash,
      );

      final resIntegro = RegistroAcao.verificarIntegridadeCadeia([a1, a2, a3Bifurcada]);
      expect(resIntegro.integro, isTrue);
      expect(resIntegro.bifurcacoesOffline, equals(1));

      final a2Adulterada = a2.copyWith(descricao: 'Valor alterado manualmente');
      final resAdulterado = RegistroAcao.verificarIntegridadeCadeia([a1, a2Adulterada]);
      expect(resAdulterado.integro, isFalse);
      expect(resAdulterado.acoesAdulteradas, contains('a2'));
    });

    test('ConsolidadorLwwEMidias bloqueia timestamp futuro absurdo e TurnoCaixa recalcula saldo após movimento tardio', () {
      final agora = RelogioRedeService.agora().toUtc();
      final vence = ConsolidadorLwwEMidias.bVencePorLwwOuTombstone(
        atualizadaEmA: agora.subtract(const Duration(seconds: 10)),
        excluidoA: false,
        atualizadaEmB: agora.add(const Duration(days: 30)),
        excluidoB: false,
      );
      expect(vence, isTrue); // dentro do teto (+5m) ambos comparam contra teto

      final venceContraPresente = ConsolidadorLwwEMidias.bVencePorLwwOuTombstone(
        atualizadaEmA: agora.add(const Duration(minutes: 6)),
        excluidoA: false,
        atualizadaEmB: agora.add(const Duration(days: 10)),
        excluidoB: false,
      );
      // Ambos clampeados ao teto (+5m), então empate (null) em vez de futuro distante vencer sempre
      expect(venceContraPresente, isNull);

      final mov1 = MovimentoCaixa(
        id: 'mc1',
        tipo: TipoMovimentoCaixa.suprimento,
        valor: 50.0,
        motivo: 'Troco',
        dataHora: DateTime(2026, 12, 7, 9, 0),
        autorCpf: '11122233344',
        autorNome: 'Ana',
      );
      final movTardio = MovimentoCaixa(
        id: 'mc2',
        tipo: TipoMovimentoCaixa.sangria,
        valor: 30.0,
        motivo: 'Pagamento entrega',
        dataHora: DateTime(2026, 12, 7, 11, 0),
        autorCpf: '11122233344',
        autorNome: 'Ana',
      );
      final turnoFechado = TurnoCaixa(
        id: 't1',
        dataAbertura: DateTime(2026, 12, 7, 8, 0),
        dataFechamento: DateTime(2026, 12, 7, 18, 0),
        saldoInicial: 100.0,
        abertoPorCpf: '11122233344',
        abertoPorNome: 'Ana',
        status: StatusTurnoCaixa.fechado,
        movimentacoes: [mov1],
        vendasDinheiroFechamento: 200.0,
        saldoEsperadoFechamento: 350.0,
        atualizadaEm: agora,
      );
      final turnoComMovTardio = TurnoCaixa(
        id: 't1',
        dataAbertura: DateTime(2026, 12, 7, 8, 0),
        saldoInicial: 100.0,
        abertoPorCpf: '11122233344',
        abertoPorNome: 'Ana',
        status: StatusTurnoCaixa.aberto,
        movimentacoes: [mov1, movTardio],
        atualizadaEm: agora,
      );

      final mesclado = ConsolidadorPedidosETurnos.mesclarDoisTurnosCaixa(
        turnoFechado,
        turnoComMovTardio,
      );
      expect(mesclado.aberto, isFalse);
      expect(mesclado.movimentacoes.length, equals(2));
      expect(mesclado.saldoEsperadoFechamento, equals(320.0));
    });

    test('BackupService gera lacre SHA-256 e rejeita backup adulterado', () async {
      final backup = await BackupService.gerarJson();
      expect(backup['integridadeSha256'], isNotEmpty);
      expect(BackupService.verificarIntegridadeBackup(backup), isTrue);

      final adulterado = Map<String, dynamic>.from(backup)
        ..['versao'] = 999;
      expect(BackupService.verificarIntegridadeBackup(adulterado), isFalse);
      expect(
        () => BackupService.aplicarJson(adulterado, substituir: false),
        throwsA(isA<FormatException>()),
      );
    });

    test('ValidadorIntegridadePdv bloqueia desconto e total divergente em autoatendimento; cadeia detecta elo removido', () {
      final loja = Loja(
        id: 'loja_auto_val',
        cpfDonoOriginal: '11122233344',
        nome: 'Loja Auto',
        cnpj: '',
        telefone: '',
        endereco: '',
        numero: '',
        email: '',
        categorias: '',
        tags: '',
        itensLoja: [ItemLoja(id: 'i1', nome: 'Suco', preco: '10.0')],
      );

      final pedComDesconto = PedidoLoja(
        id: 'p_desc',
        lojaId: 'loja_auto_val',
        numero: 1,
        clienteNome: 'Cliente',
        produtoNome: 'Suco',
        dataHora: DateTime(2026, 12, 7),
        valor: 5.0,
        desconto: 5.0,
        itens: [
          ItemVendido(itemId: 'i1', nomeItem: 'Suco', quantidade: 1, precoItem: 10.0),
        ],
      );
      expect(
        ValidadorIntegridadePdv.validarPedido(
          pedComDesconto,
          loja,
          ehAutoatendimento: true,
        ).valido,
        isFalse,
      );

      final pedTotalErrado = PedidoLoja(
        id: 'p_tot',
        lojaId: 'loja_auto_val',
        numero: 2,
        clienteNome: 'Cliente',
        produtoNome: 'Suco',
        dataHora: DateTime(2026, 12, 7),
        valor: 1.0,
        itens: [
          ItemVendido(itemId: 'i1', nomeItem: 'Suco', quantidade: 1, precoItem: 10.0),
        ],
      );
      expect(
        ValidadorIntegridadePdv.validarPedido(
          pedTotalErrado,
          loja,
          ehAutoatendimento: true,
        ).valido,
        isFalse,
      );

      final a1 = RegistroAcao.criarEncadeada(
        id: 'e1',
        dataHora: DateTime(2026, 12, 7, 10, 0),
        tipo: TipoAcao.novaVenda,
        descricao: 'Elo 1',
        cpfAutor: '11122233344',
        nomeAutor: 'Ana',
        emailAutor: '',
      );
      final a2 = RegistroAcao.criarEncadeada(
        id: 'e2',
        dataHora: DateTime(2026, 12, 7, 10, 1),
        tipo: TipoAcao.novaVenda,
        descricao: 'Elo 2',
        cpfAutor: '11122233344',
        nomeAutor: 'Ana',
        emailAutor: '',
        hashAnterior: a1.hash,
      );
      final a3 = RegistroAcao.criarEncadeada(
        id: 'e3',
        dataHora: DateTime(2026, 12, 7, 10, 2),
        tipo: TipoAcao.novaVenda,
        descricao: 'Elo 3',
        cpfAutor: '11122233344',
        nomeAutor: 'Ana',
        emailAutor: '',
        hashAnterior: a2.hash,
      );

      // Removendo o elo intermediário a2, a cadeia deve acusar elo faltante
      final resSemElo = RegistroAcao.verificarIntegridadeCadeia([a1, a3]);
      expect(resSemElo.integro, isFalse);
      expect(resSemElo.elosFaltantes, equals(1));
    });

    test('TurnoCaixa reconcilia pedido atrasado e BackupService assina com Ed25519', () async {
      final turno = TurnoCaixa(
        id: 't_rec',
        dataAbertura: DateTime(2026, 12, 7, 8, 0),
        dataFechamento: DateTime(2026, 12, 7, 18, 0),
        saldoInicial: 50.0,
        abertoPorCpf: '11122233344',
        abertoPorNome: 'Ana',
        status: StatusTurnoCaixa.fechado,
        vendasDinheiroFechamento: 0.0,
        saldoEsperadoFechamento: 50.0,
      );
      final pedidoAtrasado = PedidoLoja(
        id: 'ped_atrasado',
        lojaId: 'loja_t',
        numero: 10,
        clienteNome: 'João',
        produtoNome: 'Café',
        dataHora: DateTime(2026, 12, 7, 12, 0),
        valor: 25.0,
        valorPago: 25.0,
        quitado: true,
        formaPagamento: 'Dinheiro',
        status: StatusTurnoCaixa.fechado == StatusTurnoCaixa.fechado
            ? StatusPedido.concluido
            : StatusPedido.novo,
      );
      final reconciliado = ConsolidadorPedidosETurnos.reconciliarTurnoComPedidos(
        turno,
        [pedidoAtrasado],
      );
      expect(reconciliado.vendasDinheiroFechamento, equals(25.0));
      expect(reconciliado.saldoEsperadoFechamento, equals(75.0));

      const cpf = '77788899900';
      final backupAssinado = await BackupService.gerarJson(cpfAssinante: cpf);
      expect(backupAssinado['assinaturaBackupEd25519'], isNotEmpty);
      expect(
        await BackupService.verificarIntegridadeCompletaBackup(backupAssinado),
        isTrue,
      );

      final assinaturaFalsa = Map<String, dynamic>.from(backupAssinado)
        ..['assinaturaBackupEd25519'] = '00' * 64;
      expect(
        await BackupService.verificarIntegridadeCompletaBackup(assinaturaFalsa),
        isFalse,
      );
    });

    test('MovimentosRepositorioLoja.calcularMapaSaldosPorLoja soma além de 120 registros e janelaParcial evita falso positivo', () async {
      final db = await BancoDadosService.db;
      const lojaId = 'loja_saldos_130';
      final movs = List<MovimentoEstoque>.generate(
        130,
        (i) => MovimentoEstoque(
          id: 'm_$i',
          itemId: 'item_full',
          tipo: TipoMovimentoEstoque.entrada,
          quantidade: 1.0,
          dataHora: DateTime(2026, 12, 1).add(Duration(minutes: i)),
        ),
      );
      await MovimentosRepositorioLoja.salvarLote(db, lojaId, movs);
      final mapa = await MovimentosRepositorioLoja.calcularMapaSaldosPorLoja(
        lojaId,
        executor: db,
      );
      expect(mapa['item_full'], equals(130.0));

      final a1 = RegistroAcao.criarEncadeada(
        id: 'jp1',
        dataHora: DateTime(2026, 12, 7, 10, 0),
        tipo: TipoAcao.novaVenda,
        descricao: 'Ação 1',
        cpfAutor: '11122233344',
        nomeAutor: 'Ana',
        emailAutor: '',
      );
      final a3 = RegistroAcao.criarEncadeada(
        id: 'jp3',
        dataHora: DateTime(2026, 12, 7, 10, 2),
        tipo: TipoAcao.novaVenda,
        descricao: 'Ação 3',
        cpfAutor: '11122233344',
        nomeAutor: 'Ana',
        emailAutor: '',
        hashAnterior: 'hash_fora_janela',
      );
      final resParcial = RegistroAcao.verificarIntegridadeCadeia(
        [a1, a3],
        janelaParcial: true,
      );
      expect(resParcial.integro, isTrue);
      expect(resParcial.elosFaltantes, equals(0));
    });

    test('AssinaturaRedeService rejeita nonce expirado (>30 min) e BackupService bloqueia Path Traversal', () async {
      AssinaturaRedeService.limparCacheNoncesParaTestes();
      const cpf = '55544433322';
      final expirado = {
        'tipo': 'pedido_atualizado',
        'nonce': 'nonce_antigo_123',
        'assinanteCpf': cpf,
        'assinadoEm': DateTime.now()
            .toUtc()
            .subtract(const Duration(minutes: 45))
            .toIso8601String(),
        'assinaturaEd25519': 'aa',
      };
      expect(await AssinaturaRedeService.verificarPayload(expirado), isFalse);

      final backupTraversal = await BackupService.gerarJson();
      final midias = Map<String, dynamic>.from(
        backupTraversal['midias'] as Map? ?? const {},
      );
      midias['../../fora_sandbox.txt'] = base64Encode(utf8.encode('evil'));
      midias['instalador_falso.exe'] = base64Encode(utf8.encode('MZ'));
      backupTraversal['midias'] = midias;
      backupTraversal['integridadeSha256'] =
          BackupService.calcularIntegridadeSha256(backupTraversal);

      final res = await BackupService.aplicarJson(
        backupTraversal,
        substituir: false,
      );
      expect(res.midiasImportadas, equals(0));

      final permitido = SegurancaServidorRelay.validarCaminhoLeituraPermitido(
        '${tempDir.path}/imagens_irmao/foto.jpg',
        pastaBasePermitida: '${tempDir.path}/imagens',
      );
      expect(permitido, isFalse);

      final backupJsonBloqueado =
          SegurancaServidorRelay.validarCaminhoLeituraPermitido(
        '${tempDir.path}/Nous/backups/nous_backup_2026_12_07.json',
        pastaBasePermitida: tempDir.path,
      );
      expect(backupJsonBloqueado, isFalse);
    });

    test('Tombstone de PagamentoFuncionario resiste a salvamento da loja e atenderPedido checa SQLite fora da RAM', () async {
      const cpfDono = '33322211100';
      const cpfVisitante = '99988877766';
      final pag = PagamentoFuncionario(
        id: 'pag_tomb_1',
        cpf: '99988877766',
        nome: 'Carlos',
        valor: 150.0,
        dataHora: DateTime(2026, 12, 7, 10, 0),
        atualizadaEm: DateTime(2026, 12, 7, 10, 0),
      );
      final loja = Loja(
        id: 'loja_tomb_pag',
        nome: 'Loja Tombstone',
        cnpj: '12345678000199',
        telefone: '11999990000',
        endereco: 'Rua B',
        numero: '20',
        email: 'tomb@nous.local',
        categorias: 'Geral',
        tags: 'geral',
        cpfDonoOriginal: cpfDono,
        membros: [
          MembroLoja(
            cpf: cpfDono,
            nome: 'Dono',
            papel: PapelMembro.dono,
            desde: DateTime(2026, 1, 1),
          ),
        ],
        pagamentosFuncionarios: [pag],
        atualizadaEm: DateTime(2026, 12, 7, 10, 0),
      );

      await LojasService.salvar(cpfDono, [loja]);
      await LojasService.excluirPagamentoFuncionarioIndividual(loja.id, pag.id);

      final mapaBanco = await PagamentosRepositorioLoja.buscarPorIds(
        loja.id,
        [pag.id],
      );
      expect(mapaBanco[pag.id]?.excluido, isTrue);

      // Mesmo salvando novamente a loja com o pagamento antigo em memória, o tombstone vence
      await LojasService.salvar(cpfDono, [loja]);
      final ativos = await PagamentosRepositorioLoja.carregarParaMemoria(loja.id);
      expect(ativos.any((p) => p.id == pag.id), isFalse);

      // Pedido histórico presente no SQLite mas ausente da RAM (pedidosLoja: [])
      final pedHistorico = PedidoLoja(
        id: 'ped_hist_sqlite',
        lojaId: loja.id,
        numero: 99,
        clienteNome: 'Cliente',
        produtoNome: 'Pastel',
        dataHora: DateTime(2026, 12, 1, 12, 0),
        valor: 20.0,
        status: StatusPedido.concluido,
        atualizadaEm: DateTime(2026, 12, 1, 12, 5),
      );
      await LojasService.salvar(
        cpfDono,
        [loja.copyWith(pedidosLoja: [pedHistorico])],
      );

      final auth = AuthProvider();
      final pdv = PdvProvider();
      await pdv.entrarComCpf(cpfDono);
      final lojaSemPedidosEmRam = loja.copyWith(
        pagamentosFuncionarios: const [],
        pedidosLoja: const [],
      );
      await pdv.adicionarOuAtualizarLoja(lojaSemPedidosEmRam);

      final servidor = ServidorRedeLocal();
      final porta = await _escolherPortaLivre();
      final ok = await servidor.iniciar(
        auth: auth,
        loja: lojaSemPedidosEmRam,
        pdv: pdv,
        portaInicial: porta,
      );
      expect(ok, isTrue);

      final client = HttpClient();
      try {
        final req = await client.post(
          '127.0.0.1',
          servidor.porta,
          '/api/pedido',
        );
        req.headers.contentType = ContentType.json;
        req.headers.set('x-cpf-remetente', cpfVisitante);
        req.write(jsonEncode(pedHistorico.copyWith(valor: 1.0).toJson()));
        final resp = await req.close();
        expect(resp.statusCode, equals(HttpStatus.forbidden));
      } finally {
        client.close(force: true);
        await servidor.parar();
      }
    });
  });
}
