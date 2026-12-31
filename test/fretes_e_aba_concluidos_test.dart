import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/features/chat/services/helpers/chat_identidade_helper.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/delivery/models/corrida_frete.dart';
import 'package:nous/src/features/delivery/services/corridas_repositorio.dart';
import 'package:nous/src/features/delivery/services/delivery_service.dart';
import 'package:nous/src/features/pdv/models/gasto_diario.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/models/registro_acao.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/services/lojas_service.dart';
import 'package:nous/src/features/pdv/views/widgets/gestao_loja/bloco_pedidos_gestao_widget.dart';
import 'package:nous/src/features/pdv/views/widgets/gestao_loja_container.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    SharedPreferences.setMockInitialValues({});
    tempDir = Directory.systemTemp.createTempSync('nous_fretes_concluidos_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (MethodCall methodCall) async => tempDir.path,
    );
    BancoDadosService.resetDbInstanciaParaTestes();
    await BancoDadosService.db;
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

  group('Fretes e Viagens - Anti-loop e Persistência Incremental', () {
    test(
      'DeliveryService.processarRecepcaoRede não dispara notificarMudanca quando corrida recebida é idêntica à local',
      () async {
        final agora = DateTime(2026, 12, 17, 18, 0);
        final corrida = CorridaFrete(
          id: 'corrida_idempotente_1',
          solicitanteCpf: '11122233344',
          solicitanteNome: 'Cliente',
          origemEndereco: 'Rua A, 10',
          destinoEndereco: 'Rua B, 20',
          valorProposto: 35.0,
          valorFinal: 35.0,
          formaPagamento: 'Pix',
          criadaEm: agora,
          atualizadaEm: agora,
        );

        ChatIdentidadeHelper.definirCpfAtivoSessao('11122233344');
        addTearDown(ChatIdentidadeHelper.resetarSessaoParaTestes);
        await CorridasRepositorio.salvar(corrida);

        var notificacoes = 0;
        void listener() => notificacoes++;
        DeliveryService.atualizacoesCorridasNotifier.addListener(listener);
        try {
          // Recebe exatamente a mesma corrida (sem evolução de estado/timestamp)
          await DeliveryService.processarRecepcaoRede(corrida.toJson());
          expect(notificacoes, 0);

          // Recebe com atualização real de status e timestamp posterior
          final corridaAtualizada = corrida.copyWith(
            status: StatusCorridaFrete.concluida,
            atualizadaEm: agora.add(const Duration(minutes: 5)),
          );
          await DeliveryService.processarRecepcaoRede(
            corridaAtualizada.toJson(),
          );
          expect(notificacoes, 1);
        } finally {
          DeliveryService.atualizacoesCorridasNotifier.removeListener(listener);
        }
      },
    );

    test(
      'PdvProvider.registrarPedidoRotaIncremental persiste pedido, ação e gasto sem apagar pedidos anteriores',
      () async {
        const cpf = '11122233344';
        const lojaId = 'loja_fretes_incremental_1';
        final agora = DateTime.now();

        final pedidoAntigo = PedidoLoja(
          id: 'ped_antigo_fiado',
          numero: 1,
          clienteNome: 'Zé Preto',
          produtoNome: 'Frete antigo',
          dataHora: agora.subtract(const Duration(days: 5)),
          valor: 100.0,
          status: StatusPedido.concluido,
          formaPagamento: 'A Prazo',
          quitado: false,
          valorPago: 0.0,
          lojaId: lojaId,
        );

        final loja = Loja(
          id: lojaId,
          cpfDonoOriginal: cpf,
          nome: 'Fretes Express',
          cnpj: '',
          telefone: '',
          endereco: '',
          numero: '',
          email: '',
          categorias: 'Fretes e Viagens',
          tags: 'frete',
          pedidosLoja: [pedidoAntigo],
        );

        final pdv = PdvProvider();
        await pdv.entrarComCpf(cpf);
        await pdv.adicionarOuAtualizarLoja(loja);

        final novoPedido = PedidoLoja(
          id: 'ped_rota_nova_2',
          numero: 2,
          clienteNome: 'Maria',
          produtoNome: 'Rota Centro -> Bairro',
          dataHora: agora,
          valor: 50.0,
          status: StatusPedido.concluido,
          formaPagamento: 'Dinheiro',
          quitado: true,
          valorPago: 50.0,
          lojaId: lojaId,
          atualizadaEm: agora,
        );
        final acao = RegistroAcao.criarEncadeada(
          id: 'acao_rota_2',
          cpfAutor: cpf,
          nomeAutor: 'Motorista',
          emailAutor: '',
          tipo: TipoAcao.novaVenda,
          descricao: 'Nova rota',
          dataHora: agora,
          acoesExistentes: const [],
        );
        final gasto = GastoDiario.novo(
          valor: 15.0,
          descricao: 'Combustível',
          autorNome: 'Motorista',
          autorCpf: cpf,
          formaPagamento: 'Dinheiro',
          pago: true,
        );

        await pdv.registrarPedidoRotaIncremental(
          lojaId: lojaId,
          pedido: novoPedido,
          acoesCriadas: [acao],
          gasto: gasto,
          atualizadaEm: agora,
        );

        final antigoBanco =
            await LojasService.buscarPedidoPorId(lojaId, 'ped_antigo_fiado');
        final novoBanco =
            await LojasService.buscarPedidoPorId(lojaId, 'ped_rota_nova_2');
        expect(antigoBanco, isNotNull);
        expect(novoBanco, isNotNull);
        expect(novoBanco!.valor, 50.0);
        expect(pdv.buscarPorId(lojaId)!.gastosDiarios.length, 1);
      },
    );
  });

  group('Gestão do Perfil - Aba Concluídos', () {
    testWidgets(
      'Mostra apenas concluídos de hoje por padrão e exibe anteriores ao buscar por cliente, número ou data',
      (tester) async {
        final agora = DateTime.now();
        final ontem = agora.subtract(const Duration(days: 1));
        final ontemDataStr =
            '${ontem.day.toString().padLeft(2, '0')}/${ontem.month.toString().padLeft(2, '0')}';

        final pedidoHoje = PedidoLoja(
          id: 'ped_hoje_1',
          numero: 12,
          clienteNome: 'João Hoje',
          produtoNome: 'Marmita P',
          dataHora: agora,
          valor: 22.0,
          status: StatusPedido.concluido,
          formaPagamento: 'Pix',
          quitado: true,
          valorPago: 22.0,
          lojaId: 'loja_gestao_teste',
        );

        final pedidoOntem = PedidoLoja(
          id: 'ped_ontem_1',
          numero: 5,
          clienteNome: 'Zé Preto',
          produtoNome: 'Frete Ontem',
          dataHora: ontem,
          valor: 150.0,
          status: StatusPedido.concluido,
          formaPagamento: 'A Prazo',
          quitado: false,
          valorPago: 0.0,
          lojaId: 'loja_gestao_teste',
        );

        await tester.pumpWidget(
          ChangeNotifierProvider<PdvProvider>(
            create: (_) => PdvProvider(),
            child: MaterialApp(
              home: Scaffold(
                body: SingleChildScrollView(
                  child: BlocoPedidosGestaoWidget(
                    theme: AppTheme.dark,
                    lojaId: 'loja_gestao_teste',
                    autorCpf: '11122233344',
                    autorNome: 'Operador',
                    autorEmail: '',
                    decoracaoBloco: BoxDecoration(
                      color: AppTheme.dark.cardBackgroundColor,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    abaPedidos: AbaPedidos.concluidos,
                    aoTrocarAbaPedidos: (_) {},
                    pedidos: [pedidoHoje, pedidoOntem],
                    clientes: const [],
                    aoAceitar: (_) {},
                    aoRecusar: (_) {},
                    aoConcluir: (_) {},
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Por padrão, apenas o pedido concluído de hoje aparece
        expect(find.textContaining('João Hoje'), findsOneWidget);
        expect(find.textContaining('Zé Preto'), findsNothing);

        // Busca pelo nome do cliente de ontem
        final campoBusca = find.byType(TextField);
        await tester.enterText(campoBusca, 'Zé Preto');
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.textContaining('Frete Ontem'), findsOneWidget);
        expect(find.textContaining('João Hoje'), findsNothing);

        // Busca por número com # (1 dígito)
        await tester.enterText(campoBusca, '#5');
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.textContaining('Frete Ontem'), findsOneWidget);

        // Busca por data dd/MM de ontem
        await tester.enterText(campoBusca, ontemDataStr);
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.textContaining('Frete Ontem'), findsOneWidget);

        // Limpa busca para cancelar debounce e retorna à visão padrão do dia
        await tester.tap(find.byIcon(Icons.close));
        await tester.pump();
        expect(find.textContaining('João Hoje'), findsOneWidget);
        expect(find.textContaining('Frete Ontem'), findsNothing);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 2));
        await tester.pumpAndSettle();
      },
    );
  });
}
