import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/card_hover_nous.dart';
import 'package:nous/src/features/autogestao/educacao/models/curso_autogerido.dart';
import 'package:nous/src/features/autogestao/educacao/services/educacao_service.dart';
import 'package:nous/src/features/autogestao/educacao/views/sala_curso_view.dart';
import 'package:nous/src/features/autogestao/models/pasta_social.dart';
import 'package:nous/src/features/autogestao/saude/models/consulta_saude.dart';
import 'package:nous/src/features/autogestao/saude/services/saude_service.dart';
import 'package:nous/src/features/autogestao/saude/views/saude_paciente_view.dart';
import 'package:nous/src/features/autogestao/services/pastas_sociais_service.dart';
import 'package:nous/src/features/autogestao/views/pasta_social_detalhe_view.dart';
import 'package:nous/src/features/autogestao/views/projeto_social_detalhe_view.dart';
import 'package:nous/src/features/busca/models/projeto_comunitario.dart';
import 'package:nous/src/features/busca/services/projetos_comunitarios_service.dart';

/// Card embutido no feed de Republicações e Descoberta para exibir um Projeto
/// Comunitário, Pasta Social, Curso ou Agenda de Saúde com navegação direta.
class CardEntidadeCompartilhadaWidget extends StatefulWidget {
  final AppTheme theme;
  final String entidadeTipo; // 'projeto', 'pasta', 'curso', 'agenda_saude'
  final String entidadeId;

  const CardEntidadeCompartilhadaWidget({
    super.key,
    required this.theme,
    required this.entidadeTipo,
    required this.entidadeId,
  });

  @override
  State<CardEntidadeCompartilhadaWidget> createState() =>
      _CardEntidadeCompartilhadaWidgetState();
}

