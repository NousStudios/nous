import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/custom_app_bar.dart';
import 'package:nous/src/core/widgets/floating_bottom_nav_bar.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/autogestao/models/pasta_social.dart';
import 'package:nous/src/features/autogestao/services/pastas_sociais_service.dart';
import 'package:nous/src/features/autogestao/views/dialogs/dialog_acoes_pasta_widgets.dart';
import 'package:nous/src/features/autogestao/views/dialogs/dialog_doacao_social.dart';
import 'package:nous/src/features/autogestao/views/dialogs/dialog_editar_pasta_social.dart';
import 'package:nous/src/features/busca/models/projeto_comunitario.dart';
import 'package:nous/src/features/busca/services/projetos_comunitarios_service.dart';
import 'package:nous/src/features/pdv/views/agora_digital_view.dart';
import 'package:nous/src/core/widgets/estado_vazio_container.dart';

/// Tela de Pasta de Gestão Social fiel ao protótipo:
/// SALDO -> Histórico (Data - ENTRADA/SAÍDA - Usuário - Motivo - Comentário) ->
/// 4 ícones (Mídias, Comentários, Compartilhar, Denunciar) -> Membros / Depositar ->
/// Botão Editar (para o criador, contendo também Excluir Pasta).
class PastaSocialDetalheView extends StatefulWidget {
  final String pastaId;

  const PastaSocialDetalheView({
    super.key,
    required this.pastaId,
  });

  @override
  State<PastaSocialDetalheView> createState() => _PastaSocialDetalheViewState();
}

class _PastaSocialDetalheViewState extends State<PastaSocialDetalheView> {
  final ScrollController _scrollController = ScrollController();
  final ScrollController _historicoScrollController = ScrollController();
  PastaSocial? _pasta;
  List<ProjetoComunitario> _projetos = [];

  @override
  void initState() {
    super.initState();
    PastasSociaisService.versaoAtualizacao.addListener(_carregar);
    ProjetosComunitariosService.versaoAtualizacao.addListener(_carregar);
    _carregar();
  }

  @override
  void dispose() {
    PastasSociaisService.versaoAtualizacao.removeListener(_carregar);
    ProjetosComunitariosService.versaoAtualizacao.removeListener(_carregar);
    _scrollController.dispose();
    _historicoScrollController.dispose();
    super.dispose();
  }

  Future<void> _carregar() async {
    final res = await Future.wait([
      PastasSociaisService.obterPorId(widget.pastaId),
      ProjetosComunitariosService.listarTodos(),
    ]);
    if (!mounted) return;
    final pasta = res[0] as PastaSocial?;
    final projetos = res[1] as List<ProjetoComunitario>;
    setState(() {
      _pasta = pasta;
      _projetos = projetos.where((p) => p.pastaId == widget.pastaId).toList();
    });
  }

  String _moeda(double v) => 'R\$ ${v.toStringAsFixed(2).replaceAll('.', ',')}';

  String _data(DateTime d) {
    final dia = d.day.toString().padLeft(2, '0');
    final mes = d.month.toString().padLeft(2, '0');
    return '$dia/$mes/${d.year}';
  }

  Future<void> _depositarOuMovimentar(
    AppTheme theme, {
    required bool ehCriador,
  }) async {
    final pasta = _pasta;
    if (pasta == null) return;
    final usuario = context.read<AuthProvider>().contaAtual;
    final res = await DialogDoacaoSocial.mostrar(
      context,
      theme: theme,
      tituloAlvo: pasta.nome,
      permitirSaida: ehCriador,
      saldoDisponivel: pasta.saldoPublico,
    );
    if (res == null) return;
    await PastasSociaisService.registrarMovimento(
      pasta: pasta,
      tipo: res.tipo,
      valor: res.valor,
      autorCpf: usuario?.cpf ?? '',
      autorNome: usuario?.nome ?? 'Cidadão Nous',
      motivo: res.motivo,
      comentario: res.comentario,
    );
  }

