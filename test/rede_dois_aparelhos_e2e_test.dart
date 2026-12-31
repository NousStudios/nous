import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nous/src/core/services/assinatura_rede_service.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/core/services/preferencias_soberanas_service.dart';
import 'package:nous/src/features/pdv/models/categoria_loja.dart';
import 'package:nous/src/features/pdv/models/grupo_componentes_loja.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/membro_loja.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/services/loja/lojas_excluidas_service.dart';
import 'package:nous/src/features/pdv/services/lojas_service.dart';
import 'package:nous/src/features/pdv/services/outbox_pdv_service.dart';
import 'package:nous/src/features/pdv/services/rede_local/servidor_rede_local.dart';
import 'package:nous/src/features/pdv/views/widgets/formulario_dados_loja.dart';
import 'package:nous/src/features/pdv/views/widgets/loja/sincronizador_estado_loja.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  const cpfDono = '11122233344';
  const cpfSocio = '22233344455';
  const lojaId = 'loja_e2e_2_aparelhos';

  Loja criarLoja() {
    return Loja(
      id: lojaId,
      cpfDonoOriginal: cpfDono,
      nome: 'Mercado União',
      cnpj: '12345678000199',
      telefone: '11999990001',
      endereco: 'Rua Central',
      numero: '10',
      email: 'uniao@nous.local',
      categorias: 'Mercado',
      tags: 'mercado',
      categoriasLoja: const [
        CategoriaLoja(id: 'cat_1', nome: 'Bebidas', ativo: true),
      ],
      gruposComponentesLoja: const [
        GrupoComponentesLoja(id: 'grp_1', nome: 'Gelo', ativo: true),
      ],
      membros: [
        MembroLoja(
          cpf: cpfDono,
          nome: 'Dono',
          papel: PapelMembro.dono,
          desde: DateTime(2026, 1, 1),
        ),
        MembroLoja(
          cpf: cpfSocio,
          nome: 'Sócio',
          papel: PapelMembro.socio,
          desde: DateTime(2026, 1, 2),
        ),
      ],
    );
  }

  setUpAll(() async {
    HttpOverrides.global = null;
    SharedPreferences.setMockInitialValues({});
    tempDir = Directory.systemTemp.createTempSync('nous_e2e_rede_test_');
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (MethodCall methodCall) async => tempDir.path,
    );
    await BancoDadosService.db;
  });

  tearDownAll(() async {
    await ServidorRedeLocal().parar();
    try {
      await (await BancoDadosService.db).close();
    } catch (_) {}
    BancoDadosService.resetDbInstanciaParaTestes();
    try {
      tempDir.deleteSync(recursive: true);
    } catch (_) {}
  });

  group('Simulação de 2 Aparelhos na Rede Local (Balcão + Secundário)', () {
    test('Aparelho Secundário recebe exclusão via WebSocket, drena Outbox HTTP e sincroniza preferências', () async {
      await LojasService.salvar(cpfDono, [criarLoja()]);
      final pdvBalcao = PdvProvider();
      await pdvBalcao.entrarComCpf(cpfDono);

      final servidor = ServidorRedeLocal();
      final iniciou = await servidor.iniciar(
        loja: pdvBalcao.buscarPorId(lojaId),
        pdv: pdvBalcao,
        portaInicial: 18980,
      );
      expect(iniciou, isTrue);

      final porta = servidor.porta;
      final ws = await WebSocket.connect(
        'ws://127.0.0.1:$porta/api/ws',
        headers: {'x-forwarded-for': '192.168.1.55'},
      );

      final eventosRecebidos = <Map<String, dynamic>>[];
      final sub = ws.listen((raw) {
        if (raw is String) {
          final map = jsonDecode(raw) as Map<String, dynamic>;
          eventosRecebidos.add(map);
        }
      });

      // Identifica o 2º aparelho com assinatura Ed25519 válida do CPF dono
      final payloadIdent = await AssinaturaRedeService.assinarPayload(
        {
          'tipo': 'identificacao',
          'cpf': cpfDono,
          'nomeUsuario': 'Dono Celular',
          'nomeDispositivo': 'Celular Secundário',
          'lojaId': lojaId,
        },
        cpfDono,
      );
      ws.add(jsonEncode(payloadIdent));
      await Future<void>.delayed(const Duration(milliseconds: 120));

      // 1) Aparelho Secundário estava offline e enfileirou uma venda no Outbox
      final pedidoOffline = PedidoLoja(
        id: 'ped_offline_e2e_1',
        numero: 10,
        clienteNome: 'João Offline',
        produtoNome: 'Água 500ml',
        dataHora: DateTime(2026, 12, 2, 19, 0),
        valor: 5.0,
        formaPagamento: 'Pix',
        quitado: true,
        valorPago: 5.0,
        status: StatusPedido.concluido,
      );

      await OutboxPdvService.enfileirarEvento(
        id: 'evt_e2e_1',
        entidadeTipo: 'pedido',
        entidadeId: pedidoOffline.id,
        lojaId: lojaId,
        tipoEvento: 'pedido_adicionado',
        payload: {
          ...pedidoOffline.toJson(),
          'lojaId': lojaId,
        },
      );

      final resultadoOutbox = await OutboxPdvService.drenarPendentes(
        lojaId: lojaId,
        despachante: (evento) async {
          final client = HttpClient();
          try {
            final req = await client.post('127.0.0.1', porta, '/api/pedido');
            req.headers.contentType = ContentType.json;
            req.write(jsonEncode(evento['payload']));
            final res = await req.close();
            await res.drain<void>();
            return res.statusCode == HttpStatus.ok;
          } finally {
            client.close();
          }
        },
      );
      expect(resultadoOutbox.entregues, 1);
      expect(await OutboxPdvService.contarPendentes(lojaId: lojaId), 0);

      // Confirma que o Balcão recebeu e persistiu o pedido vindo do Outbox
      final lojaNoBalcao = pdvBalcao.buscarPorId(lojaId)!;
      expect(
        lojaNoBalcao.pedidosLoja.any((p) => p.id == 'ped_offline_e2e_1'),
        isTrue,
      );

      // 2) Balcão exclui a loja e notifica todos na rede
      await LojasExcluidasService.registrarExclusao(
        lojaId: lojaId,
        cpfDono: cpfDono,
      );
      servidor.notificarTodos({
        'tipo': 'loja_excluida',
        'lojaId': lojaId,
        'cpfAutor': cpfDono,
      });

      await Future<void>.delayed(const Duration(milliseconds: 120));
      expect(
        eventosRecebidos.any(
          (e) => e['tipo'] == 'loja_excluida' && e['lojaId'] == lojaId,
        ),
        isTrue,
      );

      // 3) Sincronização de preferências em tempo real via WebSocket (preferencias_cpf_sync)
      final chaveTemaDono = 'pref_tema_e2e_$cpfDono';
      await PreferenciasSoberanasService.salvarTexto(
        chaveTemaDono,
        'escuro',
      );
      ws.add(jsonEncode({
        'tipo': 'preferencias_cpf_sync',
        'cpf': cpfDono,
        'itens': [
          {
            'chave': chaveTemaDono,
            'valor': 'claro',
            'atualizado_em': DateTime.now()
                .add(const Duration(minutes: 2))
                .toIso8601String(),
          },
        ],
      }));
      await Future<void>.delayed(const Duration(milliseconds: 150));

      expect(
        await PreferenciasSoberanasService.obterTexto(chaveTemaDono),
        'claro',
      );

      await sub.cancel();
      await ws.close();
      await servidor.parar();
      pdvBalcao.dispose();
    });

    test('SincronizadorEstadoLoja detecta alterações mutáveis (categoria/grupo/pedido) sem depender só de IDs', () {
      final lojaInicial = criarLoja();
      final controllers = ControllersDadosLoja();
      addTearDown(controllers.dispose);

      // Estado alterado vindo da rede: mesmo ID de categoria e grupo, porém ativo=false
      final lojaRemota = lojaInicial.copyWith(
        categoriasLoja: const [
          CategoriaLoja(id: 'cat_1', nome: 'Bebidas', ativo: false),
        ],
        gruposComponentesLoja: const [
          GrupoComponentesLoja(id: 'grp_1', nome: 'Gelo', ativo: false),
        ],
      );

      var detectouCategoria = false;
      var detectouGrupo = false;

      final mudou = SincronizadorEstadoLoja.sincronizar(
        lojaAtual: lojaRemota,
        controllers: controllers,
        movimentosEstoque: lojaInicial.movimentosEstoque,
        pedidos: lojaInicial.pedidosLoja,
        membros: lojaInicial.membros,
        mesas: lojaInicial.mesas,
        itens: lojaInicial.itensLoja,
        categorias: lojaInicial.categoriasLoja,
        gruposComponentes: lojaInicial.gruposComponentesLoja,
        clientes: lojaInicial.clientesLoja,
        fornecedores: lojaInicial.fornecedoresLoja,
        galeria: lojaInicial.galeria,
        musicas: lojaInicial.musicas,
        arquivosAudio: lojaInicial.arquivosAudio,
        videos: lojaInicial.videos,
        arquivos: lojaInicial.arquivos,
        descricoesAnexos: lojaInicial.descricoesAnexos,
        logoAtual: lojaInicial.logo,
        lojaOnlineAtual: false,
        perguntarBaixaEstoqueAtual: lojaInicial.perguntarBaixaEstoqueAoVender,
        tempoConclusaoMinutosAtual: lojaInicial.tempoConclusaoMinutos,
        aplicarMudancas: ({
          required bool onlineMudou,
          required bool perguntarBaixaEstoqueMudou,
          required bool logoMudou,
          required bool galeriaMudou,
          required bool musicasMudaram,
          required bool arquivosAudioMudaram,
          required bool videosMudaram,
          required bool arquivosMudaram,
          required bool descricoesMudaram,
          required bool tempoConclusaoMudou,
          required bool movsMudaram,
          required bool pedidosMudaram,
          required bool membrosMudaram,
          required bool mesasMudaram,
          required bool itensMudaram,
          required bool categoriasMudaram,
          required bool gruposMudaram,
          required bool clientesMudaram,
          required bool fornecedoresMudaram,
        }) {
          detectouCategoria = categoriasMudaram;
          detectouGrupo = gruposMudaram;
        },
      );

      expect(mudou, isTrue);
      expect(detectouCategoria, isTrue);
      expect(detectouGrupo, isTrue);
    });
  });
}
