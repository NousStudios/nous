import 'package:nous/src/core/utils/validadores_documentos_br.dart';
import 'package:nous/src/features/autogestao/educacao/models/curso_autogerido.dart';
import 'package:nous/src/features/autogestao/models/prestador_servico_publico.dart';

enum ModalidadeAtendimentoSaude {
  presencial,
  teleconsulta,
}

enum StatusConsultaSaude {
  solicitada,
  confirmada,
  emAtendimento,
  concluida,
  cancelada,
}

/// Bloco de dados clínicos sob SIGILO ESTRITO (visível apenas ao paciente e
/// ao profissional de saúde responsável pelo atendimento).
class DadosClinicosSigilosos {
  final String motivoQueixa;
  final String anamnese;
  final String diagnostico;
  final String prescricaoReceita;
  final String encaminhamento;
  final String observacoesClinicas;

  const DadosClinicosSigilosos({
    this.motivoQueixa = '',
    this.anamnese = '',
    this.diagnostico = '',
    this.prescricaoReceita = '',
    this.encaminhamento = '',
    this.observacoesClinicas = '',
  });

  bool get estaVazio =>
      motivoQueixa.isEmpty &&
      anamnese.isEmpty &&
      diagnostico.isEmpty &&
      prescricaoReceita.isEmpty &&
      encaminhamento.isEmpty &&
      observacoesClinicas.isEmpty;

  DadosClinicosSigilosos copyWith({
    String? motivoQueixa,
    String? anamnese,
    String? diagnostico,
    String? prescricaoReceita,
    String? encaminhamento,
    String? observacoesClinicas,
  }) {
    return DadosClinicosSigilosos(
      motivoQueixa: motivoQueixa ?? this.motivoQueixa,
      anamnese: anamnese ?? this.anamnese,
      diagnostico: diagnostico ?? this.diagnostico,
      prescricaoReceita: prescricaoReceita ?? this.prescricaoReceita,
      encaminhamento: encaminhamento ?? this.encaminhamento,
      observacoesClinicas: observacoesClinicas ?? this.observacoesClinicas,
    );
  }

  Map<String, dynamic> toJson() => {
        'motivoQueixa': motivoQueixa,
        'anamnese': anamnese,
        'diagnostico': diagnostico,
        'prescricaoReceita': prescricaoReceita,
        'encaminhamento': encaminhamento,
        'observacoesClinicas': observacoesClinicas,
      };

  factory DadosClinicosSigilosos.fromJson(Map<String, dynamic> json) {
    return DadosClinicosSigilosos(
      motivoQueixa: json['motivoQueixa'] as String? ?? '',
      anamnese: json['anamnese'] as String? ?? '',
      diagnostico: json['diagnostico'] as String? ?? '',
      prescricaoReceita: json['prescricaoReceita'] as String? ?? '',
      encaminhamento: json['encaminhamento'] as String? ?? '',
      observacoesClinicas: json['observacoesClinicas'] as String? ?? '',
    );
  }
}

/// Agenda/Plantão público disponibilizado por um Médico ou Clínica.
class AgendaDisponibilidadeSaude {
  final String id;
  final String medicoCpf;
  final String medicoNome;
  final String perfilProfissionalId;
  final String perfilProfissionalNome;
  final String especialidade;
  final String crmRegistro;
  final String diasHorariosResumo;
  final ModalidadeAtendimentoSaude modalidade;
  final ModeloFinanciamentoCurso modeloFinanciamento;
  final String pastaFinanciadoraId;
  final String pastaFinanciadoraNome;
  final double valorConsulta;
  final bool ativo;
  final DateTime criadaEm;
  final DateTime atualizadaEm;
  final bool excluido;

  const AgendaDisponibilidadeSaude({
    required this.id,
    required this.medicoCpf,
    required this.medicoNome,
    this.perfilProfissionalId = '',
    this.perfilProfissionalNome = '',
    required this.especialidade,
    this.crmRegistro = '',
    required this.diasHorariosResumo,
    this.modalidade = ModalidadeAtendimentoSaude.presencial,
    this.modeloFinanciamento = ModeloFinanciamentoCurso.gratuitoVoluntario,
    this.pastaFinanciadoraId = '',
    this.pastaFinanciadoraNome = '',
    this.valorConsulta = 0.0,
    this.ativo = true,
    required this.criadaEm,
    required this.atualizadaEm,
    this.excluido = false,
  });

  String get rotuloModalidade =>
      modalidade == ModalidadeAtendimentoSaude.teleconsulta
          ? 'Teleconsulta (Vídeo)'
          : 'Presencial';

