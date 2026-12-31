import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/core/services/preferencias_soberanas_service.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/chat/models/mensagem_chat.dart';
import 'package:nous/src/features/chat/services/chat_repositorio_sqlite.dart';
import 'package:nous/src/features/chat/services/chat_service.dart';
import 'package:nous/src/features/pdv/models/categoria_loja.dart';
import 'package:nous/src/features/pdv/models/configuracoes_impressora.dart';
import 'package:nous/src/features/pdv/models/grupo_componentes_loja.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/services/loja/consolidador_loja_local.dart';
import 'package:nous/src/features/pdv/services/outbox_pdv_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    tempDir = await Directory.systemTemp.createTemp('nous_sync_prefs_');

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (MethodCall methodCall) async => tempDir.path,
    );
    SharedPreferences.setMockInitialValues({});
    BancoDadosService.resetDbInstanciaParaTestes();
  });

  tearDownAll(() async {
    PreferenciasSoberanasService.aoSalvarSincronizavel = null;
    try {
      await tempDir.delete(recursive: true);
    } catch (_) {}
  });

  group('PreferenciasSoberanasService e ThemeController em tempo real', () {
    test(
        'dispara hook para chaves sincronizáveis e ignora chaves estritamente locais',
        () async {
      final disparadas = <String>[];
      PreferenciasSoberanasService.aoSalvarSincronizavel =
          (chave, valor, atualizadoEm) {
        disparadas.add(chave);
      };

      await PreferenciasSoberanasService.salvarTexto(
        'mapa_compartilhar_localizacao_12345678900',
        'true',
      );
      await PreferenciasSoberanasService.salvarLista(
        'nous_conversas_silenciadas_12345678900',
        ['conv_1'],
      );
      await PreferenciasSoberanasService.salvarTexto(
        'mapa_compartilhar_localizacao',
        'true',
      );
      await PreferenciasSoberanasService.salvarTexto(
        'biometria_cpf_vinculado',
        '12345678900',
      );
      await PreferenciasSoberanasService.salvarTexto(
        'nous_servidor_externo_nuvem',
        'https://exemplo.com',
      );
      await PreferenciasSoberanasService.salvarTexto(
        'chat_ultima_sync_loja_1',
        '2026-12-02T10:00:00Z',
      );

      expect(disparadas, contains('mapa_compartilhar_localizacao_12345678900'));
      expect(disparadas, contains('nous_conversas_silenciadas_12345678900'));
      expect(disparadas, isNot(contains('biometria_cpf_vinculado')));
      expect(disparadas, isNot(contains('nous_servidor_externo_nuvem')));
      expect(disparadas, isNot(contains('chat_ultima_sync_loja_1')));

      final exportadas = await PreferenciasSoberanasService.exportarDoCpf(
        '123.456.789-00',
      );
      final chavesExportadas = exportadas.map((e) => e['chave']).toSet();
      expect(chavesExportadas, contains('mapa_compartilhar_localizacao_12345678900'));
      expect(chavesExportadas, contains('nous_conversas_silenciadas_12345678900'));
      expect(chavesExportadas, isNot(contains('mapa_compartilhar_localizacao')));
      expect(chavesExportadas, isNot(contains('biometria_cpf_vinculado')));
    });

    test(
        'mesclarRemotas espelha SharedPreferences, emite stream e atualiza ThemeController ao vivo',
        () async {
      const cpfMascarado = '987.654.321-00';
      const cpfLimpo = '98765432100';

      await ThemeController.init();
      await ThemeController.carregarTemaDoUsuario(cpfMascarado);

      final temaInicial = ThemeController.currentTheme.value;
      final temaRemoto = temaInicial.copyWith(fontScale: 1.3);

      final atualizadasStream = <Set<String>>[];
      final sub = PreferenciasSoberanasService.aoAtualizarRemotas.listen(
        atualizadasStream.add,
      );

      final futuro = DateTime.now().add(const Duration(minutes: 5));
      final aplicadas = await PreferenciasSoberanasService.mesclarRemotas([
        {
          'chave': 'nous_current_theme_$cpfLimpo',
          'valor': jsonEncode(temaRemoto.toJson()),
          'atualizado_em': futuro.toIso8601String(),
        },
        {
          'chave': 'mapa_exibir_local_usuario',
          'valor': 'false',
          'atualizado_em': futuro.toIso8601String(),
        },
      ]);

      await Future<void>.delayed(const Duration(milliseconds: 50));
      await sub.cancel();

      expect(aplicadas, contains('nous_current_theme_$cpfLimpo'));
      expect(aplicadas, contains('mapa_exibir_local_usuario'));
      expect(atualizadasStream, isNotEmpty);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('mapa_exibir_local_usuario'), equals('false'));
      expect(ThemeController.currentTheme.value.fontScale, closeTo(1.3, 0.001));
    });
  });

  group('ConsolidadorLojaLocal: Impressora, Layout e Modelos Ativos', () {
    Loja criarLoja({
      required ConfiguracoesImpressora impressora,
      DateTime? dadosAtualizadosEm,
      bool layoutExpandido = false,
      String tipoLayoutMaior = '',
    }) {
      return Loja(
        id: 'loja_cfg_1',
        cpfDonoOriginal: '12345678900',
        nome: 'Loja Config',
        cnpj: '',
        telefone: '',
        endereco: '',
        numero: '',
        email: '',
        categorias: '',
        tags: '',
        configuracoesImpressora: impressora,
        dadosAtualizadosEm: dadosAtualizadosEm,
        layoutExpandido: layoutExpandido,
        tipoLayoutMaior: tipoLayoutMaior,
      );
    }

    test(
        'checkboxes/rodapé de impressora propagam mesmo quando remetente não tem hardware cadastrado, preservando hardware local do receptor',
        () {
      final lojaPcComUsb = criarLoja(
        impressora: ConfiguracoesImpressora(
          tipoConexao: 'usb',
          nomeImpressora: 'ELGIN i9',
          camposClienteComanda: const ['nome'],
          imprimirAutomaticoAoConcluir: false,
          rodape: 'Antigo',
          atualizadaEm: DateTime(2026, 12, 2, 10, 0),
        ),
        dadosAtualizadosEm: DateTime(2026, 12, 2, 10, 0),
      );

      final lojaCelularSemHardware = criarLoja(
        impressora: ConfiguracoesImpressora(
          tipoConexao: 'usb',
          nomeImpressora: '',
          enderecoRede: '',
          camposClienteComanda: const ['nome', 'telefone', 'divida'],
          camposClientePersonalizados: true,
          imprimirAutomaticoAoConcluir: true,
          rodape: 'Obrigado pela preferência!',
          tamanhoFonte: 'grande',
          atualizadaEm: DateTime(2026, 12, 2, 10, 5),
        ),
        dadosAtualizadosEm: DateTime(2026, 12, 2, 10, 5),
      );

      final consolidada = ConsolidadorLojaLocal.consolidar(
        lojaCelularSemHardware,
        lojaPcComUsb,
      );

      // Opções configuracionais da mudança mais recente venceram
      expect(
        consolidada.configuracoesImpressora.camposClienteComanda,
        equals(['nome', 'telefone', 'divida']),
      );
      expect(consolidada.configuracoesImpressora.imprimirAutomaticoAoConcluir, isTrue);
      expect(consolidada.configuracoesImpressora.rodape, equals('Obrigado pela preferência!'));
      expect(consolidada.configuracoesImpressora.tamanhoFonte, equals('grande'));

      // Hardware físico local do PC foi preservado!
      expect(consolidada.configuracoesImpressora.nomeImpressora, equals('ELGIN i9'));
      expect(consolidada.configuracoesImpressora.tipoConexao, equals('usb'));
    });

    test('layoutExpandido e tipoLayoutMaior preservam preferência local do dispositivo', () {
      final lojaAntiga = criarLoja(
        impressora: const ConfiguracoesImpressora(),
        dadosAtualizadosEm: DateTime(2026, 12, 2, 10, 0),
        layoutExpandido: false,
        tipoLayoutMaior: 'padrao',
      );
      final lojaNova = criarLoja(
        impressora: const ConfiguracoesImpressora(),
        dadosAtualizadosEm: DateTime(2026, 12, 2, 10, 10),
        layoutExpandido: true,
        tipoLayoutMaior: 'caixa_lateral',
      );

      final consolidada = ConsolidadorLojaLocal.consolidar(lojaNova, lojaAntiga);
      expect(consolidada.layoutExpandido, isFalse);
      expect(consolidada.tipoLayoutMaior, equals('padrao'));
    });

    test('CategoriaLoja e GrupoComponentesLoja serializam ativo com fallback true', () {
      final catDesativada = CategoriaLoja.nova(nome: 'Bebidas', ativo: false);
      final catRestaurada = CategoriaLoja.fromJson(catDesativada.toJson());
      expect(catRestaurada.ativo, isFalse);

      final catLegada = CategoriaLoja.fromJson({'id': 'c1', 'nome': 'Lanches'});
      expect(catLegada.ativo, isTrue);

      final grpDesativado = GrupoComponentesLoja.novo(nome: 'Adicionais', ativo: false);
      final grpRestaurado = GrupoComponentesLoja.fromJson(grpDesativado.toJson());
      expect(grpRestaurado.ativo, isFalse);

      final grpLegado = GrupoComponentesLoja.fromJson({'id': 'g1', 'nome': 'Molhos'});
      expect(grpLegado.ativo, isTrue);
    });
  });

  group('OutboxPdvService multi-loja e Chat favoritar mensagem', () {
    test('OutboxPdvService.drenarPendentes sem lojaId drena múltiplas lojas', () async {
      await OutboxPdvService.enfileirarEvento(
        id: 'evt_l1',
        entidadeTipo: 'pedido',
        entidadeId: 'p1',
        lojaId: 'loja_a',
        tipoEvento: 'pedido_atualizado',
        payload: {'id': 'p1'},
      );
      await OutboxPdvService.enfileirarEvento(
        id: 'evt_l2',
        entidadeTipo: 'pedido',
        entidadeId: 'p2',
        lojaId: 'loja_b',
        tipoEvento: 'pedido_atualizado',
        payload: {'id': 'p2'},
      );

      final lojasDrenadas = <String>[];
      final res = await OutboxPdvService.drenarPendentes(
        despachante: (evento) async {
          lojasDrenadas.add(evento['loja_id'].toString());
          return true;
        },
      );

      expect(res.entregues, greaterThanOrEqualTo(2));
      expect(lojasDrenadas, containsAll(['loja_a', 'loja_b']));
    });

    test('ChatRepositorioSqlite.alternarFavoritaMensagem aceita valor explícito', () async {
      final msg = MensagemChat(
        id: 'msg_fav_1',
        conversaId: 'conv_fav_1',
        remetenteId: '11122233344',
        remetenteNome: 'Teste',
        texto: 'Olá',
        dataHora: DateTime(2026, 12, 2, 12, 0),
      );
      await ChatService.salvarMensagem(msg);

      final fav1 = await ChatRepositorioSqlite.alternarFavoritaMensagem(
        msg.id,
        favoritar: true,
      );
      expect(fav1, isTrue);

      final fav2 = await ChatRepositorioSqlite.alternarFavoritaMensagem(
        msg.id,
        favoritar: false,
      );
      expect(fav2, isFalse);
    });
  });
}
