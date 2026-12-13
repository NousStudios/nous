import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/card_hover_nous.dart';
import 'package:nous/src/features/autogestao/models/pasta_social.dart';
import 'package:nous/src/features/autogestao/services/pastas_sociais_service.dart';
import 'package:nous/src/features/autogestao/views/pasta_social_detalhe_view.dart';
import 'package:nous/src/features/autogestao/views/projeto_social_detalhe_view.dart';
import 'package:nous/src/features/busca/models/projeto_comunitario.dart';
import 'package:nous/src/features/busca/services/projetos_comunitarios_service.dart';

/// Card embutido no feed de Republicações para exibir um Projeto Comunitário
/// ou Pasta Social compartilhada (diretamente ou com comentário/citação).
class CardEntidadeCompartilhadaWidget extends StatefulWidget {
  final AppTheme theme;
  final String entidadeTipo; // 'projeto' ou 'pasta'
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
  bool _carregando = true;

  bool get _ehPasta => widget.entidadeTipo == 'pasta';

  @override
  void initState() {
    super.initState();
    if (_ehPasta) {
      PastasSociaisService.versaoAtualizacao.addListener(_carregar);
    } else {
      ProjetosComunitariosService.versaoAtualizacao.addListener(_carregar);
    }
    _carregar();
  }

  @override
  void didUpdateWidget(covariant CardEntidadeCompartilhadaWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.entidadeTipo != widget.entidadeTipo ||
        oldWidget.entidadeId != widget.entidadeId) {
      if (oldWidget.entidadeTipo == 'pasta') {
        PastasSociaisService.versaoAtualizacao.removeListener(_carregar);
      } else {
        ProjetosComunitariosService.versaoAtualizacao.removeListener(_carregar);
      }
      if (_ehPasta) {
        PastasSociaisService.versaoAtualizacao.addListener(_carregar);
      } else {
        ProjetosComunitariosService.versaoAtualizacao.addListener(_carregar);
      }
      _carregar();
    }
  }

  @override
  void dispose() {
    if (_ehPasta) {
      PastasSociaisService.versaoAtualizacao.removeListener(_carregar);
    } else {
      ProjetosComunitariosService.versaoAtualizacao.removeListener(_carregar);
    }
    super.dispose();
  }

  Future<void> _carregar() async {
    if (_ehPasta) {
      final pasta = await PastasSociaisService.obterPorId(widget.entidadeId);
      if (!mounted) return;
      setState(() {
        _pasta = pasta;
        _projeto = null;
        _carregando = false;
      });
    } else {
      final proj =
          await ProjetosComunitariosService.obterPorId(widget.entidadeId);
      if (!mounted) return;
      setState(() {
        _projeto = proj;
        _pasta = null;
        _carregando = false;
      });
    }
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
          _ehPasta ? 'Carregando pasta...' : 'Carregando projeto...',
          style: theme.getTextStyle(
            fontSize: 12,
            color: theme.secondaryTextColor,
          ),
        ),
      );
    }

    final disponivel = _ehPasta
        ? (_pasta != null && !_pasta!.excluida)
        : (_projeto != null && !_projeto!.excluido);

    if (!disponivel) {
      return CardHoverNous(
        theme: theme,
        destaqueInterno: true,
        padding: const EdgeInsets.all(12),
        child: Text(
          _ehPasta
              ? 'Pasta não disponível ou excluída.'
              : 'Projeto não disponível ou excluído.',
          style: theme.getTextStyle(
            fontSize: 12,
            color: theme.secondaryTextColor,
          ),
        ),
      );
    }

    final titulo = _ehPasta ? _pasta!.nome : _projeto!.titulo;
    final descricao = _ehPasta ? _pasta!.descricao : _projeto!.descricao;
    final rodape = _ehPasta
        ? 'Saldo público: ${_moeda(_pasta!.saldoPublico)}'
        : 'Orçamento: ${_moeda(_projeto!.orcamentoSolicitado)} • Votos: +${_projeto!.totalVotosPositivos} / -${_projeto!.totalVotosNegativos}';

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
              Icon(
                _ehPasta
                    ? Icons.folder_shared_outlined
                    : Icons.campaign_outlined,
                size: 16,
                color: theme.buttonColor,
              ),
              const SizedBox(width: 6),
              Text(
                _ehPasta ? 'Pasta Social' : 'Projeto Comunitário',
                style: theme.getTextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: theme.buttonColor,
                ),
              ),
              const Spacer(),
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
