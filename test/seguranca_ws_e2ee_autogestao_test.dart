import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:nous/src/core/services/assinatura_rede_service.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/core/services/criptografia_service.dart';
import 'package:nous/src/core/utils/validadores_documentos_br.dart';
import 'package:nous/src/features/auth/models/usuario_nous.dart';
import 'package:nous/src/features/auth/services/contas_nous_service.dart';
import 'package:nous/src/features/autogestao/educacao/services/educacao_service.dart';
import 'package:nous/src/features/autogestao/saude/models/consulta_saude.dart';
import 'package:nous/src/features/autogestao/saude/services/saude_service.dart';
import 'package:nous/src/features/autogestao/services/atuacao_cargos_service.dart';
import 'package:nous/src/features/autogestao/services/sigilo_e2ee_service.dart';
import 'package:nous/src/features/pdv/models/terminal_conectado_info.dart';
import 'package:nous/src/features/pdv/services/rede_local/handlers/helpers/servidor_ws_identificacao_usuarios_helper.dart';
import 'package:nous/src/features/pdv/services/rede_local/handlers/servidor_ws_message_handler.dart';

class _FakeWebSocket implements WebSocket {
  final List<String> enviados = [];
  bool fechado = false;

  @override
  void add(dynamic data) {
    enviados.add(data.toString());
  }

