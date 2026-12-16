import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/timeline/services/leitor_pdf_rsvp_service.dart';

/// Leitor e gerador de prévia visual de PDFs nativo do Nous (via `printing`).
/// - No feed (`modoFeedPreview: true`), exibe a primeira página do PDF e abre a
///   janela da publicação ao tocar.
/// - Na janela da publicação (`modoFeedPreview: false`), renderiza todas as páginas
///   e alterna entre rolagem de publicações (layout normal) e rolagem das páginas
///   do PDF (modo Full Screen).
class LeitorPdfNousWidget extends StatefulWidget {
  final AppTheme theme;
  final String caminhoArquivo;
  final String nomeArquivo;
  final int tamanhoBytes;
  final bool modoFeedPreview;
  final bool modoFullScreen;
  final VoidCallback? onAbrirPublicacao;
  final ValueChanged<bool>? onAlternarFullScreen;

  const LeitorPdfNousWidget({
    super.key,
    required this.theme,
    required this.caminhoArquivo,
    this.nomeArquivo = '',
    this.tamanhoBytes = 0,
    this.modoFeedPreview = false,
    this.modoFullScreen = false,
    this.onAbrirPublicacao,
    this.onAlternarFullScreen,
  });

  @override
  State<LeitorPdfNousWidget> createState() => _LeitorPdfNousWidgetState();
}

class _LeitorPdfNousWidgetState extends State<LeitorPdfNousWidget> {
  static const int _tamanhoLote = 5;
  static const int _maxDocsEmCache = 3;
  static final Map<String, Uint8List> _cacheCapa = {};
  static final Map<String, List<Uint8List>> _cachePaginas = {};
  static final Map<String, int> _cacheTotalPaginas = {};