class _CardEntidadeCompartilhadaWidgetState
    extends State<CardEntidadeCompartilhadaWidget> {
  ProjetoComunitario? _projeto;
  PastaSocial? _pasta;
  CursoAutogerido? _curso;
  AgendaDisponibilidadeSaude? _agenda;
  bool _carregando = true;

  bool get _ehPasta => widget.entidadeTipo == 'pasta';
  bool get _ehCurso => widget.entidadeTipo == 'curso';
  bool get _ehAgenda => widget.entidadeTipo == 'agenda_saude';

  @override
  void initState() {
    super.initState();
    _vincularListener(widget.entidadeTipo, adicionar: true);
    _carregar();
  }

  @override
  void didUpdateWidget(covariant CardEntidadeCompartilhadaWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.entidadeTipo != widget.entidadeTipo ||
        oldWidget.entidadeId != widget.entidadeId) {
      _vincularListener(oldWidget.entidadeTipo, adicionar: false);
      _vincularListener(widget.entidadeTipo, adicionar: true);
      _carregar();
    }
  }

  @override
  void dispose() {
    _vincularListener(widget.entidadeTipo, adicionar: false);
    super.dispose();
  }

  void _vincularListener(String tipo, {required bool adicionar}) {
    final notifier = switch (tipo) {
      'pasta' => PastasSociaisService.versaoAtualizacao,
      'curso' => EducacaoService.versaoAtualizacao,
      'agenda_saude' => SaudeService.versaoAtualizacao,
      _ => ProjetosComunitariosService.versaoAtualizacao,
    };
    if (adicionar) {
      notifier.addListener(_carregar);
    } else {
      notifier.removeListener(_carregar);
    }
  }

  Future<void> _carregar() async {
    if (_ehPasta) {
      final pasta = await PastasSociaisService.obterPorId(widget.entidadeId);
      if (!mounted) return;
      setState(() {
        _pasta = pasta;
        _projeto = null;
        _curso = null;
        _agenda = null;
        _carregando = false;
      });
      return;
    }
    if (_ehCurso) {
      final curso = await EducacaoService.obterPorId(widget.entidadeId);
      if (!mounted) return;
      setState(() {
        _curso = curso;
        _pasta = null;
        _projeto = null;
        _agenda = null;
        _carregando = false;
      });
      return;
    }
    if (_ehAgenda) {
      final agendas = await SaudeService.listarAgendas();
      final agenda = agendas.where((a) => a.id == widget.entidadeId).firstOrNull;
      if (!mounted) return;
      setState(() {
        _agenda = agenda;
        _pasta = null;
        _projeto = null;
        _curso = null;
        _carregando = false;
      });
      return;
    }

    final proj = await ProjetosComunitariosService.obterPorId(widget.entidadeId);
    if (!mounted) return;
    setState(() {
      _projeto = proj;
      _pasta = null;
      _curso = null;
      _agenda = null;
      _carregando = false;
    });
  }

  String _moeda(double v) =>
      'R\$ ${v.toStringAsFixed(2).replaceAll('.', ',')}';

  void _abrirDetalhe() {
    if (_ehPasta) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => PastaSocialDetalheView(pastaId: widget.entidadeId),
        ),
      );
    } else if (_ehCurso) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => SalaCursoView(cursoId: widget.entidadeId),
        ),
      );
    } else if (_ehAgenda) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => const SaudePacienteView(),
        ),
      );
    } else {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) =>
              ProjetoSocialDetalheView(projetoId: widget.entidadeId),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;

    if (_carregando) {
      return CardHoverNous(
        theme: theme,
        destaqueInterno: true,
        padding: const EdgeInsets.all(12),
        child: Text(
          'Carregando...',
          style: theme.getTextStyle(
            fontSize: 12,
            color: theme.secondaryTextColor,
          ),
        ),
      );
    }

    final disponivel = _ehPasta
        ? (_pasta != null && !_pasta!.excluida)
        : _ehCurso
            ? (_curso != null && !_curso!.excluido)
            : _ehAgenda
                ? (_agenda != null && !_agenda!.excluido)
                : (_projeto != null && !_projeto!.excluido);

    if (!disponivel) {
      return CardHoverNous(
        theme: theme,
        destaqueInterno: true,
        padding: const EdgeInsets.all(12),
        child: Text(
          _ehPasta
              ? 'Pasta não disponível ou excluída.'
              : _ehCurso
                  ? 'Curso não disponível ou excluído.'
                  : _ehAgenda
                      ? 'Agenda de saúde não disponível.'
                      : 'Projeto não disponível ou excluído.',
          style: theme.getTextStyle(
            fontSize: 12,
            color: theme.secondaryTextColor,
          ),
        ),
      );
    }

    late final IconData icone;
    late final String rotuloTipo;
    late final String titulo;
    late final String descricao;
    late final String rodape;

    if (_ehPasta) {
      icone = Icons.folder_shared_outlined;
      rotuloTipo = 'Pasta Social';
      titulo = _pasta!.nome;
      descricao = _pasta!.descricao;
      rodape = 'Saldo público: ${_moeda(_pasta!.saldoPublico)}';
    } else if (_ehCurso) {
      icone = Icons.school_outlined;
      rotuloTipo = 'Curso Autogerido';
      titulo = _curso!.titulo;
      descricao = _curso!.descricao;
      rodape =
          '${_curso!.tema} • ${_curso!.rotuloFinanciamento} • ${_curso!.modulos.length} módulo(s)';
    } else if (_ehAgenda) {
      icone = Icons.medical_services_outlined;
      rotuloTipo = 'Saúde • Atendimento';
      titulo = '${_agenda!.especialidade} (${_agenda!.rotuloModalidade})';
      descricao = 'Profissional: ${_agenda!.medicoNome}';
      rodape =
          '${_agenda!.diasHorariosResumo} • ${_agenda!.rotuloFinanciamento}';
    } else {
      icone = Icons.campaign_outlined;
      rotuloTipo = 'Projeto Comunitário (${_projeto!.categoria})';
      titulo = _projeto!.titulo;
      descricao = _projeto!.descricao;
      rodape =
          'Orçamento: ${_moeda(_projeto!.orcamentoSolicitado)} • Votos: +${_projeto!.totalVotosPositivos} / -${_projeto!.totalVotosNegativos}';
    }

    return CardHoverNous(
      theme: theme,
      destaqueInterno: true,
      padding: const EdgeInsets.all(12),
      onTap: _abrirDetalhe,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icone, size: 16, color: theme.buttonColor),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  rotuloTipo,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.getTextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: theme.buttonColor,
                  ),
                ),
              ),
              Icon(
                Icons.open_in_new_rounded,
                size: 14,
                color: theme.secondaryTextColor,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            titulo,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.getTextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: theme.textColor,
            ),
          ),
          if (descricao.trim().isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              descricao.trim(),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: theme.getTextStyle(
                fontSize: 12.5,
                color: theme.secondaryTextColor,
              ),
            ),
          ],
          const SizedBox(height: 8),
          Text(
            rodape,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.getTextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: theme.textColor.withValues(alpha: 0.85),
            ),
          ),
        ],
      ),
    );
  }
}
