/// Configuração de agendamento automático (ligar/desligar ou abrir/fechar)
/// seguindo o mesmo padrão de organização de horários e datas de [PedidoProgramado].
class AgendamentoFuncionamento {
  /// Quando `true`, o sistema liga/desliga automaticamente conforme a regra.
  /// Quando `false`, o controle é exclusivamente manual.
  final bool ativo;

  /// `'dias_semana'` ou `'calendario'`.
  final String modoProgramacao;

  /// Dias da semana ativos (`1 = Seg ... 7 = Dom`, compatível com `DateTime.weekday`).
  final List<int> diasSemana;

  /// Datas específicas selecionadas no calendário (modo `'calendario'`).
  final List<DateTime> datasEspecificas;

  /// Horário de início / abertura no formato `'HH:mm'` (ex.: `'08:00'`).
  final String horarioInicio;

  /// Horário de término / fechamento no formato `'HH:mm'` (ex.: `'18:00'`).
  final String horarioFim;

  /// Quando o lojista abre/fecha manualmente uma loja com agendamento ativo,
  /// preserva a decisão manual até este instante (próxima virada de período).
  final DateTime? sobrescritaManualAte;

  const AgendamentoFuncionamento({
    this.ativo = false,
    this.modoProgramacao = 'dias_semana',
    this.diasSemana = const [1, 2, 3, 4, 5],
    this.datasEspecificas = const [],
    this.horarioInicio = '08:00',
    this.horarioFim = '18:00',
    this.sobrescritaManualAte,
  });

  AgendamentoFuncionamento copyWith({
    bool? ativo,
    String? modoProgramacao,
    List<int>? diasSemana,
    List<DateTime>? datasEspecificas,
    String? horarioInicio,
    String? horarioFim,
    DateTime? sobrescritaManualAte,
    bool limparSobrescritaManual = false,
  }) {
    return AgendamentoFuncionamento(
      ativo: ativo ?? this.ativo,
      modoProgramacao: modoProgramacao ?? this.modoProgramacao,
      diasSemana: diasSemana ?? this.diasSemana,
      datasEspecificas: datasEspecificas ?? this.datasEspecificas,
      horarioInicio: horarioInicio ?? this.horarioInicio,
      horarioFim: horarioFim ?? this.horarioFim,
      sobrescritaManualAte: limparSobrescritaManual
          ? null
          : (sobrescritaManualAte ?? this.sobrescritaManualAte),
    );
  }

  Map<String, dynamic> toJson() => {
        'ativo': ativo,
        'modoProgramacao': modoProgramacao,
        'diasSemana': diasSemana,
        'datasEspecificas':
            datasEspecificas.map((d) => d.toIso8601String()).toList(),
        'horarioInicio': horarioInicio,
        'horarioFim': horarioFim,
        if (sobrescritaManualAte != null)
          'sobrescritaManualAte': sobrescritaManualAte!.toIso8601String(),
      };

  factory AgendamentoFuncionamento.fromJson(Map<String, dynamic> json) {
    final modo = json['modoProgramacao'] as String? ?? 'dias_semana';
    return AgendamentoFuncionamento(
      ativo: json['ativo'] as bool? ?? false,
      modoProgramacao: (modo == 'calendario' || modo == 'datas_especificas')
          ? 'calendario'
          : 'dias_semana',
      diasSemana: (json['diasSemana'] as List<dynamic>?)
              ?.map((e) => (e as num).toInt())
              .where((d) => d >= 1 && d <= 7)
              .toList() ??
          const [1, 2, 3, 4, 5],
      datasEspecificas: (json['datasEspecificas'] as List<dynamic>?)
              ?.map((e) => DateTime.tryParse(e.toString()))
              .whereType<DateTime>()
              .toList() ??
          const [],
      horarioInicio: json['horarioInicio'] as String? ?? '08:00',
      horarioFim: json['horarioFim'] as String? ?? '18:00',
      sobrescritaManualAte: json['sobrescritaManualAte'] != null
          ? DateTime.tryParse(json['sobrescritaManualAte'].toString())
          : null,
    );
  }

  static int _paraMinutos(String hhmm, {int padrao = 480}) {
    final partes = hhmm.split(':');
    if (partes.length != 2) return padrao;
    final h = int.tryParse(partes[0].trim());
    final m = int.tryParse(partes[1].trim());
    if (h == null || m == null) return padrao;
    return h.clamp(0, 23) * 60 + m.clamp(0, 59);
  }

  /// Verifica se a data (ano/mês/dia) coincide com a regra de dias ou calendário.
  bool coincideComData(DateTime dia) {
    if (modoProgramacao == 'calendario') {
      return datasEspecificas.any(
        (d) => d.year == dia.year && d.month == dia.month && d.day == dia.day,
      );
    }
    if (diasSemana.isEmpty) return true;
    return diasSemana.contains(dia.weekday);
  }

  /// Retorna `true` se [agora] está dentro da janela configurada (suporta virada da noite).
  bool estaNoPeriodoAtivo(DateTime agora) {
    final inicioMin = _paraMinutos(horarioInicio, padrao: 480);
    final fimMin = _paraMinutos(horarioFim, padrao: 1080);
    final agoraMin = agora.hour * 60 + agora.minute;

    if (inicioMin == fimMin) {
      return coincideComData(agora);
    }

    if (inicioMin < fimMin) {
      return coincideComData(agora) && agoraMin >= inicioMin && agoraMin < fimMin;
    }

    // Turno com virada da noite (ex.: 18:00 às 02:00)
    if (agoraMin >= inicioMin) {
      return coincideComData(agora);
    }
    if (agoraMin < fimMin) {
      final ontem = agora.subtract(const Duration(days: 1));
      return coincideComData(ontem);
    }
    return false;
  }

