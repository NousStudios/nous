import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/themed_switch.dart';
import 'package:nous/src/core/widgets/themed_text_field.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/services/educacao_perfil_catalogo.dart';
import 'package:nous/src/features/pdv/services/imagem_service.dart';
import 'package:nous/src/features/pdv/views/widgets/educacao/icone_perfil_educacao_widget.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

/// Bloco de dados cadastrais específico para Perfis Profissionais de Educação / Professor.
class BlocoDadosEducacaoWidget extends StatefulWidget {
  final AppTheme theme;
  final Loja loja;
  final bool habilitado;

  const BlocoDadosEducacaoWidget({
    super.key,
    required this.theme,
    required this.loja,
    required this.habilitado,
  });

  @override
  State<BlocoDadosEducacaoWidget> createState() =>
      _BlocoDadosEducacaoWidgetState();
}

class _BlocoDadosEducacaoWidgetState extends State<BlocoDadosEducacaoWidget> {
  late final TextEditingController _disciplinaController;
  late final TextEditingController _registroController;
  late String _subcategoria;
  late List<String> _disciplinas;
  late List<String> _titulacoes;
  late List<String> _diplomas;
  late bool _atuacaoOnline;

  @override
  void initState() {
    super.initState();
    _disciplinaController = TextEditingController();
    _registroController = TextEditingController();
    _sincronizarComLoja(widget.loja);
  }

