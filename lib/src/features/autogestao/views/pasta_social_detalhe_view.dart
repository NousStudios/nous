import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/custom_app_bar.dart';
import 'package:nous/src/features/pdv/views/widgets/estado_vazio_container.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/autogestao/models/pasta_social.dart';
import 'package:nous/src/features/autogestao/services/pastas_sociais_service.dart';
import 'package:nous/src/features/autogestao/views/dialogs/dialog_criar_projeto_social.dart';
import 'package:nous/src/features/autogestao/views/dialogs/dialog_doacao_social.dart';
import 'package:nous/src/features/autogestao/views/projeto_social_detalhe_view.dart';
import 'package:nous/src/features/autogestao/views/widgets/card_hover_autogestao.dart';
import 'package:nous/src/features/busca/models/projeto_comunitario.dart';
import 'package:nous/src/features/busca/services/projetos_comunitarios_service.dart';

/// Tela de detalhe de uma Pasta de Gestão Social:
/// Saldo público transparente, participação (entrar/sair), doações, projetos
/// solicitando orçamento e livro-caixa auditável.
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
  PastaSocial? _pasta;
  List<PastaSocial> _todasPastas = [];
  List<ProjetoComunitario> _projetos = [];
  int _abaAtiva = 0; // 0: Projetos, 1: Livro-Caixa Público, 2: Participantes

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
    super.dispose();
  }

  Future<void> _carregar() async {
    final res = await Future.wait([
      PastasSociaisService.listarTodas(),
      ProjetosComunitariosService.listarTodos(),
    ]);
    if (!mounted) return;
    final pastas = res[0] as List<PastaSocial>;
    final projetos = res[1] as List<ProjetoComunitario>;
    PastaSocial? atual;
    for (final p in pastas) {
      if (p.id == widget.pastaId) {
        atual = p;
        break;
      }
    }
    setState(() {
      _todasPastas = pastas;
      _pasta = atual;
      _projetos = projetos.where((p) => p.pastaId == widget.pastaId).toList();
    });
  }

  String _moeda(double v) => 'R\$ ${v.toStringAsFixed(2).replaceAll('.', ',')}';

  String _data(DateTime d) {
    final dia = d.day.toString().padLeft(2, '0');
    final mes = d.month.toString().padLeft(2, '0');
    final h = d.hour.toString().padLeft(2, '0');
    final m = d.minute.toString().padLeft(2, '0');
    return '$dia/$mes/${d.year} $h:$m';
  }

  Future<void> _alternarParticipacao() async {
    final pasta = _pasta;
    if (pasta == null) return;
    final cpf = context.read<AuthProvider>().contaAtual?.cpf ?? '';
    await PastasSociaisService.alternarParticipacao(
      pasta: pasta,
      cpfUsuario: cpf,
    );
  }

  Future<void> _doar(AppTheme theme) async {
    final pasta = _pasta;
    if (pasta == null) return;
    final usuario = context.read<AuthProvider>().contaAtual;
    final res = await DialogDoacaoSocial.mostrar(
      context,
      theme: theme,
      tituloAlvo: pasta.nome,
    );
    if (res == null) return;
    await PastasSociaisService.registrarDoacao(
      pasta: pasta,
      valor: res.valor,
      autorCpf: usuario?.cpf ?? '',
      autorNome: usuario?.nome ?? 'Cidadão Nous',
      descricao: res.descricao,
    );
  }

  Future<void> _criarProjetoNaPasta(AppTheme theme) async {
    final pasta = _pasta;
    if (pasta == null) return;
    final usuario = context.read<AuthProvider>().contaAtual;
    await DialogCriarProjetoSocial.mostrar(
      context,
      theme: theme,
      criadorCpf: usuario?.cpf ?? '',
      criadorNome: usuario?.nome ?? 'Cidadão Nous',
      pastasDisponiveis: _todasPastas,
      pastaIdInicial: pasta.id,
    );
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

        final participa = pasta.contemMembro(cpfLogado);

        return Scaffold(
          backgroundColor: theme.backgroundColor,
          appBar: CustomAppBar(
            title: pasta.nome,
            showBackButton: true,
          ),
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 780),
                child: Scrollbar(
                  controller: _scrollController,
                  child: ListView(
                    controller: _scrollController,
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                    children: [
                      // Painel de Saldo Público e Governança da Pasta
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: theme.cardBackgroundColor,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: theme.borderColor.withValues(alpha: 0.7),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.folder_outlined,
                                  size: 28,
                                  color: theme.textColor,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        pasta.nome,
                                        style: theme.getTextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.bold,
                                          color: theme.textColor,
                                        ),
                                      ),
                                      Text(
                                        'Escopo: ${pasta.nivel.rotulo} • ${pasta.membrosCpfs.length} participante(s)',
                                        style: theme.getTextStyle(
                                          fontSize: 12,
                                          color: theme.secondaryTextColor,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            if (pasta.descricao.isNotEmpty) ...[
                              const SizedBox(height: 10),
                              Text(
                                pasta.descricao,
                                style: theme.getTextStyle(
                                  fontSize: 13,
                                  color: theme.secondaryTextColor,
                                ),
                              ),
                            ],
                            const SizedBox(height: 14),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: theme.backgroundColor.withValues(
                                  alpha: 0.45,
                                ),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: theme.borderColor.withValues(
                                    alpha: 0.6,
                                  ),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'SALDO PÚBLICO TRANSPARENTE',
                                    style: theme.getTextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: theme.secondaryTextColor,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    _moeda(pasta.saldoPublico),
                                    style: theme.getTextStyle(
                                      fontSize: 24,
                                      fontWeight: FontWeight.bold,
                                      color: theme.textColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                ElevatedButton.icon(
                                  onPressed: _alternarParticipacao,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: participa
                                        ? theme.backgroundColor
                                        : theme.textColor,
                                    foregroundColor: participa
                                        ? theme.textColor
                                        : theme.backgroundColor,
                                    side: BorderSide(color: theme.borderColor),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  icon: Icon(
                                    participa
                                        ? Icons.exit_to_app
                                        : Icons.group_add_outlined,
                                    size: 16,
                                  ),
                                  label: Text(
                                    participa
                                        ? 'Sair da Pasta'
                                        : 'Entrar na Pasta',
                                    style: theme.getTextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.bold,
                                      color: participa
                                          ? theme.textColor
                                          : theme.backgroundColor,
                                    ),
                                  ),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () => _doar(theme),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: theme.textColor,
                                    side: BorderSide(color: theme.borderColor),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  icon: const Icon(
                                    Icons.volunteer_activism_outlined,
                                    size: 16,
                                  ),
                                  label: Text(
                                    'Contribuir / Doar',
                                    style: theme.getTextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: theme.textColor,
                                    ),
                                  ),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () => _criarProjetoNaPasta(theme),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: theme.textColor,
                                    side: BorderSide(color: theme.borderColor),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  icon: const Icon(Icons.add, size: 16),
                                  label: Text(
                                    'Propor Projeto',
                                    style: theme.getTextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: theme.textColor,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Seletor de Abas internas
                      Row(
                        children: [
                          _buildBotaoAba(
                            theme,
                            indice: 0,
                            rotulo: 'Projetos (${_projetos.length})',
                          ),
                          const SizedBox(width: 8),
                          _buildBotaoAba(
                            theme,
                            indice: 1,
                            rotulo: 'Livro-Caixa (${pasta.movimentos.length})',
                          ),
                          const SizedBox(width: 8),
                          _buildBotaoAba(
                            theme,
                            indice: 2,
                            rotulo: 'Membros (${pasta.membrosCpfs.length})',
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      if (_abaAtiva == 0) _buildAbaProjetos(theme),
                      if (_abaAtiva == 1) _buildAbaLivroCaixa(theme, pasta),
                      if (_abaAtiva == 2) _buildAbaMembros(theme, pasta),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildBotaoAba(
    AppTheme theme, {
    required int indice,
    required String rotulo,
  }) {
    final ativo = _abaAtiva == indice;
    return Expanded(
      child: OutlinedButton(
        onPressed: () => setState(() => _abaAtiva = indice),
        style: OutlinedButton.styleFrom(
          backgroundColor: ativo ? theme.textColor : theme.cardBackgroundColor,
          foregroundColor: ativo ? theme.backgroundColor : theme.textColor,
          side: BorderSide(color: theme.borderColor),
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        child: Text(
          rotulo,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.getTextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: ativo ? theme.backgroundColor : theme.textColor,
          ),
        ),
      ),
    );
  }

  Widget _buildAbaProjetos(AppTheme theme) {
    if (_projetos.isEmpty) {
      return EstadoVazioContainer(
        theme: theme,
        mensagem:
            'Nenhum projeto vinculado a esta pasta ainda. Proponha um projeto para solicitar orçamento ou resolver um problema coletivo.',
      );
    }
    return Column(
      children: _projetos.map((proj) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: CardHoverAutogestao(
            theme: theme,
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => ProjetoSocialDetalheView(projetoId: proj.id),
                ),
              );
            },
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        proj.titulo,
                        style: theme.getTextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.bold,
                          color: theme.textColor,
                        ),
                      ),
                    ),
                    Text(
                      _moeda(proj.orcamentoSolicitado),
                      style: theme.getTextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: theme.textColor,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  proj.descricao,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.getTextStyle(
                    fontSize: 12.5,
                    color: theme.secondaryTextColor,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '+${proj.totalVotosPositivos} positivos • -${proj.totalVotosNegativos} negativos • ${proj.propostasAlternativas.length} alternativa(s)',
                  style: theme.getTextStyle(
                    fontSize: 11.5,
                    color: theme.secondaryTextColor,
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildAbaLivroCaixa(AppTheme theme, PastaSocial pasta) {
    if (pasta.movimentos.isEmpty) {
      return EstadoVazioContainer(
        theme: theme,
        mensagem:
            'Nenhuma movimentação registrada ainda. Todas as doações e repasses aprovados aparecerão aqui em tempo real.',
      );
    }
    return Column(
      children: pasta.movimentos.map((mov) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.cardBackgroundColor,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: theme.borderColor.withValues(alpha: 0.6),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  mov.ehEntrada ? Icons.arrow_downward : Icons.arrow_upward,
                  size: 18,
                  color: mov.ehEntrada ? theme.textColor : theme.dangerColor,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        mov.descricao,
                        style: theme.getTextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: theme.textColor,
                        ),
                      ),
                      Text(
                        '${mov.autorNome.isEmpty ? "Cidadão" : mov.autorNome} • ${_data(mov.dataHora)}',
                        style: theme.getTextStyle(
                          fontSize: 11.5,
                          color: theme.secondaryTextColor,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  '${mov.ehEntrada ? "+" : "-"} ${_moeda(mov.valor)}',
                  style: theme.getTextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: mov.ehEntrada ? theme.textColor : theme.dangerColor,
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildAbaMembros(AppTheme theme, PastaSocial pasta) {
    if (pasta.membrosCpfs.isEmpty) {
      return EstadoVazioContainer(
        theme: theme,
        mensagem:
            'Nenhum membro registrado ainda. Toque em "Entrar na Pasta" para participar das deliberações.',
      );
    }
    return Column(
      children: pasta.membrosCpfs.map((cpf) {
        final mascarado = cpf.length >= 11
            ? '${cpf.substring(0, 3)}.***.***-${cpf.substring(cpf.length - 2)}'
            : cpf;
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: theme.cardBackgroundColor,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: theme.borderColor.withValues(alpha: 0.6),
              ),
            ),
            child: Row(
              children: [
                Icon(Icons.person_outline, size: 18, color: theme.textColor),
                const SizedBox(width: 10),
                Text(
                  'Cidadão CPF $mascarado',
                  style: theme.getTextStyle(
                    fontSize: 13,
                    color: theme.textColor,
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }
}
