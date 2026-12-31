import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/estado_vazio_container.dart';
import 'package:nous/src/features/pdv/models/mapa_arquitetural.dart';
import 'package:nous/src/features/pdv/services/mapa_arquitetural_service.dart';
import 'package:nous/src/features/pdv/views/widgets/mapa_arquitetural/mapa_ficha_arquivo_widget.dart';
import 'package:nous/src/features/pdv/views/widgets/mapa_arquitetural/mapa_grafo_visual_widget.dart';
import 'package:nous/src/features/pdv/views/widgets/mapa_arquitetural/mapa_lista_arquivos_widget.dart';
import 'package:nous/src/features/pdv/views/widgets/mapa_arquitetural/mapa_lista_modulos_widget.dart';
import 'package:nous/src/features/pdv/views/widgets/mapa_arquitetural/mapa_resumo_topo_widget.dart';
import 'package:url_launcher/url_launcher.dart';

/// Tela nativa do Mapa Arquitetural do SuperApp Nous.
/// Carrega `assets/mapa/mapa_arquitetural.json` (100% offline, leve e
/// atualizado pelo script `atualizar_mapa.ps1` junto com o site).
class MapaArquiteturalView extends StatefulWidget {
  final AppTheme theme;

  const MapaArquiteturalView({
    super.key,
    required this.theme,
  });

  @override
  State<MapaArquiteturalView> createState() => _MapaArquiteturalViewState();
}

class _MapaArquiteturalViewState extends State<MapaArquiteturalView> {
  final TextEditingController _buscaController = TextEditingController();
  late Future<MapaArquiteturalDados> _futuroDados;

  String _termoBusca = '';
  bool _mostrarMapaVisual = true;
  MapaArquiteturalModulo? _moduloSelecionado;
  MapaArquiteturalArquivo? _arquivoSelecionado;
  String? _camadaSelecionada;

  @override
  void initState() {
    super.initState();
    _futuroDados = MapaArquiteturalService.carregar();
  }

  @override
  void dispose() {
    _buscaController.dispose();
    super.dispose();
  }

  void _voltarParaEcossistema() {
    setState(() {
      _moduloSelecionado = null;
      _arquivoSelecionado = null;
      _camadaSelecionada = null;
    });
  }

  void _selecionarModulo(MapaArquiteturalModulo mod) {
    setState(() {
      _moduloSelecionado = mod;
      _camadaSelecionada = null;
      _arquivoSelecionado = null;
    });
  }

  void _abrirArquivo(
    MapaArquiteturalDados dados,
    MapaArquiteturalArquivo arq,
  ) {
    setState(() {
      _arquivoSelecionado = arq;
      _moduloSelecionado = dados.modulosPorId[arq.mod];
    });
  }

