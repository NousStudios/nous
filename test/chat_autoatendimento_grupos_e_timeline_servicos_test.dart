import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/features/auth/models/usuario_nous.dart';
import 'package:nous/src/features/busca/models/projeto_comunitario.dart';
import 'package:nous/src/features/busca/services/avaliacoes_produto_service.dart';
import 'package:nous/src/features/busca/services/projetos_comunitarios_service.dart';
import 'package:nous/src/features/chat/models/mensagem_chat.dart';
import 'package:nous/src/features/chat/services/chat_autoatendimento_service.dart';
import 'package:nous/src/features/chat/services/chat_conversas_service.dart';
import 'package:nous/src/features/chat/services/chat_grupos_service.dart';
import 'package:nous/src/features/chat/services/chat_repositorio_sqlite.dart';
import 'package:nous/src/features/chat/services/chat_service.dart';
import 'package:nous/src/features/pdv/models/cliente.dart';
import 'package:nous/src/features/pdv/models/item_loja.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/services/lojas_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Loja _criarLojaTeste({
  required String id,
  String nome = 'Padaria Popular',
  List<ItemLoja> itens = const [],
  List<Cliente> clientes = const [],
}) {
  return Loja(
    id: id,
    cpfDonoOriginal: '11122233344',
    nome: nome,
    cnpj: '12345678000199',
    telefone: '11999990000',
    endereco: 'Rua das Flores',
    numero: '100',
    email: 'contato@padaria.local',
    categorias: 'Padaria',
    tags: 'pao,cafe',
    itensLoja: itens,
    clientesLoja: clientes,
  );
}

