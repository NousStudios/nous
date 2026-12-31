import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:nous/src/core/controllers/navegacao_universal_controller.dart';
import 'package:nous/src/core/services/atualizacao_service.dart';
import 'package:nous/src/core/services/rede_logger_service.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/atualizacao_dialog.dart';
import 'package:nous/src/core/widgets/floating_bottom_nav_bar.dart';
import 'package:nous/src/core/widgets/nav_bar/slot_duplo_giratorio_widget.dart';
import 'package:nous/src/features/busca/views/busca_mapa_view.dart';
import 'package:nous/src/features/chat/views/mensageria_view.dart';
import 'package:nous/src/features/pdv/views/perfis_pdv_view.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    SharedPreferences.setMockInitialValues({});
    tempDir = Directory.systemTemp.createTempSync('nous_nav_test_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (MethodCall methodCall) async => tempDir.path,
    );
  });

  tearDownAll(() {
    try {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    } catch (_) {}
  });

  group('RedeLoggerService', () {
    test('mantém buffer circular limitado e registra erros', () {
      RedeLoggerService.limpar();
      for (var i = 0; i < 130; i++) {
        RedeLoggerService.registrar('Teste', 'Msg $i', erro: i.isEven);
      }
      final regs = RedeLoggerService.registros;
      expect(regs.length, 120);
      expect(regs.first.mensagem, 'Msg 10');
      expect(regs.last.mensagem, 'Msg 129');
      RedeLoggerService.limpar();
    });
  });

  group('FloatingBottomNavBar — Restauração de Última Tela', () {
    test('usuário novo abre BuscaMapaView por padrão', () async {
      final tela = await FloatingBottomNavBar.obterTelaInicialPorCpf(
        '00011122233',
      );
      expect(tela, isA<BuscaMapaView>());
    });

    test('usuário recorrente retorna para a última aba salva do CPF', () async {
      await FloatingBottomNavBar.salvarUltimaAba('12345678900', 0, 1);
      final telaPdv = await FloatingBottomNavBar.obterTelaInicialPorCpf(
        '123.456.789-00',
      );
      expect(telaPdv, isA<PerfisPdvView>());

      await FloatingBottomNavBar.salvarUltimaAba('12345678900', 1, 1);
      final telaChat = await FloatingBottomNavBar.obterTelaInicialPorCpf(
        '12345678900',
      );
      expect(telaChat, isA<MensageriaView>());
    });
  });

  group('NavegacaoUniversalController — Estado e Ocultação', () {
    test('gira slots com memória independente e controla motivos de ocultação',
        () {
      final ctrl = NavegacaoUniversalController.instancia;
      ctrl.resetarParaPadrao();

      expect(ctrl.slotAtivo, 2);
      expect(ctrl.subIndiceAtivo, 0);

      ctrl.girarSlot(2, false, salvarPreferencia: false);
      expect(ctrl.slotAtivo, 2);
      expect(ctrl.subIndiceAtivo, 1);
      expect(ctrl.ultimaTransicao?.direcaoVertical, -1);

      ctrl.tocarSlot(4, salvarPreferencia: false);
      expect(ctrl.slotAtivo, 4);
      expect(ctrl.subIndiceAtivo, 0);
      expect(ctrl.ultimaTransicao?.direcaoVertical, 0);
      expect(ctrl.subIndiceDoSlot(2), 1);

      ctrl.definirOcultoPorMotivo('navegacao_ao_vivo', true);
      ctrl.definirOcultoPorMotivo('mensageria_conversa_aberta', true);
      expect(ctrl.barraOculta, isTrue);

      ctrl.definirOcultoPorMotivo('navegacao_ao_vivo', false);
      expect(ctrl.barraOculta, isTrue);

      ctrl.definirOcultoPorMotivo('mensageria_conversa_aberta', false);
      expect(ctrl.barraOculta, isFalse);

      ctrl.resetarParaPadrao();
    });
  });

  group('SlotDuploGiratorioWidget — Cilindro 3D e Gestos', () {
    testWidgets(
        'arraste curto não gira, arraste longo gira e roda do mouse trava em 1 giro',
        (tester) async {
      final giros = <bool>[];
      int sub = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: StatefulBuilder(
                builder: (context, setState) => SizedBox(
                  width: 80,
                  height: 58,
                  child: SlotDuploGiratorioWidget(
                    theme: ThemeController.currentTheme.value,
                    slot: 2,
                    subIndice: sub,
                    selecionado: true,
                    direcaoPreferidaParaCima: true,
                    icone0: Icons.search,
                    icone1: Icons.play_circle_outline,
                    label0: 'Busca e Mapa',
                    label1: 'Player Universal',
                    onTocar: () {},
                    onGirar: (paraCima) {
                      giros.add(paraCima);
                      setState(() => sub = sub == 0 ? 1 : 0);
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      final alvo = find.byType(SlotDuploGiratorioWidget);

      // Arraste curto para cima: deve retornar sem disparar giro
      await tester.drag(alvo, const Offset(0, -6));
      await tester.pumpAndSettle();
      expect(giros, isEmpty);

      // Arraste longo para cima: dispara exatamente 1 giro para cima
      await tester.drag(alvo, const Offset(0, -40));
      await tester.pumpAndSettle();
      expect(giros, [true]);
      expect(sub, 1);

      // Rajada na rodinha do mouse para baixo: trava garante 1 único giro
      final centro = tester.getCenter(alvo);
      final pointer = TestPointer(1, PointerDeviceKind.mouse);
      await tester.sendEventToBinding(pointer.hover(centro));
      await tester.sendEventToBinding(pointer.scroll(const Offset(0, 40)));
      await tester.sendEventToBinding(pointer.scroll(const Offset(0, 40)));
      await tester.pumpAndSettle();
      expect(giros, [true, false]);
      expect(sub, 0);
    });
  });

  group('FloatingBottomNavBar — Modo Casca Estática', () {
    testWidgets('mantém a mesma instância montada ao girar slots',
        (tester) async {
      final ctrl = NavegacaoUniversalController.instancia;
      ctrl.resetarParaPadrao();

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Stack(
              children: [
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: FloatingBottomNavBar(emCasca: true),
                ),
              ],
            ),
          ),
        ),
      );

      final estadoInicial = tester.state(find.byType(FloatingBottomNavBar));
      ctrl.girarSlot(2, false, salvarPreferencia: false);
      await tester.pumpAndSettle();
      final estadoPosGiro = tester.state(find.byType(FloatingBottomNavBar));

      expect(identical(estadoInicial, estadoPosGiro), isTrue);
      expect(ctrl.slotAtivo, 2);
      expect(ctrl.subIndiceAtivo, 1);
      ctrl.resetarParaPadrao();
    });
  });

  group('AtualizacaoDialog — Reatividade de infoAtualizacao', () {
    testWidgets('atualiza botão Instalar imediatamente quando infoAtualizacao muda',
        (tester) async {
      AtualizacaoService.verificando.value = false;
      AtualizacaoService.baixando.value = false;
      AtualizacaoService.temAtualizacao.value = true;
      AtualizacaoService.infoAtualizacao.value = const InfoAtualizacao(
        versao: '1.1.45',
        nomeVersao: 'v1.1.45',
        urlDownload: 'http://127.0.0.1/antigo.apk',
        descricao: '',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: AtualizacaoDialog(theme: ThemeController.currentTheme.value),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Instalar v1.1.45'), findsOneWidget);

      AtualizacaoService.infoAtualizacao.value = const InfoAtualizacao(
        versao: '1.1.47',
        nomeVersao: 'v1.1.47',
        urlDownload: 'http://127.0.0.1/novo.apk',
        descricao: '',
      );
      await tester.pump();

      expect(find.text('Instalar v1.1.47'), findsOneWidget);
    });
  });
}
