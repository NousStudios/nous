import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/utils/validadores_documentos_br.dart';
import 'package:nous/src/core/widgets/card_hover_nous.dart';
import 'package:nous/src/features/auth/models/usuario_nous.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/autogestao/models/atuacao_cargo_publico.dart';
import 'package:nous/src/features/autogestao/services/atuacao_cargos_service.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/membro_loja.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/views/vitrine_loja_view.dart';

/// Exibe no cabeçalho do Perfil Público os cargos fixados do cidadão
/// (oriundos de Perfis Profissionais e atuações em Serviços Públicos).
class CargosFixadosPerfilWidget extends StatefulWidget {
  final AppTheme theme;
  final UsuarioNous conta;
  final bool ehProprioUsuario;
  final Color textoSobreFundo;
  final Color corBordaPerfil;

  const CargosFixadosPerfilWidget({
    super.key,
    required this.theme,
    required this.conta,
    required this.ehProprioUsuario,
    required this.textoSobreFundo,
    required this.corBordaPerfil,
  });

  @override
  State<CargosFixadosPerfilWidget> createState() =>
      _CargosFixadosPerfilWidgetState();
}

class _CargosFixadosPerfilWidgetState extends State<CargosFixadosPerfilWidget> {
  List<AtuacaoCargoPublico> _atuacoes = const [];

  @override
  void initState() {
    super.initState();
    AtuacaoCargosService.versaoAtualizacao.addListener(_carregar);
    _carregar();
  }

  @override
  void didUpdateWidget(covariant CargosFixadosPerfilWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.conta.cpf != widget.conta.cpf) {
      _carregar();
    }
  }

  @override
  void dispose() {
    AtuacaoCargosService.versaoAtualizacao.removeListener(_carregar);
    super.dispose();
  }

  Future<void> _carregar() async {
    final lista = await AtuacaoCargosService.listarPorCpf(widget.conta.cpf);
    if (!mounted) return;
    setState(() => _atuacoes = lista);
  }

  String _rotuloPapel(PapelMembro papel) => switch (papel) {
        PapelMembro.dono => 'Dono',
        PapelMembro.socio => 'Sócio',
        PapelMembro.admin => 'Admin',
        PapelMembro.funcionario => 'Membro',
      };

  @override
  Widget build(BuildContext context) {
    String cpfVisualizador = '';
    try {
      cpfVisualizador = context.watch<AuthProvider>().contaAtual?.cpf ?? '';
    } catch (_) {}
    if (!widget.ehProprioUsuario &&
        widget.conta.dadoEstaPrivado('cargosPublicos') &&
        !widget.conta.dadoAutorizadoPara('cargosPublicos', cpfVisualizador)) {
      return const SizedBox.shrink();
    }

    final cpfNorm = ValidadoresDocumentosBr.normalizarCpf(widget.conta.cpf);
    List<Loja> lojas = const [];
    try {
      lojas = context.watch<PdvProvider>().lojas;
    } catch (_) {}

    final chips = <({String titulo, Loja? loja})>[];
    final vistos = <String>{};
    final perfisComCargoPublico = <String>{};

    // 1. Cargos de Serviços Públicos registrados em atuações
    for (final a in _atuacoes) {
      if (a.perfilProfissionalId.isNotEmpty &&
          widget.conta.perfisProfissionaisOcultos
              .contains(a.perfilProfissionalId)) {
        continue;
      }
      if (a.cargoTitulo.isEmpty) continue;
      final lojaRef = a.perfilProfissionalId.isNotEmpty
          ? lojas.where((l) => l.id == a.perfilProfissionalId).firstOrNull
          : null;
      final ehProfessor = a.cargoTitulo.toLowerCase() == 'professor' ||
          (lojaRef != null && lojaRef.ehPerfilProfessor);
      final disciplinas = lojaRef?.disciplinasEfetivasEducacao ?? const [];
      final label = (ehProfessor && disciplinas.isNotEmpty)
          ? 'Professor • ${disciplinas.join(', ')}'
          : (a.areaServicoTitulo.isNotEmpty
              ? '${a.cargoTitulo} • ${a.areaServicoTitulo}'
              : a.cargoTitulo);
      final chave = a.perfilProfissionalId.isNotEmpty
          ? 'perfil|${a.perfilProfissionalId}'
          : '${a.cargoTitulo}|${a.areaServicoTitulo}'.toLowerCase();
      if (!vistos.add(chave)) continue;
      if (a.perfilProfissionalId.isNotEmpty) {
        perfisComCargoPublico.add(a.perfilProfissionalId);
      }
      chips.add((titulo: label, loja: lojaRef));
    }

    // 2. Cargos exercidos em Perfis Profissionais
    for (final loja in lojas) {
      if (loja.excluido) continue;
      if (widget.conta.perfisProfissionaisOcultos.contains(loja.id)) continue;
      if (perfisComCargoPublico.contains(loja.id)) continue;
      final membro = loja.membros
          .where(
            (m) =>
                !m.ehPerfilProfissional &&
                ValidadoresDocumentosBr.normalizarCpf(m.cpf) == cpfNorm,
          )
          .firstOrNull;
      if (membro == null) continue;
      if (loja.ehPerfilProfessor) {
        final disciplinas = loja.disciplinasEfetivasEducacao;
        final label = disciplinas.isNotEmpty
            ? 'Professor • ${disciplinas.join(', ')}'
            : 'Professor • Educação';
        final chave = 'perfil|${loja.id}';
        if (!vistos.add(chave)) continue;
        chips.add((titulo: label, loja: loja));
        continue;
      }
      final cargoPers = loja.cargosPersonalizados
          .where((c) => c.id == membro.cargoPersonalizadoId)
          .firstOrNull
          ?.nome;
      final cargo = membro.cargoPersonalizadoId == 'desenvolvedor'
          ? 'Desenvolvedor'
          : (cargoPers != null && cargoPers.isNotEmpty)
              ? cargoPers
              : (loja.id == PdvProvider.idLojaColetivaNous
                  ? 'Cidadão Nous'
                  : _rotuloPapel(membro.papel));
      final chave = '$cargo|${loja.nome}'.toLowerCase();
      if (!vistos.add(chave)) continue;
      chips.add((titulo: '$cargo • ${loja.nome}', loja: loja));
    }

    if (chips.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: chips.take(6).map((item) {
          return CardHoverNous(
            theme: widget.theme,
            borderRadius: 10,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            onTap: item.loja == null
                ? null
                : () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => VitrineLojaView(lojaId: item.loja!.id),
                      ),
                    ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.badge_outlined,
                  size: 13.5,
                  color: widget.textoSobreFundo,
                ),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    item.titulo,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: widget.theme.getTextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: widget.textoSobreFundo,
                    ),
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }
}
