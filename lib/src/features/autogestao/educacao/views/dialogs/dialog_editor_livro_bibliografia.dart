import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/dialog_padrao_nous.dart';
import 'package:nous/src/core/widgets/themed_text_field.dart';
import 'package:nous/src/features/autogestao/educacao/models/curso_autogerido.dart';
import 'package:nous/src/features/autogestao/educacao/services/educacao_service.dart';
import 'package:nous/src/features/pdv/services/imagem_service.dart';
import 'package:nous/src/features/pdv/services/rede_local/cliente_rede_local.dart';
import 'package:nous/src/features/timeline/services/leitor_pdf_rsvp_service.dart';
import 'package:path/path.dart' as p;

/// Modal de criação e edição de livros PDF na bibliografia de um curso/projeto.
class DialogEditorLivroBibliografia {
  DialogEditorLivroBibliografia._();

  static Future<void> mostrar(
    BuildContext context, {
    required AppTheme theme,
    required CursoAutogerido curso,
    required String Function(String) formatarTituloLegivel,
    VoidCallback? onAtualizado,
    LivroBibliografiaCurso? existente,
  }) async {
    final tituloCtrl = TextEditingController(
      text: existente != null ? formatarTituloLegivel(existente.titulo) : '',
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
                              tituloCtrl.text = formatarTituloLegivel(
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
}