  String get rotuloFinanciamento => switch (modeloFinanciamento) {
        ModeloFinanciamentoCurso.gratuitoVoluntario => 'Gratuito / Voluntário',
        ModeloFinanciamentoCurso.financiadoPasta => 'Financiado por Pasta',
        ModeloFinanciamentoCurso.pagoDireto => 'Particular / Direto',
        ModeloFinanciamentoCurso.misto => 'Misto (Pasta + Direto)',
      };

  AgendaDisponibilidadeSaude copyWith({
    String? especialidade,
    String? crmRegistro,
    String? diasHorariosResumo,
    ModalidadeAtendimentoSaude? modalidade,
    ModeloFinanciamentoCurso? modeloFinanciamento,
    String? pastaFinanciadoraId,
    String? pastaFinanciadoraNome,
    double? valorConsulta,
    bool? ativo,
    DateTime? atualizadaEm,
    bool? excluido,
  }) {
    return AgendaDisponibilidadeSaude(
      id: id,
      medicoCpf: medicoCpf,
      medicoNome: medicoNome,
      perfilProfissionalId: perfilProfissionalId,
      perfilProfissionalNome: perfilProfissionalNome,
      especialidade: especialidade ?? this.especialidade,
      crmRegistro: crmRegistro ?? this.crmRegistro,
      diasHorariosResumo: diasHorariosResumo ?? this.diasHorariosResumo,
      modalidade: modalidade ?? this.modalidade,
      modeloFinanciamento: modeloFinanciamento ?? this.modeloFinanciamento,
      pastaFinanciadoraId: pastaFinanciadoraId ?? this.pastaFinanciadoraId,
      pastaFinanciadoraNome:
          pastaFinanciadoraNome ?? this.pastaFinanciadoraNome,
      valorConsulta: valorConsulta ?? this.valorConsulta,
      ativo: ativo ?? this.ativo,
      criadaEm: criadaEm,
      atualizadaEm: atualizadaEm ?? this.atualizadaEm,
      excluido: excluido ?? this.excluido,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'medicoCpf': medicoCpf,
        'medicoNome': medicoNome,
        'perfilProfissionalId': perfilProfissionalId,
        'perfilProfissionalNome': perfilProfissionalNome,
        'especialidade': especialidade,
        'crmRegistro': crmRegistro,
        'diasHorariosResumo': diasHorariosResumo,
        'modalidade': modalidade.name,
        'modeloFinanciamento': modeloFinanciamento.name,
        'pastaFinanciadoraId': pastaFinanciadoraId,
        'pastaFinanciadoraNome': pastaFinanciadoraNome,
        'valorConsulta': valorConsulta,
        'ativo': ativo,
        'criadaEm': criadaEm.toIso8601String(),
        'atualizadaEm': atualizadaEm.toIso8601String(),
        'excluido': excluido,
      };

  factory AgendaDisponibilidadeSaude.fromJson(Map<String, dynamic> json) {
    final criada =
        DateTime.tryParse(json['criadaEm'] as String? ?? '') ?? DateTime.now();
    return AgendaDisponibilidadeSaude(
      id: json['id'] as String? ?? '',
      medicoCpf: json['medicoCpf'] as String? ?? '',
      medicoNome: json['medicoNome'] as String? ?? '',
      perfilProfissionalId: json['perfilProfissionalId'] as String? ?? '',
      perfilProfissionalNome: json['perfilProfissionalNome'] as String? ?? '',
      especialidade: json['especialidade'] as String? ?? 'Clínica Geral',
      crmRegistro: json['crmRegistro'] as String? ?? '',
      diasHorariosResumo: json['diasHorariosResumo'] as String? ?? '',
      modalidade: ModalidadeAtendimentoSaude.values.firstWhere(
        (e) => e.name == (json['modalidade'] as String? ?? ''),
        orElse: () => ModalidadeAtendimentoSaude.presencial,
      ),
      modeloFinanciamento: ModeloFinanciamentoCurso.values.firstWhere(
        (e) => e.name == (json['modeloFinanciamento'] as String? ?? ''),
        orElse: () => ModeloFinanciamentoCurso.gratuitoVoluntario,
      ),
      pastaFinanciadoraId: json['pastaFinanciadoraId'] as String? ?? '',
      pastaFinanciadoraNome: json['pastaFinanciadoraNome'] as String? ?? '',
      valorConsulta: (json['valorConsulta'] as num?)?.toDouble() ?? 0.0,
      ativo: json['ativo'] as bool? ?? true,
      criadaEm: criada,
      atualizadaEm:
          DateTime.tryParse(json['atualizadaEm'] as String? ?? '') ?? criada,
      excluido: json['excluido'] as bool? ?? false,
    );
  }
}

/// Consulta de Saúde com separação rigorosa entre metadados operacionais
/// e prontuário clínico sigiloso.
class ConsultaSaude {
  final String id;
  final String pacienteCpf;
  final String pacienteNome;
  final String medicoCpf;
  final String medicoNome;
  final String perfilClinicaId;
  final String perfilClinicaNome;
  final String especialidade;
  final String crmRegistro;
  final DateTime dataHoraAgendada;
  final ModalidadeAtendimentoSaude modalidade;
  final StatusConsultaSaude status;
  final ModeloFinanciamentoCurso modeloFinanciamento;
  final String pastaFinanciadoraId;
  final double valorConsulta;
  final DadosClinicosSigilosos dadosClinicos;
  final AvaliacaoServicoPublico? avaliacaoPaciente;
  final DateTime criadaEm;
  final DateTime atualizadaEm;
  final bool excluido;

