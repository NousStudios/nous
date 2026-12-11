import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/leitor_pdf_nous_widget.dart';
import 'package:nous/src/features/auth/models/usuario_nous.dart';
import 'package:nous/src/features/chat/models/mensagem_chat.dart';
import 'package:nous/src/features/chat/services/imagem_para_pdf_service.dart';
import 'package:nous/src/features/chat/views/widgets/cards/card_mensagem_arquivo.dart';
import 'package:nous/src/features/chat/views/widgets/visualizador_imagem_chat_dialog.dart';
import 'package:nous/src/features/chat/views/widgets/visualizador_pdf_chat_dialog.dart';
import 'package:nous/src/features/timeline/views/dialogs/dialog_enviar_publicacao_chat.dart';

// PNG 1x1 transparente válido para testes de conversão em PDF e exibição de imagem.
final Uint8List _png1x1 = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

void main() {
  test('ImagemParaPdfService converte PNG em bytes de PDF válidos', () async {
    final pdfBytes = await ImagemParaPdfService.converterBytesParaPdf(_png1x1);
    expect(pdfBytes.length, greaterThan(100));
    final cabecalho = ascii.decode(pdfBytes.sublist(0, 5), allowInvalid: true);
    expect(cabecalho, '%PDF-');
  });

  test('ImagemParaPdfService gera nome .pdf a partir do caminho da imagem', () {
    expect(
      ImagemParaPdfService.gerarNomePdf('/tmp/pasta/pedido_0042.png'),
      'pedido_0042.pdf',
    );
  });

  testWidgets(
    'VisualizadorImagemChatDialog exibe botão Transformar em PDF ao lado de Baixar e Encaminhar',
    (tester) async {
      late Directory dirTemp;
      late File imgFile;
      await tester.runAsync(() async {
        dirTemp = await Directory.systemTemp.createTemp('nous_img_test_');
        imgFile = File('${dirTemp.path}/teste.png');
        await imgFile.writeAsBytes(_png1x1);
      });

      final theme = AppTheme();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: VisualizadorImagemChatDialog(
              caminhoImagem: imgFile.path,
              theme: theme,
              permitirDownload: true,
              permitirEncaminhar: true,
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.byTooltip('Baixar imagem'), findsOneWidget);
      expect(find.byTooltip('Transformar em PDF'), findsOneWidget);
      expect(find.byTooltip('Encaminhar imagem'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(() async {
        if (dirTemp.existsSync()) {
          await dirTemp.delete(recursive: true);
        }
      });
    },
  );

  testWidgets(
    'DialogEnviarPublicacaoChat no modo personalizado oculta Story e usa título customizado',
    (tester) async {
      final theme = AppTheme();
      final usuario = UsuarioNous(
        cpf: '12345678901',
        nome: 'Maria Silva',
        dataNascimento: '10/05/1995',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DialogEnviarPublicacaoChat(
              theme: theme,
              remetente: usuario,
              tituloDialogo: 'Compartilhar Pedido no Chat',
              exibirBotaoStory: false,
              aoEnviarParaDestino: (_) async {},
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Compartilhar Pedido no Chat'), findsOneWidget);
      expect(find.text('Publicar no seu Story'), findsNothing);
    },
  );

  testWidgets(
    'VisualizadorPdfChatDialog exibe barra superior completa e LeitorPdfNousWidget',
    (tester) async {
      late Directory dirTemp;
      late File pdfFile;
      await tester.runAsync(() async {
        dirTemp = await Directory.systemTemp.createTemp('nous_pdf_test_');
        pdfFile = File('${dirTemp.path}/catalogo.pdf');
        final bytes = await ImagemParaPdfService.converterBytesParaPdf(_png1x1);
        await pdfFile.writeAsBytes(bytes);
      });

      final theme = AppTheme();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: VisualizadorPdfChatDialog(
              caminhoPdf: pdfFile.path,
              nomeArquivo: 'catalogo.pdf',
              tamanhoBytes: 2048,
              theme: theme,
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('catalogo.pdf'), findsOneWidget);
      expect(find.text('PDF • 2.0 KB'), findsOneWidget);
      expect(find.byTooltip('Baixar PDF'), findsOneWidget);
      expect(find.byTooltip('Encaminhar PDF'), findsOneWidget);
      expect(find.byTooltip('Abrir em outro aplicativo'), findsOneWidget);
      expect(find.byType(LeitorPdfNousWidget), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(() async {
        if (dirTemp.existsSync()) {
          await dirTemp.delete(recursive: true);
        }
      });
    },
  );

  testWidgets(
    'CardMensagemArquivo renderiza prévia LeitorPdfNousWidget quando PDF existe localmente',
    (tester) async {
      late Directory dirTemp;
      late File pdfFile;
      await tester.runAsync(() async {
        dirTemp = await Directory.systemTemp.createTemp('nous_card_pdf_');
        pdfFile = File('${dirTemp.path}/pedido.pdf');
        final bytes = await ImagemParaPdfService.converterBytesParaPdf(_png1x1);
        await pdfFile.writeAsBytes(bytes);
      });

      final theme = AppTheme();
      final msg = MensagemChat(
        id: 'm1',
        conversaId: 'c1',
        remetenteId: '12345678901',
        remetenteNome: 'Maria',
        texto: '',
        tipo: 'arquivo',
        caminhoAnexo: pdfFile.path,
        nomeAnexo: 'pedido.pdf',
        tamanhoAnexo: 1024,
        dataHora: DateTime(2026, 12, 10),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CardMensagemArquivo(
              msg: msg,
              enviadaPorMim: true,
              theme: theme,
              onAbrir: () {},
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.byType(LeitorPdfNousWidget), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(() async {
        if (dirTemp.existsSync()) {
          await dirTemp.delete(recursive: true);
        }
      });
    },
  );
}
