import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/features/chat/models/chamada_sessao.dart';
import 'package:nous/src/features/chat/models/registro_chamada.dart';
import 'package:nous/src/features/chat/services/chamada_historico_service.dart';
import 'package:nous/src/features/chat/services/chamada_webrtc_service.dart';
import 'package:nous/src/features/chat/services/chat_recursos_extras_service.dart';
import 'package:nous/src/features/chat/services/chat_repositorio_sqlite.dart';
import 'package:nous/src/features/chat/services/helpers/chamada_sinalizacao_helper.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/membro_loja.dart';
import 'package:nous/src/features/pdv/services/rede_local/handlers/helpers/cliente_ws_chamada_webrtc_helper.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  Map<String, dynamic> criarDadosChamada({
    String id = 'call_1',
    String conversaId = 'user_11111111111_user_22222222222',
    String tipo = 'voz',
    String remetenteId = '11111111111',
    String remetenteNome = 'Ana',
    String destinatarioId = '22222222222',
    String destinatarioNome = 'Beto',
    List<String> participantesIds = const [],
  }) {
    return {
      'id': id,
      'conversaId': conversaId,
      'tipo': tipo,
      'estado': 'iniciando',
      'remetenteId': remetenteId,
      'remetenteNome': remetenteNome,
      'destinatarioId': destinatarioId,
      'destinatarioNome': destinatarioNome,
      'participantesIds': participantesIds,
      'iniciadaEm': DateTime(2026, 5, 1, 10, 0).toIso8601String(),
    };
  }

  Loja criarLojaTeste({
    required String id,
    required String cpfDono,
    List<MembroLoja> membros = const [],
  }) =>
      Loja(
        id: id,
        cpfDonoOriginal: cpfDono,
        nome: 'Loja Teste',
        cnpj: '00.000.000/0001-00',
        telefone: '11999999999',
        endereco: 'Rua A',
        numero: '10',
        email: 'loja@teste.com',
        categorias: '',
        tags: '',
        membros: membros,
      );

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    SharedPreferences.setMockInitialValues({});
    tempDir = Directory.systemTemp.createTempSync('nous_chamada_webrtc_test_');

    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => tempDir.path,
    );
    messenger.setMockMethodCallHandler(
      const MethodChannel('FlutterWebRTC.Method'),
      (call) async => call.method == 'createVideoRenderer'
          ? <String, dynamic>{'textureId': 1}
          : null,
    );
    for (final ch in const ['xyz.luan/audioplayers', 'xyz.luan/audioplayers.global']) {
      messenger.setMockMethodCallHandler(MethodChannel(ch), (_) async => null);
    }

    BancoDadosService.resetDbInstanciaParaTestes();
    await ChatRepositorioSqlite.obterDb();
  });

  tearDown(() async {
    final service = ChamadaWebRtcService.instancia;
    service.onChamadaRecebida = null;
    service.onChamadaEncerrada = null;
    await service.encerrarChamada(notificarRede: false);

    final db = await ChatRepositorioSqlite.obterDb();
    for (final t in const ['historico_chamadas_chat', 'mensagens_chat', 'conversas_chat']) {
      await db.delete(t);
    }
  });

  tearDownAll(() async {
    final db = await BancoDadosService.db;
    await db.close();
    BancoDadosService.resetDbInstanciaParaTestes();
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  group('ChamadaWebRtcService — máquina de estados', () {
    test('receberConvite transiciona para tocando e dispara onChamadaRecebida',
        () async {
      final service = ChamadaWebRtcService.instancia;
      ChamadaSessao? recebida;
      service.onChamadaRecebida = (s) => recebida = s;

      await service.receberConvite(
        criarDadosChamada(id: 'call_convite_1', tipo: 'video'),
        {'sdp': 'v=0', 'type': 'offer'},
      );

      expect(service.sessaoAtiva.value, isNotNull);
      expect(service.sessaoAtiva.value!.id, equals('call_convite_1'));
      expect(service.sessaoAtiva.value!.estado, equals(EstadoChamada.tocando));
      expect(service.sessaoAtiva.value!.tipo, equals(TipoChamada.video));
      expect(recebida?.id, equals('call_convite_1'));
      expect(service.chamadaMinimizada.value, isFalse);
      expect(service.statusConexao.value, equals('normal'));
    });

    test('receberConvite rejeita automaticamente quando já está conectada',
        () async {
      final service = ChamadaWebRtcService.instancia;
      final sessaoConectada = ChamadaSessao(
        id: 'call_ativa',
        conversaId: 'conv_1',
        tipo: TipoChamada.voz,
        estado: EstadoChamada.conectada,
        remetenteId: '11111111111',
        remetenteNome: 'Ana',
        destinatarioId: '22222222222',
        destinatarioNome: 'Beto',
        iniciadaEm: DateTime(2026, 5, 1, 10, 0),
      );
      service.sessaoAtiva.value = sessaoConectada;

      ChamadaSessao? segundaRecebida;
      service.onChamadaRecebida = (s) => segundaRecebida = s;

      await service.receberConvite(
        criarDadosChamada(id: 'call_ocupado'),
        {'sdp': 'v=0', 'type': 'offer'},
      );

      expect(service.sessaoAtiva.value?.id, equals('call_ativa'));
      expect(
        service.sessaoAtiva.value?.estado,
        equals(EstadoChamada.conectada),
      );
      expect(segundaRecebida, isNull);
    });

    test('rejeitarChamada e encerrarChamada limpam estado e notificam callback',
        () async {
      final service = ChamadaWebRtcService.instancia;
      var encerradas = 0;
      service.onChamadaEncerrada = () => encerradas++;

      await service.receberConvite(
        criarDadosChamada(id: 'call_recusa'),
        {'sdp': 'v=0', 'type': 'offer'},
      );
      expect(service.sessaoAtiva.value, isNotNull);

      await service.rejeitarChamada();
      // Aguarda microtasks do histórico disparado com unawaited
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(service.sessaoAtiva.value, isNull);
      expect(service.segundosChamada.value, equals(0));
      expect(service.videoRemotoAtivo.value, isFalse);
      expect(service.telaRemotaAtiva.value, isFalse);
      expect(encerradas, equals(1));

      final registros =
          await ChatRecursosExtrasService.listarHistoricoChamadas();
      expect(registros, hasLength(1));
      expect(registros.first.id, equals('reg_call_recusa'));
      expect(registros.first.recebida, isTrue);
      expect(registros.first.atendida, isFalse);
    });

    test('alternarMuteParticipante alterna participante no ValueNotifier', () {
      final service = ChamadaWebRtcService.instancia;
      expect(service.participantesMutadosLocalmente.value, isEmpty);

      service.alternarMuteParticipante('user_99');
      expect(
        service.participantesMutadosLocalmente.value,
        contains('user_99'),
      );

      service.alternarMuteParticipante('user_99');
      expect(service.participantesMutadosLocalmente.value, isEmpty);
    });
  });

  group('ChamadaHistoricoService — SQLite FFI real', () {
    test('formatarDuracao formata minutos e segundos com zero à esquerda', () {
      expect(ChamadaHistoricoService.formatarDuracao(0), equals('00:00'));
      expect(ChamadaHistoricoService.formatarDuracao(65), equals('01:05'));
      expect(ChamadaHistoricoService.formatarDuracao(754), equals('12:34'));
    });

    test('registrarEncerramento persiste chamada conectada e ignora sem conversa',
        () async {
      final sessaoSemConversa = ChamadaSessao.fromJson(
        criarDadosChamada(id: 'call_sem_conv', conversaId: ''),
      );
      await ChamadaHistoricoService.registrarEncerramento(
        sessao: sessaoSemConversa,
        foiConectada: true,
        duracaoSegundos: 30,
        rejeitada: false,
        ehChamadorLocal: true,
      );
      expect(await ChatRecursosExtrasService.listarHistoricoChamadas(), isEmpty);

      final sessaoVideo = ChamadaSessao.fromJson(
        criarDadosChamada(id: 'call_video_ok', tipo: 'video'),
      );
      await ChamadaHistoricoService.registrarEncerramento(
        sessao: sessaoVideo,
        foiConectada: true,
        duracaoSegundos: 83,
        rejeitada: false,
        ehChamadorLocal: true,
      );

      final historico =
          await ChatRecursosExtrasService.listarHistoricoChamadas();
      expect(historico, hasLength(1));
      expect(historico.first.id, equals('reg_call_video_ok'));
      expect(historico.first.atendida, isTrue);
      expect(historico.first.duracaoSegundos, equals(83));
      expect(historico.first.tipo, equals(TipoChamada.video));

      final msgs = await ChatRepositorioSqlite.carregarMensagens(
        sessaoVideo.conversaId,
      );
      expect(msgs, hasLength(1));
      expect(msgs.first.id, equals('chamada_call_video_ok'));
      expect(msgs.first.texto, equals('📹 Chamada de vídeo — 01:23'));
    });

    test('leitura ordenada (DESC), contagem e limpeza no SQLite FFI', () async {
      final base = DateTime(2026, 5, 1, 12, 0);
      await ChatRecursosExtrasService.registrarChamada(
        RegistroChamada(
          id: 'reg_1',
          conversaId: 'c1',
          tituloContato: 'Mais Antiga',
          dataHora: base,
        ),
      );
      await ChatRecursosExtrasService.registrarChamada(
        RegistroChamada(
          id: 'reg_2',
          conversaId: 'c1',
          tituloContato: 'Mais Recente',
          dataHora: base.add(const Duration(minutes: 10)),
        ),
      );
      await ChatRecursosExtrasService.registrarChamada(
        RegistroChamada(
          id: 'reg_3',
          conversaId: 'c2',
          tituloContato: 'Intermediária',
          dataHora: base.add(const Duration(minutes: 5)),
        ),
      );

      final todos = await ChatRecursosExtrasService.listarHistoricoChamadas();
      expect(todos, hasLength(3));
      expect(
        todos.map((r) => r.id).toList(),
        equals(['reg_2', 'reg_3', 'reg_1']),
      );

      final limitados =
          await ChatRecursosExtrasService.listarHistoricoChamadas(limite: 2);
      expect(limitados, hasLength(2));
      expect(limitados.map((r) => r.id).toList(), equals(['reg_2', 'reg_3']));

      await ChatRecursosExtrasService.excluirRegistroChamada('reg_3');
      final aposExcluir =
          await ChatRecursosExtrasService.listarHistoricoChamadas();
      expect(aposExcluir.map((r) => r.id).toList(), equals(['reg_2', 'reg_1']));

      final db = await ChatRepositorioSqlite.obterDb();
      await db.delete('historico_chamadas_chat');
      expect(await ChatRecursosExtrasService.listarHistoricoChamadas(), isEmpty);
    });
  });

  group('Roteamento de sinais — ClienteWsChamadaWebRtcHelper e Helper', () {
    test('ChamadaSinalizacaoHelper expõe config válida e despacho seguro offline',
        () {
      expect(
        ChamadaSinalizacaoHelper.configuracaoWebRtc['sdpSemantics'],
        equals('unified-plan'),
      );
      expect(
        ChamadaSinalizacaoHelper.configuracaoWebRtc['iceServers'],
        isNotEmpty,
      );

      // Não deve lançar exceção quando Servidor e Cliente estão offline
      ChamadaSinalizacaoHelper.enviarRejeicao('call_off', motivo: 'ocupado');
      ChamadaSinalizacaoHelper.enviarEncerramento('call_off');
      ChamadaSinalizacaoHelper.enviarCandidatoIceLocal(
        'call_off',
        RTCIceCandidate(null, '0', 0),
      );
    });

    test('processarSinalChamada roteia convite direto pelo CPF normalizado',
        () async {
      await Future<void>.sync(() {
        ClienteWsChamadaWebRtcHelper.processarSinalChamada(
          dados: {
            'tipo': 'chamada_iniciar',
            'chamada': criarDadosChamada(
              id: 'call_ws_cpf',
              destinatarioId: '222.222.222-22',
            ),
            'sdp': {'sdp': 'v=0', 'type': 'offer'},
          },
          meuCpf: '22222222222',
          lojasLocal: const [],
        );
      });
      await Future<void>.delayed(Duration.zero);

      expect(ChamadaWebRtcService.instancia.sessaoAtiva.value?.id,
          equals('call_ws_cpf'));
    });

    test('processarSinalChamada ignora convite destinado a outro usuário',
        () async {
      ClienteWsChamadaWebRtcHelper.processarSinalChamada(
        dados: {
          'tipo': 'chamada_iniciar',
          'chamada': criarDadosChamada(
            id: 'call_outro',
            destinatarioId: '99999999999',
          ),
          'sdp': {'sdp': 'v=0', 'type': 'offer'},
        },
        meuCpf: '22222222222',
        lojasLocal: const [],
      );
      await Future<void>.delayed(Duration.zero);

      expect(ChamadaWebRtcService.instancia.sessaoAtiva.value, isNull);
    });

    test('processarSinalChamada roteia convite por participantesIds e loja local',
        () async {
      final lojaDoMembro = criarLojaTeste(
        id: 'loja_42',
        cpfDono: '88888888888',
        membros: [
          MembroLoja(
            cpf: '222.222.222-22',
            nome: 'Beto',
            papel: PapelMembro.funcionario,
            desde: DateTime(2026, 1, 1),
          ),
        ],
      );

      ClienteWsChamadaWebRtcHelper.processarSinalChamada(
        dados: {
          'tipo': 'chamada_iniciar',
          'chamada': criarDadosChamada(
            id: 'call_loja_42',
            destinatarioId: 'loja_42',
          ),
          'sdp': {'sdp': 'v=0', 'type': 'offer'},
        },
        meuCpf: '22222222222',
        lojasLocal: [lojaDoMembro],
      );
      await Future<void>.delayed(Duration.zero);

      expect(
        ChamadaWebRtcService.instancia.sessaoAtiva.value?.id,
        equals('call_loja_42'),
      );

      // Encerramento via sinal limpa a sessão ativa
      ClienteWsChamadaWebRtcHelper.processarSinalChamada(
        dados: {'tipo': 'chamada_encerrada', 'chamadaId': 'call_loja_42'},
        meuCpf: '22222222222',
        lojasLocal: [lojaDoMembro],
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(ChamadaWebRtcService.instancia.sessaoAtiva.value, isNull);
    });
  });
}