  const ConsultaSaude({
    required this.id,
    required this.pacienteCpf,
    required this.pacienteNome,
    required this.medicoCpf,
    required this.medicoNome,
    this.perfilClinicaId = '',
    this.perfilClinicaNome = '',
    required this.especialidade,
    this.crmRegistro = '',
    required this.dataHoraAgendada,
    this.modalidade = ModalidadeAtendimentoSaude.presencial,
    this.status = StatusConsultaSaude.solicitada,
    this.modeloFinanciamento = ModeloFinanciamentoCurso.gratuitoVoluntario,
    this.pastaFinanciadoraId = '',
    this.valorConsulta = 0.0,
    this.dadosClinicos = const DadosClinicosSigilosos(),
    this.avaliacaoPaciente,
    required this.criadaEm,
    required this.atualizadaEm,
    this.excluido = false,
  });

  String get rotuloStatus => switch (status) {
        StatusConsultaSaude.solicitada => 'Solicitada',
        StatusConsultaSaude.confirmada => 'Confirmada',
        StatusConsultaSaude.emAtendimento => 'Em Atendimento',
        StatusConsultaSaude.concluida => 'Concluída',
        StatusConsultaSaude.cancelada => 'Cancelada',
      };

  /// Verifica se o visualizador está autorizado a ler dados clínicos e nome
  /// do paciente (estritamente o próprio paciente ou o médico responsável).
  bool podeVerDadosClinicos(String cpfVisualizador) {
    final norm = ValidadoresDocumentosBr.normalizarCpf(cpfVisualizador);
    if (norm.isEmpty) return false;
    return ValidadoresDocumentosBr.normalizarCpf(pacienteCpf) == norm ||
        ValidadoresDocumentosBr.normalizarCpf(medicoCpf) == norm;
  }

  /// Remove prontuário, queixa, prescrição e identidade do paciente para
  /// terceiros, Gerência e nós não autorizados na rede local.
  ConsultaSaude sanitizarParaVisualizador(String? cpfVisualizador) {
    if (cpfVisualizador != null && podeVerDadosClinicos(cpfVisualizador)) {
      return this;
    }
    final avaliacaoAnonima = avaliacaoPaciente == null
        ? null
        : AvaliacaoServicoPublico(
            id: avaliacaoPaciente!.id,
            autorCpf: '',
            autorNome: 'Paciente (Sigilo)',
            nota: avaliacaoPaciente!.nota,
            comentario: avaliacaoPaciente!.comentario,
            data: avaliacaoPaciente!.data,
          );
    return ConsultaSaude(
      id: id,
      pacienteCpf: '',
      pacienteNome: 'Paciente (Sigilo)',
      medicoCpf: medicoCpf,
      medicoNome: medicoNome,
      perfilClinicaId: perfilClinicaId,
      perfilClinicaNome: perfilClinicaNome,
      especialidade: especialidade,
      crmRegistro: crmRegistro,
      dataHoraAgendada: dataHoraAgendada,
      modalidade: modalidade,
      status: status,
      modeloFinanciamento: modeloFinanciamento,
      pastaFinanciadoraId: pastaFinanciadoraId,
      valorConsulta: valorConsulta,
      dadosClinicos: const DadosClinicosSigilosos(),
      avaliacaoPaciente: avaliacaoAnonima,
      criadaEm: criadaEm,
      atualizadaEm: atualizadaEm,
      excluido: excluido,
    );
  }