  Future<void> _abrirNoSite() async {
    final uri = Uri.parse(MapaArquiteturalService.urlMapaSite);
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    return Scaffold(
      backgroundColor: theme.backgroundColor,
      appBar: AppBar(
        backgroundColor: theme.backgroundColor,
        surfaceTintColor: Colors.transparent,
        iconTheme: IconThemeData(color: theme.textColor),
        title: Text(
          'Mapa Arquitetural',
          style: theme.getTextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: theme.textColor,
          ),
        ),
        actions: [
          IconButton(
            tooltip: _mostrarMapaVisual
                ? 'Ocultar esquema visual'
                : 'Mostrar esquema visual',
            onPressed: () {
              setState(() {
                _mostrarMapaVisual = !_mostrarMapaVisual;
              });
            },
            icon: Icon(
              _mostrarMapaVisual
                  ? Icons.hub_rounded
                  : Icons.hub_outlined,
              color: _mostrarMapaVisual
                  ? theme.textColor
                  : theme.secondaryTextColor,
              size: 20,
            ),
          ),
          IconButton(
            tooltip: 'Abrir mapa visual no site',
            onPressed: _abrirNoSite,
            icon: Icon(
              Icons.open_in_new_rounded,
              color: theme.secondaryTextColor,
              size: 20,
            ),
          ),
        ],
      ),
      body: FutureBuilder<MapaArquiteturalDados>(
        future: _futuroDados,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return Center(
              child: CircularProgressIndicator(color: theme.textColor),
            );
          }
          if (snapshot.hasError || !snapshot.hasData) {
            return Padding(
              padding: const EdgeInsets.all(20),
              child: EstadoVazioContainer(
                theme: theme,
                mensagem:
                    'Não foi possível carregar o mapa arquitetural nesta versão.',
              ),
            );
          }

          final dados = snapshot.data!;
          final largura = MediaQuery.sizeOf(context).width;
          final ehDesktop = largura >= 960;

          return SafeArea(
            child: ehDesktop
                ? _buildLayoutDesktop(theme, dados)
                : _buildLayoutCompacto(theme, dados),
          );
        },
      ),
    );
  }

  Widget _buildBarraBusca(AppTheme theme) {
    return TextField(
      controller: _buscaController,
      style: theme.getTextStyle(fontSize: 13, color: theme.textColor),
      onChanged: (valor) {
        setState(() {
          _termoBusca = valor;
          _camadaSelecionada = null;
        });
      },
      decoration: InputDecoration(
        hintText: 'Buscar arquivo, módulo, tabela ou função...',
        hintStyle: theme.getTextStyle(
          fontSize: 13,
          color: theme.secondaryTextColor,
        ),
        prefixIcon: Icon(
          Icons.search_rounded,
          color: theme.secondaryTextColor,
          size: 20,
        ),
        suffixIcon: _termoBusca.isNotEmpty
            ? IconButton(
                onPressed: () {
                  _buscaController.clear();
                  setState(() {
                    _termoBusca = '';
                  });
                },
                icon: Icon(
                  Icons.close_rounded,
                  color: theme.secondaryTextColor,
                  size: 18,
                ),
              )
            : null,
        filled: true,
        fillColor: theme.cardBackgroundColor.withValues(alpha: 0.55),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(
            color: theme.borderColor.withValues(alpha: 0.6),
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(
            color: theme.borderColor.withValues(alpha: 0.6),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: theme.textColor),
        ),
      ),
    );
  }

  Widget _buildBreadcrumb(AppTheme theme) {
    final partes = <Widget>[
      _itemBreadcrumb(
        theme: theme,
        texto: 'Ecossistema',
        ativo: _moduloSelecionado == null && _arquivoSelecionado == null,
        onTap: _voltarParaEcossistema,
      ),
    ];

    if (_moduloSelecionado != null) {
      partes.add(_separadorBreadcrumb(theme));
      partes.add(
        _itemBreadcrumb(
          theme: theme,
          texto: _moduloSelecionado!.label.isNotEmpty
              ? _moduloSelecionado!.label
              : _moduloSelecionado!.name,
          ativo: _arquivoSelecionado == null,
          onTap: () {
            setState(() {
              _arquivoSelecionado = null;
            });
          },
        ),
      );
    }

    if (_arquivoSelecionado != null) {
      partes.add(_separadorBreadcrumb(theme));
      partes.add(
        _itemBreadcrumb(
          theme: theme,
          texto: _arquivoSelecionado!.file,
          ativo: true,
          onTap: () {},
        ),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: partes),
    );
  }

  Widget _itemBreadcrumb({
    required AppTheme theme,
    required String texto,
    required bool ativo,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: ativo ? null : onTap,
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Text(
          texto,
          style: theme.getTextStyle(
            fontSize: 12,
            fontWeight: ativo ? FontWeight.bold : FontWeight.w500,
            color: ativo ? theme.textColor : theme.secondaryTextColor,
          ),
        ),
      ),
    );
  }

  Widget _separadorBreadcrumb(AppTheme theme) {
    return Icon(
      Icons.chevron_right_rounded,
      size: 16,
      color: theme.secondaryTextColor.withValues(alpha: 0.7),
    );
  }

  Widget _buildConteudoListaEsquerda(
    AppTheme theme,
    MapaArquiteturalDados dados,
  ) {
    final buscando = _termoBusca.trim().isNotEmpty;
    if (buscando) {
      final resultados = MapaArquiteturalService.buscarArquivos(
        dados,
        _termoBusca,
      );
      return MapaListaArquivosWidget(
        theme: theme,
        arquivos: resultados,
        camadaSelecionada: _camadaSelecionada,
        arquivoSelecionadoId: _arquivoSelecionado?.id,
        mostrarModuloNoSubtitulo: true,
        onSelecionarCamada: (c) => setState(() => _camadaSelecionada = c),
        onSelecionarArquivo: (arq) => _abrirArquivo(dados, arq),
      );
    }

    if (_moduloSelecionado != null) {
      final arquivos =
          dados.arquivosPorModulo[_moduloSelecionado!.id] ?? const [];
      return MapaListaArquivosWidget(
        theme: theme,
        arquivos: arquivos,
        camadaSelecionada: _camadaSelecionada,
        arquivoSelecionadoId: _arquivoSelecionado?.id,
        onSelecionarCamada: (c) => setState(() => _camadaSelecionada = c),
        onSelecionarArquivo: (arq) => _abrirArquivo(dados, arq),
      );
    }

    return MapaListaModulosWidget(
      theme: theme,
      modulos: dados.modulos,
      moduloSelecionadoId: _moduloSelecionado?.id,
      onSelecionarModulo: _selecionarModulo,
    );
  }

  Widget _buildBlocoMapaVisual(
    AppTheme theme,
    MapaArquiteturalDados dados, {
    required double altura,
  }) {
    if (!_mostrarMapaVisual || _termoBusca.trim().isNotEmpty) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: MapaGrafoVisualWidget(
        theme: theme,
        dados: dados,
        altura: altura,
        moduloSelecionado: _moduloSelecionado,
        arquivoSelecionado: _arquivoSelecionado,
        camadaSelecionada: _camadaSelecionada,
        onSelecionarModulo: _selecionarModulo,
        onSelecionarArquivo: (arq) => _abrirArquivo(dados, arq),
        onVoltarEcossistema: _voltarParaEcossistema,
      ),
    );
  }

  Widget _buildLayoutDesktop(AppTheme theme, MapaArquiteturalDados dados) {
    final buscando = _termoBusca.trim().isNotEmpty;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MapaResumoTopoWidget(theme: theme, meta: dados.meta),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: _buildBreadcrumb(theme)),
              const SizedBox(width: 12),
              SizedBox(width: 320, child: _buildBarraBusca(theme)),
            ],
          ),
          const SizedBox(height: 10),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Palco principal do mapa (amplo, sem scroll em volta e sem cortar ao arrastar)
                if (_mostrarMapaVisual && !buscando) ...[
                  Expanded(
                    child: MapaGrafoVisualWidget(
                      theme: theme,
                      dados: dados,
                      moduloSelecionado: _moduloSelecionado,
                      arquivoSelecionado: _arquivoSelecionado,
                      camadaSelecionada: _camadaSelecionada,
                      onSelecionarModulo: _selecionarModulo,
                      onSelecionarArquivo: (arq) => _abrirArquivo(dados, arq),
                      onVoltarEcossistema: _voltarParaEcossistema,
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                // Inspetor lateral (ou lista cheia quando o mapa está oculto ou em busca)
                if (!_mostrarMapaVisual || buscando)
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.only(right: 4),
                      child: _buildConteudoListaEsquerda(theme, dados),
                    ),
                  )
                else
                  SizedBox(
                    width: 370,
                    child: Container(
                      decoration: BoxDecoration(
                        color: theme.cardBackgroundColor.withValues(alpha: 0.32),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: theme.borderColor.withValues(alpha: 0.45),
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(14),
                        child: _arquivoSelecionado != null
                            ? MapaFichaArquivoWidget(
                                theme: theme,
                                dados: dados,
                                arquivo: _arquivoSelecionado!,
                                onAbrirArquivo: (arq) =>
                                    _abrirArquivo(dados, arq),
                              )
                            : _buildConteudoListaEsquerda(theme, dados),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLayoutCompacto(AppTheme theme, MapaArquiteturalDados dados) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_arquivoSelecionado == null) ...[
            MapaResumoTopoWidget(theme: theme, meta: dados.meta),
            const SizedBox(height: 12),
            _buildBarraBusca(theme),
            const SizedBox(height: 10),
          ],
          _buildBreadcrumb(theme),
          const SizedBox(height: 10),
          if (_arquivoSelecionado != null)
            MapaFichaArquivoWidget(
              theme: theme,
              dados: dados,
              arquivo: _arquivoSelecionado!,
              onAbrirArquivo: (arq) => _abrirArquivo(dados, arq),
            )
          else ...[
            _buildBlocoMapaVisual(theme, dados, altura: 310),
            _buildConteudoListaEsquerda(theme, dados),
          ],
        ],
      ),
    );
  }
}