  @override
  void didUpdateWidget(covariant BlocoDadosEducacaoWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.loja.id != widget.loja.id ||
        oldWidget.loja.subcategoriaEducacao != widget.loja.subcategoriaEducacao ||
        oldWidget.loja.disciplinaEducacao != widget.loja.disciplinaEducacao ||
        oldWidget.loja.disciplinasEducacao.length !=
            widget.loja.disciplinasEducacao.length ||
        oldWidget.loja.registroProfissionalEducacao !=
            widget.loja.registroProfissionalEducacao ||
        oldWidget.loja.atuacaoOnlineEducacao !=
            widget.loja.atuacaoOnlineEducacao ||
        oldWidget.loja.titulacoesEducacao.length !=
            widget.loja.titulacoesEducacao.length ||
        oldWidget.loja.diplomasEducacao.length !=
            widget.loja.diplomasEducacao.length) {
      _sincronizarComLoja(widget.loja);
    }
  }

  void _sincronizarComLoja(Loja loja) {
    _subcategoria = loja.ehInstituicaoEnsino
        ? EducacaoPerfilCatalogo.subcategoriaInstituicao
        : EducacaoPerfilCatalogo.subcategoriaProfessor;
    _disciplinas = List<String>.from(loja.disciplinasEfetivasEducacao);
    final personalizadas = _disciplinas.where(
      (d) => !EducacaoPerfilCatalogo.disciplinasConsagradas.any(
        (c) => c.toLowerCase() == d.toLowerCase(),
      ),
    );
    final textoPers = personalizadas.isNotEmpty ? personalizadas.first : '';
    if (_disciplinaController.text != textoPers) {
      _disciplinaController.text = textoPers;
    }
    if (_registroController.text != loja.registroProfissionalEducacao) {
      _registroController.text = loja.registroProfissionalEducacao;
    }
    _titulacoes = List<String>.from(loja.titulacoesEducacao);
    _diplomas = List<String>.from(loja.diplomasEducacao);
    _atuacaoOnline = loja.atuacaoOnlineEducacao;
  }

  @override
  void dispose() {
    _disciplinaController.dispose();
    _registroController.dispose();
    super.dispose();
  }

  void _alternarDisciplina(String disc) {
    setState(() {
      final idx = _disciplinas.indexWhere(
        (d) => d.toLowerCase() == disc.toLowerCase(),
      );
      if (idx != -1) {
        _disciplinas.removeAt(idx);
      } else {
        _disciplinas.add(disc);
      }
    });
    _persistir();
  }

  void _adicionarDisciplinaPersonalizada() {
    final texto = _disciplinaController.text.trim();
    if (texto.isEmpty) return;
    setState(() {
      final jaExiste = _disciplinas.any(
        (d) => d.toLowerCase() == texto.toLowerCase(),
      );
      if (!jaExiste) {
        _disciplinas.add(texto);
      }
      _disciplinaController.clear();
    });
    _persistir();
  }

  void _persistir() {
    final listaFinal = List<String>.from(_disciplinas);
    final digitada = _disciplinaController.text.trim();
    if (digitada.isNotEmpty &&
        !listaFinal.any((d) => d.toLowerCase() == digitada.toLowerCase())) {
      listaFinal.add(digitada);
    }
    context.read<PdvProvider>().atualizarConfiguracaoEducacao(
      widget.loja.id,
      subcategoriaEducacao: _subcategoria,
      disciplinaEducacao: listaFinal.isNotEmpty ? listaFinal.first : '',
      disciplinasEducacao: listaFinal,
      titulacoesEducacao: _titulacoes,
      diplomasEducacao: _diplomas,
      registroProfissionalEducacao: _registroController.text.trim(),
      atuacaoOnlineEducacao: _atuacaoOnline,
    );
  }

  Future<void> _anexarDiplomaPdf() async {
    if (!widget.habilitado) return;
    const grupo = XTypeGroup(label: 'Documentos PDF', extensions: ['pdf']);
    final arquivo = await openFile(acceptedTypeGroups: const [grupo]);
    if (arquivo == null || !mounted) return;

    final salvo = await ImagemService.salvarAnexoLocal(
      arquivo.path,
      'diplomas',
    );
    if (!mounted || salvo == null) return;

    setState(() {
      if (!_diplomas.contains(salvo)) {
        _diplomas.add(salvo);
      }
    });
    _persistir();
  }

  Future<void> _abrirDiploma(String caminho) async {
    final resolvido = ImagemService.resolverCaminhoExistente(caminho) ?? caminho;
    if (File(resolvido).existsSync()) {
      await launchUrl(Uri.file(resolvido));
    }
  }

  void _removerDiploma(int index) {
    if (!widget.habilitado) return;
    setState(() => _diplomas.removeAt(index));
    _persistir();
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final ehProfessor =
        _subcategoria == EducacaoPerfilCatalogo.subcategoriaProfessor;
    final nomePreview = ehProfessor
        ? EducacaoPerfilCatalogo.formatarNomeProfessor(
            widget.loja.nome,
            _titulacoes,
          )
        : widget.loja.nome;

    return AbsorbPointer(
      absorbing: !widget.habilitado,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 16),
          Divider(color: theme.borderColor.withValues(alpha: 0.6)),
          const SizedBox(height: 12),

          // Cabeçalho + Preview dinâmico
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: theme.cardBackgroundColor,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: theme.borderColor),
                ),
                alignment: Alignment.center,
                child: IconePerfilEducacaoWidget(
                  subcategoria: _subcategoria,
                  disciplina: _disciplinaController.text,
                  size: 24,
                  color: theme.textColor,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Perfil Educacional e Formação',
                      style: theme.getTextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: theme.textColor,
                      ),
                    ),
                    Text(
                      'Exibição pública: $nomePreview',
                      style: theme.getTextStyle(
                        fontSize: 12,
                        color: theme.secondaryTextColor,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Subcategoria: Professor x Instituição de Ensino
          Text(
            'Subcategoria',
            style: theme.getTextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: theme.secondaryTextColor,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _BotaoSubcategoria(
                  theme: theme,
                  titulo: 'Professor',
                  subtitulo: 'Docente autônomo',
                  selecionado: ehProfessor,
                  icone: IconePerfilEducacaoWidget(
                    subcategoria: EducacaoPerfilCatalogo.subcategoriaProfessor,
                    disciplina: _disciplinaController.text,
                    size: 20,
                    color: ehProfessor
                        ? theme.textColor
                        : theme.secondaryTextColor,
                  ),
                  aoClicar: () {
                    setState(() {
                      _subcategoria =
                          EducacaoPerfilCatalogo.subcategoriaProfessor;
                    });
                    _persistir();
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _BotaoSubcategoria(
                  theme: theme,
                  titulo: 'Instituição de Ensino',
                  subtitulo: 'Escola, curso ou coletivo',
                  selecionado: !ehProfessor,
                  icone: IconePerfilEducacaoWidget(
                    subcategoria:
                        EducacaoPerfilCatalogo.subcategoriaInstituicao,
                    size: 20,
                    color: !ehProfessor
                        ? theme.textColor
                        : theme.secondaryTextColor,
                  ),
                  aoClicar: () {
                    setState(() {
                      _subcategoria =
                          EducacaoPerfilCatalogo.subcategoriaInstituicao;
                    });
                    _persistir();
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Atuação Online / EaD
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: theme.backgroundColor.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: theme.borderColor.withValues(alpha: 0.6)),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.laptop_mac_outlined,
                  size: 18,
                  color: theme.secondaryTextColor,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Atuação Online / EaD',
                        style: theme.getTextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: theme.textColor,
                        ),
                      ),
                      Text(
                        'Sem sede física obrigatória no endereço',
                        style: theme.getTextStyle(
                          fontSize: 11,
                          color: theme.secondaryTextColor,
                        ),
                      ),
                    ],
                  ),
                ),
                ThemedSwitch(
                  theme: theme,
                  value: _atuacaoOnline,
                  onChanged: (v) {
                    setState(() => _atuacaoOnline = v);
                    _persistir();
                  },
                ),
              ],
            ),
          ),

          if (ehProfessor) ...[
            const SizedBox(height: 14),
            Text(
              'Disciplinas / Áreas Ministradas (selecione uma ou mais)',
              style: theme.getTextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: theme.secondaryTextColor,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: EducacaoPerfilCatalogo.disciplinasConsagradas.map((
                disc,
              ) {
                final selecionada = _disciplinas.any(
                  (d) => d.toLowerCase() == disc.toLowerCase(),
                );
                return InkWell(
                  onTap: () => _alternarDisciplina(disc),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: selecionada
                          ? theme.buttonColor.withValues(alpha: 0.18)
                          : theme.cardBackgroundColor,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: selecionada
                            ? theme.buttonColor
                            : theme.borderColor,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconePerfilEducacaoWidget(
                          subcategoria:
                              EducacaoPerfilCatalogo.subcategoriaProfessor,
                          disciplina: disc,
                          size: 14,
                          color: selecionada
                              ? theme.textColor
                              : theme.secondaryTextColor,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          disc,
                          style: theme.getTextStyle(
                            fontSize: 11,
                            fontWeight: selecionada
                                ? FontWeight.bold
                                : FontWeight.normal,
                            color: selecionada
                                ? theme.textColor
                                : theme.secondaryTextColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 10),
            if (_disciplinas.any(
              (d) => !EducacaoPerfilCatalogo.disciplinasConsagradas.any(
                (c) => c.toLowerCase() == d.toLowerCase(),
              ),
            )) ...[
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: _disciplinas
                    .where(
                      (d) => !EducacaoPerfilCatalogo.disciplinasConsagradas.any(
                        (c) => c.toLowerCase() == d.toLowerCase(),
                      ),
                    )
                    .map(
                      (d) => InputChip(
                        label: Text(
                          d,
                          style: theme.getTextStyle(
                            fontSize: 11,
                            color: theme.textColor,
                          ),
                        ),
                        backgroundColor:
                            theme.buttonColor.withValues(alpha: 0.18),
                        deleteIconColor: theme.secondaryTextColor,
                        side: BorderSide(color: theme.borderColor),
                        onDeleted: () => _alternarDisciplina(d),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 8),
            ],
            Row(
              children: [
                Expanded(
                  child: ThemedTextField(
                    theme: theme,
                    controller: _disciplinaController,
                    label: 'Adicionar disciplina personalizada',
                    onSubmitted: (_) => _adicionarDisciplinaPersonalizada(),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  tooltip: 'Adicionar disciplina',
                  onPressed: _adicionarDisciplinaPersonalizada,
                  icon: Icon(Icons.add_circle_outline, color: theme.textColor),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Titulação acadêmica
            Text(
              'Titulação Acadêmica (exibida no perfil público)',
              style: theme.getTextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: theme.secondaryTextColor,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                color: theme.backgroundColor.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: theme.borderColor.withValues(alpha: 0.6),
                ),
              ),
              child: Column(
                children: EducacaoPerfilCatalogo.titulacoesDisponiveis.map((
                  opcao,
                ) {
                  final ativo = _titulacoes.contains(opcao.chave);
                  return Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${opcao.rotulo} (${opcao.abreviacao})',
                            style: theme.getTextStyle(
                              fontSize: 13,
                              color: theme.textColor,
                            ),
                          ),
                        ),
                        ThemedSwitch(
                          theme: theme,
                          value: ativo,
                          onChanged: (v) {
                            setState(() {
                              if (v) {
                                if (!_titulacoes.contains(opcao.chave)) {
                                  _titulacoes.add(opcao.chave);
                                }
                              } else {
                                _titulacoes.remove(opcao.chave);
                              }
                            });
                            _persistir();
                          },
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
          ],

          const SizedBox(height: 12),
          ThemedTextField(
            theme: theme,
            controller: _registroController,
            label: 'Currículo Lattes, ORCID ou Registro Profissional',
            onChanged: (_) => _persistir(),
          ),
          const SizedBox(height: 14),

          // Diplomas e Certificados em PDF
          Row(
            children: [
              Expanded(
                child: Text(
                  'Diplomas e Certificados (PDF)',
                  style: theme.getTextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: theme.secondaryTextColor,
                  ),
                ),
              ),
              OutlinedButton.icon(
                onPressed: widget.habilitado ? _anexarDiplomaPdf : null,
                style: OutlinedButton.styleFrom(
                  foregroundColor: theme.textColor,
                  side: BorderSide(color: theme.borderColor),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                ),
                icon: const Icon(Icons.picture_as_pdf_outlined, size: 16),
                label: Text(
                  'Anexar PDF',
                  style: theme.getTextStyle(fontSize: 12),
                ),
              ),
            ],
          ),
          if (_diplomas.isNotEmpty) ...[
            const SizedBox(height: 8),
            ...List.generate(_diplomas.length, (index) {
              final caminho = _diplomas[index];
              final nomeArquivo = p.basename(caminho);
              return Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: theme.backgroundColor.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: theme.borderColor.withValues(alpha: 0.6),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.picture_as_pdf_outlined,
                      size: 18,
                      color: theme.buttonColor,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: InkWell(
                        onTap: () => _abrirDiploma(caminho),
                        child: Text(
                          nomeArquivo,
                          style: theme.getTextStyle(
                            fontSize: 12,
                            color: theme.textColor,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    if (widget.habilitado)
                      IconButton(
                        tooltip: 'Remover diploma',
                        icon: Icon(
                          Icons.delete_outline,
                          size: 18,
                          color: theme.dangerColor,
                        ),
                        onPressed: () => _removerDiploma(index),
                      ),
                  ],
                ),
              );
            }),
          ],
        ],
      ),
    );
  }
}

class _BotaoSubcategoria extends StatelessWidget {
  final AppTheme theme;
  final String titulo;
  final String subtitulo;
  final bool selecionado;
  final Widget icone;
  final VoidCallback aoClicar;

  const _BotaoSubcategoria({
    required this.theme,
    required this.titulo,
    required this.subtitulo,
    required this.selecionado,
    required this.icone,
    required this.aoClicar,
  });

  @override
  Widget build(BuildContext context) {
    final corFundo = selecionado
        ? Color.alphaBlend(
            theme.borderColor.withValues(alpha: 0.18),
            theme.cardBackgroundColor,
          )
        : theme.cardBackgroundColor;
    final corTexto = selecionado ? theme.textColor : theme.secondaryTextColor;
    return InkWell(
      onTap: aoClicar,
      borderRadius: BorderRadius.circular(10),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: corFundo,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selecionado ? theme.textColor : Colors.transparent,
            width: 1.5,
          ),
        ),
        child: Row(
          children: [
            icone,
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    titulo,
                    style: theme.getTextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: corTexto,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    subtitulo,
                    style: theme.getTextStyle(
                      fontSize: 10,
                      color: theme.secondaryTextColor,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
