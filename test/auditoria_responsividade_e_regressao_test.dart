import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/auth/views/widgets/cadastrar_apelido_dialog.dart';
import 'package:nous/src/features/autogestao/educacao/models/curso_autogerido.dart';
import 'package:nous/src/features/chat/models/mensagem_chat.dart';
import 'package:nous/src/features/chat/views/dialogs/dialog_historico_edicoes.dart';
import 'package:nous/src/features/notificacoes/providers/notificacoes_provider.dart';
import 'package:nous/src/features/pdv/models/categoria_loja.dart';
import 'package:nous/src/features/pdv/models/configuracoes_impressora.dart';
import 'package:nous/src/features/pdv/models/grupo_componentes_loja.dart';
import 'package:nous/src/features/pdv/models/item_loja.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/services/rede_local/handlers/helpers/cardapio_web_comanda_builder_helper.dart';
import 'package:nous/src/features/pdv/services/rede_local/handlers/helpers/cardapio_web_html_template.dart';
import 'package:nous/src/features/pdv/views/widgets/ajustar_imagem_dialog.dart';
import 'package:nous/src/features/pdv/views/widgets/backup_dialog.dart';
import 'package:nous/src/features/pdv/views/widgets/criar_perfil_dialog.dart';
import 'package:nous/src/features/pdv/views/widgets/modo_balcao/dialogo_componentes_balcao.dart';
import 'package:nous/src/features/pdv/views/widgets/venda_concluida_dialog.dart';
import 'package:nous/src/features/timeline/views/widgets/perfil_section/opcoes_aba_timeline_dialog.dart';
import 'package:provider/provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final themeEscuro = AppTheme.dark;

  Future<void> abrirEVerificarSemOverflow(
    WidgetTester tester, {
    required Size tamanho,
    required void Function(BuildContext ctx) aoAbrir,
    required String textoEsperado,
  }) async {
    tester.view.physicalSize = tamanho;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final auth = AuthProvider();
    final pdv = PdvProvider();
    final notif = NotificacoesProvider();

    try {
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: auth),
            ChangeNotifierProvider<PdvProvider>.value(value: pdv),
            ChangeNotifierProvider<NotificacoesProvider>.value(value: notif),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (ctx) => Center(
                  child: ElevatedButton(
                    onPressed: () => aoAbrir(ctx),
                    child: const Text('Abrir'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Abrir'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(tester.takeException(), isNull);
      expect(find.text(textoEsperado), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    } finally {
      auth.dispose();
      pdv.dispose();
      notif.dispose();
    }
  }

  group('Responsividade mobile estreito (360x640, teclado 360x380) e desktop (1280x720)', () {
    for (final tamanho in const [
      Size(360, 640),
      Size(360, 380),
      Size(1280, 720),
    ]) {
      testWidgets('CadastrarApelidoDialog sem overflow em $tamanho', (tester) async {
        await abrirEVerificarSemOverflow(
          tester,
          tamanho: tamanho,
          aoAbrir: (ctx) => CadastrarApelidoDialog.mostrar(
            ctx,
            cpf: '52998224725',
            theme: themeEscuro,
          ),
          textoEsperado: 'Identificação do Usuário',
        );
      });

      testWidgets('BackupDialog sem overflow em $tamanho', (tester) async {
        await abrirEVerificarSemOverflow(
          tester,
          tamanho: tamanho,
          aoAbrir: (ctx) => BackupDialog.mostrar(ctx, theme: themeEscuro),
          textoEsperado: 'Backup dos dados',
        );
      });

      testWidgets('CriarPerfilDialog sem overflow em $tamanho', (tester) async {
        await abrirEVerificarSemOverflow(
          tester,
          tamanho: tamanho,
          aoAbrir: (ctx) => showCriarPerfilDialog(ctx),
          textoEsperado: 'Categoria da Loja ou Função',
        );
      });

      testWidgets('OpcoesAbaTimelineDialog sem overflow em $tamanho', (tester) async {
        await abrirEVerificarSemOverflow(
          tester,
          tamanho: tamanho,
          aoAbrir: (ctx) => OpcoesAbaTimelineDialog.mostrarOpcoes(
            ctx,
            theme: themeEscuro,
            nomeTimeline: 'Fotos e Galeria Principal do Perfil',
            suportaGaleria: true,
            estaEmGaleria: false,
          ),
          textoEsperado: 'Ocultar timeline do perfil',
        );
      });

      testWidgets('DialogHistoricoEdicoes sem overflow em $tamanho', (tester) async {
        final msg = MensagemChat(
          id: 'm1',
          conversaId: 'c1',
          remetenteId: '52998224725',
          remetenteNome: 'João',
          destinatarioId: '11144477735',
          texto: 'Versão final editada',
          dataHora: DateTime(2026, 12, 20, 10, 0),
          historicoEdicoes: List.generate(
            8,
            (i) => {
              'textoAnterior': 'Texto anterior longo número $i para testar rolagem em telas estreitas',
              'dataHoraEdicao': DateTime(2026, 12, 20, 9, i).toIso8601String(),
            },
          ),
        );
        await abrirEVerificarSemOverflow(
          tester,
          tamanho: tamanho,
          aoAbrir: (ctx) => DialogHistoricoEdicoes.mostrar(
            ctx,
            theme: themeEscuro,
            msg: msg,
          ),
          textoEsperado: 'Histórico de Edições',
        );
      });

      testWidgets('DialogoComponentesBalcao sem overflow em $tamanho', (tester) async {
        final item = const ItemVendido(
          itemId: 'i1',
          nomeItem: 'X-Tudo Artesanal Especial',
          precoItem: 28.0,
          quantidade: 1,
        );
        final grupos = const [
          GrupoComponentesLoja(
            id: 'g1',
            nome: 'Adicionais',
            itemIds: ['ad1', 'ad2'],
          ),
        ];
        final itens = const [
          ItemLoja(id: 'ad1', nome: 'Bacon Extra Crocante', preco: '4,50'),
          ItemLoja(id: 'ad2', nome: 'Queijo Cheddar Cremoso', preco: '3,50'),
        ];
        await abrirEVerificarSemOverflow(
          tester,
          tamanho: tamanho,
          aoAbrir: (ctx) => DialogoComponentesBalcao.mostrar(
            context: ctx,
            theme: themeEscuro,
            item: item,
            grupos: grupos,
            itens: itens,
          ),
          textoEsperado: 'Adicionais',
        );
      });

      testWidgets('AjustarImagemDialog sem overflow em $tamanho', (tester) async {
        await abrirEVerificarSemOverflow(
          tester,
          tamanho: tamanho,
          aoAbrir: (ctx) => AjustarImagemDialog.mostrar(
            ctx,
            theme: themeEscuro,
            caminhoImagem: 'caminho_inexistente_teste.jpg',
          ),
          textoEsperado: 'Ajustar e Recortar Imagem',
        );
      });

      testWidgets('VendaConcluidaDialog sem overflow em $tamanho', (tester) async {
        final pedido = PedidoLoja(
          id: 'ped_resp_1',
          numero: 42,
          clienteNome: 'Cliente Mobile',
          produtoNome: 'Marmita Executiva',
          dataHora: DateTime(2026, 12, 24, 12, 0),
          valor: 35.0,
          formaPagamento: 'Pix',
          status: StatusPedido.aceito,
          comanda: 'Pedido #0042\n1x Marmita Executiva   35,00',
        );
        await abrirEVerificarSemOverflow(
          tester,
          tamanho: tamanho,
          aoAbrir: (ctx) => VendaConcluidaDialog.mostrar(
            ctx,
            theme: themeEscuro,
            pedido: pedido,
            configuracoesImpressora: const ConfiguracoesImpressora(),
          ),
          textoEsperado: 'Venda concluída',
        );
      });
    }
  });

  group('Regressão de modularização (Cardápio Web e Educação)', () {
    test('CardapioWebHtmlTemplate injeta todos os snippets sem placeholders residuais', () {
      final html = CardapioWebHtmlTemplate.html;
      expect(html, contains('<!DOCTYPE html>'));
      expect(html, contains('carregarCatalogo()'));
      expect(html, contains('async function enviarPedidoFinal()'));
      expect(html, contains('nousstudios.com.br'));
      expect(html.contains('/*__JS_CATALOGO_WEB__*/'), isFalse);
      expect(html.contains('/*__JS_PEDIDO_WEB__*/'), isFalse);
      expect(html.contains('/*__CSS_CHAT_HIST__*/'), isFalse);
      expect(html.contains('/*__JS_MAPA_FRETE__*/'), isFalse);
    });

    test('CardapioWebComandaBuilderHelper calcula itens, categoria, adicionais e comanda', () {
      final loja = Loja(
        id: 'lj_1',
        nome: 'Lanchonete Popular',
        cnpj: '12.345.678/0001-99',
        telefone: '11999998888',
        endereco: 'Rua A',
        numero: '10',
        email: 'loja@nous.local',
        categorias: 'Lanches',
        tags: 'lanches',
        itensLoja: const [
          ItemLoja(id: 'it_1', nome: 'Lanche Base', preco: '10,00'),
          ItemLoja(id: 'op_1', nome: 'Ovo', preco: '2,50'),
        ],
        categoriasLoja: const [
          CategoriaLoja(
            id: 'cat_1',
            nome: 'Artesanais',
            preco: '5,00',
            itemIds: ['it_1'],
          ),
        ],
      );

      final res = CardapioWebComandaBuilderHelper.processarItens(
        itensRaw: [
          {
            'itemId': 'it_1',
            'categoriaId': 'cat_1',
            'quantidade': 2,
            'comentario': 'Bem passado',
            'opcoesIds': ['op_1'],
          },
        ],
        loja: loja,
        parsePreco: (s) => double.parse(s.replaceAll(',', '.')),
      );

      expect(res.itens, hasLength(1));
      expect(res.subtotal, closeTo(35.0, 0.001));
      expect(res.textoItens, contains('2x Lanche Base'));
      expect(res.textoItens, contains('Obs: Bem passado'));

      final comanda = CardapioWebComandaBuilderHelper.montarComanda(
        loja: loja,
        proximoNumero: 7,
        agora: DateTime(2026, 12, 24, 15, 30),
        ehAgendado: false,
        agendadoPara: null,
        nomeCli: 'Ana',
        cpfCli: '52998224725',
        telefoneCli: '11999998888',
        tipoEntrega: 'entrega',
        enderecoCompleto: 'Rua A, 10',
        textoItens: res.textoItens,
        subtotal: res.subtotal,
        origemFrete: 'faixa_km',
        valorFrete: 5.0,
        totalFinal: 40.0,
        formaPag: 'Dinheiro',
        valorRecebido: 50.0,
        troco: 10.0,
        comentarioComAgendamento: '',
      );

      expect(comanda, contains('Pedido #0007'));
      expect(comanda, contains('40,00'));
      expect(comanda, contains('Troco para'));
      expect(comanda, contains('nousstudios.com.br'));
    });

    test('CursoAutogerido reexporta componentes e preserva round-trip JSON', () {
      final curso = CursoAutogerido(
        id: 'cur_1',
        titulo: 'Economia Solidária',
        descricao: 'Curso introdutório',
        professorCpf: '52998224725',
        professorNome: 'Prof. Paulo',
        bibliografia: [
          LivroBibliografiaCurso(
            id: 'liv_1',
            titulo: 'Autogestão na Prática',
            caminhoRelativo: 'anexos/livro.pdf',
            adicionadoEm: DateTime(2026, 12, 1),
          ),
        ],
        criadoEm: DateTime(2026, 12, 1),
        atualizadaEm: DateTime(2026, 12, 1),
      );
      final restaurado = CursoAutogerido.fromJson(curso.toJson());
      expect(restaurado.id, 'cur_1');
      expect(restaurado.bibliografia, hasLength(1));
      expect(restaurado.bibliografia.first.titulo, 'Autogestão na Prática');
    });
  });
}
