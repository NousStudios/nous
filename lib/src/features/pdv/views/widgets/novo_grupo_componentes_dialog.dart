import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:nous/src/core/services/relogio_rede_service.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/themed_text_field.dart';
import 'package:nous/src/features/pdv/models/grupo_componentes_loja.dart';
import 'package:nous/src/features/pdv/models/item_loja.dart';
import 'package:nous/src/features/pdv/services/imagem_service.dart';
import 'package:nous/src/features/pdv/views/widgets/opcoes_imagem_dialog.dart';

class NovoGrupoComponentesDialog extends StatefulWidget {
  final AppTheme theme;

  final List<ItemLoja> itensDisponiveis;

  final GrupoComponentesLoja? grupoParaEditar;

  final void Function(GrupoComponentesLoja grupo) onCriar;

  const NovoGrupoComponentesDialog({
    super.key,
    required this.theme,
    required this.itensDisponiveis,
    this.grupoParaEditar,
    required this.onCriar,
  });

  static Future<void> mostrar(
    BuildContext context, {
    required AppTheme theme,
    required List<ItemLoja> itensDisponiveis,
    GrupoComponentesLoja? grupoParaEditar,
    required void Function(GrupoComponentesLoja grupo) onCriar,
  }) {
    return showDialog<void>(
      context: context,
      builder: (context) => NovoGrupoComponentesDialog(
        theme: theme,
        itensDisponiveis: itensDisponiveis,
        grupoParaEditar: grupoParaEditar,
        onCriar: onCriar,
      ),
    );
  }

  @override
  State<NovoGrupoComponentesDialog> createState() =>
      _NovoGrupoComponentesDialogState();
}