  @override
  Future close([int? code, String? reason]) async {
    fechado = true;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    SharedPreferences.setMockInitialValues({});
    tempDir = await Directory.systemTemp.createTemp('nous_seguranca_ws_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (MethodCall call) async => tempDir.path,
    );
    BancoDadosService.resetDbInstanciaParaTestes();
    SaudeService.resetarEstadoParaTestes();
    EducacaoService.resetarEstadoParaTestes();
    AtuacaoCargosService.resetarEstadoParaTestes();
  });

  tearDownAll(() async {
    await (await BancoDadosService.db).close();
    BancoDadosService.resetDbInstanciaParaTestes();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('Autenticação Ed25519 no Handshake WebSocket', () {
    test('rejeita identificacao sem assinatura ou adulterada e aceita assinada', () async {
      AssinaturaRedeService.limparCacheNoncesParaTestes();
      const cpfMedico = '12345678909';
      const cpfInvasor = '98765432100';
      final pubMedico = await CriptografiaService.obterOuGerarChavePublica(
        cpfMedico,
      );
      await CriptografiaService.obterOuGerarChavePublica(cpfInvasor);

      await ContasNousService.salvar(
        UsuarioNous(
          cpf: cpfMedico,
          nome: 'Dra. Helena',
          dataNascimento: '01/01/1985',
          chavePublica: pubMedico,
        ),
      );

      final wsLegitimo = _FakeWebSocket();
      final wsAtacante = _FakeWebSocket();
      final terminais = <WebSocket, TerminalConectadoInfo>{
        wsLegitimo: TerminalConectadoInfo(
          id: 'term_med',
          ip: '192.168.0.10',
          nome: 'PC Consultório',
          conectadoEm: DateTime.now(),
        ),
        wsAtacante: TerminalConectadoInfo(
          id: 'term_atk',
          ip: '192.168.0.99',
          nome: 'Atacante',
          conectadoEm: DateTime.now(),
        ),
      };

      final ctx = ServidorWsContext(
        clientesWs: [wsLegitimo, wsAtacante],
        terminaisWs: terminais,
        pdvProvider: null,
        authProvider: null,
        obterLojaAtiva: () => null,
        atualizarListasTerminais: () {},
        notificarPresencas: () {},
        consolidarContaTerminal: (_) {},
        processarSinalChamadaLocal: (_) {},
      );

      // 1. Conexão legítima assinada identifica o CPF corretamente
      final payloadLegitimo = await AssinaturaRedeService.assinarPayload(
        {
          'tipo': 'identificacao',
          'nomeDispositivo': 'PC Consultório',
          'cpf': cpfMedico,
          'nomeUsuario': 'Dra. Helena',
        },
        cpfMedico,
      );
      await ServidorWsIdentificacaoUsuariosHelper.processarIdentificacao(
        wsLegitimo,
        payloadLegitimo,
        ctx,
      );
      expect(terminais[wsLegitimo]!.cpf, cpfMedico);
      expect(wsLegitimo.fechado, isFalse);

      // 2. Tentativa de spoofing sem assinatura é rejeitada e NÃO derruba o médico
      await ServidorWsIdentificacaoUsuariosHelper.processarIdentificacao(
        wsAtacante,
        {
          'tipo': 'identificacao',
          'nomeDispositivo': 'Atacante',
          'cpf': cpfMedico,
        },
        ctx,
      );
      expect(terminais[wsAtacante]!.cpf, isNull);
      expect(wsLegitimo.fechado, isFalse);
      expect(
        wsAtacante.enviados.any((m) => m.contains('identificacao_rejeitada')),
        isTrue,
      );

      // 3. Tentativa assinada com chave de outro CPF tentando se passar pelo médico
      final payloadForjado = await AssinaturaRedeService.assinarPayload(
        {
          'tipo': 'identificacao',
          'nomeDispositivo': 'Atacante',
          'cpf': cpfMedico,
        },
        cpfInvasor,
      );
      await ServidorWsIdentificacaoUsuariosHelper.processarIdentificacao(
        wsAtacante,
        payloadForjado,
        ctx,
      );
      expect(terminais[wsAtacante]!.cpf, isNull);
      expect(wsLegitimo.fechado, isFalse);
    });
  });

  group('E2EE para Prontuários Médicos e Notas Individuais', () {
    test('prontuário fica cifrado no SQLite e decifra apenas para médico e paciente', () async {
      const cpfMedico = '11144477735';
      const cpfPaciente = '22255588816';
      final pubTrocaMed =
          await CriptografiaService.obterOuGerarChaveTroca(cpfMedico);
      final pubTrocaPac =
          await CriptografiaService.obterOuGerarChaveTroca(cpfPaciente);

      await ContasNousService.salvar(
        UsuarioNous(
          cpf: cpfMedico,
          nome: 'Dr. Marcos',
          dataNascimento: '01/01/1980',
          chaveTrocaPublica: pubTrocaMed,
        ),
      );
      await ContasNousService.salvar(
        UsuarioNous(
          cpf: cpfPaciente,
          nome: 'Joana Paciente',
          dataNascimento: '01/01/1992',
          chaveTrocaPublica: pubTrocaPac,
        ),
      );

      final agenda = AgendaDisponibilidadeSaude(
        id: 'ag_e2ee_1',
        medicoCpf: cpfMedico,
        medicoNome: 'Dr. Marcos',
        especialidade: 'Clínica Geral',
        crmRegistro: 'CRM/SP 123456',
        diasHorariosResumo: 'Seg 09h-12h',
        criadaEm: DateTime.now(),
        atualizadaEm: DateTime.now(),
      );
      await SaudeService.salvarAgenda(agenda);

      final consulta = await SaudeService.agendarConsulta(
        agenda: agenda,
        pacienteCpf: cpfPaciente,
        pacienteNome: 'Joana Paciente',
        dataHoraAgendada: DateTime.now().add(const Duration(days: 1)),
        modalidade: ModalidadeAtendimentoSaude.teleconsulta,
        motivoQueixa: 'Cefaleia intensa há 3 dias',
      );
      expect(
        CriptografiaService.ehTextoCifrado(consulta.dadosClinicos.motivoQueixa),
        isTrue,
      );

      await SaudeService.concluirAtendimentoComProntuario(
        consultaId: consulta.id,
        anamnese: 'Paciente relata dor frontal contínua',
        diagnostico: 'Enxaqueca tensional',
        prescricaoReceita: 'Dipirona 500mg se dor',
      );

      // No banco bruto, todo conteúdo sensível está cifrado com e2ee:v1:
      final bruta = (await SaudeService.listarTodasConsultasInterno())
          .firstWhere((c) => c.id == consulta.id);
      expect(
        CriptografiaService.ehTextoCifrado(bruta.dadosClinicos.diagnostico),
        isTrue,
      );
      expect(
        CriptografiaService.ehTextoCifrado(
          bruta.dadosClinicos.prescricaoReceita,
        ),
        isTrue,
      );
      expect(bruta.dadosClinicos.diagnostico.contains('Enxaqueca'), isFalse);

      // Médico e paciente decifram perfeitamente
      final visaoMedico = (await SaudeService.listarConsultasDoUsuario(
        cpfMedico,
      )).firstWhere((c) => c.id == consulta.id);
      final visaoPaciente = (await SaudeService.listarConsultasDoUsuario(
        cpfPaciente,
      )).firstWhere((c) => c.id == consulta.id);

      expect(visaoMedico.dadosClinicos.motivoQueixa, 'Cefaleia intensa há 3 dias');
      expect(visaoMedico.dadosClinicos.diagnostico, 'Enxaqueca tensional');
      expect(visaoPaciente.dadosClinicos.diagnostico, 'Enxaqueca tensional');
      expect(
        visaoPaciente.dadosClinicos.prescricaoReceita,
        'Dipirona 500mg se dor',
      );
    });

    test('parecer de nota individual fica cifrado no SQLite e decifra para aluno e professor', () async {
      const cpfProf = '33366699927';
      const cpfAluno = '44477700038';
      final pubProf = await CriptografiaService.obterOuGerarChaveTroca(cpfProf);
      final pubAluno = await CriptografiaService.obterOuGerarChaveTroca(cpfAluno);

      await ContasNousService.salvar(
        UsuarioNous(
          cpf: cpfProf,
          nome: 'Prof. Clara',
          dataNascimento: '01/01/1988',
          chaveTrocaPublica: pubProf,
        ),
      );
      await ContasNousService.salvar(
        UsuarioNous(
          cpf: cpfAluno,
          nome: 'Pedro Aluno',
          dataNascimento: '01/01/2000',
          chaveTrocaPublica: pubAluno,
        ),
      );

      final curso = await EducacaoService.criarCurso(
        titulo: 'Algoritmos Livres',
        tema: 'Computação',
        descricao: 'Curso completo',
        professorCpf: cpfProf,
        professorNome: 'Prof. Clara',
      );
      await EducacaoService.matricularAluno(
        cursoId: curso.id,
        alunoCpf: cpfAluno,
        alunoNome: 'Pedro Aluno',
      );
      await EducacaoService.lancarNotaAluno(
        cursoId: curso.id,
        alunoCpf: cpfAluno,
        alunoNome: 'Pedro Aluno',
        tituloAtividade: 'Trabalho 1',
        nota: 9.5,
        parecerProfessor: 'Ótima resolução de grafos.',
      );

      final bruto = await EducacaoService.obterPorId(curso.id);
      expect(bruto, isNotNull);
      expect(
        CriptografiaService.ehTextoCifrado(
          bruto!.notasPrivadas.first.parecerProfessor,
        ),
        isTrue,
      );

      final visaoAluno = await EducacaoService.obterPorId(
        curso.id,
        cpfVisualizador: cpfAluno,
      );
      final visaoProf = await EducacaoService.obterPorId(
        curso.id,
        cpfVisualizador: cpfProf,
      );
      expect(
        visaoAluno!.notasPrivadas.first.parecerProfessor,
        'Ótima resolução de grafos.',
      );
      expect(
        visaoProf!.notasPrivadas.first.parecerProfessor,
        'Ótima resolução de grafos.',
      );
    });

    test('fail-closed: recusa gravar prontuário ou parecer em claro sem chaveTrocaPublica', () async {
      const cpfMedSemChave = '66611122233';
      const cpfPacSemChave = '77722233344';
      await ContasNousService.salvar(
        const UsuarioNous(
          cpf: cpfMedSemChave,
          nome: 'Médico Sem Chave',
          dataNascimento: '1985-01-01',
        ),
      );
      await ContasNousService.salvar(
        const UsuarioNous(
          cpf: cpfPacSemChave,
          nome: 'Paciente Sem Chave',
          dataNascimento: '1995-01-01',
        ),
      );
      final agenda = AgendaDisponibilidadeSaude(
        id: 'ag_sem_chave',
        medicoCpf: cpfMedSemChave,
        medicoNome: 'Médico Sem Chave',
        especialidade: 'Geral',
        crmRegistro: 'CRM/SP 99999',
        diasHorariosResumo: 'Seg 10h',
        criadaEm: DateTime.now(),
        atualizadaEm: DateTime.now(),
      );
      await SaudeService.salvarAgenda(agenda);

      expect(
        () => SaudeService.agendarConsulta(
          agenda: agenda,
          pacienteCpf: cpfPacSemChave,
          pacienteNome: 'Paciente Sem Chave',
          dataHoraAgendada: DateTime.now().add(const Duration(days: 1)),
          modalidade: ModalidadeAtendimentoSaude.teleconsulta,
          motivoQueixa: 'Sintoma que jamais pode ir em texto claro',
        ),
        throwsA(isA<SigiloE2eeException>()),
      );

      final curso = await EducacaoService.criarCurso(
        titulo: 'Curso Fail-Closed',
        tema: 'Segurança',
        descricao: 'Teste',
        professorCpf: cpfMedSemChave,
        professorNome: 'Prof Sem Chave',
      );
      await EducacaoService.matricularAluno(
        cursoId: curso.id,
        alunoCpf: cpfPacSemChave,
        alunoNome: 'Aluno Sem Chave',
      );
      expect(
        () => EducacaoService.lancarNotaAluno(
          cursoId: curso.id,
          alunoCpf: cpfPacSemChave,
          alunoNome: 'Aluno Sem Chave',
          tituloAtividade: 'Prova 1',
          nota: 8.0,
          parecerProfessor: 'Parecer que não pode ir em texto claro',
        ),
        throwsA(isA<SigiloE2eeException>()),
      );
    });
  });

  group('Validação estrutural de Registros Profissionais', () {
    test('reconhece conselhos oficiais e aceita registro comunitário livre', () {
      final crm = ValidadoresDocumentosBr.validarRegistroConselho('CRM/SP 123456');
      expect(crm.formatoOficialReconhecido, isTrue);
      expect(crm.conselho, 'CRM');
      expect(crm.uf, 'SP');

      final coren = ValidadoresDocumentosBr.validarRegistroConselho('COREN-MG 654321');
      expect(coren.formatoOficialReconhecido, isTrue);
      expect(coren.conselho, 'COREN');
      expect(coren.uf, 'MG');

      final crp = ValidadoresDocumentosBr.validarRegistroConselho('CRP 06/12345');
      expect(crp.formatoOficialReconhecido, isTrue);
      expect(crp.conselho, 'CRP');

      final livre = ValidadoresDocumentosBr.validarRegistroConselho('Diploma Coletivo 2026');
      expect(livre.formatoOficialReconhecido, isFalse);
      expect(livre.resumo, contains('Registro comunitário/livre'));
    });
  });
}
