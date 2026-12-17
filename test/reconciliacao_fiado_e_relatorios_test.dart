import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/membro_loja.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/models/turno_caixa.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/services/loja/pedidos_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/lojas_service.dart';
import 'package:nous/src/features/pdv/services/rede_local/helpers/delta_loja_helper.dart';
import 'package:nous/src/features/pdv/services/rede_local/helpers/envio_http_cliente_helper.dart';
import 'package:nous/src/features/pdv/services/rede_local/servidor_rede_local.dart';
import 'package:nous/src/features/pdv/views/widgets/relatorios/filtros_relatorio_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Loja _criarLojaTeste({
  required String id,
  required String cpfDono,
  List<MembroLoja> membros = const [],
  List<PedidoLoja> pedidosLoja = const [],
  List<TurnoCaixa> turnosCaixa = const [],
  DateTime? atualizadaEm,
}) {
  return Loja(
    id: id,
    cpfDonoOriginal: cpfDono,
    nome: 'Providence',
    cnpj: '',
    telefone: '',
    endereco: '',
    numero: '',
    email: '',
    categorias: 'Marmitaria',
    tags: 'marmita',
    membros: membros,
    pedidosLoja: pedidosLoja,
    turnosCaixa: turnosCaixa,
    atualizadaEm: atualizadaEm,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;

  setUpAll(() async {
    HttpOverrides.global = null;
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    SharedPreferences.setMockInitialValues({});
    tempDir = Directory.systemTemp.createTempSync('nous_reconciliacao_test_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (MethodCall methodCall) async => tempDir.path,
    );
    BancoDadosService.resetDbInstanciaParaTestes();
    await BancoDadosService.db;
  });

  tearDownAll(() async {
    await ServidorRedeLocal().parar();
    try {
      final db = await BancoDadosService.db;
      await db.close();
    } catch (_) {}
    BancoDadosService.resetDbInstanciaParaTestes();
    try {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    } catch (_) {}
  });

  group('Integridade de Sincronização de Fiado e Relatórios', () {
    test(
      'POST /api/pedidos/reconciliar sobe abate de R\$ 500 do cliente para o servidor mesmo em Modo Usuário (lojaAtiva == null)',
      () async {
        const cpfDono = '11122233344';
        const lojaId = 'loja_providence_teste_sync';
        final dataAntiga = DateTime.now().subtract(const Duration(days: 40));

        final pedidoServidorComDivida = PedidoLoja(
          id: 'ped_ze_preto_1',
          numero: 101,
          clienteId: 'cli_ze_preto',
          clienteNome: 'Zé Preto',
          produtoNome: 'Marmitas do mês',
          dataHora: dataAntiga,
          valor: 500.0,
          status: StatusPedido.concluido,
          formaPagamento: 'A Prazo',
          quitado: false,
          valorPago: 0.0,
          lojaId: lojaId,
          atualizadaEm: dataAntiga,
        );

        final lojaServidor = _criarLojaTeste(
          id: lojaId,
          cpfDono: cpfDono,
          membros: [
            MembroLoja(
              cpf: cpfDono,
              nome: 'Dono',
              papel: PapelMembro.dono,
              desde: dataAntiga,
            ),
          ],
          pedidosLoja: [pedidoServidorComDivida],
          atualizadaEm: dataAntiga,
        );

        final pdvServidor = PdvProvider();
        await pdvServidor.entrarComCpf(cpfDono);
        await pdvServidor.adicionarOuAtualizarLoja(lojaServidor);

        // Inicia o servidor em Modo Usuário Nous (lojaAtiva: null)
        final iniciou = await ServidorRedeLocal().iniciar(
          loja: null,
          pdv: pdvServidor,
          portaInicial: 49310,
        );
        expect(iniciou, isTrue);

        try {
          final agora = DateTime.now();
          final pedidoClienteQuitado = pedidoServidorComDivida.copyWith(
            quitado: true,
            valorPago: 500.0,
            atualizadaEm: agora,
            pagamentosFiado: [
              PagamentoFiado(
                id: 'pag_ze_500',
                valor: 500.0,
                formaPagamento: 'Dinheiro',
                dataHora: agora,
                autorCpf: cpfDono,
                autorNome: 'Dono',
              ),
            ],
          );

          final httpHelper = EnvioHttpClienteHelper();
          final retornados = await httpHelper.reconciliarPedidosNoServidor(
            ipServidor: '127.0.0.1',
            portaServidor: ServidorRedeLocal().porta,
            lojaId: lojaId,
            ids: const [],
            pedidos: [pedidoClienteQuitado],
            cpfRemetente: cpfDono,
          );

          expect(retornados.length, 1);
          expect(retornados.first.quitado, isTrue);
          expect(retornados.first.valorPago, 500.0);

          final lojaAtualizadaServidor = pdvServidor.buscarPorId(lojaId);
          expect(lojaAtualizadaServidor, isNotNull);
          final pedidoNoServidor = lojaAtualizadaServidor!.pedidosLoja
              .firstWhere((p) => p.id == 'ped_ze_preto_1');
          expect(pedidoNoServidor.quitado, isTrue);
          expect(pedidoNoServidor.valorPago, 500.0);
          expect(pedidoNoServidor.pagamentosFiado.length, 1);

          final pedidoNoBanco = await LojasService.buscarPedidoPorId(
            lojaId,
            'ped_ze_preto_1',
          );
          expect(pedidoNoBanco, isNotNull);
          expect(pedidoNoBanco!.quitado, isTrue);
          expect(pedidoNoBanco.valorPago, 500.0);
        } finally {
          await ServidorRedeLocal().parar();
        }
      },
    );

    test(
      'POST /api/loja/atualizar não rejeita por falso positivo 403 quando cliente envia loja compactada por DeltaLojaHelper',
      () async {
        const cpfDono = '11122233344';
        const cpfFunc = '55566677788';
        const lojaId = 'loja_delta_rbac_teste';
        final agora = DateTime.now();

        final turnosServidor = List.generate(
          10,
          (i) => TurnoCaixa(
            id: 'turno_$i',
            status: StatusTurnoCaixa.fechado,
            dataAbertura: agora.subtract(Duration(days: 20 + i)),
            dataFechamento: agora.subtract(Duration(days: 19 + i)),
            saldoInicial: 100.0,
            saldoFinalInformado: 200.0,
            abertoPorNome: 'Dono',
            abertoPorCpf: cpfDono,
          ),
        );

        final lojaServidor = _criarLojaTeste(
          id: lojaId,
          cpfDono: cpfDono,
          membros: [
            MembroLoja(
              cpf: cpfDono,
              nome: 'Dono',
              papel: PapelMembro.dono,
              desde: agora,
            ),
            MembroLoja(
              cpf: cpfFunc,
              nome: 'Operador',
              papel: PapelMembro.funcionario,
              desde: agora,
            ),
          ],
          turnosCaixa: turnosServidor,
        );

        final pdvServidor = PdvProvider();
        await pdvServidor.entrarComCpf(cpfDono);
        await pdvServidor.adicionarOuAtualizarLoja(lojaServidor);

        final iniciou = await ServidorRedeLocal().iniciar(
          loja: lojaServidor,
          pdv: pdvServidor,
          portaInicial: 49320,
        );
        expect(iniciou, isTrue);

        try {
          // Cliente compacta com DeltaLojaHelper (trunca turnos para 5)
          final lojaCompacta = DeltaLojaHelper.compactarParaRede(lojaServidor);
          expect(lojaCompacta.turnosCaixa.length, 5);

          final client = HttpClient();
          final req = await client.postUrl(
            Uri.parse(
              'http://127.0.0.1:${ServidorRedeLocal().porta}/api/loja/atualizar',
            ),
          );
          req.headers.contentType = ContentType.json;
          req.headers.set('x-cpf-remetente', cpfFunc);
          req.write(jsonEncode(lojaCompacta.toJson()));
          final resp = await req.close();
          await resp.drain<void>();
          client.close();

          expect(resp.statusCode, HttpStatus.ok);
        } finally {
          await ServidorRedeLocal().parar();
        }
      },
    );

    test(
      'PedidosRepositorioLoja.carregarAtualizadosRecentemente encontra pedido recente salvo em hora local',
      () async {
        const lojaId = 'loja_fuso_teste_sync';
        final agora = DateTime.now();
        final pedido = PedidoLoja(
          id: 'ped_fuso_1',
          numero: 1,
          clienteNome: 'Cliente Teste',
          produtoNome: 'Marmita',
          dataHora: agora.subtract(const Duration(hours: 2)),
          valor: 25.0,
          status: StatusPedido.concluido,
          formaPagamento: 'Pix',
          quitado: true,
          valorPago: 25.0,
          lojaId: lojaId,
          atualizadaEm: agora,
        );

        final db = await BancoDadosService.db;
        await PedidosRepositorioLoja.salvarLote(db, lojaId, [pedido]);

        final recentes =
            await PedidosRepositorioLoja.carregarAtualizadosRecentemente(
          lojaId,
          desde: DateTime.now().subtract(const Duration(days: 1)),
        );
        expect(recentes.any((p) => p.id == 'ped_fuso_1'), isTrue);
      },
    );

    testWidgets(
      'FiltrosRelatorioWidget ao clicar em "<" com campo vazio preenche com a data de ontem',
      (tester) async {
        final controller = TextEditingController();
        var alterou = false;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: FiltrosRelatorioWidget(
                theme: AppTheme.dark,
                formaSelecionada: null,
                onFormaChanged: (_) {},
                dataController: controller,
                scrollController: ScrollController(),
                onDataChanged: () => alterou = true,
                dataInicial: null,
              ),
            ),
          ),
        );

        await tester.tap(find.byIcon(Icons.chevron_left_rounded));
        await tester.pump();

        final ontem = DateTime.now().subtract(const Duration(days: 1));
        final esperado =
            '${ontem.day.toString().padLeft(2, '0')}/${ontem.month.toString().padLeft(2, '0')}/${ontem.year}';
        expect(alterou, isTrue);
        expect(controller.text, esperado);
      },
    );
  });
}