class _NovoGrupoComponentesDialogState
    extends State<NovoGrupoComponentesDialog> {
  final _nomeController = TextEditingController();

  final List<String> _itemIdsSelecionados = [];
  String _foto = '';

  @override
  void initState() {
    super.initState();
    final grupo = widget.grupoParaEditar;
    if (grupo != null) {
      _nomeController.text = grupo.nome;
      final resolvida = ImagemService.resolverCaminhoExistente(grupo.foto);
      _foto = resolvida ?? grupo.foto;
      _itemIdsSelecionados.addAll(grupo.itemIds);
    }
  }

  @override
  void dispose() {
    _nomeController.dispose();
    super.dispose();
  }

  void _abrirSeletorDeItem() {
    final theme = widget.theme;
    final itensAindaNaoEscolhidos = widget.itensDisponiveis
        .where((item) => !_itemIdsSelecionados.contains(item.id))
        .toList();

    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: theme.cardBackgroundColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16.0),
            side: BorderSide(color: theme.borderColor),
          ),
          title: Text(
            'Adicionar item',
            textAlign: TextAlign.center,
            style: theme.getTextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: theme.textColor,
            ),
          ),
          content: SizedBox(
            width: 280,
            child: itensAindaNaoEscolhidos.isEmpty
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      widget.itensDisponiveis.isEmpty
                          ? 'Nenhum item foi criado ainda. Use o botão '
                              '"Novo Item" para criar um primeiro.'
                          : 'Todos os itens já foram adicionados a este '
                              'grupo.',
                      textAlign: TextAlign.center,
                      style: theme.getTextStyle(
                        fontSize: 13,
                        color: theme.secondaryTextColor,
                      ),
                    ),
                  )
                : SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final item in itensAindaNaoEscolhidos)
                          ListTile(
                            title: Text(item.nome, style: theme.getTextStyle()),
                            onTap: () {
                              setState(
                                  () => _itemIdsSelecionados.add(item.id));
                              Navigator.of(dialogContext).pop();
                            },
                          ),
                      ],
                    ),
                  ),
          ),
        );
      },
    );
  }

  void _removerItemSelecionado(String itemId) {
    setState(() => _itemIdsSelecionados.remove(itemId));
  }

  String _nomeDoItem(String itemId) {
    return widget.itensDisponiveis
        .where((item) => item.id == itemId)
        .map((item) => item.nome)
        .firstOrNull ??
        'Item removido';
  }

  Future<void> _alterarFoto() async {
    if (_foto.isNotEmpty) {
      OpcoesImagemDialog.mostrar(
        context,
        theme: widget.theme,
        titulo: 'Imagem do Grupo',
        onEscolherNova: _selecionarNovaFoto,
        onRemover: () => setState(() => _foto = ''),
      );
    } else {
      await _selecionarNovaFoto();
    }
  }

  Future<void> _selecionarNovaFoto() async {
    const grupo = XTypeGroup(
      label: 'Imagens',
      extensions: ['jpg', 'jpeg', 'png', 'webp'],
    );
    final arquivo = await openFile(acceptedTypeGroups: const [grupo]);
    if (arquivo == null) return;

    final salvo = await ImagemService.salvarImagemLocal(arquivo.path);
    if (salvo == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: widget.theme.cardBackgroundColor,
            content: Text(
              'A imagem deve ser um arquivo válido de até meio giga (500MB).',
              style: widget.theme.getTextStyle(color: widget.theme.dangerColor),
            ),
          ),
        );
      }
      return;
    }

    setState(() => _foto = salvo);
  }

  void _criar() {
    final nome = _nomeController.text.trim();
    if (nome.isEmpty) return;

    final grupoExistente = widget.grupoParaEditar;
    final grupo = grupoExistente != null
        ? grupoExistente.copyWith(
            nome: nome,
            foto: _foto,
            itemIds: List.of(_itemIdsSelecionados),
            atualizadaEm: RelogioRedeService.agora().toUtc(),
          )
        : GrupoComponentesLoja.novo(
            nome: nome,
            foto: _foto,
            itemIds: List.of(_itemIdsSelecionados),
          );

    widget.onCriar(grupo);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final editando = widget.grupoParaEditar != null;

    final larguraTela = MediaQuery.sizeOf(context).width;
    final larguraPopup = larguraTela < 380 ? larguraTela * 0.9 : 340.0;

    final fotoResolvida = ImagemService.resolverCaminhoExistente(_foto);
    final temFoto = fotoResolvida != null;

    return AlertDialog(
      backgroundColor: theme.cardBackgroundColor,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20.0),
        side: BorderSide(color: theme.borderColor, width: 1.5),
      ),
      title: Text(
        editando ? 'Editar Grupo de Componentes' : 'Novo Grupo de Componentes',
        textAlign: TextAlign.center,
        style: theme.getTextStyle(
          fontSize: 18,
          fontWeight: FontWeight.bold,
          color: theme.textColor,
        ),
      ),
      content: SizedBox(
        width: larguraPopup,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              InkWell(
                onTap: _alterarFoto,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    color: theme.cardBackgroundColor,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: theme.borderColor),
                  ),
                  child: temFoto
                      ? ClipRRect(
                          borderRadius: BorderRadius.circular(11),
                          child: Image.file(
                            File(fotoResolvida),
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) => Icon(
                              Icons.broken_image_outlined,
                              color: theme.secondaryTextColor,
                              size: 32,
                            ),
                          ),
                        )
                      : Icon(
                          Icons.image_outlined,
                          color: theme.secondaryTextColor,
                          size: 32,
                        ),
                ),
              ),
              const SizedBox(height: 16),

              ThemedTextField(
                theme: theme,
                controller: _nomeController,
                label: 'Nome do grupo de componentes',
              ),
              const SizedBox(height: 16),

              for (final itemId in _itemIdsSelecionados) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                      horizontal: 14, vertical: 10),
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(
                    color: theme.cardBackgroundColor,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: theme.borderColor),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          _nomeDoItem(itemId),
                          style: theme.getTextStyle(fontSize: 14),
                        ),
                      ),
                      GestureDetector(
                        onTap: () => _removerItemSelecionado(itemId),
                        child: Icon(Icons.close,
                            size: 18, color: theme.secondaryTextColor),
                      ),
                    ],
                  ),
                ),
              ],

              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: theme.textColor,
                  side: BorderSide(color: theme.borderColor),
                  minimumSize: const Size(double.infinity, 46),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: _abrirSeletorDeItem,
                icon: Icon(Icons.add, color: theme.textColor, size: 18),
                label: Text(
                  'Adicionar item',
                  style: theme.getTextStyle(fontSize: 13),
                ),
              ),
            ],
          ),
        ),
      ),
      actionsAlignment: MainAxisAlignment.center,
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(
            'Cancelar',
            style: theme.getTextStyle(color: theme.secondaryTextColor),
          ),
        ),
        SizedBox(
          width: 140,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: theme.buttonColor,
              foregroundColor: theme.buttonTextColor,
              side: BorderSide(color: theme.borderColor),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              padding: const EdgeInsets.symmetric(vertical: 10),
            ),
            onPressed: _criar,
            child: Text(
              editando ? 'Salvar' : 'Criar',
              style: theme.getTextStyle(
                fontWeight: FontWeight.bold,
                color: theme.buttonTextColor,
              ),
            ),
          ),
        ),
      ],
    );
  }
}