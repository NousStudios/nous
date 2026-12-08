import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/pdv/models/cliente.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/providers/helpers/pdv_layout_impressora_helper.dart';
import 'package:nous/src/features/pdv/views/widgets/ajustes_loja/bloco_baixa_estoque_venda_widget.dart';
import 'package:nous/src/features/pdv/views/widgets/nova_venda/botao_hover_forma.dart';
import 'package:nous/src/features/pdv/views/widgets/nova_venda/cliente_seletor_nova_venda_widget.dart';

void main() {
  group('Configuração de Baixa de Estoque ao Vender', () {
    test('Loja mantém padrão true e serializa/desserializa corretamente', () {
      const lojaPadrao = Loja(
        id: 'l1',
        nome: 'Marmitaria',
        cnpj: '',
        telefone: '',
        endereco: '',
        numero: '',
        email: '',
        categorias: '',
        tags: '',
      );
      expect(lojaPadrao.perguntarBaixaEstoqueAoVender, isTrue);

      final lojaDesligada =
          PdvLayoutImpressoraHelper.atualizarPerguntarBaixaEstoqueAoVender(
        lojaPadrao,
        false,
      );
      expect(lojaDesligada.perguntarBaixaEstoqueAoVender, isFalse);

      final json = lojaDesligada.toJson();
      expect(json['perguntarBaixaEstoqueAoVender'], isFalse);

      final restaurada = Loja.fromJson(json);
      expect(restaurada.perguntarBaixaEstoqueAoVender, isFalse);

      // Compatibilidade retroativa quando o campo não existe no JSON antigo
      final jsonAntigo = Map<String, dynamic>.from(json)
        ..remove('perguntarBaixaEstoqueAoVender');
      final restauradaAntiga = Loja.fromJson(jsonAntigo);
      expect(restauradaAntiga.perguntarBaixaEstoqueAoVender, isTrue);
    });

    testWidgets(
      'BlocoBaixaEstoqueVendaWidget exibe título centralizado e alterna estado',
      (tester) async {
        final theme = ThemeController.currentTheme.value;
        var valorAtual = true;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: StatefulBuilder(
                builder: (context, setState) => BlocoBaixaEstoqueVendaWidget(
                  theme: theme,
                  decoracaoBloco: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  podeEditar: true,
                  perguntarBaixaEstoqueAoVender: valorAtual,
                  onAlterarPerguntarBaixaEstoque: (novo) {
                    setState(() => valorAtual = novo);
                  },
                ),
              ),
            ),
          ),
        );

        expect(find.text('Baixa de Estoque ao Vender'), findsOneWidget);
        expect(find.text('Perguntar ao finalizar venda'), findsOneWidget);

        await tester.tap(find.byType(GestureDetector).last);
        await tester.pumpAndSettle();

        expect(valorAtual, isFalse);
        expect(find.text('Não perguntar ao finalizar venda'), findsOneWidget);
      },
    );
  });

  group('Navegação por teclado na Nova Venda', () {
    testWidgets(
      'BotaoHoverForma aceita foco por Tab e acionamento por Enter',
      (tester) async {
        final theme = ThemeController.currentTheme.value;
        var clicou = false;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: BotaoHoverForma(
                theme: theme,
                rotulo: 'Pix',
                selecionada: false,
                aoClicar: () => clicou = true,
              ),
            ),
          ),
        );

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();

        expect(clicou, isTrue);
      },
    );

    testWidgets(
      'ClienteSeletor seleciona primeiro sugerido e avança ao pressionar Enter',
      (tester) async {
        final theme = ThemeController.currentTheme.value;
        final controller = TextEditingController(text: 'Jo');
        final focusNode = FocusNode();
        Cliente? selecionado;
        var avancou = false;

        final cliente = Cliente(id: 'c1', nome: 'João Silva', telefone: '1199');

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ClienteSeletorNovaVendaWidget(
                theme: theme,
                clienteController: controller,
                clienteFocusNode: focusNode,
                clienteSelecionado: null,
                clienteFocado: true,
                sugestoes: [cliente],
                todosClientes: [cliente],
                onClienteFocadoChanged: (_) {},
                onDigitarCliente: (_) {},
                onSelecionarCliente: (c) => selecionado = c,
                onAvancarParaProduto: () => avancou = true,
                onNovoCliente: () {},
                obterDadoPrioritario: (c) => c.telefone,
                decoracaoDoBloco: const BoxDecoration(),
                decoracaoCampo: (label) => InputDecoration(labelText: label),
                tituloDoBloco: (t) => Text(t),
                botaoPequeno: (t, cb) =>
                    TextButton(onPressed: cb, child: Text(t)),
              ),
            ),
          ),
        );

        await tester.tap(find.byType(TextField));
        await tester.pump();
        await tester.testTextInput.receiveAction(TextInputAction.next);
        await tester.pump();

        expect(selecionado?.id, 'c1');
        expect(avancou, isTrue);

        controller.dispose();
        focusNode.dispose();
      },
    );
  });
}
