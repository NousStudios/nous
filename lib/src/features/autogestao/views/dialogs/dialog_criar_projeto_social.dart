import 'dart:async';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/autogestao/models/pasta_social.dart';
import 'package:nous/src/features/autogestao/models/servico_publico_item.dart';
import 'package:nous/src/features/autogestao/models/voto_projeto.dart';
import 'package:nous/src/features/autogestao/services/publicacao_entidade_social_helper.dart';
import 'package:nous/src/features/busca/models/projeto_comunitario.dart';
import 'package:nous/src/features/busca/services/projetos_comunitarios_service.dart';
import 'package:nous/src/features/pdv/services/imagem_service.dart';
import 'package:nous/src/features/pdv/views/widgets/loja/seletor_localizacao_mapa_loja_widget.dart';

/// Diálogo completo de criação de Projeto Social / Comunitário:
/// título, foto (opcional), envolvidos, local (opcional), pasta (opcional),
/// descrição (obrigatória), galeria (opcional), documentos (opcional) e orçamento.
class DialogCriarProjetoSocial extends StatefulWidget {
  final AppTheme theme;
  final String criadorCpf;
  final String criadorNome;
  final List<PastaSocial> pastasDisponiveis;
  final String? pastaIdInicial;
  final String? categoriaInicial;
  final String? tituloInicial;
  final String? descricaoInicial;
  final ProjetoComunitario? projetoExistente;

  const DialogCriarProjetoSocial({
    super.key,
    required this.theme,
    required this.criadorCpf,
    required this.criadorNome,
    required this.pastasDisponiveis,
    this.pastaIdInicial,
    this.categoriaInicial,
    this.tituloInicial,
    this.descricaoInicial,
    this.projetoExistente,
  });

  static Future<ProjetoComunitario?> mostrar(
    BuildContext context, {
    required AppTheme theme,
    required String criadorCpf,
    required String criadorNome,
    required List<PastaSocial> pastasDisponiveis,
    String? pastaIdInicial,
    String? categoriaInicial,
    String? tituloInicial,
    String? descricaoInicial,
    ProjetoComunitario? projetoExistente,
  }) {
    return showDialog<ProjetoComunitario>(
      context: context,
      builder: (dialogCtx) => Dialog(
        backgroundColor: theme.cardBackgroundColor,
        insetPadding: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: theme.borderColor),
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 540,
            maxHeight: MediaQuery.sizeOf(dialogCtx).height * 0.90,
          ),
          child: SingleChildScrollView(
            child: DialogCriarProjetoSocial(
              theme: theme,
              criadorCpf: criadorCpf,
              criadorNome: criadorNome,
              pastasDisponiveis: pastasDisponiveis,
              pastaIdInicial: pastaIdInicial,
              categoriaInicial: categoriaInicial,
              tituloInicial: tituloInicial,
              descricaoInicial: descricaoInicial,
              projetoExistente: projetoExistente,
            ),
          ),
        ),
      ),
    );
  }

  @override
  State<DialogCriarProjetoSocial> createState() =>
      _DialogCriarProjetoSocialState();
}

class _DialogCriarProjetoSocialState extends State<DialogCriarProjetoSocial> {
  final TextEditingController _tituloCtrl = TextEditingController();
  final TextEditingController _descricaoCtrl = TextEditingController();
  final TextEditingController _localCtrl = TextEditingController();
  final TextEditingController _orcamentoCtrl = TextEditingController();
  final TextEditingController _envolvidoCtrl = TextEditingController();

  String _caminhoFoto = '';
  String _pastaIdSelecionada = '';
  String _categoria = 'Infraestrutura';
  double? _latitude;
  double? _longitude;
  final List<String> _envolvidosNomes = [];
  final List<String> _galeria = [];
  final List<DocumentoProjeto> _documentos = [];
  String? _erro;
  bool _salvando = false;

  @override
  void initState() {
    super.initState();
    final existente = widget.projetoExistente;
    if (existente != null) {
      _tituloCtrl.text = existente.titulo;
      _descricaoCtrl.text = existente.descricao;
      _localCtrl.text = existente.enderecoResumo;
      if (existente.orcamentoSolicitado > 0) {
        _orcamentoCtrl.text =
            existente.orcamentoSolicitado.toStringAsFixed(2);
      }
      _caminhoFoto = existente.caminhoFoto;
      _pastaIdSelecionada = existente.pastaId;
      _categoria = existente.categoria;
      if (existente.temLocalNoMapa) {
        _latitude = existente.latitude;
        _longitude = existente.longitude;
      }
      _envolvidosNomes.addAll(existente.envolvidosNomes);
      _galeria.addAll(existente.galeria);
      _documentos.addAll(existente.documentos);
      return;
    }
    _pastaIdSelecionada = widget.pastaIdInicial ?? '';
    if (widget.tituloInicial != null &&
        widget.tituloInicial!.trim().isNotEmpty) {
      _tituloCtrl.text = widget.tituloInicial!.trim();
    }
    if (widget.descricaoInicial != null &&
        widget.descricaoInicial!.trim().isNotEmpty) {
      _descricaoCtrl.text = widget.descricaoInicial!.trim();
    }
    if (widget.categoriaInicial != null &&
        widget.categoriaInicial!.trim().isNotEmpty) {
      _categoria = widget.categoriaInicial!.trim();
    }
    if (widget.criadorNome.trim().isNotEmpty) {
      _envolvidosNomes.add(widget.criadorNome.trim());
    }
  }

