import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/custom_app_bar.dart';
import 'package:nous/src/features/pdv/views/widgets/estado_vazio_container.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/autogestao/services/pastas_sociais_service.dart';
import 'package:nous/src/features/autogestao/views/dialogs/dialog_criar_projeto_social.dart';
import 'package:nous/src/features/autogestao/views/dialogs/dialog_doacao_social.dart';
import 'package:nous/src/features/autogestao/views/dialogs/dialog_votar_projeto.dart';
import 'package:nous/src/features/autogestao/views/widgets/card_voto_justificado_widget.dart';
import 'package:nous/src/features/busca/models/projeto_comunitario.dart';
import 'package:nous/src/features/busca/services/projetos_comunitarios_service.dart';

/// Tela completa de um Projeto de Autogestão Social:
/// Exibe capa, pasta, local, orçamento transparente, descrição, envolvidos,
/// galeria, documentos, ações de Votar (com justificativa obrigatória),
/// Compartilhar, Denunciar e lista pública de votos/propostas alternativas.
class ProjetoSocialDetalheView extends StatefulWidget {
  final String projetoId;

  const ProjetoSocialDetalheView({
    super.key,
    required this.projetoId,
  });

  @override
  State<ProjetoSocialDetalheView> createState() =>
      _ProjetoSocialDetalheViewState();
}

class _ProjetoSocialDetalheViewState extends State<ProjetoSocialDetalheView> {
  final ScrollController _scrollController = ScrollController();
  ProjetoComunitario? _projeto;
  bool _apenasAlternativas = false;

  @override
  void initState() {
    super.initState();
    ProjetosComunitariosService.versaoAtualizacao.addListener(_carregar);
    _carregar();
  }

