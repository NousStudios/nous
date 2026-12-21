import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/card_hover_nous.dart';
import 'package:nous/src/core/widgets/dialog_padrao_nous.dart';
import 'package:nous/src/core/widgets/estado_vazio_container.dart';
import 'package:nous/src/core/widgets/themed_text_field.dart';
import 'package:nous/src/features/autogestao/educacao/models/curso_autogerido.dart';
import 'package:nous/src/features/autogestao/educacao/services/educacao_service.dart';
import 'package:nous/src/features/pdv/services/imagem_service.dart';
import 'package:nous/src/features/pdv/services/rede_local/cliente_rede_local.dart';
import 'package:nous/src/features/pdv/services/rede_local/servidor_rede_local.dart';
import 'package:nous/src/features/timeline/services/leitor_pdf_rsvp_service.dart';
import 'package:nous/src/features/timeline/views/player_universal/leitor_pdf_rsvp_view.dart';
import 'package:path/path.dart' as p;

/// Aba / Seção de Bibliografia do curso ou projeto.
/// Permite ao professor postar, editar e excluir livros em PDF (com envio para
/// a rede local e validação de camada de texto) e permite a alunos e visitantes
/// baixar automaticamente e ler cada livro no modo tradicional ou em modo PPS.
class SecaoBibliografiaCursoWidget extends StatelessWidget {
  final AppTheme theme;
  final CursoAutogerido curso;
  final bool podeEditar;
  final VoidCallback? onAtualizado;

  const SecaoBibliografiaCursoWidget({
    super.key,
    required this.theme,
    required this.curso,
    this.podeEditar = false,
    this.onAtualizado,
  });

  /// Converte nomes crus de arquivo com hifens/underlines em um título legível.
  static String _formatarTituloLegivel(String raw) {
    final limpo = raw.trim();
    if (limpo.isEmpty) return 'Livro sem título';
    // Só humaniza se parecer um slug/nome de arquivo (muitos hifens/underlines e quase nenhum espaço)
    final semEspacos = !limpo.contains(' ');
    final temSeparadorSlug = limpo.contains('-') || limpo.contains('_');
    if (semEspacos && temSeparadorSlug) {
      final texto = limpo
          .replaceAll(RegExp(r'[-_]+'), ' ')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
      if (texto.isEmpty) return limpo;
      return texto[0].toUpperCase() + texto.substring(1);
    }
    return limpo;
  }