  final ScrollController _scrollCtrl = ScrollController();
  List<Uint8List> _paginas = [];
  Uint8List? _bytesPdf;
  Uint8List? _capa;
  int _totalPaginas = 0;
  bool _carregando = true;
  bool _carregandoMais = false;
  bool _erro = false;

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_onScroll);
    _carregarPdf(notificarInicio: false);
  }

  @override
  void didUpdateWidget(covariant LeitorPdfNousWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.caminhoArquivo != widget.caminhoArquivo ||
        oldWidget.modoFeedPreview != widget.modoFeedPreview) {
      _bytesPdf = null;
      _totalPaginas = 0;
      _paginas = [];
      _carregarPdf(notificarInicio: false);
    }
  }

  @override
  void dispose() {
    _scrollCtrl.removeListener(_onScroll);
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!widget.modoFullScreen || _carregandoMais || _carregando) return;
    if (_totalPaginas > 0 && _paginas.length >= _totalPaginas) return;
    if (!_scrollCtrl.hasClients) return;
    final pos = _scrollCtrl.position;
    if (pos.pixels >= pos.maxScrollExtent - 320) {
      _carregarProximoLote();
    }
  }

  void _salvarCachePaginas(String path, List<Uint8List> lista) {
    if (_cachePaginas.length >= _maxDocsEmCache &&
        !_cachePaginas.containsKey(path)) {
      _cachePaginas.remove(_cachePaginas.keys.first);
    }
    _cachePaginas[path] = List<Uint8List>.from(lista);
  }

  Future<void> _carregarPdf({bool notificarInicio = true}) async {
    final path = widget.caminhoArquivo;
    if (widget.modoFeedPreview) {
      final cache = _cacheCapa[path];
      if (cache != null) {
        if (notificarInicio && mounted) {
          setState(() {
            _capa = cache;
            _carregando = false;
            _erro = false;
          });
        } else {
          _capa = cache;
          _carregando = false;
          _erro = false;
        }
        return;
      }
    } else {
      final cacheTodas = _cachePaginas[path];
      if (cacheTodas != null && cacheTodas.isNotEmpty) {
        final totalCache = _cacheTotalPaginas[path] ?? cacheTodas.length;
        if (notificarInicio && mounted) {
          setState(() {
            _paginas = List<Uint8List>.from(cacheTodas);
            _totalPaginas = totalCache;
            _carregando = false;
            _erro = false;
          });
        } else {
          _paginas = List<Uint8List>.from(cacheTodas);
          _totalPaginas = totalCache;
          _carregando = false;
          _erro = false;
        }
        return;
      }
    }

    if (notificarInicio && mounted) {
      setState(() {
        _carregando = true;
        _erro = false;
      });
    } else {
      _carregando = true;
      _erro = false;
    }

    try {
      final file = File(path);
      if (!await file.exists()) {
        if (mounted) setState(() => _erro = true);
        return;
      }
      final bytes = await file.readAsBytes();
      _bytesPdf = bytes;

      if (widget.modoFeedPreview) {
        await for (final page in Printing.raster(bytes, pages: const [0], dpi: 140)) {
          final png = await page.toPng();
          _cacheCapa[path] = png;
          if (mounted) {
            setState(() {
              _capa = png;
              _carregando = false;
            });
          }
          break;
        }
        if (mounted && _capa == null) {
          setState(() => _carregando = false);
        }
        return;
      }

      final total = await LeitorPdfRsvpService.contarPaginasArquivo(path);
      if (!mounted) return;
      _totalPaginas = total;
      if (total > 0) _cacheTotalPaginas[path] = total;

      await _carregarProximoLote(inicial: true);
    } catch (_) {
      if (mounted) {
        setState(() {
          _carregando = false;
          _carregandoMais = false;
          _erro = true;
        });
      }
    }
  }

  Future<void> _carregarProximoLote({bool inicial = false}) async {
    if (_carregandoMais) return;
    final path = widget.caminhoArquivo;
    var bytes = _bytesPdf;
    if (bytes == null) {
      final file = File(path);
      if (!await file.exists()) return;
      bytes = await file.readAsBytes();
      _bytesPdf = bytes;
    }

    final inicio = _paginas.length;
    if (_totalPaginas > 0 && inicio >= _totalPaginas) return;

    final fimExclusivo = _totalPaginas > 0
        ? (inicio + _tamanhoLote).clamp(0, _totalPaginas)
        : inicio + _tamanhoLote;
    final indices = [for (var i = inicio; i < fimExclusivo; i++) i];
    if (indices.isEmpty) return;

    if (!inicial && mounted) {
      setState(() => _carregandoMais = true);
    } else {
      _carregandoMais = true;
    }

    try {
      final lista = List<Uint8List>.from(_paginas);
      var adicionou = 0;
      await for (final page in Printing.raster(
        bytes,
        pages: indices,
        dpi: 140,
      )) {
        final png = await page.toPng();
        lista.add(png);
        adicionou++;
        if (mounted) {
          setState(() {
            _paginas = List<Uint8List>.from(lista);
            _carregando = false;
          });
        }
      }
      if (adicionou < indices.length && _totalPaginas == 0) {
        _totalPaginas = lista.length;
      }
      if (lista.isNotEmpty) {
        _salvarCachePaginas(path, lista);
        _cacheCapa[path] ??= lista.first;
      }
    } catch (_) {
      if (inicial && mounted && _paginas.isEmpty) {
        setState(() => _erro = true);
      }
    } finally {
      if (mounted) {
        setState(() {
          _carregando = false;
          _carregandoMais = false;
        });
      }
    }
  }

  String _formatarTamanho(int bytes) {
    if (bytes <= 0) return '';
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final tam = _formatarTamanho(widget.tamanhoBytes);

    if (widget.modoFeedPreview) {
      return GestureDetector(
        onTap: widget.onAbrirPublicacao,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: theme.backgroundColor.withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: theme.borderColor.withValues(alpha: 0.6),
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_capa != null)
                Flexible(
                  child: Container(
                    color: const Color(0xFFF7F7F7),
                    alignment: Alignment.center,
                    child: Image.memory(
                      _capa!,
                      fit: BoxFit.contain,
                    ),
                  ),
                )
              else if (_carregando)
                SizedBox(
                  height: 150,
                  child: Center(
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: theme.buttonColor,
                    ),
                  ),
                )
              else
                SizedBox(
                  height: 110,
                  child: Center(
                    child: Icon(
                      Icons.picture_as_pdf_outlined,
                      size: 40,
                      color: theme.buttonColor,
                    ),
                  ),
                ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: theme.cardBackgroundColor.withValues(alpha: 0.9),
                  border: Border(
                    top: BorderSide(
                      color: theme.borderColor.withValues(alpha: 0.35),
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.picture_as_pdf_rounded,
                      size: 18,
                      color: theme.buttonColor,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        widget.nomeArquivo.isNotEmpty
                            ? widget.nomeArquivo
                            : 'Documento PDF',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.getTextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: theme.textColor,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      tam.isNotEmpty ? 'PDF • $tam' : 'PDF',
                      style: theme.getTextStyle(
                        fontSize: 11,
                        color: theme.secondaryTextColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    // Modo Leitor Completo (dentro da tela da Publicação)
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Container(
        color: theme.backgroundColor.withValues(alpha: 0.8),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (_erro)
              Center(
                child: Text(
                  'Não foi possível renderizar este PDF.',
                  style: theme.getTextStyle(
                    fontSize: 13,
                    color: theme.secondaryTextColor,
                  ),
                ),
              )
            else if (_paginas.isEmpty && _carregando)
              Center(
                child: CircularProgressIndicator(color: theme.buttonColor),
              )
            else
              Scrollbar(
                controller: _scrollCtrl,
                thumbVisibility: widget.modoFullScreen,
                child: ListView.separated(
                  controller: _scrollCtrl,
                  physics: widget.modoFullScreen
                      ? const BouncingScrollPhysics()
                      : const NeverScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(10, 44, 10, 14),
                  itemCount: _paginas.length +
                      (_totalPaginas > _paginas.length ? 1 : 0),
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (_, idx) {
                    if (idx >= _paginas.length) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: _carregandoMais
                              ? CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: theme.buttonColor,
                                )
                              : OutlinedButton.icon(
                                  onPressed: _carregarProximoLote,
                                  icon: Icon(
                                    Icons.expand_more,
                                    color: theme.textColor,
                                    size: 18,
                                  ),
                                  label: Text(
                                    'Carregar mais páginas (${_paginas.length} de $_totalPaginas)',
                                    style: theme.getTextStyle(
                                      fontSize: 12.5,
                                      color: theme.textColor,
                                    ),
                                  ),
                                ),
                        ),
                      );
                    }
                    return Center(
                      child: InteractiveViewer(
                        panEnabled: widget.modoFullScreen,
                        scaleEnabled: widget.modoFullScreen,
                        minScale: 1.0,
                        maxScale: 3.0,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: Container(
                            color: const Color(0xFFF7F7F7),
                            child: Image.memory(
                              _paginas[idx],
                              fit: BoxFit.contain,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),

            // Barra flutuante superior: contador de páginas + botão Full Screen
            Positioned(
              top: 8,
              left: 10,
              right: 10,
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: theme.cardBackgroundColor.withValues(alpha: 0.88),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: theme.borderColor.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Text(
                      _paginas.isEmpty
                          ? 'Carregando PDF...'
                          : _totalPaginas > _paginas.length
                          ? '${_paginas.length} de $_totalPaginas páginas${widget.modoFullScreen ? ' • Role para ler' : ''}'
                          : '${_paginas.length} ${_paginas.length == 1 ? 'página' : 'páginas'}${widget.modoFullScreen ? ' • Role para ler' : ''}',
                      style: theme.getTextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: theme.textColor,
                      ),
                    ),
                  ),
                  const Spacer(),
                  if (widget.onAlternarFullScreen != null)
                    IconButton(
                      tooltip: widget.modoFullScreen
                          ? 'Sair da tela cheia'
                          : 'Ler em tela cheia',
                      style: IconButton.styleFrom(
                        backgroundColor:
                            theme.cardBackgroundColor.withValues(alpha: 0.88),
                      ),
                      icon: Icon(
                        widget.modoFullScreen
                            ? Icons.fullscreen_exit_rounded
                            : Icons.fullscreen_rounded,
                        size: 20,
                        color: theme.textColor,
                      ),
                      onPressed: () =>
                          widget.onAlternarFullScreen!(!widget.modoFullScreen),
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