  @override
  void dispose() {
    ProjetosComunitariosService.versaoAtualizacao.removeListener(_carregar);
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _carregar() async {
    final p = await ProjetosComunitariosService.obterPorId(widget.projetoId);
    if (mounted) {
      setState(() => _projeto = p);
    }
  }

  String _moeda(double v) => 'R\$ ${v.toStringAsFixed(2).replaceAll('.', ',')}';

  Future<void> _votar(AppTheme theme, {required bool favoravelInicial}) async {
    final proj = _projeto;
    if (proj == null) return;
    final usuario = context.read<AuthProvider>().contaAtual;
    final cpf = usuario?.cpf ?? '';
    final meuVoto = proj.votoDoCpf(cpf);

    final resultado = await DialogVotarProjeto.mostrar(
      context,
      theme: theme,
      tituloProjeto: proj.titulo,
      favoravelInicial: favoravelInicial,
      votoAnterior: meuVoto,
    );
    if (resultado == null) return;

    await ProjetosComunitariosService.registrarVotoJustificado(
      projeto: proj,
      cpfUsuario: cpf,
      nomeUsuario: usuario?.nome ?? 'Cidadão Nous',
      favoravel: resultado.favoravel,
      justificativa: resultado.justificativa,
      ehPropostaAlternativa: resultado.ehPropostaAlternativa,
    );
  }

  Future<void> _doar(AppTheme theme) async {
    final proj = _projeto;
    if (proj == null) return;
    final usuario = context.read<AuthProvider>().contaAtual;
    final res = await DialogDoacaoSocial.mostrar(
      context,
      theme: theme,
      tituloAlvo: proj.titulo,
    );
    if (res == null) return;

    await ProjetosComunitariosService.registrarDoacaoProjeto(
      projeto: proj,
      valor: res.valor,
      autorCpf: usuario?.cpf ?? '',
      autorNome: usuario?.nome ?? 'Cidadão Nous',
      descricao: res.comentario.isNotEmpty
          ? '${res.motivo} - ${res.comentario}'
          : res.motivo,
    );
  }

  Future<void> _editarProjeto(AppTheme theme) async {
    final proj = _projeto;
    if (proj == null) return;
    final usuario = context.read<AuthProvider>().contaAtual;
    final pastas = await PastasSociaisService.listarTodas();
    if (!mounted) return;
    await DialogCriarProjetoSocial.mostrar(
      context,
      theme: theme,
      criadorCpf: usuario?.cpf ?? proj.criadorCpf,
      criadorNome: usuario?.nome ?? proj.criadorNome,
      pastasDisponiveis: pastas,
      projetoExistente: proj,
    );
  }

  Future<void> _excluirProjeto(AppTheme theme) async {
    final proj = _projeto;
    if (proj == null) return;
    final confirmou = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: theme.cardBackgroundColor,
        title: Text(
          'Excluir Projeto',
          style: theme.getTextStyle(
            fontWeight: FontWeight.bold,
            color: theme.dangerColor,
          ),
        ),
        content: Text(
          'Tem certeza que deseja excluir o projeto "${proj.titulo}"?',
          style: theme.getTextStyle(
            fontSize: 13,
            color: theme.secondaryTextColor,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              'Cancelar',
              style: theme.getTextStyle(color: theme.secondaryTextColor),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              'Excluir',
              style: theme.getTextStyle(
                color: theme.dangerColor,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
    if (confirmou != true || !mounted) return;
    await ProjetosComunitariosService.salvar(
      proj.copyWith(excluido: true, atualizadoEm: DateTime.now()),
    );
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _compartilhar() async {
    final proj = _projeto;
    if (proj == null) return;
    final resumo =
        'Projeto Nous: ${proj.titulo}\n${proj.descricao}\nOrçamento solicitado: ${_moeda(proj.orcamentoSolicitado)} | Votos: +${proj.totalVotosPositivos} / -${proj.totalVotosNegativos}';
    await Clipboard.setData(ClipboardData(text: resumo));
    await ProjetosComunitariosService.registrarCompartilhamento(proj);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Resumo do projeto copiado para compartilhar.'),
        ),
      );
    }
  }

  Future<void> _denunciar(AppTheme theme) async {
    final proj = _projeto;
    if (proj == null) return;
    final motivoCtrl = TextEditingController();
    final confirmou = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: theme.cardBackgroundColor,
        title: Text(
          'Denunciar Projeto',
          style: theme.getTextStyle(
            fontWeight: FontWeight.bold,
            color: theme.dangerColor,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Descreva de forma objetiva a irregularidade ou motivo da denúncia pública.',
              style: theme.getTextStyle(
                fontSize: 12.5,
                color: theme.secondaryTextColor,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: motivoCtrl,
              maxLines: 3,
              style: theme.getTextStyle(color: theme.textColor),
              decoration: InputDecoration(
                hintText: 'Motivo da denúncia...',
                hintStyle: theme.getTextStyle(color: theme.secondaryTextColor),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              'Cancelar',
              style: theme.getTextStyle(color: theme.secondaryTextColor),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              'Registrar Denúncia',
              style: theme.getTextStyle(
                color: theme.dangerColor,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
    final motivo = motivoCtrl.text.trim();
    motivoCtrl.dispose();
    if (confirmou != true || motivo.isEmpty || !mounted) return;

    final usuario = context.read<AuthProvider>().contaAtual;
    await ProjetosComunitariosService.registrarDenunciaProjeto(
      projeto: proj,
      autorCpf: usuario?.cpf ?? '',
      autorNome: usuario?.nome ?? 'Cidadão Nous',
      motivo: motivo,
    );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Denúncia registrada com transparência no projeto.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final cpfLogado = context.watch<AuthProvider>().contaAtual?.cpf ?? '';
    final cpfLimpo = cpfLogado.replaceAll(RegExp(r'\D'), '');

    return ValueListenableBuilder<AppTheme>(
      valueListenable: ThemeController.currentTheme,
      builder: (context, theme, _) {
        final proj = _projeto;
        if (proj == null) {
          return Scaffold(
            backgroundColor: theme.backgroundColor,
            appBar: const CustomAppBar(title: 'Projeto', showBackButton: true),
            body: Center(
              child: CircularProgressIndicator(color: theme.textColor),
            ),
          );
        }

        final meuVoto = proj.votoDoCpf(cpfLimpo);
        final votosExibidos = _apenasAlternativas
            ? proj.propostasAlternativas
            : proj.votos;
        final progresso = proj.orcamentoSolicitado > 0
            ? (proj.valorArrecadado / proj.orcamentoSolicitado).clamp(0.0, 1.0)
            : 0.0;

        return Scaffold(
          backgroundColor: theme.backgroundColor,
          appBar: CustomAppBar(
            title: proj.titulo,
            showBackButton: true,
          ),
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 800),
                child: Scrollbar(
                  controller: _scrollController,
                  child: ListView(
                    controller: _scrollController,
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
                    children: [
                      // Foto de Capa se existir
                      if (proj.caminhoFoto.isNotEmpty &&
                          File(proj.caminhoFoto).existsSync())
                        ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: Image.file(
                            File(proj.caminhoFoto),
                            height: 210,
                            width: double.infinity,
                            fit: BoxFit.cover,
                          ),
                        ),
                      if (proj.caminhoFoto.isNotEmpty &&
                          File(proj.caminhoFoto).existsSync())
                        const SizedBox(height: 14),

                      // Cabeçalho do Projeto + Metadados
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
                            Text(
                              proj.titulo,
                              style: theme.getTextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.bold,
                                color: theme.textColor,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                _buildBadge(theme, proj.categoria),
                                if (proj.pastaNome.isNotEmpty)
                                  _buildBadge(theme, 'Pasta: ${proj.pastaNome}'),
                                if (proj.enderecoResumo.isNotEmpty)
                                  _buildBadge(theme, proj.enderecoResumo),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(
                              proj.descricao,
                              style: theme.getTextStyle(
                                fontSize: 14,
                                color: theme.textColor,
                              ),
                            ),
                            if (proj.envolvidosNomes.isNotEmpty) ...[
                              const SizedBox(height: 12),
                              Text(
                                'Envolvidos: ${proj.envolvidosNomes.join(", ")}',
                                style: theme.getTextStyle(
                                  fontSize: 12,
                                  color: theme.secondaryTextColor,
                                ),
                              ),
                            ],
                            if (cpfLimpo.isNotEmpty &&
                                proj.criadorCpf.replaceAll(
                                      RegExp(r'\D'),
                                      '',
                                    ) ==
                                    cpfLimpo) ...[
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  OutlinedButton.icon(
                                    onPressed: () => _editarProjeto(theme),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: theme.textColor,
                                      side: BorderSide(color: theme.borderColor),
                                    ),
                                    icon: const Icon(
                                      Icons.edit_outlined,
                                      size: 16,
                                    ),
                                    label: Text(
                                      'Editar',
                                      style: theme.getTextStyle(
                                        fontSize: 12.5,
                                        color: theme.textColor,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  TextButton.icon(
                                    onPressed: () => _excluirProjeto(theme),
                                    icon: Icon(
                                      Icons.delete_outline,
                                      size: 16,
                                      color: theme.dangerColor,
                                    ),
                                    label: Text(
                                      'Excluir',
                                      style: theme.getTextStyle(
                                        fontSize: 12.5,
                                        color: theme.dangerColor,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Bloco Financeiro Transparente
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
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'ORÇAMENTO SOLICITADO',
                                        style: theme.getTextStyle(
                                          fontSize: 11,
                                          color: theme.secondaryTextColor,
                                        ),
                                      ),
                                      Text(
                                        _moeda(proj.orcamentoSolicitado),
                                        style: theme.getTextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.bold,
                                          color: theme.textColor,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        'ARRECADADO',
                                        style: theme.getTextStyle(
                                          fontSize: 11,
                                          color: theme.secondaryTextColor,
                                        ),
                                      ),
                                      Text(
                                        _moeda(proj.valorArrecadado),
                                        style: theme.getTextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.bold,
                                          color: theme.textColor,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            if (proj.orcamentoSolicitado > 0) ...[
                              const SizedBox(height: 10),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: LinearProgressIndicator(
                                  value: progresso,
                                  minHeight: 8,
                                  backgroundColor: theme.backgroundColor,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    theme.textColor,
                                  ),
                                ),
                              ),
                            ],
                            const SizedBox(height: 12),
                            OutlinedButton.icon(
                              onPressed: () => _doar(theme),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: theme.textColor,
                                side: BorderSide(color: theme.borderColor),
                              ),
                              icon: const Icon(
                                Icons.volunteer_activism_outlined,
                                size: 16,
                              ),
                              label: Text(
                                'Contribuir para este Projeto',
                                style: theme.getTextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: theme.textColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Galeria e Documentos (se houver)
                      if (proj.galeria.isNotEmpty) ...[
                        Text(
                          'Galeria (${proj.galeria.length})',
                          style: theme.getTextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.bold,
                            color: theme.textColor,
                          ),
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          height: 104,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: proj.galeria.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(width: 8),
                            itemBuilder: (_, idx) {
                              final path = proj.galeria[idx];
                              if (!File(path).existsSync()) {
                                return const SizedBox.shrink();
                              }
                              return ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: Image.file(
                                  File(path),
                                  width: 120,
                                  height: 104,
                                  fit: BoxFit.cover,
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],
                      if (proj.documentos.isNotEmpty) ...[
                        Text(
                          'Documentos Anexados (${proj.documentos.length})',
                          style: theme.getTextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.bold,
                            color: theme.textColor,
                          ),
                        ),
                        const SizedBox(height: 8),
                        ...proj.documentos.map((doc) {
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: theme.cardBackgroundColor,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: theme.borderColor.withValues(
                                    alpha: 0.6,
                                  ),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.description_outlined,
                                    size: 18,
                                    color: theme.textColor,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      doc.nome,
                                      style: theme.getTextStyle(
                                        fontSize: 13,
                                        color: theme.textColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }),
                        const SizedBox(height: 14),
                      ],

                      // Barra de Deliberação (Votar Positivo / Negativo / Compartilhar / Denunciar)
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: theme.cardBackgroundColor,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: theme.borderColor.withValues(alpha: 0.7),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              meuVoto != null
                                  ? 'Você já votou neste projeto (${meuVoto.favoravel ? "Positivo" : "Negativo"})'
                                  : 'Deliberação Pública (comentar exige votar e justificar)',
                              style: theme.getTextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: theme.textColor,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                ElevatedButton.icon(
                                  onPressed: () =>
                                      _votar(theme, favoravelInicial: true),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: theme.buttonColor,
                                    foregroundColor: theme.buttonTextColor,
                                  ),
                                  icon: const Icon(
                                    Icons.thumb_up_outlined,
                                    size: 16,
                                  ),
                                  label: Text(
                                    'Positivo (${proj.totalVotosPositivos})',
                                    style: theme.getTextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.bold,
                                      color: theme.buttonTextColor,
                                    ),
                                  ),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () =>
                                      _votar(theme, favoravelInicial: false),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: theme.dangerColor,
                                    side: BorderSide(color: theme.dangerColor),
                                  ),
                                  icon: const Icon(
                                    Icons.thumb_down_outlined,
                                    size: 16,
                                  ),
                                  label: Text(
                                    'Negativo (${proj.totalVotosNegativos})',
                                    style: theme.getTextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.bold,
                                      color: theme.dangerColor,
                                    ),
                                  ),
                                ),
                                OutlinedButton.icon(
                                  onPressed: _compartilhar,
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: theme.textColor,
                                    side: BorderSide(color: theme.borderColor),
                                  ),
                                  icon: const Icon(
                                    Icons.share_outlined,
                                    size: 16,
                                  ),
                                  label: Text(
                                    'Compartilhar (${proj.compartilhamentos})',
                                    style: theme.getTextStyle(
                                      fontSize: 12.5,
                                      color: theme.textColor,
                                    ),
                                  ),
                                ),
                                TextButton.icon(
                                  onPressed: () => _denunciar(theme),
                                  icon: Icon(
                                    Icons.flag_outlined,
                                    size: 16,
                                    color: theme.dangerColor,
                                  ),
                                  label: Text(
                                    'Denunciar (${proj.denuncias.length})',
                                    style: theme.getTextStyle(
                                      fontSize: 12.5,
                                      color: theme.dangerColor,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),

                      // Cabeçalho de Votos Justificados + Filtro de Alternativas
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Votos e Justificativas Públicas (${proj.votos.length})',
                              style: theme.getTextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                                color: theme.textColor,
                              ),
                            ),
                          ),
                          FilterChip(
                            selected: _apenasAlternativas,
                            label: Text(
                              'Alternativas (${proj.propostasAlternativas.length})',
                              style: theme.getTextStyle(
                                fontSize: 11.5,
                                color: _apenasAlternativas
                                    ? theme.backgroundColor
                                    : theme.textColor,
                              ),
                            ),
                            selectedColor: theme.textColor,
                            backgroundColor: theme.cardBackgroundColor,
                            side: BorderSide(color: theme.borderColor),
                            onSelected: (v) =>
                                setState(() => _apenasAlternativas = v),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      if (votosExibidos.isEmpty)
                        EstadoVazioContainer(
                          theme: theme,
                          mensagem: _apenasAlternativas
                              ? 'Nenhuma proposta alternativa registrada ainda.'
                              : 'Nenhum voto registrado ainda. Vote acima e exponha seu raciocínio para iniciar a deliberação.',
                        )
                      else
                        ...votosExibidos.map((v) {
                          final ehMeu =
                              v.cpf.replaceAll(RegExp(r'\D'), '') == cpfLimpo;
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: CardVotoJustificadoWidget(
                              theme: theme,
                              voto: v,
                              ehMeuVoto: ehMeu,
                            ),
                          );
                        }),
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

  Widget _buildBadge(AppTheme theme, String texto) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: theme.backgroundColor.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: theme.borderColor.withValues(alpha: 0.6)),
      ),
      child: Text(
        texto,
        style: theme.getTextStyle(
          fontSize: 11.5,
          color: theme.secondaryTextColor,
        ),
      ),
    );
  }
}
