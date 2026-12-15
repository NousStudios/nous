import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/utils/formatadores_br.dart';
import 'package:nous/src/core/utils/validadores_documentos_br.dart';
import 'package:nous/src/core/widgets/card_hover_nous.dart';
import 'package:nous/src/core/widgets/estado_vazio_container.dart';
import 'package:nous/src/features/auth/models/usuario_nous.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/autogestao/models/atuacao_cargo_publico.dart';
import 'package:nous/src/features/autogestao/services/atuacao_cargos_service.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/membro_loja.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/views/vitrine_loja_view.dart';

/// Timeline dedicada de Cargos Fixados e Atuações Públicas do cidadão ou
/// Perfil Profissional (ex.: aulas ministradas, atendimentos de saúde sem dados
/// sigilosos, cursos publicados e resoluções de problemas).
class ListaAtuacoesCargoWidget extends StatefulWidget {
  final AppTheme theme;
  final UsuarioNous contaPerfil;
  final bool ehProprioUsuario;

  const ListaAtuacoesCargoWidget({
    super.key,
    required this.theme,
    required this.contaPerfil,
    required this.ehProprioUsuario,
  });

  @override
  State<ListaAtuacoesCargoWidget> createState() =>
      _ListaAtuacoesCargoWidgetState();
}

class _ListaAtuacoesCargoWidgetState extends State<ListaAtuacoesCargoWidget> {
  List<AtuacaoCargoPublico> _atuacoes = const [];
  String _filtroCargo = 'Todos';
  bool _carregando = true;

  bool get _ehPerfilLoja => widget.contaPerfil.cpf.startsWith('loja_');

  String get _lojaIdSintetico =>
      _ehPerfilLoja ? widget.contaPerfil.cpf.substring(5) : '';

  @override
  void initState() {
    super.initState();
    AtuacaoCargosService.versaoAtualizacao.addListener(_recarregar);
    _recarregar();
  }

