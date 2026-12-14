import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/utils/formatadores_br.dart';
import 'package:nous/src/core/widgets/card_hover_nous.dart';
import 'package:nous/src/core/widgets/estado_vazio_container.dart';
import 'package:nous/src/features/autogestao/models/pasta_social.dart';
import 'package:nous/src/features/autogestao/models/prestador_servico_publico.dart';
import 'package:nous/src/features/autogestao/models/problema_servico_publico.dart';
import 'package:nous/src/features/autogestao/models/servico_publico_item.dart';
import 'package:nous/src/features/autogestao/views/pasta_social_detalhe_view.dart';
import 'package:nous/src/features/autogestao/views/projeto_social_detalhe_view.dart';
import 'package:nous/src/features/busca/models/projeto_comunitario.dart';
import 'package:nous/src/features/pdv/views/vitrine_loja_view.dart';

/// Seções modulares da tela de Gerência (Economia/Pastas, Prestadores e Problemas).
class GerenciaSecoesWidget {
  GerenciaSecoesWidget._();

  static Widget secaoEconomia(
    BuildContext context, {
    required AppTheme theme,
    required ServicoPublicoItem servico,
    required List<PastaSocial> pastas,
    required List<ProjetoComunitario> projetos,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Pastas Sociais disponíveis para financiamento (${pastas.length})',
          style: theme.getTextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: theme.textColor,
          ),
        ),
        const SizedBox(height: 8),
        if (pastas.isEmpty)
          EstadoVazioContainer(
            theme: theme,
            mensagem: 'Nenhuma Pasta Social encontrada.',
          )
        else
          ...pastas.map((pasta) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: CardHoverNous(
                theme: theme,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => PastaSocialDetalheView(pastaId: pasta.id),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(Icons.folder_outlined, color: theme.textColor),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            pasta.nome,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.getTextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.bold,
                              color: theme.textColor,
                            ),
                          ),
                          Text(
                            'Saldo público: ${FormatadoresBr.moeda(pasta.saldoPublico)}',
                            style: theme.getTextStyle(
                              fontSize: 12,
                              color: theme.secondaryTextColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right, color: theme.secondaryTextColor),
                  ],
                ),
              ),
            );
          }),
        const SizedBox(height: 14),
        Text(
          'Projetos de ${servico.titulo} na Ágora (${projetos.length})',
          style: theme.getTextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: theme.textColor,
          ),
        ),
        const SizedBox(height: 8),
        if (projetos.isEmpty)
          EstadoVazioContainer(
            theme: theme,
            mensagem:
                'Nenhum projeto econômico/estrutural votado nesta área ainda.',
          )
        else
          ...projetos.map((proj) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: CardHoverNous(
                theme: theme,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => ProjetoSocialDetalheView(projetoId: proj.id),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            proj.titulo,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.getTextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.bold,
                              color: theme.textColor,
                            ),
                          ),
                          Text(
                            'Orçamento: ${FormatadoresBr.moeda(proj.orcamentoSolicitado)} • +${proj.totalVotosPositivos} / -${proj.totalVotosNegativos}',
                            style: theme.getTextStyle(
                              fontSize: 12,
                              color: theme.secondaryTextColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right, color: theme.secondaryTextColor),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }

  static Widget secaoPrestadores(
    BuildContext context, {
    required AppTheme theme,
    required ServicoPublicoItem servico,
    required List<PrestadorServicoPublico> prestadores,
    required ValueChanged<PrestadorServicoPublico> onAvaliar,
  }) {
    if (prestadores.isEmpty) {
      return EstadoVazioContainer(
        theme: theme,
        mensagem:
            'Nenhum ${servico.rotuloPrestador} habilitado nesta área ainda.',
      );
    }
    return Column(
      children: prestadores.map((p) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: CardHoverNous(
            theme: theme,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(servico.iconePrestador, color: theme.textColor),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${p.nome} • ${p.cargo}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.getTextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: theme.textColor,
                            ),
                          ),
                          Text(
                            '${p.rotuloVinculo}${p.valorRemuneracaoMensal > 0 ? ' (${FormatadoresBr.moeda(p.valorRemuneracaoMensal)}/mês)' : ''}${p.pastaFinanciadoraNome.isNotEmpty ? ' • Pasta ${p.pastaFinanciadoraNome}' : ''}',
                            style: theme.getTextStyle(
                              fontSize: 12,
                              color: theme.secondaryTextColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (p.avaliacoes.isNotEmpty)
                      Row(
                        children: [
                          Icon(
                            Icons.star_rounded,
                            size: 16,
                            color: theme.textColor,
                          ),
                          const SizedBox(width: 3),
                          Text(
                            p.notaMedia.toStringAsFixed(1),
                            style: theme.getTextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.bold,
                              color: theme.textColor,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
                if (p.numeroRegistroOficial.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Registro / Documento: ${p.numeroRegistroOficial}',
                    style: theme.getTextStyle(
                      fontSize: 12,
                      color: theme.textColor,
                    ),
                  ),
                ],
                if (p.qualificacaoResumo.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    p.qualificacaoResumo,
                    style: theme.getTextStyle(
                      fontSize: 12,
                      color: theme.secondaryTextColor,
                    ),
                  ),
                ],
                if (p.contratoResumo.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Contrato: ${p.contratoResumo}',
                    style: theme.getTextStyle(
                      fontSize: 11.5,
                      color: theme.secondaryTextColor,
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    if (p.perfilProfissionalId.isNotEmpty)
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: theme.textColor,
                          side: BorderSide(color: theme.borderColor),
                        ),
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) =>
                                VitrineLojaView(lojaId: p.perfilProfissionalId),
                          ),
                        ),
                        icon: const Icon(Icons.storefront_outlined, size: 15),
                        label: Text(
                          p.perfilProfissionalNome.isNotEmpty
                              ? p.perfilProfissionalNome
                              : 'Ver Perfil Profissional',
                          style: theme.getTextStyle(
                            fontSize: 12,
                            color: theme.textColor,
                          ),
                        ),
                      ),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: theme.textColor,
                        side: BorderSide(color: theme.borderColor),
                      ),
                      onPressed: () => onAvaliar(p),
                      icon: const Icon(Icons.star_outline_rounded, size: 15),
                      label: Text(
                        'Avaliar (${p.avaliacoes.length})',
                        style: theme.getTextStyle(
                          fontSize: 12,
                          color: theme.textColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  static Widget cardProblema(
    BuildContext context, {
    required AppTheme theme,
    required ProblemaServicoPublico prob,
    required VoidCallback onResponder,
    required VoidCallback onLevarParaAgora,
    required VoidCallback onMarcarResolvido,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: CardHoverNous(
        theme: theme,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    prob.titulo,
                    style: theme.getTextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: theme.textColor,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: theme.borderColor.withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    prob.rotuloStatus,
                    style: theme.getTextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: theme.textColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${prob.rotuloCategoria} • por ${prob.autorNome} (${prob.papelAutor}) em ${FormatadoresBr.data(prob.criadoEm)}',
              style: theme.getTextStyle(
                fontSize: 11.5,
                color: theme.secondaryTextColor,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              prob.descricao,
              style: theme.getTextStyle(fontSize: 12.5, color: theme.textColor),
            ),
            if (prob.respostas.isNotEmpty) ...[
              const SizedBox(height: 8),
              ...prob.respostas.map(
                (r) => Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: theme.backgroundColor.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '${r.autorNome} (${r.papelAutor}): ${r.texto}',
                      style: theme.getTextStyle(
                        fontSize: 11.5,
                        color: theme.textColor,
                      ),
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: theme.textColor,
                    side: BorderSide(color: theme.borderColor),
                  ),
                  onPressed: onResponder,
                  child: Text(
                    'Responder (${prob.respostas.length})',
                    style: theme.getTextStyle(
                      fontSize: 11.5,
                      color: theme.textColor,
                    ),
                  ),
                ),
                if (prob.projetoAgoraId.isNotEmpty)
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: theme.textColor,
                      side: BorderSide(color: theme.borderColor),
                    ),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => ProjetoSocialDetalheView(
                          projetoId: prob.projetoAgoraId,
                        ),
                      ),
                    ),
                    icon: const Icon(Icons.hub_outlined, size: 15),
                    label: Text(
                      'Ver na Ágora',
                      style: theme.getTextStyle(
                        fontSize: 11.5,
                        color: theme.textColor,
                      ),
                    ),
                  )
                else
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      backgroundColor: theme.buttonColor,
                      foregroundColor: theme.buttonTextColor,
                      side: BorderSide(color: theme.borderColor),
                    ),
                    onPressed: onLevarParaAgora,
                    icon: const Icon(Icons.hub_outlined, size: 15),
                    label: Text(
                      'Levar para a Ágora',
                      style: theme.getTextStyle(
                        fontSize: 11.5,
                        color: theme.buttonTextColor,
                      ),
                    ),
                  ),
                if (prob.status != StatusProblemaServico.resolvido)
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: theme.textColor,
                      side: BorderSide(color: theme.borderColor),
                    ),
                    onPressed: onMarcarResolvido,
                    child: Text(
                      'Marcar Resolvido',
                      style: theme.getTextStyle(
                        fontSize: 11.5,
                        color: theme.textColor,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
