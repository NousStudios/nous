import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/core/utils/validadores_documentos_br.dart';
import 'package:nous/src/features/autogestao/models/atuacao_cargo_publico.dart';
import 'package:nous/src/features/autogestao/models/prestador_servico_publico.dart';
import 'package:nous/src/features/autogestao/saude/models/consulta_saude.dart';
import 'package:nous/src/features/autogestao/services/atuacao_cargos_service.dart';
import 'package:nous/src/features/autogestao/services/publicacao_entidade_social_helper.dart';
import 'package:nous/src/features/autogestao/services/sigilo_e2ee_service.dart';
import 'package:nous/src/features/pdv/services/rede_local/cliente_rede_local.dart';
import 'package:nous/src/features/pdv/services/rede_local/servidor_rede_local.dart';

/// Repositório local-first e sincronizador WS do módulo Saúde.
/// Garante separação estrita entre prontuário sigiloso e estatísticas/timeline.
class SaudeService {
  SaudeService._();

  static final ValueNotifier<int> versaoAtualizacao = ValueNotifier<int>(0);
  static bool _tabelasGarantidas = false;

  @visibleForTesting
  static void resetarEstadoParaTestes() {
    _tabelasGarantidas = false;
  }

  static Future<Database> _db() async {
    final db = await BancoDadosService.db;
    if (!_tabelasGarantidas) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS agendas_saude (
          id TEXT PRIMARY KEY,
          medico_cpf TEXT NOT NULL,
          dados_json TEXT NOT NULL,
          atualizada_em TEXT NOT NULL
        )
      ''');
      await db.execute('''
        CREATE TABLE IF NOT EXISTS consultas_saude (
          id TEXT PRIMARY KEY,
          paciente_cpf TEXT NOT NULL,
          medico_cpf TEXT NOT NULL,
          dados_json TEXT NOT NULL,
          atualizada_em TEXT NOT NULL
        )
      ''');
      await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_agendas_saude_medico ON agendas_saude (medico_cpf, atualizada_em DESC);',
      );
      await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_consultas_saude_medico ON consultas_saude (medico_cpf, atualizada_em DESC);',
      );
      await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_consultas_saude_paciente ON consultas_saude (paciente_cpf, atualizada_em DESC);',
      );
      _tabelasGarantidas = true;
    }
    return db;
  }

  static void _despacharWs(Map<String, dynamic> payload) {
    if (ServidorRedeLocal().ativo) {
      ServidorRedeLocal().notificarTodos(payload);
    } else if (ClienteRedeLocal().conectado) {
      ClienteRedeLocal().enviarEventoWs(payload);
    }
  }

  // ===================== AGENDAS =====================

  static Future<List<AgendaDisponibilidadeSaude>> listarAgendas({
    bool incluirExcluidas = false,
  }) async {
    final db = await _db();
    final rows = await db.query('agendas_saude', orderBy: 'atualizada_em DESC');
    final res = <AgendaDisponibilidadeSaude>[];
    for (final r in rows) {
      try {
        final a = AgendaDisponibilidadeSaude.fromJson(
          jsonDecode(r['dados_json'] as String) as Map<String, dynamic>,
        );
        if (incluirExcluidas || !a.excluido) res.add(a);
      } catch (_) {}
    }
    return res;
  }

  static Future<void> salvarAgenda(
    AgendaDisponibilidadeSaude agenda, {
    bool originadoDaRede = false,
    bool registrarNoCargo = false,
  }) async {
    final db = await _db();
    await db.insert(
      'agendas_saude',
      {
        'id': agenda.id,
        'medico_cpf': ValidadoresDocumentosBr.normalizarCpf(agenda.medicoCpf),
        'dados_json': jsonEncode(agenda.toJson()),
        'atualizada_em': agenda.atualizadaEm.toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    versaoAtualizacao.value++;
    if (!originadoDaRede) {
      _despacharWs({
        'tipo': 'agenda_saude_salva',
        'agenda': agenda.toJson(),
      });
    }
    if (registrarNoCargo) {
      await AtuacaoCargosService.registrarAtuacao(
        cpfProfissional: agenda.medicoCpf,
        nomeProfissional: agenda.medicoNome,
        perfilProfissionalId: agenda.perfilProfissionalId,
        perfilProfissionalNome: agenda.perfilProfissionalNome,
        cargoTitulo: 'Médico',
        areaServicoId: 'saude',
        areaServicoTitulo: 'Saúde',
        tipo: TipoAtuacaoCargo.plantaoAgenda,
        resumoPublico:
            'Disponibilizou agenda em ${agenda.especialidade} (${agenda.rotuloModalidade}) — ${agenda.diasHorariosResumo}.',
        referenciaEntidadeId: agenda.id,
      );
      unawaited(
        PublicacaoEntidadeSocialHelper.publicarAgendaSaudeAutomaticamente(
          agenda,
        ),
      );
    }
  }

  static Future<void> mesclarAgendasRemotas(
    List<AgendaDisponibilidadeSaude> remotas,
  ) async {
    if (remotas.isEmpty) return;
    final locais = await listarAgendas(incluirExcluidas: true);
    final mapa = {for (final a in locais) a.id: a};
    for (final r in remotas) {
      final local = mapa[r.id];
      if (local == null ||
          r.atualizadaEm.isAfter(local.atualizadaEm) ||
          (r.excluido && !local.excluido)) {
        await salvarAgenda(
          local == null
              ? r
              : r.copyWith(excluido: local.excluido || r.excluido),
          originadoDaRede: true,
        );
      }
    }
  }

  // ===================== CONSULTAS =====================

  static Future<List<ConsultaSaude>> listarTodasConsultasInterno({
    bool incluirExcluidas = false,
  }) async {
    final db = await _db();
    final rows =
        await db.query('consultas_saude', orderBy: 'atualizada_em DESC');
    final res = <ConsultaSaude>[];
    for (final r in rows) {
      try {
        final c = ConsultaSaude.fromJson(
          jsonDecode(r['dados_json'] as String) as Map<String, dynamic>,
        );
        if (incluirExcluidas || !c.excluido) res.add(c);
      } catch (_) {}
    }
    return res;
  }

  /// Lista consultas brutas onde [cpfUsuario] é paciente ou médico,
  /// preservando o ciphertext E2EE intacto (uso exclusivo para sync de rede).
  static Future<List<ConsultaSaude>> listarConsultasBrutasDoUsuario(
    String cpfUsuario,
  ) async {
    final cpfNorm = ValidadoresDocumentosBr.normalizarCpf(cpfUsuario);
    if (cpfNorm.length != 11) return const [];
    final todas = await listarTodasConsultasInterno(incluirExcluidas: true);
    return todas.where((c) => c.podeVerDadosClinicos(cpfNorm)).toList();
  }

  /// Lista consultas onde [cpfUsuario] é o paciente OU o médico responsável,
  /// decifrando automaticamente os dados clínicos E2EE quando aplicável.
  static Future<List<ConsultaSaude>> listarConsultasDoUsuario(
    String cpfUsuario,
  ) async {
    final todas = await listarTodasConsultasInterno();
    final filtradas =
        todas.where((c) => c.podeVerDadosClinicos(cpfUsuario)).toList();
    final decifradas = <ConsultaSaude>[];
    final memoChaves = <String, Future<String>>{};
    for (final c in filtradas) {
      final ehMedico =
          ValidadoresDocumentosBr.mesmoCpf(cpfUsuario, c.medicoCpf);
      final outroCpf = ehMedico ? c.pacienteCpf : c.medicoCpf;
      await SigiloE2eeService.obterChaveTrocaPublicaMemoizada(
        outroCpf,
        memoLote: memoChaves,
      );
      final dadosDecifrados = await SigiloE2eeService.decifrarDadosClinicos(
        c.dadosClinicos,
        meuCpf: cpfUsuario,
        outroCpf: outroCpf,
      );
      decifradas.add(c.copyWith(dadosClinicos: dadosDecifrados));
    }
    return decifradas;
  }

  /// Lista estatísticas anonimizadas para a Gerência (ZERO vazamento clínico).
  static Future<List<ConsultaSaude>> listarConsultasAnonimizadasParaGerencia() async {
    final todas = await listarTodasConsultasInterno();
    return todas.map((c) => c.sanitizarParaVisualizador(null)).toList();
  }

  static Future<ConsultaSaude> agendarConsulta({
    required AgendaDisponibilidadeSaude agenda,
    required String pacienteCpf,
    required String pacienteNome,
    required DateTime dataHoraAgendada,
    required ModalidadeAtendimentoSaude modalidade,
    required String motivoQueixa,
  }) async {
    final agora = DateTime.now();
    final dadosCifrados = await SigiloE2eeService.cifrarDadosClinicos(
      DadosClinicosSigilosos(motivoQueixa: motivoQueixa.trim()),
      meuCpf: pacienteCpf,
      outroCpf: agenda.medicoCpf,
    );
    final consulta = ConsultaSaude(
      id: 'cons_${agora.microsecondsSinceEpoch}',
      pacienteCpf: ValidadoresDocumentosBr.normalizarCpf(pacienteCpf),
      pacienteNome: pacienteNome.trim(),
      medicoCpf: ValidadoresDocumentosBr.normalizarCpf(agenda.medicoCpf),
      medicoNome: agenda.medicoNome,
      perfilClinicaId: agenda.perfilProfissionalId,
      perfilClinicaNome: agenda.perfilProfissionalNome,
      especialidade: agenda.especialidade,
      crmRegistro: agenda.crmRegistro,
      dataHoraAgendada: dataHoraAgendada,
      modalidade: modalidade,
      status: StatusConsultaSaude.solicitada,
      modeloFinanciamento: agenda.modeloFinanciamento,
      pastaFinanciadoraId: agenda.pastaFinanciadoraId,
      valorConsulta: agenda.valorConsulta,
      dadosClinicos: dadosCifrados,
      criadaEm: agora,
      atualizadaEm: agora,
    );
    await salvarConsulta(consulta);
    return consulta;
  }

  static Future<void> salvarConsulta(
    ConsultaSaude consulta, {
    bool originadoDaRede = false,
  }) async {
    final db = await _db();
    await db.insert(
      'consultas_saude',
      {
        'id': consulta.id,
        'paciente_cpf':
            ValidadoresDocumentosBr.normalizarCpf(consulta.pacienteCpf),
        'medico_cpf': ValidadoresDocumentosBr.normalizarCpf(consulta.medicoCpf),
        'dados_json': jsonEncode(consulta.toJson()),
        'atualizada_em': consulta.atualizadaEm.toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    versaoAtualizacao.value++;
    if (!originadoDaRede) {
      _despacharWs({
        'tipo': 'consulta_saude_salva',
        'consulta': consulta.toJson(),
      });
    }
  }

  static Future<ConsultaSaude?> atualizarStatusConsulta({
    required String consultaId,
    required StatusConsultaSaude novoStatus,
  }) async {
    final todas = await listarTodasConsultasInterno();
    final atual = todas.where((c) => c.id == consultaId).firstOrNull;
    if (atual == null) return null;
    final atualizada = atual.copyWith(
      status: novoStatus,
      atualizadaEm: DateTime.now(),
    );
    await salvarConsulta(atualizada);
    return atualizada;
  }

  /// Conclui a consulta salvando prontuário e receita SIGILOSOS, e gera
  /// registro público na Timeline de Cargos do médico SEM dados do paciente.
  static Future<ConsultaSaude?> concluirAtendimentoComProntuario({
    required String consultaId,
    required String anamnese,
    required String diagnostico,
    required String prescricaoReceita,
    String encaminhamento = '',
    String observacoesClinicas = '',
  }) async {
    final todas = await listarTodasConsultasInterno();
    final atual = todas.where((c) => c.id == consultaId).firstOrNull;
    if (atual == null) return null;

    final prontuarioBruto = atual.dadosClinicos.copyWith(
      anamnese: anamnese.trim(),
      diagnostico: diagnostico.trim(),
      prescricaoReceita: prescricaoReceita.trim(),
      encaminhamento: encaminhamento.trim(),
      observacoesClinicas: observacoesClinicas.trim(),
    );
    final prontuario = await SigiloE2eeService.cifrarDadosClinicos(
      prontuarioBruto,
      meuCpf: atual.medicoCpf,
      outroCpf: atual.pacienteCpf,
    );
    final concluida = atual.copyWith(
      status: StatusConsultaSaude.concluida,
      dadosClinicos: prontuario,
      atualizadaEm: DateTime.now(),
    );
    await salvarConsulta(concluida);

    final modTxt = concluida.modalidade == ModalidadeAtendimentoSaude.teleconsulta
        ? 'Teleconsulta'
        : 'Presencial';
    await AtuacaoCargosService.registrarAtuacao(
      cpfProfissional: concluida.medicoCpf,
      nomeProfissional: concluida.medicoNome,
      perfilProfissionalId: concluida.perfilClinicaId,
      perfilProfissionalNome: concluida.perfilClinicaNome,
      cargoTitulo: 'Médico',
      areaServicoId: 'saude',
      areaServicoTitulo: 'Saúde',
      tipo: TipoAtuacaoCargo.atendimentoSaude,
      resumoPublico:
          'Atendimento de ${concluida.especialidade} concluído ($modTxt). Dados clínicos e identidade do paciente protegidos por sigilo.',
      referenciaEntidadeId: concluida.id,
    );
    return concluida;
  }

  static Future<ConsultaSaude?> avaliarConsulta({
    required String consultaId,
    required String pacienteCpf,
    required String pacienteNome,
    required int nota,
    String comentario = '',
  }) async {
    final todas = await listarTodasConsultasInterno();
    final atual = todas.where((c) => c.id == consultaId).firstOrNull;
    if (atual == null) return null;
    final atualizada = atual.copyWith(
      avaliacaoPaciente: AvaliacaoServicoPublico(
        id: 'avs_${DateTime.now().microsecondsSinceEpoch}',
        autorCpf: ValidadoresDocumentosBr.normalizarCpf(pacienteCpf),
        autorNome: pacienteNome,
        nota: nota.clamp(1, 5),
        comentario: comentario.trim(),
        data: DateTime.now(),
      ),
      atualizadaEm: DateTime.now(),
    );
    await salvarConsulta(atualizada);
    return atualizada;
  }

  static Future<void> mesclarConsultasRemotas(
    List<ConsultaSaude> remotas,
  ) async {
    if (remotas.isEmpty) return;
    final locais = await listarTodasConsultasInterno(incluirExcluidas: true);
    final mapa = {for (final c in locais) c.id: c};
    for (final r in remotas) {
      final local = mapa[r.id];
      if (local == null) {
        await salvarConsulta(r, originadoDaRede: true);
        continue;
      }
      final base = r.atualizadaEm.isAfter(local.atualizadaEm) ? r : local;
      // Protege identidade imutável (médico e paciente) contra sequestro ou pacote sanitizado
      final pacienteCpfFinal = local.pacienteCpf.isNotEmpty
          ? local.pacienteCpf
          : r.pacienteCpf;
      final pacienteNomeFinal =
          local.pacienteNome.isNotEmpty &&
                  local.pacienteNome != 'Paciente (Sigilo)'
              ? local.pacienteNome
              : r.pacienteNome;
      final medicoCpfFinal =
          local.medicoCpf.isNotEmpty ? local.medicoCpf : r.medicoCpf;
      final medicoNomeFinal =
          local.medicoNome.isNotEmpty ? local.medicoNome : r.medicoNome;
      final clinico =
          base.dadosClinicos.estaVazio && !local.dadosClinicos.estaVazio
              ? local.dadosClinicos
              : base.dadosClinicos;
      final avaliacaoFinal = base.avaliacaoPaciente != null &&
              base.avaliacaoPaciente!.autorCpf.isEmpty &&
              local.avaliacaoPaciente != null &&
              local.avaliacaoPaciente!.autorCpf.isNotEmpty
          ? local.avaliacaoPaciente
          : (base.avaliacaoPaciente ?? local.avaliacaoPaciente);

      await salvarConsulta(
        ConsultaSaude(
          id: local.id,
          pacienteCpf: pacienteCpfFinal,
          pacienteNome: pacienteNomeFinal,
          medicoCpf: medicoCpfFinal,
          medicoNome: medicoNomeFinal,
          perfilClinicaId: local.perfilClinicaId.isNotEmpty
              ? local.perfilClinicaId
              : base.perfilClinicaId,
          perfilClinicaNome: local.perfilClinicaNome.isNotEmpty
              ? local.perfilClinicaNome
              : base.perfilClinicaNome,
          especialidade: base.especialidade,
          crmRegistro: base.crmRegistro,
          dataHoraAgendada: base.dataHoraAgendada,
          modalidade: base.modalidade,
          status: base.status,
          modeloFinanciamento: base.modeloFinanciamento,
          pastaFinanciadoraId: base.pastaFinanciadoraId,
          valorConsulta: base.valorConsulta,
          dadosClinicos: clinico,
          avaliacaoPaciente: avaliacaoFinal,
          criadaEm: local.criadaEm,
          atualizadaEm: base.atualizadaEm,
          excluido: local.excluido || r.excluido,
        ),
        originadoDaRede: true,
      );
    }
  }
}
