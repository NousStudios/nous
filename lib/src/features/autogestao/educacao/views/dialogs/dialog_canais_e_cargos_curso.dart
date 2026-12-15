import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/utils/validadores_documentos_br.dart';
import 'package:nous/src/core/widgets/dialog_padrao_nous.dart';
import 'package:nous/src/core/widgets/themed_switch.dart';
import 'package:nous/src/core/widgets/themed_text_field.dart';
import 'package:nous/src/features/autogestao/educacao/models/curso_autogerido.dart';
import 'package:nous/src/features/autogestao/educacao/services/educacao_service.dart';

/// Modais para criar/editar/excluir canais do Fórum e gerenciar cargos de alunos no curso.
class DialogCanaisECargosCurso {
  DialogCanaisECargosCurso._();

  static Future<void> mostrarEditorCanal(
    BuildContext context, {
    required AppTheme theme,
    required CursoAutogerido curso,
    CanalForumCurso? existente,
  }) async {
    final nomeCtrl = TextEditingController(text: existente?.nome ?? '');
    final descCtrl = TextEditingController(text: existente?.descricao ?? '');
    String? erro;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDialog) => DialogPadraoNous(
          theme: theme,
          maxWidth: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                existente == null ? 'Novo Canal' : 'Editar Canal',
                textAlign: TextAlign.center,
                style: theme.getTextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.bold,
                  color: theme.textColor,
                ),
              ),
              const SizedBox(height: 12),
              ThemedTextField(
                theme: theme,
                controller: nomeCtrl,
                label: 'Nome do canal (ex.: debates, leituras)',
                obrigatorio: true,
              ),
              const SizedBox(height: 10),
              ThemedTextField(
                theme: theme,
                controller: descCtrl,
                label: 'Descrição do canal',
                linhas: 2,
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
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: Text(
                      'Cancelar',
                      style: theme.getTextStyle(
                        color: theme.secondaryTextColor,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    onPressed: () async {
                      final limpo = nomeCtrl.text
                          .trim()
                          .toLowerCase()
                          .replaceAll(RegExp(r'^#+'), '')
                          .replaceAll(RegExp(r'\s+'), '-');
                      if (limpo.isEmpty) {
                        setStateDialog(() => erro = 'Informe o nome do canal.');
                        return;
                      }
                      final canal = CanalForumCurso(
                        id: existente?.id ??
                            'canal_${DateTime.now().microsecondsSinceEpoch}',
                        nome: limpo,
                        descricao: descCtrl.text.trim(),
                      );
                      await EducacaoService.salvarCanalForum(
                        cursoId: curso.id,
                        canal: canal,
                      );
                      if (ctx.mounted) Navigator.of(ctx).pop();
                    },
                    style: OutlinedButton.styleFrom(
                      backgroundColor: theme.cardBackgroundColor,
                      foregroundColor: theme.textColor,
                      side: BorderSide(
                        color: theme.textColor.withValues(alpha: 0.75),
                      ),
                    ),
                    child: Text(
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

  static Future<bool> confirmarExclusaoCanal(
    BuildContext context, {
    required AppTheme theme,
    required CursoAutogerido curso,
    required CanalForumCurso canal,
  }) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: theme.cardBackgroundColor,
        title: Text(
          'Excluir canal #${canal.nome}?',
          style: theme.getTextStyle(
            fontSize: 15,
            fontWeight: FontWeight.bold,
            color: theme.textColor,
          ),
        ),
        content: Text(
          'O canal será removido da lista de canais deste curso.',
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
    if (confirmar != true) return false;
    await EducacaoService.excluirCanalForum(
      cursoId: curso.id,
      canalId: canal.id,
    );
    return true;
  }

  static Future<void> mostrarGerenciadorCargos(
    BuildContext context, {
    required AppTheme theme,
    required CursoAutogerido cursoInicial,
  }) async {
    var cursoAtual = cursoInicial;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDialog) {
          Future<void> recarregar() async {
            final atualizado = await EducacaoService.obterPorId(cursoAtual.id);
            if (atualizado != null && ctx.mounted) {
              setStateDialog(() => cursoAtual = atualizado);
            }
          }

          final cargos = cursoAtual.cargosCursoAtivos;
          final alunos = cursoAtual.alunosMatriculadosCpfs;

          return DialogPadraoNous(
            theme: theme,
            maxWidth: 500,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.shield_outlined,
                      size: 18,
                      color: theme.textColor,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Cargos e Permissões da Turma',
                        style: theme.getTextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: theme.textColor,
                        ),
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: () async {
                        await _mostrarEditorCargo(
                          ctx,
                          theme: theme,
                          cursoId: cursoAtual.id,
                        );
                        await recarregar();
                      },
                      style: OutlinedButton.styleFrom(
                        backgroundColor: theme.cardBackgroundColor,
                        foregroundColor: theme.textColor,
                        side: BorderSide(color: theme.borderColor),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                      ),
                      icon: const Icon(Icons.add_rounded, size: 15),
                      label: Text(
                        'Novo Cargo',
                        style: theme.getTextStyle(
                          fontSize: 11.5,
                          color: theme.textColor,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (cargos.isEmpty)
                  Text(
                    'Nenhum cargo criado ainda. Crie cargos (ex.: Monitor, Moderador) para permitir que alunos criem ou gerenciem canais.',
                    style: theme.getTextStyle(
                      fontSize: 12,
                      color: theme.secondaryTextColor,
                    ),
                  )
                else
                  ...cargos.map((cargo) {
                    final perms = <String>[
                      if (cargo.podeCriarCanais) 'Criar canais',
                      if (cargo.podeEditarCanais) 'Editar canais',
                      if (cargo.podeExcluirCanais) 'Excluir canais',
                      if (cargo.podeGerenciarCargos) 'Gerenciar cargos',
                    ];
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: theme.backgroundColor.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: theme.borderColor),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  cargo.nome,
                                  style: theme.getTextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                    color: theme.textColor,
                                  ),
                                ),
                                Text(
                                  perms.isEmpty
                                      ? 'Sem permissões administrativas'
                                      : perms.join(' • '),
                                  style: theme.getTextStyle(
                                    fontSize: 11,
                                    color: theme.secondaryTextColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Editar cargo',
                            icon: Icon(
                              Icons.edit_outlined,
                              size: 16,
                              color: theme.textColor,
                            ),
                            onPressed: () async {
                              await _mostrarEditorCargo(
                                ctx,
                                theme: theme,
                                cursoId: cursoAtual.id,
                                existente: cargo,
                              );
                              await recarregar();
                            },
                          ),
                          IconButton(
                            tooltip: 'Excluir cargo',
                            icon: Icon(
                              Icons.delete_outline,
                              size: 16,
                              color: theme.dangerColor,
                            ),
                            onPressed: () async {
                              await EducacaoService.excluirCargoCurso(
                                cursoId: cursoAtual.id,
                                cargoId: cargo.id,
                              );
                              await recarregar();
                            },
                          ),
                        ],
                      ),
                    );
                  }),

                const SizedBox(height: 12),
                Divider(color: theme.borderColor.withValues(alpha: 0.6)),
                const SizedBox(height: 8),
                Text(
                  'Atribuir Cargos aos Alunos (${alunos.length})',
                  style: theme.getTextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: theme.textColor,
                  ),
                ),
                const SizedBox(height: 8),
                if (alunos.isEmpty)
                  Text(
                    'Nenhum aluno matriculado neste curso ainda.',
                    style: theme.getTextStyle(
                      fontSize: 12,
                      color: theme.secondaryTextColor,
                    ),
                  )
                else
                  ...alunos.map((cpfRaw) {
                    final norm = ValidadoresDocumentosBr.normalizarCpf(cpfRaw);
                    final nomeAluno =
                        cursoAtual.nomesAlunosPorCpf[norm] ?? 'Aluno Nous';
                    final cargoAtualId =
                        cursoAtual.cargosPorAlunoCpf[norm] ?? '';
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              nomeAluno,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.getTextStyle(
                                fontSize: 12.5,
                                color: theme.textColor,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          DropdownButton<String>(
                            value: cargos.any((c) => c.id == cargoAtualId)
                                ? cargoAtualId
                                : '',
                            dropdownColor: theme.cardBackgroundColor,
                            style: theme.getTextStyle(
                              fontSize: 12,
                              color: theme.textColor,
                            ),
                            underline: Container(
                              height: 1,
                              color: theme.borderColor,
                            ),
                            items: [
                              DropdownMenuItem<String>(
                                value: '',
                                child: Text(
                                  'Aluno (padrão)',
                                  style: theme.getTextStyle(
                                    fontSize: 12,
                                    color: theme.secondaryTextColor,
                                  ),
                                ),
                              ),
                              ...cargos.map(
                                (c) => DropdownMenuItem<String>(
                                  value: c.id,
                                  child: Text(
                                    c.nome,
                                    style: theme.getTextStyle(
                                      fontSize: 12,
                                      color: theme.textColor,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                            onChanged: (novoId) async {
                              await EducacaoService.atribuirCargoAluno(
                                cursoId: cursoAtual.id,
                                alunoCpf: norm,
                                cargoId: novoId,
                              );
                              await recarregar();
                            },
                          ),
                        ],
                      ),
                    );
                  }),
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: Text(
                      'Fechar',
                      style: theme.getTextStyle(color: theme.textColor),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  static Future<void> _mostrarEditorCargo(
    BuildContext context, {
    required AppTheme theme,
    required String cursoId,
    CargoCurso? existente,
  }) async {
    final nomeCtrl = TextEditingController(text: existente?.nome ?? '');
    var criar = existente?.podeCriarCanais ?? true;
    var editar = existente?.podeEditarCanais ?? false;
    var excluir = existente?.podeExcluirCanais ?? false;
    var gerenciarCargos = existente?.podeGerenciarCargos ?? false;
    String? erro;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDialog) => DialogPadraoNous(
          theme: theme,
          maxWidth: 400,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                existente == null ? 'Novo Cargo' : 'Editar Cargo',
                textAlign: TextAlign.center,
                style: theme.getTextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: theme.textColor,
                ),
              ),
              const SizedBox(height: 12),
              ThemedTextField(
                theme: theme,
                controller: nomeCtrl,
                label: 'Nome do cargo (ex.: Monitor, Moderador)',
                obrigatorio: true,
              ),
              const SizedBox(height: 12),
              _linhaPermissao(
                theme: theme,
                rotulo: 'Criar canais no fórum',
                valor: criar,
                onChanged: (v) => setStateDialog(() => criar = v),
              ),
              _linhaPermissao(
                theme: theme,
                rotulo: 'Editar canais existentes',
                valor: editar,
                onChanged: (v) => setStateDialog(() => editar = v),
              ),
              _linhaPermissao(
                theme: theme,
                rotulo: 'Excluir canais',
                valor: excluir,
                onChanged: (v) => setStateDialog(() => excluir = v),
              ),
              _linhaPermissao(
                theme: theme,
                rotulo: 'Gerenciar cargos de alunos',
                valor: gerenciarCargos,
                onChanged: (v) => setStateDialog(() => gerenciarCargos = v),
              ),
              if (erro != null) ...[
                const SizedBox(height: 6),
                Text(
                  erro!,
                  style: theme.getTextStyle(
                    fontSize: 12,
                    color: theme.dangerColor,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: Text(
                      'Cancelar',
                      style: theme.getTextStyle(
                        color: theme.secondaryTextColor,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    onPressed: () async {
                      final nome = nomeCtrl.text.trim();
                      if (nome.isEmpty) {
                        setStateDialog(() => erro = 'Informe o nome do cargo.');
                        return;
                      }
                      final cargo = CargoCurso(
                        id: existente?.id ??
                            'cargo_${DateTime.now().microsecondsSinceEpoch}',
                        nome: nome,
                        podeCriarCanais: criar,
                        podeEditarCanais: editar,
                        podeExcluirCanais: excluir,
                        podeGerenciarCargos: gerenciarCargos,
                      );
                      await EducacaoService.salvarCargoCurso(
                        cursoId: cursoId,
                        cargo: cargo,
                      );
                      if (ctx.mounted) Navigator.of(ctx).pop();
                    },
                    style: OutlinedButton.styleFrom(
                      backgroundColor: theme.cardBackgroundColor,
                      foregroundColor: theme.textColor,
                      side: BorderSide(
                        color: theme.textColor.withValues(alpha: 0.75),
                      ),
                    ),
                    child: Text(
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

  static Widget _linhaPermissao({
    required AppTheme theme,
    required String rotulo,
    required bool valor,
    required ValueChanged<bool> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              rotulo,
              style: theme.getTextStyle(fontSize: 12.5, color: theme.textColor),
            ),
          ),
          ThemedSwitch(theme: theme, value: valor, onChanged: onChanged),
        ],
      ),
    );
  }
}