Future<void> _limparTabelas(Database db) async {
  for (final tabela in const [
    'mensagens_chat',
    'conversas_chat',
    'avaliacoes_votos_cpf',
    'avaliacoes_produtos',
    'projetos_comunitarios',
    'lojas',
  ]) {
    try {
      await db.delete(tabela);
    } catch (_) {}
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    SharedPreferences.setMockInitialValues({});
    tempDir = Directory.systemTemp.createTempSync('nous_servicos_sqlite_test_');

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (MethodCall methodCall) async => tempDir.path,
    );
    BancoDadosService.resetDbInstanciaParaTestes();
    await ChatRepositorioSqlite.obterDb();
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final db = await BancoDadosService.db;
    await _limparTabelas(db);
  });

  tearDownAll(() async {
    try {
      final db = await BancoDadosService.db;
      await db.close();
    } catch (_) {}
    BancoDadosService.resetDbInstanciaParaTestes();
    if (tempDir.existsSync()) {
      try {
        tempDir.deleteSync(recursive: true);
      } catch (_) {}
    }
  });

  group('ChatAutoatendimentoService', () {
    test('resolve catálogo do PdvProvider e do SQLite local por ID normalizado', () async {
      final pdv = PdvProvider();
      final item = ItemLoja(
        id: 'item_1',
        nome: 'Pão Francês',
        preco: '1.50',
      );
      final lojaMemoria = _criarLojaTeste(id: 'loja_mem_1', itens: [item]);
      await pdv.adicionarOuAtualizarLoja(lojaMemoria);

      final resolvidaMemoria = await ChatAutoatendimentoService.obterLojaCatalogo(
        lojaIdBruto: 'loja_loja_mem_1',
        pdv: pdv,
      );
      expect(resolvidaMemoria, isNotNull);
      expect(resolvidaMemoria!.id, equals('loja_mem_1'));
      expect(resolvidaMemoria.itensLoja.single.nome, equals('Pão Francês'));

      final lojaSqlite = _criarLojaTeste(
        id: 'sql_2',
        nome: 'Quitanda SQLite',
        itens: [
          ItemLoja(id: 'item_2', nome: 'Banana', preco: '6.00'),
        ],
      );
      await LojasService.salvarLojaIndividual(lojaSqlite);

      final pdvLimpo = PdvProvider();
      final resolvidaSqlite = await ChatAutoatendimentoService.obterLojaCatalogo(
        lojaIdBruto: 'loja_sql_2',
        pdv: pdvLimpo,
      );
      expect(resolvidaSqlite, isNotNull);
      expect(resolvidaSqlite!.nome, equals('Quitanda SQLite'));
      expect(resolvidaSqlite.itensLoja.single.nome, equals('Banana'));
    });

    test('cria ficha de cliente sem duplicar por CPF e preserva fretePadrao ao atualizar', () async {
      final pdv = PdvProvider();
      final lojaInicial = _criarLojaTeste(
        id: 'loja_ficha_1',
        clientes: [
          Cliente(
            id: 'cli_nome_existente',
            nome: 'Carlos Silva',
            cnpj: '',
            telefone: '11988887777',
            endereco: 'Rua B',
            numero: '20',
            email: '',
            fretePadrao: 12.5,
          ),
        ],
      );
      await pdv.adicionarOuAtualizarLoja(lojaInicial);

      final usuarioNovo = UsuarioNous(
        cpf: '99988877766',
        nome: 'Maria Souza',
        dataNascimento: '1990-01-01',
        emails: const ['maria@nous.local'],
      );

      final criada = await ChatAutoatendimentoService.resolverOuCriarFichaCliente(
        loja: pdv.buscarPorId('loja_ficha_1')!,
        usuario: usuarioNovo,
        pdv: pdv,
      );
      expect(criada.nome, equals('Maria Souza'));
      expect(criada.cnpj, equals('99988877766'));
      expect(pdv.buscarPorId('loja_ficha_1')!.clientesLoja.length, equals(2));

      final repetida = await ChatAutoatendimentoService.resolverOuCriarFichaCliente(
        loja: pdv.buscarPorId('loja_ficha_1')!,
        usuario: UsuarioNous(
          cpf: '999.888.777-66',
          nome: 'Maria S.',
          dataNascimento: '',
        ),
        pdv: pdv,
      );
      expect(repetida.id, equals(criada.id));
      expect(pdv.buscarPorId('loja_ficha_1')!.clientesLoja.length, equals(2));

      final carlosAtualizado =
          await ChatAutoatendimentoService.resolverOuCriarFichaCliente(
        loja: pdv.buscarPorId('loja_ficha_1')!,
        usuario: UsuarioNous(
          cpf: '55544433322',
          nome: 'carlos silva',
          dataNascimento: '',
        ),
        pdv: pdv,
      );
      expect(carlosAtualizado.id, equals('cli_nome_existente'));
      expect(carlosAtualizado.cnpj, equals('55544433322'));
      expect(carlosAtualizado.fretePadrao, equals(12.5));
    });
  });

  group('ChatGruposService', () {
    test('cria grupo, gerencia adição/remoção de participantes e atualiza metadados', () async {
      final mensagensSalvas = <MensagemChat>[];
      var notificacoes = 0;

      final grupo = await ChatGruposService.criarGrupo(
        nome: 'Equipe Cozinha',
        membrosCpfs: const ['222.333.444-55', '33344455566', '11122233344'],
        autorCpf: '111.222.333-44',
        autorNome: 'Ana',
        salvarMensagem: (msg) async {
          mensagensSalvas.add(msg);
          await ChatService.salvarMensagem(msg, notificar: false);
        },
        despacharMensagemParaRede: (_) async => true,
        aoNotificar: () => notificacoes++,
      );

      expect(grupo.ehGrupo, isTrue);
      expect(
        grupo.participantesIds,
        unorderedEquals(['11122233344', '22233344455', '33344455566']),
      );
      expect(mensagensSalvas, hasLength(1));
      expect(notificacoes, equals(1));

      final gruposAna = await ChatGruposService.carregarGrupos(
        cpfParticipante: '11122233344',
      );
      expect(gruposAna.map((g) => g.id), contains(grupo.id));

      // Adiciona participante 44455566677 e remove 33344455566
      await ChatConversasService.salvarConversa(
        grupo.copyWith(
          participantesIds: const ['11122233344', '22233344455', '44455566677'],
        ),
        aoNotificar: () => notificacoes++,
      );

      final gruposNovoMembro = await ChatGruposService.carregarGrupos(
        cpfParticipante: '44455566677',
      );
      final gruposRemovido = await ChatGruposService.carregarGrupos(
        cpfParticipante: '33344455566',
      );
      expect(gruposNovoMembro.map((g) => g.id), contains(grupo.id));
      expect(gruposRemovido.map((g) => g.id), isNot(contains(grupo.id)));

      // Atualiza foto e nome do grupo (metadados)
      await ChatGruposService.atualizarFotoGrupo(
        grupo.id,
        'midias/grupo_cozinha.png',
        aoNotificar: () => notificacoes++,
      );
      await ChatConversasService.renomearConversa(
        grupo.id,
        'Cozinha Central',
        originadoDaRede: true,
        aoNotificar: () => notificacoes++,
      );

      final carregados = await ChatGruposService.carregarGrupos(
        cpfParticipante: '11122233344',
      );
      final atualizado = carregados.firstWhere((g) => g.id == grupo.id);
      expect(atualizado.foto, equals('midias/grupo_cozinha.png'));
      expect(atualizado.nomeGrupo, equals('Cozinha Central'));
      expect(atualizado.titulo, equals('Cozinha Central'));
      expect(notificacoes, greaterThanOrEqualTo(3));
    });
  });

  group('AvaliacoesProdutoService', () {
    test('calcula média e garante voto único por CPF em avaliacoes_votos_cpf', () async {
      final ok1 = await AvaliacoesProdutoService.adicionarAvaliacao(
        itemId: 'prod_cafe',
        lojaId: 'loja_1',
        autorCpf: '11122233344',
        autorNome: 'João',
        estrelas: 5,
        comentario: 'Excelente!',
      );
      final ok2 = await AvaliacoesProdutoService.adicionarAvaliacao(
        itemId: 'prod_cafe',
        lojaId: 'loja_1',
        autorCpf: '22233344455',
        autorNome: 'Lucia',
        estrelas: 4,
        comentario: 'Muito bom',
      );
      expect(ok1, isTrue);
      expect(ok2, isTrue);

      final resumo = await AvaliacoesProdutoService.obterResumoEstrelas('prod_cafe');
      expect(resumo.totalAvaliacoes, equals(2));
      expect(resumo.mediaEstrelas, equals(4.5));
      expect(resumo.contagemPorEstrela[5], equals(1));
      expect(resumo.contagemPorEstrela[4], equals(1));

      final apenasCinco = await AvaliacoesProdutoService.obterAvaliacoes(
        'prod_cafe',
        filtroEstrelas: 5,
      );
      expect(apenasCinco, hasLength(1));
      final avalId = apenasCinco.first.id;

      // Primeiro voto do CPF -> conta 1 curtida
      await AvaliacoesProdutoService.reagirAvaliacao(
        avaliacaoId: avalId,
        curtir: true,
        cpf: '77788899900',
      );
      // Voto repetido do mesmo CPF (com máscara) -> ignorado
      await AvaliacoesProdutoService.reagirAvaliacao(
        avaliacaoId: avalId,
        curtir: true,
        cpf: '777.888.999-00',
      );

      var lista = await AvaliacoesProdutoService.obterAvaliacoes('prod_cafe');
      var aval = lista.firstWhere((a) => a.id == avalId);
      expect(aval.curtidas, equals(1));
      expect(aval.descurtidas, equals(0));

      // Troca de voto do mesmo CPF para descurtir -> ajusta contadores e registro
      await AvaliacoesProdutoService.reagirAvaliacao(
        avaliacaoId: avalId,
        curtir: false,
        cpf: '77788899900',
      );
      // Outro CPF curte -> soma 1 curtida mantendo 1 descurtida
      await AvaliacoesProdutoService.reagirAvaliacao(
        avaliacaoId: avalId,
        curtir: true,
        cpf: '88899900011',
      );

      lista = await AvaliacoesProdutoService.obterAvaliacoes('prod_cafe');
      aval = lista.firstWhere((a) => a.id == avalId);
      expect(aval.curtidas, equals(1));
      expect(aval.descurtidas, equals(1));

      final db = await BancoDadosService.db;
      final votos = await db.query(
        'avaliacoes_votos_cpf',
        where: 'avaliacao_id = ?',
        whereArgs: [avalId],
      );
      expect(votos, hasLength(2));
    });
  });

  group('ProjetosComunitariosService', () {
    test('cria, lista, alterna apoio, assume responsabilidade e atualiza status no SQLite', () async {
      final t1 = DateTime(2026, 11, 1, 10, 0);
      final t2 = DateTime(2026, 11, 1, 11, 0);

      final p1 = ProjetoComunitario(
        id: 'proj_1',
        titulo: 'Horta Comunitária',
        descricao: 'Limpeza do terreno e canteiros',
        latitude: -23.55,
        longitude: -46.63,
        criadorCpf: '11122233344',
        criadorNome: 'Ana',
        criadoEm: t1,
        atualizadoEm: t1,
      );
      final p2 = ProjetoComunitario(
        id: 'proj_2',
        titulo: 'Iluminação da Praça',
        latitude: -23.56,
        longitude: -46.64,
        criadorCpf: '22233344455',
        criadorNome: 'Bruno',
        criadoEm: t2,
        atualizadoEm: t2,
      );

      await ProjetosComunitariosService.salvar(p1);
      await ProjetosComunitariosService.salvar(p2);

      var todos = await ProjetosComunitariosService.listarTodos();
      expect(todos.map((p) => p.id), equals(['proj_2', 'proj_1']));

      final apoiado = await ProjetosComunitariosService.alternarApoio(
        projeto: p1,
        cpfUsuario: '999.888.777-66',
      );
      expect(apoiado.apoiadoresCpfs, equals(['99988877766']));

      final emAndamento =
          await ProjetosComunitariosService.assumirResponsabilidade(
        projeto: apoiado,
        cpfUsuario: '333.444.555-66',
        nomeUsuario: 'Carla',
      );
      expect(emAndamento.responsavelCpf, equals('33344455566'));
      expect(emAndamento.responsavelNome, equals('Carla'));
      expect(emAndamento.status, equals(StatusProjetoComunitario.emAndamento));

      final concluido = await ProjetosComunitariosService.atualizarStatus(
        projeto: emAndamento,
        status: StatusProjetoComunitario.concluido,
      );
      expect(concluido.status, equals(StatusProjetoComunitario.concluido));

      // Mescla remota preservando apoiadores existentes + novos
      await ProjetosComunitariosService.mesclarRemotos([
        concluido.copyWith(
          apoiadoresCpfs: const ['44455566677'],
          atualizadoEm: concluido.atualizadoEm.add(const Duration(minutes: 5)),
        ),
      ]);

      todos = await ProjetosComunitariosService.listarTodos();
      final p1Final = todos.firstWhere((p) => p.id == 'proj_1');
      expect(p1Final.status, equals(StatusProjetoComunitario.concluido));
      expect(
        p1Final.apoiadoresCpfs,
        unorderedEquals(['99988877766', '44455566677']),
      );
    });
  });
}
