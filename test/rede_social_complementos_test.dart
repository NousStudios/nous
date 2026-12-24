import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/chat/services/chat_rascunhos_service.dart';
import 'package:nous/src/features/timeline/models/publicacao_social.dart';
import 'package:nous/src/features/timeline/services/timeline_repositorio_sqlite.dart';
import 'package:nous/src/features/timeline/services/timeline_service.dart';
import 'package:nous/src/features/timeline/views/dialogs/dialog_opcoes_publicacao.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    SharedPreferences.setMockInitialValues({});
    tempDir = Directory.systemTemp.createTempSync('nous_social_comp_test_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (MethodCall methodCall) async => tempDir.path,
    );
    BancoDadosService.resetDbInstanciaParaTestes();
    await TimelineRepositorioSqlite.obterDb();
  });

  tearDownAll(() async {
    try {
      final db = await BancoDadosService.db;
      await db.close();
    } catch (_) {}
    BancoDadosService.resetDbInstanciaParaTestes();
    try {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    } catch (_) {}
  });

  group('Complementos da Rede Social', () {
    test('PublicacaoSocial.somenteSeguidores preserva round-trip JSON e filtra visibilidade', () {
      final agora = DateTime(2026, 12, 24, 18, 0);
      final pub = PublicacaoSocial(
        id: 'pub_vis_1',
        autorCpf: '11122233344',
        autorNome: 'Autor',
        coautoresCpfs: const ['22233344455'],
        tipo: TipoFeedSocial.fotos,
        texto: 'Post só para seguidores',
        somenteSeguidores: true,
        criadaEm: agora,
        atualizadaEm: agora,
      );

      final restaurada = PublicacaoSocial.fromJson(pub.toJson());
      expect(restaurada.somenteSeguidores, isTrue);

      // Autor vê
      expect(restaurada.visivelPara('111.222.333-44'), isTrue);
      // Coautor vê
      expect(restaurada.visivelPara('22233344455'), isTrue);
      // Seguidor vê
      expect(
        restaurada.visivelPara('99988877766', seguindoCpfs: ['11122233344']),
        isTrue,
      );
      // Desconhecido não vê
      expect(restaurada.visivelPara('99988877766'), isFalse);
      // Público continua visível para todos
      expect(restaurada.copyWith(somenteSeguidores: false).visivelPara('99988877766'), isTrue);
    });

    test('TimelineService.sairDaColaboracao remove coautor e protege autor principal', () async {
      final agora = DateTime(2026, 12, 24, 18, 5);
      final pub = PublicacaoSocial(
        id: 'pub_colab_sair_1',
        autorCpf: '11122233344',
        autorNome: 'Autor Principal',
        coautoresCpfs: const ['22233344455', '33344455566'],
        coautoresPendentesCpfs: const ['44455566677'],
        tipo: TipoFeedSocial.escritos,
        texto: 'Texto em colaboração',
        criadaEm: agora,
        atualizadaEm: agora,
      );
      await TimelineRepositorioSqlite.salvarPublicacao(pub);

      // Autor principal não sai da própria publicação
      final tentativaAutor = await TimelineService.sairDaColaboracao(
        publicacaoId: pub.id,
        usuarioCpf: '11122233344',
      );
      expect(tentativaAutor!.coautoresCpfs, containsAll(['22233344455', '33344455566']));

      // Coautor sai e é removido imediatamente
      final aposSaida = await TimelineService.sairDaColaboracao(
        publicacaoId: pub.id,
        usuarioCpf: '222.333.444-55',
      );
      expect(aposSaida, isNotNull);
      expect(aposSaida!.coautoresCpfs, isNot(contains('22233344455')));
      expect(aposSaida.coautoresCpfs, contains('33344455566'));
      expect(aposSaida.atualizadaEm.isAfter(agora), isTrue);

      final persistida = await TimelineRepositorioSqlite.buscarPublicacaoPorId(pub.id);
      expect(persistida!.coautoresCpfs, equals(['33344455566']));
    });

    test('ChatRascunhosService salva, recupera e limpa rascunhos por conversa isoladamente', () async {
      ChatRascunhosService.salvarChatComDebounce('conv_a', 'Oi, queria pedir 2 marmitas');
      ChatRascunhosService.salvarChatComDebounce('conv_b', 'Mensagem da outra conversa');

      expect(ChatRascunhosService.obterChatSync('conv_a'), 'Oi, queria pedir 2 marmitas');
      expect(ChatRascunhosService.obterChatSync('conv_b'), 'Mensagem da outra conversa');

      await Future<void>.delayed(const Duration(milliseconds: 450));
      expect(await ChatRascunhosService.carregarChat('conv_a'), 'Oi, queria pedir 2 marmitas');

      await ChatRascunhosService.limparChat('conv_a');
      expect(ChatRascunhosService.obterChatSync('conv_a'), isEmpty);
      expect(ChatRascunhosService.obterChatSync('conv_b'), 'Mensagem da outra conversa');
    });

    testWidgets('DialogOpcoesPublicacao exibe Sair da colaboração e Copiar texto para coautor', (tester) async {
      final pub = PublicacaoSocial(
        id: 'pub_menu_1',
        autorCpf: '11122233344',
        autorNome: 'Autor',
        coautoresCpfs: const ['22233344455'],
        tipo: TipoFeedSocial.fotos,
        texto: 'Foto em colaboração',
        criadaEm: DateTime(2026, 12, 24),
        atualizadaEm: DateTime(2026, 12, 24),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => ElevatedButton(
                onPressed: () => DialogOpcoesPublicacao.mostrarMenuOpcoes(
                  ctx,
                  theme: AppTheme.dark,
                  publicacao: pub,
                  ehAutor: false,
                  ehCoautor: DialogOpcoesPublicacao.usuarioEhCoautor(pub, '22233344455'),
                  podeDenunciar: true,
                ),
                child: const Text('Menu'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Menu'));
      await tester.pumpAndSettle();

      expect(find.text('Copiar texto'), findsOneWidget);
      expect(find.text('Sair da colaboração'), findsOneWidget);
      expect(find.text('Excluir publicação'), findsNothing);
    });
  });
}
