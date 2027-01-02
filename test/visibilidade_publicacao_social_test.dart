import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/timeline/models/publicacao_social.dart';
import 'package:nous/src/features/timeline/models/story_social.dart';
import 'package:nous/src/features/timeline/services/timeline_repositorio_sqlite.dart';
import 'package:nous/src/features/timeline/services/timeline_sync_repositorio.dart';
import 'package:nous/src/features/timeline/services/timeline_sync_service.dart';
import 'package:nous/src/features/timeline/views/widgets/botao_acao_social_animado.dart';
import 'package:nous/src/features/timeline/views/widgets/visibilidade_publicacao_widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const cpfAutor = '11122233344';
  const cpfSeguidor = '55566677788';
  const cpfCoautor = '99988877766';
  const cpfEstranho = '12345678909';

  late Directory tempDir;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    tempDir = await Directory.systemTemp.createTemp('nous_vis_pub_test_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async {
        if (call.method == 'getApplicationSupportDirectory' ||
            call.method == 'getApplicationDocumentsDirectory' ||
            call.method == 'getTemporaryDirectory') {
          return tempDir.path;
        }
        return null;
      },
    );
  });

  tearDownAll(() async {
    try {
      final db = await BancoDadosService.db;
      await db.close();
    } catch (_) {}
    BancoDadosService.resetDbInstanciaParaTestes();
    try {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    } catch (_) {}
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
  });

  PublicacaoSocial criarPub({
    required String id,
    VisibilidadePublicacao visibilidade = VisibilidadePublicacao.publica,
    bool somenteSeguidores = false,
    List<String> coautoresCpfs = const [],
  }) {
    final agora = DateTime(2027, 1, 1, 12, 0);
    return PublicacaoSocial(
      id: id,
      autorCpf: cpfAutor,
      autorNome: 'Autor Teste',
      tipo: TipoFeedSocial.escritos,
      texto: 'Conteúdo $id',
      visibilidade: visibilidade,
      somenteSeguidores: somenteSeguidores,
      coautoresCpfs: coautoresCpfs,
      criadaEm: agora,
      atualizadaEm: agora,
    );
  }

  group('VisibilidadePublicacao — modelo e compatibilidade', () {
    test('fromJson lê registros legados com somenteSeguidores corretamente', () {
      final agora = DateTime(2027, 1, 1).toIso8601String();
      final pubLegadaSeg = PublicacaoSocial.fromJson({
        'id': 'p_leg_1',
        'autorCpf': cpfAutor,
        'tipo': 'escritos',
        'somenteSeguidores': true,
        'criadaEm': agora,
        'atualizadaEm': agora,
      });
      expect(
        pubLegadaSeg.visibilidadeEfetiva,
        VisibilidadePublicacao.somenteSeguidores,
      );
      expect(pubLegadaSeg.somenteSeguidores, isTrue);
      expect(pubLegadaSeg.ehPrivada, isFalse);

      final pubLegadaPub = PublicacaoSocial.fromJson({
        'id': 'p_leg_2',
        'autorCpf': cpfAutor,
        'tipo': 'escritos',
        'somenteSeguidores': false,
        'criadaEm': agora,
        'atualizadaEm': agora,
      });
      expect(pubLegadaPub.visibilidadeEfetiva, VisibilidadePublicacao.publica);
      expect(pubLegadaPub.ehPublica, isTrue);
    });

    test('round-trip de publicação privada preserva visibilidade e limpa flag legada', () {
      final pub = criarPub(
        id: 'p_priv_1',
        visibilidade: VisibilidadePublicacao.privada,
        somenteSeguidores: true,
      );
      final json = pub.toJson();
      expect(json['visibilidade'], 'privada');
      expect(json['somenteSeguidores'], isFalse);

      final rec = PublicacaoSocial.fromJson(json);
      expect(rec.visibilidadeEfetiva, VisibilidadePublicacao.privada);
      expect(rec.ehPrivada, isTrue);
      expect(rec.somenteSeguidores, isFalse);
    });

    test('copyWith mantém visibilidade e somenteSeguidores sincronizados', () {
      final base = criarPub(id: 'p_copy');
      final seg = base.copyWith(
        visibilidade: VisibilidadePublicacao.somenteSeguidores,
      );
      expect(seg.somenteSeguidores, isTrue);
      expect(seg.visibilidadeEfetiva, VisibilidadePublicacao.somenteSeguidores);

      final priv = seg.copyWith(visibilidade: VisibilidadePublicacao.privada);
      expect(priv.somenteSeguidores, isFalse);
      expect(priv.ehPrivada, isTrue);

      final pub = priv.copyWith(visibilidade: VisibilidadePublicacao.publica);
      expect(pub.somenteSeguidores, isFalse);
      expect(pub.ehPublica, isTrue);
    });
  });

  group('VisibilidadePublicacao — controle de acesso visivelPara', () {
    test('pública é visível para qualquer pessoa', () {
      final pub = criarPub(id: 'p_pub');
      expect(pub.visivelPara(null), isTrue);
      expect(pub.visivelPara(cpfEstranho), isTrue);
      expect(pub.visivelPara(cpfAutor), isTrue);
    });

    test('somenteSeguidores restringe a autor, coautor e seguidor', () {
      final pub = criarPub(
        id: 'p_seg',
        visibilidade: VisibilidadePublicacao.somenteSeguidores,
        coautoresCpfs: const [cpfCoautor],
      );
      expect(pub.visivelPara(null), isFalse);
      expect(pub.visivelPara(cpfEstranho), isFalse);
      expect(pub.visivelPara(cpfAutor), isTrue);
      expect(pub.visivelPara(cpfCoautor), isTrue);
      expect(
        pub.visivelPara(cpfSeguidor, seguindoCpfs: const [cpfAutor]),
        isTrue,
      );
    });

    test('privada é visível exclusivamente para o autor', () {
      final pub = criarPub(
        id: 'p_priv',
        visibilidade: VisibilidadePublicacao.privada,
        coautoresCpfs: const [cpfCoautor],
      );
      expect(pub.visivelPara(null), isFalse);
      expect(pub.visivelPara(cpfEstranho), isFalse);
      expect(
        pub.visivelPara(cpfSeguidor, seguindoCpfs: const [cpfAutor]),
        isFalse,
      );
      expect(pub.visivelPara(cpfCoautor), isFalse);
      expect(pub.visivelPara(cpfAutor), isTrue);
    });
  });

  group('VisibilidadePublicacao — isolamento em rede e snapshot SQLite', () {
    setUp(() async {
      final db = await BancoDadosService.db;
      await TimelineRepositorioSqlite.garantirTabelas(db);
      await db.delete('publicacoes_sociais');
      await db.delete('stories_sociais');
    });

    test('processarEventoRemoto descarta post privado de outro CPF', () async {
      final pubPrivada = criarPub(
        id: 'p_remota_priv',
        visibilidade: VisibilidadePublicacao.privada,
      );

      await TimelineSyncService.processarEventoRemoto(
        {
          'tipo': 'timeline_publicacao',
          'publicacao': pubPrivada.toJson(),
        },
        cpfLogado: cpfEstranho,
      );
      expect(
        await TimelineRepositorioSqlite.buscarPublicacaoPorId('p_remota_priv'),
        isNull,
      );

      // Para o próprio autor (ex.: outro aparelho dele), aceita normalmente.
      await TimelineSyncService.processarEventoRemoto(
        {
          'tipo': 'timeline_publicacao',
          'publicacao': pubPrivada.toJson(),
        },
        cpfLogado: cpfAutor,
      );
      expect(
        await TimelineRepositorioSqlite.buscarPublicacaoPorId('p_remota_priv'),
        isNotNull,
      );
    });

    test('exportarSnapshotSocial oculta post privado para terceiros e seguidores', () async {
      final pubPub = criarPub(id: 'snap_pub');
      final pubSeg = criarPub(
        id: 'snap_seg',
        visibilidade: VisibilidadePublicacao.somenteSeguidores,
      );
      final pubPriv = criarPub(
        id: 'snap_priv',
        visibilidade: VisibilidadePublicacao.privada,
      );
      await TimelineRepositorioSqlite.salvarPublicacao(pubPub);
      await TimelineRepositorioSqlite.salvarPublicacao(pubSeg);
      await TimelineRepositorioSqlite.salvarPublicacao(pubPriv);

      final snapSeguidor = await TimelineSyncRepositorio.exportarSnapshotSocial(
        cpfDestinatario: cpfSeguidor,
        seguindoCpfs: const [cpfAutor],
        filtrarPrivacidadeParaDestinatario: true,
      );
      final idsSeguidor = (snapSeguidor['publicacoes'] as List)
          .map((e) => (e as Map)['id'])
          .toList();
      expect(idsSeguidor, containsAll(['snap_pub', 'snap_seg']));
      expect(idsSeguidor, isNot(contains('snap_priv')));

      final snapAutor = await TimelineSyncRepositorio.exportarSnapshotSocial(
        cpfDestinatario: cpfAutor,
        filtrarPrivacidadeParaDestinatario: true,
      );
      final idsAutor = (snapAutor['publicacoes'] as List)
          .map((e) => (e as Map)['id'])
          .toList();
      expect(idsAutor, containsAll(['snap_pub', 'snap_seg', 'snap_priv']));
    });
  });

  group('VisibilidadePublicacao — widgets de seleção e selo', () {
    testWidgets('Seletor permite alternar entre os 3 níveis e exibe descrição clara',
        (tester) async {
      final theme = ThemeController.currentTheme.value;
      var atual = VisibilidadePublicacao.publica;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) =>
                  SeletorVisibilidadePublicacaoWidget(
                theme: theme,
                visibilidade: atual,
                onChanged: (v) => setState(() => atual = v),
              ),
            ),
          ),
        ),
      );

      expect(find.text('Pública'), findsOneWidget);
      expect(find.text('Seguidores'), findsOneWidget);
      expect(find.text('Somente eu'), findsOneWidget);
      expect(
        find.text(VisibilidadePublicacao.publica.descricao),
        findsOneWidget,
      );

      await tester.tap(find.text('Somente eu'));
      await tester.pumpAndSettle();
      expect(atual, VisibilidadePublicacao.privada);
      expect(
        find.text(VisibilidadePublicacao.privada.descricao),
        findsOneWidget,
      );

      await tester.tap(find.text('Seguidores'));
      await tester.pumpAndSettle();
      expect(atual, VisibilidadePublicacao.somenteSeguidores);
    });

    testWidgets('Selo mostra rótulo correspondente à visibilidade', (tester) async {
      final theme = ThemeController.currentTheme.value;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SeloVisibilidadePublicacaoWidget(
              theme: theme,
              visibilidade: VisibilidadePublicacao.privada,
            ),
          ),
        ),
      );

      expect(find.text('Somente eu'), findsOneWidget);
      expect(find.byIcon(Icons.lock_outline_rounded), findsOneWidget);
    });
  });

  group('VisibilidadePublicacao — Stories', () {
    setUp(() async {
      final db = await BancoDadosService.db;
      await TimelineRepositorioSqlite.garantirTabelas(db);
      await db.delete('stories_sociais');
    });

    StorySocial criarStory({
      required String id,
      VisibilidadePublicacao visibilidade = VisibilidadePublicacao.publica,
    }) {
      final agora = DateTime(2027, 1, 1, 14, 0);
      return StorySocial(
        id: id,
        autorCpf: cpfAutor,
        autorNome: 'Autor Teste',
        tipoMidia: 'texto',
        texto: 'Story $id',
        visibilidade: visibilidade,
        criadoEm: agora,
        expiraEm: agora.add(const Duration(hours: 24)),
      );
    }

    test('round-trip JSON e padrão público para stories legados', () {
      final agora = DateTime(2027, 1, 1).toIso8601String();
      final legado = StorySocial.fromJson({
        'id': 'st_leg',
        'autorCpf': cpfAutor,
        'criadoEm': agora,
      });
      expect(legado.visibilidade, VisibilidadePublicacao.publica);
      expect(legado.ehPublico, isTrue);

      final priv = criarStory(
        id: 'st_priv',
        visibilidade: VisibilidadePublicacao.privada,
      );
      final rec = StorySocial.fromJson(priv.toJson());
      expect(rec.visibilidade, VisibilidadePublicacao.privada);
      expect(rec.ehPrivado, isTrue);
    });

    test('visivelPara nos stories respeita pública, seguidores e somente eu', () {
      final pub = criarStory(id: 's_pub');
      final seg = criarStory(
        id: 's_seg',
        visibilidade: VisibilidadePublicacao.somenteSeguidores,
      );
      final priv = criarStory(
        id: 's_priv',
        visibilidade: VisibilidadePublicacao.privada,
      );

      expect(pub.visivelPara(cpfEstranho), isTrue);
      expect(seg.visivelPara(cpfEstranho), isFalse);
      expect(
        seg.visivelPara(cpfSeguidor, seguindoCpfs: const [cpfAutor]),
        isTrue,
      );
      expect(
        priv.visivelPara(cpfSeguidor, seguindoCpfs: const [cpfAutor]),
        isFalse,
      );
      expect(priv.visivelPara(cpfAutor), isTrue);
    });

    test('processarEventoRemoto descarta story privado de outro CPF', () async {
      final stPriv = criarStory(
        id: 'st_rem_priv',
        visibilidade: VisibilidadePublicacao.privada,
      );
      await TimelineSyncService.processarEventoRemoto(
        {'tipo': 'timeline_story', 'story': stPriv.toJson()},
        cpfLogado: cpfEstranho,
      );
      expect(
        await TimelineRepositorioSqlite.buscarStoryPorId('st_rem_priv'),
        isNull,
      );

      await TimelineSyncService.processarEventoRemoto(
        {'tipo': 'timeline_story', 'story': stPriv.toJson()},
        cpfLogado: cpfAutor,
      );
      expect(
        await TimelineRepositorioSqlite.buscarStoryPorId('st_rem_priv'),
        isNotNull,
      );
    });

    test('exportarSnapshotSocial oculta stories privados de terceiros e seguidores', () async {
      await TimelineRepositorioSqlite.salvarStory(criarStory(id: 'st_s_pub'));
      await TimelineRepositorioSqlite.salvarStory(
        criarStory(
          id: 'st_s_seg',
          visibilidade: VisibilidadePublicacao.somenteSeguidores,
        ),
      );
      await TimelineRepositorioSqlite.salvarStory(
        criarStory(
          id: 'st_s_priv',
          visibilidade: VisibilidadePublicacao.privada,
        ),
      );

      final snapSeg = await TimelineSyncRepositorio.exportarSnapshotSocial(
        cpfDestinatario: cpfSeguidor,
        seguindoCpfs: const [cpfAutor],
        filtrarPrivacidadeParaDestinatario: true,
      );
      final idsSeg = (snapSeg['stories'] as List)
          .map((e) => (e as Map)['id'])
          .toList();
      expect(idsSeg, containsAll(['st_s_pub', 'st_s_seg']));
      expect(idsSeg, isNot(contains('st_s_priv')));

      final snapAutor = await TimelineSyncRepositorio.exportarSnapshotSocial(
        cpfDestinatario: cpfAutor,
        filtrarPrivacidadeParaDestinatario: true,
      );
      final idsAutor = (snapAutor['stories'] as List)
          .map((e) => (e as Map)['id'])
          .toList();
      expect(idsAutor, containsAll(['st_s_pub', 'st_s_seg', 'st_s_priv']));
    });
  });

  group('BotaoAcaoSocialAnimado', () {
    testWidgets('executa callback e atualiza contador com animação ao tocar',
        (tester) async {
      final theme = ThemeController.currentTheme.value;
      var likes = 2;
      var ativo = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => BotaoAcaoSocialAnimado(
                theme: theme,
                icone: ativo
                    ? Icons.thumb_up_alt_rounded
                    : Icons.thumb_up_off_alt_rounded,
                ativo: ativo,
                contagem: likes,
                inclinarAoAtivar: true,
                onTap: () => setState(() {
                  ativo = !ativo;
                  likes += ativo ? 1 : -1;
                }),
              ),
            ),
          ),
        ),
      );

      expect(find.text('2'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.thumb_up_off_alt_rounded));
      await tester.pumpAndSettle();
      expect(ativo, isTrue);
      expect(find.text('3'), findsOneWidget);
      expect(find.byIcon(Icons.thumb_up_alt_rounded), findsOneWidget);
    });
  });
}