  @override
  void didUpdateWidget(covariant ListaAtuacoesCargoWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.contaPerfil.cpf != widget.contaPerfil.cpf) {
      _filtroCargo = 'Todos';
      _recarregar();
    }
  }

  @override
  void dispose() {
    AtuacaoCargosService.versaoAtualizacao.removeListener(_recarregar);
    super.dispose();
  }

  Future<void> _recarregar() async {
    final lista = _ehPerfilLoja
        ? await AtuacaoCargosService.listarPorPerfilProfissional(
            _lojaIdSintetico,
          )
        : await AtuacaoCargosService.listarPorCpf(widget.contaPerfil.cpf);
    if (!mounted) return;
    setState(() {
      _atuacoes = lista;
      _carregando = false;
    });
  }

  IconData _iconeTipo(TipoAtuacaoCargo tipo) => switch (tipo) {
        TipoAtuacaoCargo.cargoAssumido => Icons.badge_outlined,
        TipoAtuacaoCargo.cursoCriado => Icons.school_outlined,
        TipoAtuacaoCargo.aulaMinistrada => Icons.cast_for_education_outlined,
        TipoAtuacaoCargo.relatorioTurma => Icons.assignment_outlined,
        TipoAtuacaoCargo.atendimentoSaude => Icons.medical_services_outlined,
        TipoAtuacaoCargo.plantaoAgenda => Icons.event_available_outlined,
        TipoAtuacaoCargo.problemaResolvido => Icons.task_alt_outlined,
        TipoAtuacaoCargo.servicoPrestado => Icons.handshake_outlined,
      };

  String _rotuloPapel(PapelMembro papel) => switch (papel) {
        PapelMembro.dono => 'Dono',
        PapelMembro.socio => 'Sócio',
        PapelMembro.admin => 'Admin',
        PapelMembro.funcionario => 'Trabalhador',
      };

  List<({String cargo, Loja loja})> _coletarCargosEmLojas(
    BuildContext context,
  ) {
    if (_ehPerfilLoja) return const [];
    List<Loja> todas = const [];
    try {
      todas = context.watch<PdvProvider>().lojas;
    } catch (_) {}
    final cpfAlvo = ValidadoresDocumentosBr.normalizarCpf(
      widget.contaPerfil.cpf,
    );
    final resultado = <({String cargo, Loja loja})>[];
    for (final loja in todas) {
      if (loja.excluido) continue;
      if (widget.contaPerfil.perfisProfissionaisOcultos.contains(loja.id)) {
        continue;
      }
      final membro = loja.membros
          .where(
            (m) =>
                !m.ehPerfilProfissional &&
                ValidadoresDocumentosBr.normalizarCpf(m.cpf) == cpfAlvo,
          )
          .firstOrNull;
      if (membro == null) continue;
      final cargoPersonalizado = loja.cargosPersonalizados
          .where((c) => c.id == membro.cargoPersonalizadoId)
          .firstOrNull
          ?.nome;
      final cargo = membro.cargoPersonalizadoId == 'desenvolvedor'
          ? 'Desenvolvedor'
          : (cargoPersonalizado != null && cargoPersonalizado.isNotEmpty)
              ? cargoPersonalizado
              : (loja.id == PdvProvider.idLojaColetivaNous
                  ? 'Cidadão Nous'
                  : _rotuloPapel(membro.papel));
      resultado.add((cargo: cargo, loja: loja));
    }
    return resultado;
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    String cpfVisualizador = '';
    try {
      cpfVisualizador = context.watch<AuthProvider>().contaAtual?.cpf ?? '';
    } catch (_) {}
    final oculto = !widget.ehProprioUsuario &&
        widget.contaPerfil.dadoEstaPrivado('cargosPublicos') &&
        !widget.contaPerfil.dadoAutorizadoPara(
          'cargosPublicos',
          cpfVisualizador,
        );

    if (oculto) {
      return EstadoVazioContainer(
        theme: theme,
        mensagem: 'O cidadão optou por manter a timeline de cargos privada.',
      );
    }

    if (_carregando) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 28),
        child: Center(
          child: CircularProgressIndicator(color: theme.textColor),
        ),
      );
    }

    final cargosEmLojas = _coletarCargosEmLojas(context);
    final cargosUnicos = <String>{
      'Todos',
      ..._atuacoes.map((a) => a.cargoTitulo).where((c) => c.isNotEmpty),
    }.toList();

    final filtradas = _filtroCargo == 'Todos'
        ? _atuacoes
        : _atuacoes.where((a) => a.cargoTitulo == _filtroCargo).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: theme.backgroundColor.withValues(alpha: 0.38),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: theme.borderColor.withValues(alpha: 0.6)),
          ),
          child: Row(
            children: [
              Icon(
                Icons.verified_user_outlined,
                size: 18,
                color: theme.textColor,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Timeline pública de cargos e atuações. Dados clínicos de pacientes e notas individuais de alunos permanecem sob sigilo.',
                  style: theme.getTextStyle(
                    fontSize: 11.5,
                    color: theme.secondaryTextColor,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (cargosEmLojas.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            'Cargos fixados em Perfis Profissionais',
            style: theme.getTextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: theme.textColor,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: cargosEmLojas.map((item) {
              return CardHoverNous(
                theme: theme,
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                borderRadius: 10,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => VitrineLojaView(lojaId: item.loja.id),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.badge_outlined, size: 15, color: theme.textColor),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        '${item.cargo} • ${item.loja.nome}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.getTextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: theme.textColor,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ],
        if (cargosUnicos.length > 2) ...[
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: cargosUnicos.map((cargo) {
              final ativo = _filtroCargo == cargo;
              return CardHoverNous(
                theme: theme,
                selecionado: ativo,
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                borderRadius: 10,
                onTap: () => setState(() => _filtroCargo = cargo),
                child: Text(
                  cargo,
                  style: theme.getTextStyle(
                    fontSize: 11.5,
                    fontWeight: ativo ? FontWeight.bold : FontWeight.normal,
                    color: theme.textColor,
                  ),
                ),
              );
            }).toList(),
          ),
        ],
        const SizedBox(height: 12),
        if (filtradas.isEmpty)
          EstadoVazioContainer(
            theme: theme,
            mensagem:
                'Nenhuma atuação pública de cargo registrada ainda nesta timeline.',
          )
        else
          ...filtradas.map((a) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: CardHoverNous(
                theme: theme,
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          _iconeTipo(a.tipo),
                          size: 18,
                          color: theme.textColor,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            a.areaServicoTitulo.isNotEmpty
                                ? '${a.cargoTitulo} • ${a.areaServicoTitulo}'
                                : a.cargoTitulo,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.getTextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: theme.textColor,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          FormatadoresBr.data(a.criadaEm),
                          style: theme.getTextStyle(
                            fontSize: 11,
                            color: theme.secondaryTextColor,
                          ),
                        ),
                      ],
                    ),
                    if (a.perfilProfissionalNome.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Perfil Profissional: ${a.perfilProfissionalNome}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.getTextStyle(
                          fontSize: 11.5,
                          color: theme.secondaryTextColor,
                        ),
                      ),
                    ],
                    const SizedBox(height: 6),
                    Text(
                      a.resumoPublico,
                      style: theme.getTextStyle(
                        fontSize: 12.5,
                        color: theme.textColor,
                      ),
                    ),
                    if (a.notaAvaliacao != null) ...[
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Icon(
                            Icons.star_rounded,
                            size: 14,
                            color: theme.textColor,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'Avaliação média: ${a.notaAvaliacao!.toStringAsFixed(1)}',
                            style: theme.getTextStyle(
                              fontSize: 11,
                              color: theme.secondaryTextColor,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }
}
