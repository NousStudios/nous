import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/core/services/criptografia_service.dart';
import 'package:nous/src/features/auth/models/usuario_nous.dart';
import 'package:nous/src/features/auth/services/contas_nous_service.dart';
import 'package:nous/src/features/autogestao/educacao/models/curso_autogerido.dart';
import 'package:nous/src/features/autogestao/educacao/services/educacao_service.dart';
import 'package:nous/src/features/autogestao/models/atuacao_cargo_publico.dart';
import 'package:nous/src/features/autogestao/models/prestador_servico_publico.dart';
import 'package:nous/src/features/autogestao/models/problema_servico_publico.dart';
import 'package:nous/src/features/autogestao/models/servico_publico_item.dart';
import 'package:nous/src/features/autogestao/saude/models/consulta_saude.dart';
import 'package:nous/src/features/autogestao/saude/services/saude_service.dart';
import 'package:nous/src/features/autogestao/services/atuacao_cargos_service.dart';
import 'package:nous/src/features/autogestao/services/pastas_sociais_service.dart';
import 'package:nous/src/features/autogestao/services/servicos_publicos_service.dart';
import 'package:nous/src/features/busca/models/projeto_comunitario.dart';
import 'package:nous/src/features/busca/services/projetos_comunitarios_service.dart';
import 'package:nous/src/features/chat/models/mensagem_chat.dart';
import 'package:nous/src/features/chat/services/chat_service.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/membro_loja.dart';
import 'package:nous/src/features/pdv/providers/helpers/pdv_membros_cargos_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    SharedPreferences.setMockInitialValues({});
    tempDir = await Directory.systemTemp.createTemp('nous_personas_e2e_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (MethodCall call) async => tempDir.path,
    );
    BancoDadosService.resetDbInstanciaParaTestes();
    AtuacaoCargosService.resetarEstadoParaTestes();
    ServicosPublicosService.resetarEstadoParaTestes();
    EducacaoService.resetarEstadoParaTestes();
    SaudeService.resetarEstadoParaTestes();
    await BancoDadosService.inicializar();
    for (final p in const [
      ('11122233344', 'Professora Clara'),
      ('22233344455', 'João Aluno'),
      ('33344455566', 'Pedro Aluno'),
      ('44455566677', 'Dra. Ana'),
      ('55566677788', 'Marcos Souza'),
      ('99988877766', 'Terceiro'),
    ]) {
      final chaveTroca = await CriptografiaService.obterOuGerarChaveTroca(p.$1);
      await ContasNousService.salvar(
        UsuarioNous(
          cpf: p.$1,
          nome: p.$2,
          dataNascimento: '1990-01-01',
          chaveTrocaPublica: chaveTroca,
        ),
      );
    }
  });

  tearDownAll(() async {
    try {
      final db = await BancoDadosService.db;
      await db.close();
    } catch (_) {}
    BancoDadosService.resetDbInstanciaParaTestes();
    try {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    } catch (_) {}
  });

  group('Jornada E2E de Personas — Sociedade Autogerida Nous', () {
    const cpfProfClara = '11122233344';
    const cpfAlunoJoao = '22233344455';
    const cpfAlunoPedro = '33344455566';
    const cpfMedAna = '44455566677';
    const cpfPacMarcos = '55566677788';
    const cpfTerceiro = '99988877766';

    test('Catálogo de 16 Serviços Públicos possui Trindade Dialética completa', () {
      expect(ServicoPublicoItem.catalogo.length, equals(16));
      for (final s in ServicoPublicoItem.catalogo) {
        expect(s.rotuloSolicitante.isNotEmpty, isTrue);
        expect(s.rotuloPrestador.isNotEmpty, isTrue);
        expect(s.subtituloSolicitante.isNotEmpty, isTrue);
        expect(s.subtituloPrestador.isNotEmpty, isTrue);
      }
      final edu = ServicoPublicoItem.porId('educacao')!;
      expect(edu.rotuloSolicitante, equals('Aluno'));
      expect(edu.rotuloPrestador, equals('Professor'));
      final saude = ServicoPublicoItem.porId('saude')!;
      expect(saude.rotuloSolicitante, equals('Paciente'));
      expect(saude.rotuloPrestador, equals('Médico'));
    });

    test('Perfil Profissional pode ter CPF e outros Perfis Profissionais como membros (Clínica + Médico)', () {
      final clinica = Loja(
        id: 'loja_clinica_1',
        cpfDonoOriginal: cpfMedAna,
        nome: 'Clínica Popular Autogerida',
        cnpj: '12345678000199',
        telefone: '11999990000',
        endereco: 'Rua Solidária',
        numero: '100',
        email: 'clinica@nous.org',
        categorias: 'Saúde / Clínica',
        tags: 'saude,clinica',
        membros: [
          MembroLoja(
            cpf: cpfMedAna,
            nome: 'Dra. Ana',
            papel: PapelMembro.dono,
            desde: DateTime(2026, 12, 1),
          ),
        ],
      );
      expect(clinica.ehSaude, isTrue);
      expect(clinica.ehServicoPublico, isTrue);

      // Vincula o Perfil Profissional individual da médica à Clínica Popular
      final membroPerfil = MembroLoja(
        cpf: cpfMedAna,
        nome: 'Consultório Dra. Ana',
        papel: PapelMembro.socio,
        desde: DateTime(2026, 12, 2),
        ehPerfilProfissional: true,
        perfilVinculadoId: 'loja_medica_ana',
        cnpjPerfil: '98765432000111',
        registroProfissional: 'CRM-SP 123456',
      );

      final atualizada = PdvMembrosCargosHelper.adicionarMembro(
        clinica,
        membroPerfil,
      );
      expect(atualizada, isNotNull);
      expect(atualizada!.membros.length, equals(2));

      // Não permite duplicar o mesmo perfil profissional
      final dup = PdvMembrosCargosHelper.adicionarMembro(
        atualizada,
        membroPerfil,
      );
      expect(dup, isNull);

      // Serialização toJson / fromJson preserva todos os campos novos
      final restaurado = MembroLoja.fromJson(membroPerfil.toJson());
      expect(restaurado.ehPerfilProfissional, isTrue);
      expect(restaurado.perfilVinculadoId, equals('loja_medica_ana'));
      expect(restaurado.cnpjPerfil, equals('98765432000111'));
      expect(restaurado.registroProfissional, equals('CRM-SP 123456'));
    });

    test('Persona Professora Clara + Aluno João + Colega Pedro: curso, fórum, calendário, sigilo de notas e Gerência', () async {
      final agora = DateTime.now();

      // 1. Professora Clara habilita-se na Educação vinculada ao seu Perfil Profissional
      final prestClara = PrestadorServicoPublico(
        id: 'prest_edu_clara',
        servicoPublicoId: 'educacao',
        cpf: cpfProfClara,
        nome: 'Professora Clara',
        perfilProfissionalId: 'perfil_escola_clara',
        perfilProfissionalNome: 'Escola Livre Popular',
        cargo: 'Professor',
        especialidade: 'Economia Solidária e Programação',
        numeroRegistroOficial: 'Diploma Licenciatura MEC #9871',
        qualificacaoResumo: '10 anos em ensino comunitário aberto',
        tipoVinculo: TipoVinculoServicoPublico.remuneradoPasta,
        pastaFinanciadoraId: PastasSociaisService.idPastaNous,
        pastaFinanciadoraNome: 'Nous',
        valorRemuneracaoMensal: 3200.0,
        contratoResumo: '20h semanais + plantão de dúvidas',
        criadoEm: agora,
        atualizadaEm: agora,
      );
      await ServicosPublicosService.salvarPrestador(
        prestClara,
        registrarCargoTimeline: true,
      );

      // 2. Professora Clara cria um curso vinculado a Projeto na Ágora
      final curso = await EducacaoService.criarCurso(
        titulo: 'Autogestão e Programação Flutter',
        tema: 'Tecnologia Popular',
        descricao: 'Curso livre do zero à publicação de apps comunitários.',
        professorCpf: cpfProfClara,
        professorNome: 'Professora Clara',
        perfilProfissionalId: 'perfil_escola_clara',
        perfilProfissionalNome: 'Escola Livre Popular',
        modeloFinanciamento: ModeloFinanciamentoCurso.financiadoPasta,
        pastaFinanciadoraId: PastasSociaisService.idPastaNous,
        pastaFinanciadoraNome: 'Nous',
        remuneracaoProfessor: 3200.0,
        contratoProfessorResumo: 'Financiado coletivamente pela Pasta Nous',
        criarProjetoNaAgora: true,
      );
      expect(curso.projetoVinculadoId.isNotEmpty, isTrue);

      // Verifica que o projeto do curso aparece na Ágora
      final projetoCurso = await ProjetosComunitariosService.obterPorId(
        curso.projetoVinculadoId,
      );
      expect(projetoCurso, isNotNull);
      expect(projetoCurso!.categoria, equals('Educação'));

      // 3. Adiciona módulo, 2 aulas e 1 evento no calendário
      final comMod = await EducacaoService.adicionarModulo(
        cursoId: curso.id,
        titulo: 'Módulo 1: Fundamentos',
      );
      final modId = comMod!.modulos.first.id;

      final comAula1 = await EducacaoService.adicionarAula(
        cursoId: curso.id,
        moduloId: modId,
        titulo: 'Aula 1: O que é Local-First',
        tipoMidia: TipoMidiaAula.texto,
        conteudoTexto: 'Dados pertencem ao cidadão no SQLite local.',
      );
      final aula1Id = comAula1!.modulos.first.aulas.first.id;

      await EducacaoService.adicionarAula(
        cursoId: curso.id,
        moduloId: modId,
        titulo: 'Aula 2: PDF Guia Prático',
        tipoMidia: TipoMidiaAula.pdf,
        caminhoMidia: 'anexos/aulas/guia.pdf',
      );

      await EducacaoService.adicionarEventoCalendario(
        cursoId: curso.id,
        titulo: 'Aula Inaugural ao Vivo',
        dataHoraInicio: agora.add(const Duration(days: 2)),
      );

      // 4. Aluno João se matricula, conclui Aula 1 e envia mensagem no Fórum da Turma
      await EducacaoService.matricularAluno(
        cursoId: curso.id,
        alunoCpf: cpfAlunoJoao,
        alunoNome: 'Aluno João',
      );
      await EducacaoService.alternarAulaConcluida(
        cursoId: curso.id,
        moduloId: modId,
        aulaId: aula1Id,
        alunoCpf: cpfAlunoJoao,
      );

      final msgForum = MensagemChat(
        id: 'msg_forum_joao_1',
        conversaId: curso.topicoForumId,
        remetenteId: cpfAlunoJoao,
        remetenteNome: 'Aluno João',
        texto: 'Olá turma! Muito animado com o curso livre!',
        dataHora: DateTime.now(),
      );
      await ChatService.salvarMensagem(msgForum);
      final msgsForum = await ChatService.carregarMensagens(curso.topicoForumId);
      expect(msgsForum.any((m) => m.id == 'msg_forum_joao_1'), isTrue);

      // 5. Professora lança nota PRIVADA para João e publica Relatório Público da Turma
      await EducacaoService.lancarNotaAluno(
        cursoId: curso.id,
        alunoCpf: cpfAlunoJoao,
        alunoNome: 'Aluno João',
        tituloAtividade: 'Projeto Prático 1',
        nota: 9.5,
        parecerProfessor: 'Excelente domínio de arquitetura modular.',
      );
      await EducacaoService.publicarRelatorioTurma(
        cursoId: curso.id,
        titulo: 'Balanço da Semana 1',
        resumo: 'Turma engajada com 100% de participação no fórum.',
      );

      // 6. Valida progresso, SIGILO de notas e Timeline de Cargos
      final atualizado = (await EducacaoService.obterPorId(curso.id))!;
      expect(atualizado.progressoDoAluno(cpfAlunoJoao), equals(0.5));
      expect(atualizado.notasVisiveisPara(cpfAlunoJoao).length, equals(1));
      expect(atualizado.notasVisiveisPara(cpfProfClara).length, equals(1));
      // Colega Pedro e terceiros NÃO veem a nota individual de João!
      expect(atualizado.notasVisiveisPara(cpfAlunoPedro), isEmpty);
      expect(atualizado.sanitizarParaVisualizador(cpfAlunoPedro).notasPrivadas, isEmpty);

      // Timeline de Cargos da Professora Clara tem habilitação, curso, aula agendada e relatório
      final timelineClara = await AtuacaoCargosService.listarPorCpf(cpfProfClara);
      expect(timelineClara.length, greaterThanOrEqualTo(4));
      expect(
        timelineClara.any((a) => a.tipo == TipoAtuacaoCargo.cursoCriado),
        isTrue,
      );

      // 7. Aluno João avalia curso e relata problema técnico na Gerência
      await EducacaoService.avaliarCurso(
        cursoId: curso.id,
        autorCpf: cpfAlunoJoao,
        autorNome: 'Aluno João',
        nota: 5,
        comentario: 'Didática excelente!',
      );
      final prob = await ServicosPublicosService.relatarProblema(
        servicoPublicoId: 'educacao',
        categoria: CategoriaProblemaServico.tecnico,
        titulo: 'Legendas automáticas offline nos vídeos',
        descricao: 'Precisamos de suporte a legendas SRT para acessibilidade offline.',
        autorCpf: cpfAlunoJoao,
        autorNome: 'Aluno João',
        papelAutor: 'Aluno',
      );
      expect(prob.status, equals(StatusProblemaServico.aberto));

      // 8. Problema vira Projeto na Ágora e recebe voto público justificado + edição com histórico
      final projSolucao = ProjetoComunitario(
        id: 'proj_solucao_legendas',
        titulo: 'Solução: ${prob.titulo}',
        descricao: prob.descricao,
        categoria: 'Educação',
        latitude: 0,
        longitude: 0,
        criadorCpf: cpfAlunoJoao,
        criadorNome: 'Aluno João',
        criadoEm: agora,
        atualizadoEm: agora,
      );
      await ProjetosComunitariosService.salvar(projSolucao);
      final probEncaminhado = await ServicosPublicosService.vincularProjetoAgora(
        problemaId: prob.id,
        projetoAgoraId: projSolucao.id,
      );
      expect(
        probEncaminhado!.status,
        equals(StatusProblemaServico.encaminhadoAgora),
      );

      final primeiroVoto =
          await ProjetosComunitariosService.registrarVotoJustificado(
        projeto: projSolucao,
        cpfUsuario: cpfProfClara,
        nomeUsuario: 'Professora Clara',
        favoravel: true,
        justificativa: 'Fundamental para inclusão de alunos surdos em todas as aulas.',
        ehPropostaAlternativa: false,
      );
      // Edita voto e verifica preservação do histórico imutável
      final votado = await ProjetosComunitariosService.registrarVotoJustificado(
        projeto: primeiroVoto,
        cpfUsuario: cpfProfClara,
        nomeUsuario: 'Professora Clara',
        favoravel: true,
        justificativa: 'Apoio totalmente e proponho adicionar também transcrição em texto leve.',
        ehPropostaAlternativa: true,
      );
      expect(votado.votos.length, equals(1));
      expect(votado.votos.first.ehPropostaAlternativa, isTrue);
      expect(votado.votos.first.historico.length, equals(1));
    });

    test('Persona Médica Dra. Ana + Paciente Marcos + Terceiro: consulta, prontuário SIGILOSO e Timeline do Cargo sem vazamento', () async {
      final agora = DateTime.now();

      // 1. Dra. Ana habilita-se na Saúde e publica agenda de teleconsulta
      await ServicosPublicosService.salvarPrestador(
        PrestadorServicoPublico(
          id: 'prest_saude_ana',
          servicoPublicoId: 'saude',
          cpf: cpfMedAna,
          nome: 'Dra. Ana',
          perfilProfissionalId: 'loja_clinica_1',
          perfilProfissionalNome: 'Clínica Popular Autogerida',
          cargo: 'Médico',
          especialidade: 'Clínica Geral',
          numeroRegistroOficial: 'CRM-SP 123456',
          tipoVinculo: TipoVinculoServicoPublico.remuneradoPasta,
          valorRemuneracaoMensal: 6500.0,
          criadoEm: agora,
          atualizadaEm: agora,
        ),
        registrarCargoTimeline: true,
      );

      final agenda = AgendaDisponibilidadeSaude(
        id: 'ag_ana_1',
        medicoCpf: cpfMedAna,
        medicoNome: 'Dra. Ana',
        perfilProfissionalId: 'loja_clinica_1',
        perfilProfissionalNome: 'Clínica Popular Autogerida',
        especialidade: 'Clínica Geral',
        crmRegistro: 'CRM-SP 123456',
        diasHorariosResumo: 'Seg a Sex • 09h às 13h',
        modalidade: ModalidadeAtendimentoSaude.teleconsulta,
        modeloFinanciamento: ModeloFinanciamentoCurso.financiadoPasta,
        criadaEm: agora,
        atualizadaEm: agora,
      );
      await SaudeService.salvarAgenda(agenda, registrarNoCargo: true);

      // 2. Paciente Marcos agenda consulta informando queixa sigilosa
      final consulta = await SaudeService.agendarConsulta(
        agenda: agenda,
        pacienteCpf: cpfPacMarcos,
        pacienteNome: 'Marcos Souza',
        dataHoraAgendada: agora.add(const Duration(days: 1)),
        modalidade: ModalidadeAtendimentoSaude.teleconsulta,
        motivoQueixa: 'Cefaleia persistente há 3 dias e febre leve.',
      );
      expect(consulta.status, equals(StatusConsultaSaude.solicitada));

      // 3. Dra. Ana conclui atendimento emitindo diagnóstico e receita SIGILOSOS
      final concluida = await SaudeService.concluirAtendimentoComProntuario(
        consultaId: consulta.id,
        anamnese: 'Paciente lúcido, PA 120x80, sem sinais de alarme.',
        diagnostico: 'Enxaqueca tensional aguda (CID G43)',
        prescricaoReceita: 'Dipirona 500mg 6/6h por 3 dias + hidratação.',
        encaminhamento: 'Retorno em 7 dias se persistirem sintomas.',
      );
      expect(concluida!.status, equals(StatusConsultaSaude.concluida));

      // 4. Paciente Marcos e Dra. Ana leem o prontuário completo
      expect(concluida.podeVerDadosClinicos(cpfPacMarcos), isTrue);
      expect(concluida.podeVerDadosClinicos(cpfMedAna), isTrue);
      final doPaciente = await SaudeService.listarConsultasDoUsuario(cpfPacMarcos);
      expect(
        doPaciente.first.dadosClinicos.prescricaoReceita,
        contains('Dipirona'),
      );

      // 5. SIGILO ESTRITO: Terceiro e Gerência NÃO veem prontuário nem nome do paciente
      expect(concluida.podeVerDadosClinicos(cpfTerceiro), isFalse);
      final paraTerceiro = concluida.sanitizarParaVisualizador(cpfTerceiro);
      expect(paraTerceiro.pacienteCpf, isEmpty);
      expect(paraTerceiro.pacienteNome, equals('Paciente (Sigilo)'));
      expect(paraTerceiro.dadosClinicos.estaVazio, isTrue);

      final paraGerencia =
          await SaudeService.listarConsultasAnonimizadasParaGerencia();
      expect(paraGerencia.isNotEmpty, isTrue);
      for (final g in paraGerencia) {
        expect(g.dadosClinicos.estaVazio, isTrue);
        expect(g.pacienteCpf, isEmpty);
      }

      // 6. Timeline de Cargos da Dra. Ana comprova o atendimento SEM vazar nome nem diagnóstico!
      final timelineAna = await AtuacaoCargosService.listarPorCpf(cpfMedAna);
      final atendimentoReg = timelineAna
          .where((a) => a.tipo == TipoAtuacaoCargo.atendimentoSaude)
          .firstOrNull;
      expect(atendimentoReg, isNotNull);
      expect(atendimentoReg!.resumoPublico, contains('Clínica Geral'));
      expect(atendimentoReg.resumoPublico, isNot(contains('Marcos')));
      expect(atendimentoReg.resumoPublico, isNot(contains('Dipirona')));
      expect(atendimentoReg.resumoPublico, isNot(contains('Enxaqueca')));

      // 6.5 Avalia a consulta e garante que avaliacaoPaciente é anonimizada para terceiros
      final avaliada = await SaudeService.avaliarConsulta(
        consultaId: consulta.id,
        pacienteCpf: cpfPacMarcos,
        pacienteNome: 'Marcos Souza',
        nota: 5,
        comentario: 'Excelente acolhimento!',
      );
      final avaliadaParaTerceiro =
          avaliada!.sanitizarParaVisualizador(cpfTerceiro);
      expect(avaliadaParaTerceiro.avaliacaoPaciente, isNotNull);
      expect(avaliadaParaTerceiro.avaliacaoPaciente!.autorCpf, isEmpty);
      expect(
        avaliadaParaTerceiro.avaliacaoPaciente!.autorNome,
        equals('Paciente (Sigilo)'),
      );

      // 7. Mesclagem remota com pacote sanitizado ou tentativa de hijack NÃO altera medicoCpf nem apaga prontuário/paciente!
      await SaudeService.mesclarConsultasRemotas([
        ConsultaSaude(
          id: consulta.id,
          pacienteCpf: '',
          pacienteNome: 'Paciente (Sigilo)',
          medicoCpf: cpfTerceiro,
          medicoNome: 'Invasor',
          especialidade: 'Clínica Geral',
          dataHoraAgendada: agora,
          atualizadaEm: DateTime.now().add(const Duration(seconds: 5)),
          criadaEm: agora,
        ),
      ]);
      final aposSync = await SaudeService.listarConsultasDoUsuario(cpfPacMarcos);
      expect(aposSync.length, equals(1));
      expect(aposSync.first.medicoCpf, equals(cpfMedAna));
      expect(aposSync.first.pacienteNome, equals('Marcos Souza'));
      expect(
        aposSync.first.dadosClinicos.prescricaoReceita,
        contains('Dipirona'),
      );
    });
  });
}