  Future<void> _abrirLeitor(
    BuildContext context,
    LivroBibliografiaCurso livro, {
    bool iniciarModoTradicional = false,
  }) async {
    var caminho = ImagemService.resolverCaminhoExistente(
      livro.caminhoRelativo,
    );
    if ((caminho == null || caminho.isEmpty) &&
        livro.caminhoRelativo.trim().isNotEmpty) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          backgroundColor: theme.cardBackgroundColor,
          duration: const Duration(seconds: 3),
          content: Text(
            'Buscando PDF na rede local...',
            style: theme.getTextStyle(color: theme.textColor),
          ),
        ),
      );
      if (ServidorRedeLocal().ativo) {
        final recebido = await ServidorRedeLocal().solicitarAnexoDeClientes(
          livro.caminhoRelativo,
          subpasta: 'bibliografia',
        );
        if (!context.mounted) return;
        if (recebido != null && recebido.isNotEmpty) {
          caminho = recebido;
        }
      } else {
        final baixado = await ClienteRedeLocal().baixarAnexoRemoto(
          livro.caminhoRelativo,
          subpasta: 'bibliografia',
        );
        if (!context.mounted) return;
        if (baixado.isNotEmpty) {
          caminho = ImagemService.resolverCaminhoExistente(baixado) ?? baixado;
        }
      }
    }
    if (caminho == null || caminho.isEmpty) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          backgroundColor: theme.cardBackgroundColor,
          content: Text(
            'Arquivo PDF não encontrado neste aparelho. Conecte-se na mesma rede Wi-Fi do dispositivo onde o PDF foi enviado para baixá-lo.',
            style: theme.getTextStyle(color: theme.dangerColor),
          ),
        ),
      );
      return;
    }
    await LeitorPdfRsvpView.abrir(
      context,
      theme: theme,
      titulo: _formatarTituloLegivel(livro.titulo),
      autor: livro.autor,
      caminhoArquivo: caminho,
      chaveProgresso: 'bib_${curso.id}_${livro.id}',
      iniciarModoTradicional: iniciarModoTradicional,
    );
  }

  Future<void> _abrirEditorLivro(
    BuildContext context, {
    LivroBibliografiaCurso? existente,
  }) async {
    final tituloCtrl = TextEditingController(
      text: existente != null ? _formatarTituloLegivel(existente.titulo) : '',
    );
    final autorCtrl = TextEditingController(text: existente?.autor ?? '');
    final descCtrl = TextEditingController(text: existente?.descricao ?? '');
    var caminhoSalvo = existente?.caminhoRelativo ?? '';
    var totalPalavras = existente?.totalPalavras ?? 0;
    var totalPaginas = existente?.totalPaginas ?? 0;
    var obrigatorio = existente?.obrigatorio ?? true;
    var validandoPdf = false;
    var enviandoRede = false;
    String? erro;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDialog) => DialogPadraoNous(
          theme: theme,
          maxWidth: 460,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                existente == null
                    ? 'Adicionar Livro à Bibliografia'
                    : 'Editar Livro da Bibliografia',
                textAlign: TextAlign.center,
                style: theme.getTextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.bold,
                  color: theme.textColor,
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: (validandoPdf || enviandoRede)
                    ? null
                    : () async {
                        const grupo = XTypeGroup(
                          label: 'Livros em PDF',
                          extensions: ['pdf'],
                        );
                        final arquivo = await openFile(
                          acceptedTypeGroups: const [grupo],
                        );
                        if (arquivo == null || !ctx.mounted) return;
                        setStateDialog(() {
                          validandoPdf = true;
                          erro = null;
                        });
                        try {
                          final doc =
                              await LeitorPdfRsvpService.extrairDoArquivo(
                            arquivo.path,
                          );
                          if (!ctx.mounted) return;
                          if (!doc.possuiTexto) {
                            setStateDialog(() {
                              validandoPdf = false;
                              erro =
                                  'Este PDF não possui texto extraível (escaneado). Envie um PDF com camada de texto.';
                            });
                            return;
                          }
                          final salvo = await ImagemService.salvarAnexoLocal(
                            arquivo.path,
                            'bibliografia',
                          );
                          if (!ctx.mounted) return;
                          if (salvo == null) {
                            setStateDialog(() {
                              validandoPdf = false;
                              erro = 'Não foi possível salvar o arquivo PDF.';
                            });
                            return;
                          }
                          setStateDialog(() {
                            caminhoSalvo = salvo;
                            totalPalavras = doc.palavras.length;
                            totalPaginas = doc.totalPaginas;
                            if (tituloCtrl.text.trim().isEmpty) {
                              tituloCtrl.text = _formatarTituloLegivel(
                                p.basenameWithoutExtension(arquivo.path),
                              );
                            }
                            validandoPdf = false;
                          });
                        } catch (e) {
                          if (!ctx.mounted) return;
                          setStateDialog(() {
                            validandoPdf = false;
                            erro = 'Erro ao ler PDF: $e';
                          });
                        }
                      },
                style: OutlinedButton.styleFrom(
                  backgroundColor: theme.cardBackgroundColor,
                  foregroundColor: theme.textColor,
                  side: BorderSide(color: theme.borderColor),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                ),
                icon: validandoPdf
                    ? SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: theme.textColor,
                        ),
                      )
                    : const Icon(Icons.picture_as_pdf_outlined, size: 17),
                label: Text(
                  caminhoSalvo.isEmpty
                      ? 'Selecionar PDF do Livro'
                      : totalPaginas > 0
                          ? 'PDF pronto ($totalPaginas pág.)'
                          : 'PDF pronto',
                  style: theme.getTextStyle(fontSize: 12, color: theme.textColor),
                ),
              ),
              const SizedBox(height: 10),
              ThemedTextField(
                theme: theme,
                controller: tituloCtrl,
                label: 'Título do Livro / Texto',
                obrigatorio: true,
              ),
              const SizedBox(height: 10),
              ThemedTextField(
                theme: theme,
                controller: autorCtrl,
                label: 'Autor(a)',
              ),
              const SizedBox(height: 10),
              ThemedTextField(
                theme: theme,
                controller: descCtrl,
                label: 'Descrição / nota de leitura',
                linhas: 3,
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => setStateDialog(() => obrigatorio = true),
                      style: OutlinedButton.styleFrom(
                        backgroundColor: obrigatorio
                            ? theme.buttonColor
                            : theme.cardBackgroundColor,
                        foregroundColor: obrigatorio
                            ? theme.buttonTextColor
                            : theme.secondaryTextColor,
                        side: BorderSide(
                          color: obrigatorio
                              ? theme.buttonColor
                              : theme.borderColor,
                        ),
                      ),
                      child: Text(
                        'Obrigatório',
                        style: theme.getTextStyle(
                          fontSize: 12,
                          fontWeight:
                              obrigatorio ? FontWeight.bold : FontWeight.normal,
                          color: obrigatorio
                              ? theme.buttonTextColor
                              : theme.secondaryTextColor,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () =>
                          setStateDialog(() => obrigatorio = false),
                      style: OutlinedButton.styleFrom(
                        backgroundColor: !obrigatorio
                            ? theme.buttonColor
                            : theme.cardBackgroundColor,
                        foregroundColor: !obrigatorio
                            ? theme.buttonTextColor
                            : theme.secondaryTextColor,
                        side: BorderSide(
                          color: !obrigatorio
                              ? theme.buttonColor
                              : theme.borderColor,
                        ),
                      ),
                      child: Text(
                        'Opcional',
                        style: theme.getTextStyle(
                          fontSize: 12,
                          fontWeight: !obrigatorio
                              ? FontWeight.bold
                              : FontWeight.normal,
                          color: !obrigatorio
                              ? theme.buttonTextColor
                              : theme.secondaryTextColor,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              if (erro != null) ...[
                const SizedBox(height: 8),
                Text(
                  erro!,
                  style: theme.getTextStyle(
                    fontSize: 12,
                    color: theme.dangerColor,
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed:
                        enviandoRede ? null : () => Navigator.of(ctx).pop(),
                    child: Text(
                      'Cancelar',
                      style: theme.getTextStyle(
                        color: theme.secondaryTextColor,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    onPressed: (validandoPdf || enviandoRede)
                        ? null
                        : () async {
                            final tit = tituloCtrl.text.trim();
                            if (caminhoSalvo.isEmpty) {
                              setStateDialog(
                                () => erro = 'Selecione um arquivo PDF válido.',
                              );
                              return;
                            }
                            if (tit.isEmpty) {
                              setStateDialog(
                                () => erro = 'Informe o título do livro.',
                              );
                              return;
                            }
                            setStateDialog(() => enviandoRede = true);
                            // Tenta enviar o PDF para o servidor da rede local para
                            // que outros dispositivos consigam baixá-lo ao abrir.
                            var caminhoFinal = caminhoSalvo;
                            try {
                              final enviado = await ClienteRedeLocal()
                                  .enviarAnexoRemoto(
                                caminhoSalvo,
                                subpasta: 'bibliografia',
                              );
                              if (enviado.isNotEmpty) {
                                caminhoFinal = enviado;
                              }
                            } catch (_) {}

                            final livro = LivroBibliografiaCurso(
                              id: existente?.id ??
                                  'bib_${DateTime.now().microsecondsSinceEpoch}',
                              titulo: tit,
                              autor: autorCtrl.text.trim(),
                              descricao: descCtrl.text.trim(),
                              caminhoRelativo: caminhoFinal,
                              totalPalavras: totalPalavras,
                              totalPaginas: totalPaginas,
                              obrigatorio: obrigatorio,
                              adicionadoEm:
                                  existente?.adicionadoEm ?? DateTime.now(),
                            );
                            await EducacaoService.salvarLivroBibliografia(
                              cursoId: curso.id,
                              livro: livro,
                            );
                            onAtualizado?.call();
                            if (ctx.mounted) Navigator.of(ctx).pop();
                          },
                    style: OutlinedButton.styleFrom(
                      backgroundColor: theme.cardBackgroundColor,
                      foregroundColor: theme.textColor,
                      side: BorderSide(
                        color: theme.textColor.withValues(alpha: 0.75),
                      ),
                    ),
                    child: enviandoRede
                        ? SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: theme.textColor,
                            ),
                          )
                        : Text(
                            'Salvar',
                            style: theme.getTextStyle(
                              fontWeight: FontWeight.bold,
                              color: theme.textColor,
                            ),
                          ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _confirmarExclusao(
    BuildContext context,
    LivroBibliografiaCurso livro,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: theme.cardBackgroundColor,
        title: Text(
          'Remover "${_formatarTituloLegivel(livro.titulo)}"?',
          style: theme.getTextStyle(
            fontSize: 15,
            fontWeight: FontWeight.bold,
            color: theme.textColor,
          ),
        ),
        content: Text(
          'O livro será removido da bibliografia deste curso.',
          style: theme.getTextStyle(
            fontSize: 13,
            color: theme.secondaryTextColor,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              'Cancelar',
              style: theme.getTextStyle(color: theme.secondaryTextColor),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              'Excluir',
              style: theme.getTextStyle(
                fontWeight: FontWeight.bold,
                color: theme.dangerColor,
              ),
            ),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await EducacaoService.excluirLivroBibliografia(
      cursoId: curso.id,
      livroId: livro.id,
    );
    onAtualizado?.call();
  }

  @override
  Widget build(BuildContext context) {
    final livros = curso.bibliografiaAtiva;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (podeEditar) ...[
          Row(
            children: [
              Expanded(
                child: Text(
                  'Bibliografia (${livros.length})',
                  style: theme.getTextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: theme.textColor,
                  ),
                ),
              ),
              OutlinedButton.icon(
                onPressed: () => _abrirEditorLivro(context),
                style: OutlinedButton.styleFrom(
                  backgroundColor: theme.cardBackgroundColor,
                  foregroundColor: theme.textColor,
                  side: BorderSide(color: theme.borderColor),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                ),
                icon: const Icon(Icons.add_rounded, size: 16),
                label: Text(
                  'Adicionar PDF',
                  style: theme.getTextStyle(fontSize: 12, color: theme.textColor),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
        ],
        if (livros.isEmpty)
          EstadoVazioContainer(
            theme: theme,
            mensagem: podeEditar
                ? 'Nenhum livro na bibliografia ainda.\nAdicione PDFs com texto para os alunos lerem no modo tradicional ou em PPS.'
                : 'O professor ainda não publicou livros na bibliografia deste curso.',
          )
        else
          ...livros.map(
            (livro) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _buildCardLivro(context, livro),
            ),
          ),
      ],
    );
  }

  Future<void> _abrirDescricaoCompleta(
    BuildContext context,
    LivroBibliografiaCurso livro,
  ) async {
    final tituloExibicao = _formatarTituloLegivel(livro.titulo);
    final metadados = [
      if (livro.autor.isNotEmpty) livro.autor,
      if (livro.totalPaginas > 0) '${livro.totalPaginas} pág.',
    ].join(' • ');
    await showDialog<void>(
      context: context,
      builder: (ctx) => DialogPadraoNous(
        theme: theme,
        maxWidth: 460,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              tituloExibicao,
              style: theme.getTextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.bold,
                color: theme.textColor,
              ),
            ),
            if (metadados.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                metadados,
                style: theme.getTextStyle(
                  fontSize: 12,
                  color: theme.secondaryTextColor,
                ),
              ),
            ],
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: _buildBadgeObrigatoriedade(livro.obrigatorio),
            ),
            const SizedBox(height: 12),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(ctx).height * 0.5,
              ),
              child: SingleChildScrollView(
                child: Text(
                  livro.descricao.trim(),
                  style: theme.getTextStyle(
                    fontSize: 13.5,
                    color: theme.textColor,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: Text(
                  'Fechar',
                  style: theme.getTextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: theme.textColor,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBadgeObrigatoriedade(bool obrigatorio) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: obrigatorio
            ? theme.textColor.withValues(alpha: 0.12)
            : theme.backgroundColor.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: obrigatorio
              ? theme.textColor.withValues(alpha: 0.55)
              : theme.borderColor,
        ),
      ),
      child: Text(
        obrigatorio ? 'Obrigatório' : 'Opcional',
        style: theme.getTextStyle(
          fontSize: 10.5,
          fontWeight: obrigatorio ? FontWeight.bold : FontWeight.normal,
          color: obrigatorio ? theme.textColor : theme.secondaryTextColor,
        ),
      ),
    );
  }

  Widget _buildMiniaturaLivro() {
    return Container(
      width: 56,
      height: 74,
      decoration: BoxDecoration(
        color: theme.backgroundColor,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: theme.borderColor),
      ),
      child: Stack(
        children: [
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: 7,
            child: Container(
              decoration: BoxDecoration(
                color: theme.textColor.withValues(alpha: 0.14),
                borderRadius: const BorderRadius.horizontal(
                  left: Radius.circular(5),
                ),
              ),
            ),
          ),
          Center(
            child: Padding(
              padding: const EdgeInsets.only(left: 5),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.menu_book_rounded,
                    size: 24,
                    color: theme.textColor,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'PDF',
                    style: theme.getTextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.bold,
                      color: theme.secondaryTextColor,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCardLivro(BuildContext context, LivroBibliografiaCurso livro) {
    final tituloExibicao = _formatarTituloLegivel(livro.titulo);
    final metadados = [
      if (livro.autor.isNotEmpty) livro.autor,
      if (livro.totalPaginas > 0) '${livro.totalPaginas} pág.',
    ].join(' • ');

    return CardHoverNous(
      theme: theme,
      onTap: () => _abrirLeitor(context, livro),
      child: Stack(
        children: [
          Padding(
            padding: EdgeInsets.only(right: podeEditar ? 24 : 0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Lado esquerdo: miniatura do PDF (livro) + nome + obrigatório/opcional
                SizedBox(
                  width: 108,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      _buildMiniaturaLivro(),
                      const SizedBox(height: 8),
                      Text(
                        tituloExibicao,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.getTextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: theme.textColor,
                        ),
                      ),
                      const SizedBox(height: 5),
                      _buildBadgeObrigatoriedade(livro.obrigatorio),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                // Lado direito: botões Ler PDF / Ler PPS + descrição clicável abaixo
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          OutlinedButton.icon(
                            onPressed: () => _abrirLeitor(
                              context,
                              livro,
                              iniciarModoTradicional: true,
                            ),
                            style: OutlinedButton.styleFrom(
                              backgroundColor:
                                  theme.backgroundColor.withValues(alpha: 0.4),
                              foregroundColor: theme.textColor,
                              side: BorderSide(
                                color: theme.borderColor.withValues(alpha: 0.8),
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 9,
                              ),
                            ),
                            icon: const Icon(
                              Icons.picture_as_pdf_outlined,
                              size: 16,
                            ),
                            label: Text(
                              'Ler PDF',
                              style: theme.getTextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: theme.textColor,
                              ),
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => _abrirLeitor(context, livro),
                            style: OutlinedButton.styleFrom(
                              backgroundColor: theme.cardBackgroundColor,
                              foregroundColor: theme.textColor,
                              side: BorderSide(
                                color: theme.textColor.withValues(alpha: 0.65),
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 9,
                              ),
                            ),
                            icon: const Icon(
                              Icons.play_arrow_rounded,
                              size: 17,
                            ),
                            label: Text(
                              'Ler PPS',
                              style: theme.getTextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: theme.textColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (metadados.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          metadados,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.getTextStyle(
                            fontSize: 11.5,
                            color: theme.secondaryTextColor,
                          ),
                        ),
                      ],
                      if (livro.descricao.trim().isNotEmpty) ...[
                        const SizedBox(height: 8),
                        InkWell(
                          onTap: () => _abrirDescricaoCompleta(context, livro),
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color:
                                  theme.backgroundColor.withValues(alpha: 0.35),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color:
                                    theme.borderColor.withValues(alpha: 0.45),
                              ),
                            ),
                            child: Text(
                              livro.descricao.trim(),
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: theme.getTextStyle(
                                fontSize: 12,
                                color: theme.secondaryTextColor,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (podeEditar)
            Positioned(
              top: -6,
              right: -8,
              child: PopupMenuButton<String>(
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                icon: Icon(
                  Icons.more_vert_rounded,
                  size: 20,
                  color: theme.secondaryTextColor,
                ),
                color: theme.cardBackgroundColor,
                onSelected: (acao) {
                  if (acao == 'editar') {
                    _abrirEditorLivro(context, existente: livro);
                  } else if (acao == 'excluir') {
                    _confirmarExclusao(context, livro);
                  }
                },
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: 'editar',
                    child: Row(
                      children: [
                        Icon(
                          Icons.edit_outlined,
                          size: 16,
                          color: theme.textColor,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Editar',
                          style: theme.getTextStyle(
                            fontSize: 12.5,
                            color: theme.textColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'excluir',
                    child: Row(
                      children: [
                        Icon(
                          Icons.delete_outline,
                          size: 16,
                          color: theme.dangerColor,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Excluir',
                          style: theme.getTextStyle(
                            fontSize: 12.5,
                            color: theme.dangerColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