  Future<void> _editarPasta(AppTheme theme) async {
    final pasta = _pasta;
    if (pasta == null) return;
    final res = await DialogEditarPastaSocial.mostrar(
      context,
      theme: theme,
      pasta: pasta,
      projetosVinculados: _projetos,
    );
    if (!mounted) return;
    if (res == 'excluida') {
      Navigator.of(context).pop();
    } else if (res == 'pendente') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Solicitação de exclusão enviada aos donos de projetos vinculados (aceite automático em 30 dias).',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final usuario = context.watch<AuthProvider>().contaAtual;
    final cpfLogado = usuario?.cpf ?? '';

    return ValueListenableBuilder<AppTheme>(
      valueListenable: ThemeController.currentTheme,
      builder: (context, theme, _) {
        final pasta = _pasta;
        if (pasta == null) {
          return Scaffold(
            backgroundColor: theme.backgroundColor,
            appBar: const CustomAppBar(title: 'Pasta', showBackButton: true),
            body: Center(
              child: CircularProgressIndicator(color: theme.textColor),
            ),
          );
        }

        final ehCriador = pasta.ehCriador(cpfLogado) ||
            (pasta.id == PastasSociaisService.idPastaNous &&
                cpfLogado.isNotEmpty);

        return Stack(
          fit: StackFit.expand,
          children: [
            Scaffold(
              backgroundColor: theme.backgroundColor,
              appBar: CustomAppBar(
                title: pasta.nome,
                showBackButton: true,
              ),
              body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: Scrollbar(
                  controller: _scrollController,
                  child: ListView(
                    controller: _scrollController,
                    padding: const EdgeInsets.fromLTRB(18, 12, 18, 108),
                    children: [
                      if (pasta.exclusaoPendente)
                        Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: theme.dangerColor.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: theme.dangerColor.withValues(alpha: 0.5),
                            ),
                          ),
                          child: Text(
                            'Exclusão pendente: aguardando aceite dos donos de projetos vinculados (auto-aceite em 30 dias).',
                            textAlign: TextAlign.center,
                            style: theme.getTextStyle(
                              fontSize: 12,
                              color: theme.dangerColor,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),

                      // Bloco SALDO centralizado
                      Center(
                        child: Container(
                          constraints: const BoxConstraints(minWidth: 230),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 28,
                            vertical: 16,
                          ),
                          decoration: BoxDecoration(
                            color: theme.cardBackgroundColor,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: theme.borderColor.withValues(alpha: 0.8),
                            ),
                          ),
                          child: Column(
                            children: [
                              Text(
                                'SALDO',
                                style: theme.getTextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w500,
                                  color: theme.textColor,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                _moeda(pasta.saldoPublico),
                                style: theme.getTextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.bold,
                                  color: theme.textColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),

                      // Bloco Histórico
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: theme.cardBackgroundColor,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: theme.borderColor.withValues(alpha: 0.75),
                          ),
                        ),
                        child: Column(
                          children: [
                            Text(
                              'Histórico',
                              textAlign: TextAlign.center,
                              style: theme.getTextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: theme.textColor,
                              ),
                            ),
                            const SizedBox(height: 12),
                            if (pasta.movimentos.isEmpty)
                              EstadoVazioContainer(
                                theme: theme,
                                mensagem:
                                    'Nenhuma movimentação registrada ainda.',
                              )
                            else
                              ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxHeight: 280,
                                ),
                                child: Scrollbar(
                                  controller: _historicoScrollController,
                                  child: ListView.separated(
                                    controller: _historicoScrollController,
                                    shrinkWrap: true,
                                    itemCount: pasta.movimentos.length,
                                    separatorBuilder: (_, _) =>
                                        const SizedBox(height: 8),
                                    itemBuilder: (_, idx) {
                                      final mov = pasta.movimentos[idx];
                                      final tipoStr = mov.ehEntrada
                                          ? 'ENTRADA'
                                          : 'SAÍDA';
                                      final usuarioStr =
                                          mov.autorNome.trim().isEmpty
                                              ? 'Cidadão Nous'
                                              : mov.autorNome.trim();
                                      final motivoStr = mov.motivoEfetivo;
                                      final comStr = mov.comentario.trim();
                                      final linhaCompleta =
                                          '${_data(mov.dataHora)} - $tipoStr de ${_moeda(mov.valor)} - $usuarioStr'
                                          '${motivoStr.isNotEmpty ? " - $motivoStr" : ""}'
                                          '${comStr.isNotEmpty ? " - $comStr" : ""}';

                                      return Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 10,
                                        ),
                                        decoration: BoxDecoration(
                                          color: theme.backgroundColor
                                              .withValues(alpha: 0.45),
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                          border: Border.all(
                                            color: theme.borderColor.withValues(
                                              alpha: 0.65,
                                            ),
                                          ),
                                        ),
                                        child: Text(
                                          linhaCompleta,
                                          textAlign: TextAlign.center,
                                          style: theme.getTextStyle(
                                            fontSize: 12.5,
                                            color: mov.ehEntrada
                                                ? theme.textColor
                                                : theme.dangerColor,
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Linha com os 4 ícones: Fotos/Mídias, Comentários, Compartilhar, Denunciar
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          _buildIconeAcao(
                            theme,
                            icone: Icons.photo_library_outlined,
                            tooltip: 'Fotos e Mídias',
                            onTap: () => DialogAcoesPastaHelper.abrirMidias(
                              context,
                              theme: theme,
                              pasta: pasta,
                              ehCriador: ehCriador,
                            ),
                          ),
                          _buildIconeAcao(
                            theme,
                            icone: Icons.chat_bubble_outline_rounded,
                            tooltip: 'Ágora / Chat Público',
                            onTap: () {
                              final ehNous =
                                  pasta.id == PastasSociaisService.idPastaNous;
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => AgoraDigitalView(
                                    theme: theme,
                                    cpfLogado: cpfLogado,
                                    nomeLogado: usuario?.nomeExibicao
                                                .isNotEmpty ==
                                            true
                                        ? usuario!.nomeExibicao
                                        : (usuario?.nome ?? 'Cidadão Nous'),
                                    fotoLogada: usuario?.fotoExibicao ?? '',
                                    lojaIdContexto: ehNous ? null : pasta.id,
                                    tituloContexto:
                                        ehNous ? null : 'Ágora • ${pasta.nome}',
                                  ),
                                ),
                              );
                            },
                          ),
                          _buildIconeAcao(
                            theme,
                            icone: Icons.share_outlined,
                            tooltip: 'Compartilhar',
                            onTap: () =>
                                DialogAcoesPastaHelper.abrirCompartilhar(
                                  context,
                                  theme: theme,
                                  pasta: pasta,
                                ),
                          ),
                          _buildIconeAcao(
                            theme,
                            icone: Icons.security_outlined,
                            tooltip: 'Denunciar',
                            onTap: () => DialogAcoesPastaHelper.abrirDenuncia(
                              context,
                              theme: theme,
                              pasta: pasta,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Botões Membros e Depositar lado a lado
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () =>
                                  DialogAcoesPastaHelper.abrirMembros(
                                    context,
                                    theme: theme,
                                    pasta: pasta,
                                    cpfLogado: cpfLogado,
                                  ),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: theme.textColor,
                                side: BorderSide(color: theme.borderColor),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 13,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              child: Text(
                                pasta.id == PastasSociaisService.idPastaNous
                                    ? 'Membros'
                                    : 'Membros (${pasta.membrosCpfs.length})',
                                style: theme.getTextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: theme.textColor,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => _depositarOuMovimentar(
                                theme,
                                ehCriador: ehCriador,
                              ),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: theme.textColor,
                                side: BorderSide(color: theme.borderColor),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 13,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              child: Text(
                                'Depositar',
                                style: theme.getTextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: theme.textColor,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),

                      // Botão Editar abaixo de Membros e Depositar (somente criador)
                      if (ehCriador) ...[
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          onPressed: () => _editarPasta(theme),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: theme.textColor,
                            side: BorderSide(
                              color: theme.borderColor.withValues(alpha: 0.7),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          icon: const Icon(Icons.edit_outlined, size: 17),
                          label: Text(
                            'Editar Pasta',
                            style: theme.getTextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: theme.textColor,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
            const Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: FloatingBottomNavBar(
                maxWidth: FloatingBottomNavBar.larguraPadrao,
                slotSelecionado: 4,
                subIndiceSelecionado: 1,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildIconeAcao(
    AppTheme theme, {
    required IconData icone,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onTap,
      icon: Icon(icone, size: 24, color: theme.textColor),
    );
  }
}