  ConsultaSaude copyWith({
    DateTime? dataHoraAgendada,
    ModalidadeAtendimentoSaude? modalidade,
    StatusConsultaSaude? status,
    DadosClinicosSigilosos? dadosClinicos,
    AvaliacaoServicoPublico? avaliacaoPaciente,
    DateTime? atualizadaEm,
    bool? excluido,
  }) {
    return ConsultaSaude(
      id: id,
      pacienteCpf: pacienteCpf,
      pacienteNome: pacienteNome,
      medicoCpf: medicoCpf,
      medicoNome: medicoNome,
      perfilClinicaId: perfilClinicaId,
      perfilClinicaNome: perfilClinicaNome,
      especialidade: especialidade,
      crmRegistro: crmRegistro,
      dataHoraAgendada: dataHoraAgendada ?? this.dataHoraAgendada,
      modalidade: modalidade ?? this.modalidade,
      status: status ?? this.status,
      modeloFinanciamento: modeloFinanciamento,
      pastaFinanciadoraId: pastaFinanciadoraId,
      valorConsulta: valorConsulta,
      dadosClinicos: dadosClinicos ?? this.dadosClinicos,
      avaliacaoPaciente: avaliacaoPaciente ?? this.avaliacaoPaciente,
      criadaEm: criadaEm,
      atualizadaEm: atualizadaEm ?? this.atualizadaEm,
      excluido: excluido ?? this.excluido,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'pacienteCpf': pacienteCpf,
        'pacienteNome': pacienteNome,
        'medicoCpf': medicoCpf,
        'medicoNome': medicoNome,
        'perfilClinicaId': perfilClinicaId,
        'perfilClinicaNome': perfilClinicaNome,
        'especialidade': especialidade,
        'crmRegistro': crmRegistro,
        'dataHoraAgendada': dataHoraAgendada.toIso8601String(),
        'modalidade': modalidade.name,
        'status': status.name,
        'modeloFinanciamento': modeloFinanciamento.name,
        'pastaFinanciadoraId': pastaFinanciadoraId,
        'valorConsulta': valorConsulta,
        'dadosClinicos': dadosClinicos.toJson(),
        if (avaliacaoPaciente != null)
          'avaliacaoPaciente': avaliacaoPaciente!.toJson(),
        'criadaEm': criadaEm.toIso8601String(),
        'atualizadaEm': atualizadaEm.toIso8601String(),
        'excluido': excluido,
      };

  factory ConsultaSaude.fromJson(Map<String, dynamic> json) {
    final criada =
        DateTime.tryParse(json['criadaEm'] as String? ?? '') ?? DateTime.now();
    return ConsultaSaude(
      id: json['id'] as String? ?? '',
      pacienteCpf: json['pacienteCpf'] as String? ?? '',
      pacienteNome: json['pacienteNome'] as String? ?? '',
      medicoCpf: json['medicoCpf'] as String? ?? '',
      medicoNome: json['medicoNome'] as String? ?? '',
      perfilClinicaId: json['perfilClinicaId'] as String? ?? '',
      perfilClinicaNome: json['perfilClinicaNome'] as String? ?? '',
      especialidade: json['especialidade'] as String? ?? 'Clínica Geral',
      crmRegistro: json['crmRegistro'] as String? ?? '',
      dataHoraAgendada:
          DateTime.tryParse(json['dataHoraAgendada'] as String? ?? '') ??
              criada,
      modalidade: ModalidadeAtendimentoSaude.values.firstWhere(
        (e) => e.name == (json['modalidade'] as String? ?? ''),
        orElse: () => ModalidadeAtendimentoSaude.presencial,
      ),
      status: StatusConsultaSaude.values.firstWhere(
        (e) => e.name == (json['status'] as String? ?? ''),
        orElse: () => StatusConsultaSaude.solicitada,
      ),
      modeloFinanciamento: ModeloFinanciamentoCurso.values.firstWhere(
        (e) => e.name == (json['modeloFinanciamento'] as String? ?? ''),
        orElse: () => ModeloFinanciamentoCurso.gratuitoVoluntario,
      ),
      pastaFinanciadoraId: json['pastaFinanciadoraId'] as String? ?? '',
      valorConsulta: (json['valorConsulta'] as num?)?.toDouble() ?? 0.0,
      dadosClinicos: json['dadosClinicos'] is Map<String, dynamic>
          ? DadosClinicosSigilosos.fromJson(
              json['dadosClinicos'] as Map<String, dynamic>,
            )
          : const DadosClinicosSigilosos(),
      avaliacaoPaciente: json['avaliacaoPaciente'] is Map<String, dynamic>
          ? AvaliacaoServicoPublico.fromJson(
              json['avaliacaoPaciente'] as Map<String, dynamic>,
            )
          : null,
      criadaEm: criada,
      atualizadaEm:
          DateTime.tryParse(json['atualizadaEm'] as String? ?? '') ?? criada,
      excluido: json['excluido'] as bool? ?? false,
    );
  }
}