  /// Retorna `true` se uma sobrescrita manual feita pelo lojista ainda está ativa.
  bool temSobrescritaManualAtiva(DateTime agora) =>
      sobrescritaManualAte != null && agora.isBefore(sobrescritaManualAte!);

  /// Calcula o próximo instante em que o estado agendado (`estaNoPeriodoAtivo`)
  /// mudará de valor (abertura ou fechamento), usado para encerrar sobrescrita manual.
  DateTime proximaTransicaoApos(DateTime agora) {
    final estadoAtual = estaNoPeriodoAtivo(agora);
    final inicioMin = _paraMinutos(horarioInicio, padrao: 480);
    final fimMin = _paraMinutos(horarioFim, padrao: 1080);
    final candidatos = <DateTime>[];

    for (var offset = 0; offset <= 14; offset++) {
      final dia = DateTime(agora.year, agora.month, agora.day).add(
        Duration(days: offset),
      );
      final tInicio = dia.add(Duration(minutes: inicioMin));
      final tFim = dia.add(Duration(minutes: fimMin));
      if (tInicio.isAfter(agora)) candidatos.add(tInicio);
      if (tFim.isAfter(agora)) candidatos.add(tFim);
    }

    candidatos.sort();
    for (final c in candidatos) {
      if (estaNoPeriodoAtivo(c) != estadoAtual) {
        return c;
      }
    }

    // Fallback seguro: início do próximo dia às 00:00
    return DateTime(agora.year, agora.month, agora.day).add(
      const Duration(days: 1),
    );
  }

  /// Resumo curto dos dias/datas selecionados (mesmo padrão de PedidoProgramado).
  String get descricaoDiasCurta {
    if (modoProgramacao == 'calendario') {
      if (datasEspecificas.isEmpty) return 'Nenhuma data selecionada';
      if (datasEspecificas.length == 1) {
        final d = datasEspecificas.first;
        final dd = d.day.toString().padLeft(2, '0');
        final mm = d.month.toString().padLeft(2, '0');
        return '$dd/$mm/${d.year}';
      }
      return '${datasEspecificas.length} datas selecionadas';
    }

    const nomes = {
      1: 'Seg',
      2: 'Ter',
      3: 'Qua',
      4: 'Qui',
      5: 'Sex',
      6: 'Sáb',
      7: 'Dom',
    };
    final ordenados = List<int>.from(diasSemana)..sort();
    if (ordenados.isEmpty || ordenados.length == 7) {
      return 'Todos os dias';
    }
    if (ordenados.length == 5 &&
        ordenados.every((d) => d >= 1 && d <= 5)) {
      return 'Seg a Sex';
    }
    if (ordenados.length == 2 &&
        ordenados.contains(6) &&
        ordenados.contains(7)) {
      return 'Sáb e Dom';
    }
    return ordenados.map((d) => nomes[d] ?? '').join(', ');
  }

  /// Descrição legível completa para exibição em cards e janelas.
  String get resumoLegivel =>
      '$descricaoDiasCurta • $horarioInicio às $horarioFim';

  /// Retorna um resumo curto do próximo horário de abertura (quando fechado)
  /// ou de fechamento (quando aberto).
  String resumoProximoHorario(DateTime agora) {
    if (!ativo) return '';
    if (estaNoPeriodoAtivo(agora)) {
      return 'Fecha às $horarioFim';
    }
    final inicioMin = _paraMinutos(horarioInicio, padrao: 480);
    final agoraMin = agora.hour * 60 + agora.minute;
    const nomes = {
      1: 'Seg',
      2: 'Ter',
      3: 'Qua',
      4: 'Qui',
      5: 'Sex',
      6: 'Sáb',
      7: 'Dom',
    };

    for (var offset = 0; offset <= 14; offset++) {
      final dia = DateTime(agora.year, agora.month, agora.day).add(
        Duration(days: offset),
      );
      if (!coincideComData(dia)) continue;
      if (offset == 0 && agoraMin >= inicioMin) continue;
      if (offset == 0) return 'Abre hoje às $horarioInicio';
      if (offset == 1) return 'Abre amanhã às $horarioInicio';
      final nomeDia = nomes[dia.weekday] ?? '';
      return 'Abre $nomeDia às $horarioInicio';
    }
    return '';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! AgendamentoFuncionamento) return false;
    if (ativo != other.ativo ||
        modoProgramacao != other.modoProgramacao ||
        horarioInicio != other.horarioInicio ||
        horarioFim != other.horarioFim ||
        sobrescritaManualAte != other.sobrescritaManualAte ||
        diasSemana.length != other.diasSemana.length ||
        datasEspecificas.length != other.datasEspecificas.length) {
      return false;
    }
    for (int i = 0; i < diasSemana.length; i++) {
      if (diasSemana[i] != other.diasSemana[i]) return false;
    }
    for (int i = 0; i < datasEspecificas.length; i++) {
      if (!datasEspecificas[i].isAtSameMomentAs(other.datasEspecificas[i])) {
        return false;
      }
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
        ativo,
        modoProgramacao,
        Object.hashAll(diasSemana),
        Object.hashAll(datasEspecificas),
        horarioInicio,
        horarioFim,
        sobrescritaManualAte,
      );
}