  @override
  void dispose() {
    _tituloCtrl.dispose();
    _descricaoCtrl.dispose();
    _localCtrl.dispose();
    _orcamentoCtrl.dispose();
    _envolvidoCtrl.dispose();
    super.dispose();
  }

  Future<void> _escolherFotoCapa() async {
    try {
      final xfile = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
      );
      if (xfile == null) return;
      final salva = await ImagemService.salvarImagemLocal(xfile.path);
      if (mounted && salva != null) {
        setState(() => _caminhoFoto = salva);
      }
    } catch (_) {}
  }

  Future<void> _adicionarFotoGaleria() async {
    try {
      final xfile = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
      );
      if (xfile == null) return;
      final salva = await ImagemService.salvarImagemLocal(xfile.path);
      if (mounted && salva != null) {
        setState(() => _galeria.add(salva));
      }
    } catch (_) {}
  }

  Future<void> _adicionarDocumento() async {
    try {
      final file = await openFile();
      if (file == null) return;
      if (mounted) {
        setState(() {
          _documentos.add(
            DocumentoProjeto(nome: file.name, caminho: file.path),
          );
        });
      }
    } catch (_) {}
  }

  void _adicionarEnvolvido() {
    final nome = _envolvidoCtrl.text.trim();
    if (nome.isEmpty) return;
    if (!_envolvidosNomes.contains(nome)) {
      setState(() {
        _envolvidosNomes.add(nome);
        _envolvidoCtrl.clear();
      });
    }
  }

  Future<void> _salvar() async {
    final titulo = _tituloCtrl.text.trim();
    final descricao = _descricaoCtrl.text.trim();
    if (titulo.isEmpty) {
      setState(() => _erro = 'Informe o título do projeto.');
      return;
    }
    if (descricao.isEmpty) {
      setState(() => _erro = 'A descrição do projeto é obrigatória.');
      return;
    }
    if (_salvando) return;
    setState(() {
      _erro = null;
      _salvando = true;
    });

    try {
      final agora = DateTime.now();
      final cpfLimpo = widget.criadorCpf.replaceAll(RegExp(r'\D'), '');
      final orcamento = double.tryParse(
            _orcamentoCtrl.text.trim().replaceAll(',', '.'),
          ) ??
          0.0;

      String pastaNome = '';
      for (final p in widget.pastasDisponiveis) {
        if (p.id == _pastaIdSelecionada) {
          pastaNome = p.nome;
          break;
        }
      }

      final existente = widget.projetoExistente;
      final projeto = existente != null
          ? existente.copyWith(
              titulo: titulo,
              descricao: descricao,
              categoria: _categoria,
              latitude: _latitude ?? 0.0,
              longitude: _longitude ?? 0.0,
              enderecoResumo: _localCtrl.text.trim(),
              caminhoFoto: _caminhoFoto,
              pastaId: _pastaIdSelecionada,
              pastaNome: pastaNome,
              orcamentoSolicitado: orcamento < 0 ? 0.0 : orcamento,
              envolvidosNomes: List<String>.from(_envolvidosNomes),
              galeria: List<String>.from(_galeria),
              documentos: List<DocumentoProjeto>.from(_documentos),
              atualizadoEm: agora,
            )
          : ProjetoComunitario(
              id: 'proj_${agora.millisecondsSinceEpoch}',
              titulo: titulo,
              descricao: descricao,
              categoria: _categoria,
              latitude: _latitude ?? 0.0,
              longitude: _longitude ?? 0.0,
              enderecoResumo: _localCtrl.text.trim(),
              criadorCpf: cpfLimpo,
              criadorNome: widget.criadorNome.trim(),
              status: StatusProjetoComunitario.aberto,
              caminhoFoto: _caminhoFoto,
              pastaId: _pastaIdSelecionada,
              pastaNome: pastaNome,
              orcamentoSolicitado: orcamento < 0 ? 0.0 : orcamento,
              envolvidosCpfs: cpfLimpo.isEmpty ? const [] : [cpfLimpo],
              envolvidosNomes: List<String>.from(_envolvidosNomes),
              galeria: List<String>.from(_galeria),
              documentos: List<DocumentoProjeto>.from(_documentos),
              criadoEm: agora,
              atualizadoEm: agora,
            );

      await ProjetosComunitariosService.salvar(projeto);
      if (widget.projetoExistente == null) {
        unawaited(
          PublicacaoEntidadeSocialHelper.publicarProjetoAutomaticamente(projeto),
        );
      }
      if (mounted) Navigator.of(context).pop(projeto);
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  InputDecoration _inputDec(AppTheme theme, String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: theme.getTextStyle(
        fontSize: 12.5,
        color: theme.secondaryTextColor,
      ),
      filled: true,
      fillColor: theme.backgroundColor.withValues(alpha: 0.45),
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: theme.borderColor),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: theme.borderColor.withValues(alpha: 0.6)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final categorias = [
      'Infraestrutura',
      ...ServicoPublicoItem.catalogo.map((e) => e.titulo),
    ];

    return Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.analytics_outlined, color: theme.textColor),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  widget.projetoExistente != null
                      ? 'Editar Projeto'
                      : 'Criar Novo Projeto',
                  style: theme.getTextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: theme.textColor,
                  ),
                ),
              ),
              IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: Icon(Icons.close, color: theme.secondaryTextColor),
              ),
            ],
          ),
          const SizedBox(height: 10),

          Text(
            'Título do Projeto *',
            style: theme.getTextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: theme.textColor,
            ),
          ),
          const SizedBox(height: 5),
          TextField(
            controller: _tituloCtrl,
            style: theme.getTextStyle(fontSize: 14, color: theme.textColor),
            decoration: _inputDec(
              theme,
              'Ex.: Reforma da iluminação da praça central',
            ),
          ),
          const SizedBox(height: 12),

          Text(
            'Descrição do Problema e da Solução (obrigatório) *',
            style: theme.getTextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: theme.textColor,
            ),
          ),
          const SizedBox(height: 5),
          TextField(
            controller: _descricaoCtrl,
            maxLines: 4,
            style: theme.getTextStyle(fontSize: 13.5, color: theme.textColor),
            decoration: _inputDec(
              theme,
              'Explique o problema, como pretende resolver, etapas e benefícios para a comunidade...',
            ),
          ),
          const SizedBox(height: 12),

          // Área / Categoria + Pasta
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Área / Serviço',
                      style: theme.getTextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: theme.textColor,
                      ),
                    ),
                    const SizedBox(height: 5),
                    DropdownButtonFormField<String>(
                      initialValue: categorias.contains(_categoria)
                          ? _categoria
                          : categorias.first,
                      isExpanded: true,
                      dropdownColor: theme.cardBackgroundColor,
                      style: theme.getTextStyle(
                        fontSize: 13,
                        color: theme.textColor,
                      ),
                      decoration: _inputDec(theme, ''),
                      items: categorias
                          .map(
                            (c) => DropdownMenuItem(
                              value: c,
                              child: Text(
                                c,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _categoria = v);
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Pasta (opcional)',
                      style: theme.getTextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: theme.textColor,
                      ),
                    ),
                    const SizedBox(height: 5),
                    DropdownButtonFormField<String>(
                      initialValue: widget.pastasDisponiveis.any(
                        (p) => p.id == _pastaIdSelecionada,
                      )
                          ? _pastaIdSelecionada
                          : '',
                      isExpanded: true,
                      dropdownColor: theme.cardBackgroundColor,
                      style: theme.getTextStyle(
                        fontSize: 13,
                        color: theme.textColor,
                      ),
                      decoration: _inputDec(theme, ''),
                      items: [
                        const DropdownMenuItem(
                          value: '',
                          child: Text('Sem pasta vinculada'),
                        ),
                        ...widget.pastasDisponiveis.map(
                          (p) => DropdownMenuItem(
                            value: p.id,
                            child: Text(
                              p.nome,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ],
                      onChanged: (v) {
                        setState(() => _pastaIdSelecionada = v ?? '');
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Orçamento Solicitado com centralidade visual
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 320),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Text(
                    'Orçamento Solicitado (R\$)',
                    textAlign: TextAlign.center,
                    style: theme.getTextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: theme.textColor,
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _orcamentoCtrl,
                    textAlign: TextAlign.center,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    style: theme.getTextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: theme.textColor,
                    ),
                    decoration: _inputDec(theme, '0,00').copyWith(
                      prefixText: 'R\$ ',
                      prefixStyle: theme.getTextStyle(
                        fontSize: 15,
                        color: theme.secondaryTextColor,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Local (opcional) com mapa retangular igual ao da loja
          Text(
            'Local do Projeto (opcional)',
            style: theme.getTextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: theme.textColor,
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _localCtrl,
            onChanged: (_) => setState(() {}),
            style: theme.getTextStyle(fontSize: 13.5, color: theme.textColor),
            decoration: _inputDec(theme, 'Rua, bairro ou referência'),
          ),
          const SizedBox(height: 8),
          SeletorLocalizacaoMapaLojaWidget(
            theme: theme,
            latitude: _latitude,
            longitude: _longitude,
            logoLoja: _caminhoFoto,
            nomeLoja: _tituloCtrl.text.trim().isEmpty
                ? 'Projeto'
                : _tituloCtrl.text.trim(),
            enderecoConsulta: _localCtrl.text.trim(),
            onCoordenadaAlterada: (lat, lng) {
              setState(() {
                _latitude = lat;
                _longitude = lng;
              });
            },
          ),
          const SizedBox(height: 12),

          // Lista de envolvidos
          Text(
            'Envolvidos no Projeto',
            style: theme.getTextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: theme.textColor,
            ),
          ),
          const SizedBox(height: 5),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _envolvidoCtrl,
                  onSubmitted: (_) => _adicionarEnvolvido(),
                  style: theme.getTextStyle(
                    fontSize: 13,
                    color: theme.textColor,
                  ),
                  decoration: _inputDec(
                    theme,
                    'Nome de um participante ou colaborador',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                onPressed: _adicionarEnvolvido,
                tooltip: 'Adicionar envolvido',
                icon: Icon(Icons.person_add_outlined, color: theme.textColor),
              ),
            ],
          ),
          if (_envolvidosNomes.isNotEmpty) ...[
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: _envolvidosNomes.map((nome) {
                return Chip(
                  label: Text(
                    nome,
                    style: theme.getTextStyle(
                      fontSize: 11.5,
                      color: theme.textColor,
                    ),
                  ),
                  backgroundColor: theme.backgroundColor.withValues(alpha: 0.4),
                  side: BorderSide(color: theme.borderColor),
                  deleteIconColor: theme.secondaryTextColor,
                  onDeleted: () {
                    setState(() => _envolvidosNomes.remove(nome));
                  },
                );
              }).toList(),
            ),
          ],
          const SizedBox(height: 12),

          // Anexos opcionais: Foto capa, Galeria, Documentos
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: _escolherFotoCapa,
                style: OutlinedButton.styleFrom(
                  foregroundColor: theme.textColor,
                  side: BorderSide(color: theme.borderColor),
                ),
                icon: const Icon(Icons.photo_camera_outlined, size: 16),
                label: Text(
                  _caminhoFoto.isEmpty ? 'Foto de Capa' : 'Capa Anexada ✓',
                  style: theme.getTextStyle(
                    fontSize: 12,
                    color: theme.textColor,
                  ),
                ),
              ),
              OutlinedButton.icon(
                onPressed: _adicionarFotoGaleria,
                style: OutlinedButton.styleFrom(
                  foregroundColor: theme.textColor,
                  side: BorderSide(color: theme.borderColor),
                ),
                icon: const Icon(Icons.collections_outlined, size: 16),
                label: Text(
                  _galeria.isEmpty
                      ? 'Galeria'
                      : 'Galeria (${_galeria.length})',
                  style: theme.getTextStyle(
                    fontSize: 12,
                    color: theme.textColor,
                  ),
                ),
              ),
              OutlinedButton.icon(
                onPressed: _adicionarDocumento,
                style: OutlinedButton.styleFrom(
                  foregroundColor: theme.textColor,
                  side: BorderSide(color: theme.borderColor),
                ),
                icon: const Icon(Icons.attach_file, size: 16),
                label: Text(
                  _documentos.isEmpty
                      ? 'Documentos'
                      : 'Documentos (${_documentos.length})',
                  style: theme.getTextStyle(
                    fontSize: 12,
                    color: theme.textColor,
                  ),
                ),
              ),
            ],
          ),

          if (_erro != null) ...[
            const SizedBox(height: 10),
            Text(
              _erro!,
              style: theme.getTextStyle(
                fontSize: 12,
                color: theme.dangerColor,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],

          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: _salvando ? null : () => Navigator.of(context).pop(),
                child: Text(
                  'Cancelar',
                  style: theme.getTextStyle(color: theme.secondaryTextColor),
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                onPressed: _salvando ? null : _salvar,
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.buttonColor,
                  foregroundColor: theme.buttonTextColor,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: Text(
                  _salvando
                      ? 'Salvando...'
                      : (widget.projetoExistente != null
                          ? 'Salvar'
                          : 'Publicar Projeto'),
                  style: theme.getTextStyle(
                    fontWeight: FontWeight.bold,
                    color: theme.buttonTextColor,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
