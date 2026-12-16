import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/custom_app_bar.dart';
import 'package:nous/src/core/widgets/leitor_pdf_nous_widget.dart';
import 'package:nous/src/features/timeline/services/leitor_pdf_rsvp_service.dart';
import 'package:nous/src/features/timeline/views/player_universal/widgets/barra_modo_leitura_pdf_widget.dart';

/// Leitor inovador de PDF em modo RSVP (Palavra por Segundo - PPS) do Player Universal Nous.
/// Exibe uma única palavra centralizada com controles ergonômicos ao redor (voltar, avançar,
/// ritmo PPS, pausa natural em pontuação, foco óptico e retomada automática) — responsivo
/// para celular e computador (com atalhos de teclado no desktop).
class LeitorPdfRsvpView extends StatefulWidget {
  final AppTheme theme;
  final String titulo;
  final String autor;
  final String caminhoArquivo;
  final String chaveProgresso;
  final bool iniciarModoTradicional;

  const LeitorPdfRsvpView({
    super.key,
    required this.theme,
    required this.titulo,
    this.autor = '',
    required this.caminhoArquivo,
    required this.chaveProgresso,
    this.iniciarModoTradicional = false,
  });

  static Future<void> abrir(
    BuildContext context, {
    required AppTheme theme,
    required String titulo,
    String autor = '',
    required String caminhoArquivo,
    String? chaveProgresso,
    bool iniciarModoTradicional = false,
  }) {
    return Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => LeitorPdfRsvpView(
          theme: theme,
          titulo: titulo,
          autor: autor,
          caminhoArquivo: caminhoArquivo,
          chaveProgresso: chaveProgresso ?? caminhoArquivo,
          iniciarModoTradicional: iniciarModoTradicional,
        ),
      ),
    );
  }

  @override
  State<LeitorPdfRsvpView> createState() => _LeitorPdfRsvpViewState();
}

class _LeitorPdfRsvpViewState extends State<LeitorPdfRsvpView> {
  static const List<double> _presetsPps = [1.5, 3.0, 5.0, 8.0, 12.0];

  bool _carregando = true;
  String? _erro;
  DocumentoPdfRsvp _documento =
      const DocumentoPdfRsvp(palavras: [], totalPaginas: 0);

  int _indiceAtual = 0;
  double _pps = 3.0;
  double _tamanhoFonte = 42.0;
  bool _reproduzindo = false;
  bool _destacarFoco = true;
  bool _pausaPontuacao = true;
  late bool _modoTradicional;

  Timer? _timer;
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _modoTradicional = widget.iniciarModoTradicional;
    _carregarDocumento();
  }

  void _alternarModoTradicional(bool tradicional) {
    if (_modoTradicional == tradicional) return;
    if (tradicional && _reproduzindo) {
      _pausar();
    }
    setState(() => _modoTradicional = tradicional);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _salvarProgressoAtual();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _carregarDocumento() async {
    try {
      final doc = await LeitorPdfRsvpService.extrairDoArquivo(
        widget.caminhoArquivo,
      );
      if (!mounted) return;
      if (!doc.possuiTexto) {
        setState(() {
          _carregando = false;
          _erro =
              'Este PDF não possui camada de texto extraível (documento escaneado ou vazio).';
        });
        return;
      }
      final prog = await LeitorPdfRsvpService.carregarProgresso(
        widget.chaveProgresso,
      );
      if (!mounted) return;
      setState(() {
        _documento = doc;
        _indiceAtual = prog.indicePalavra.clamp(0, doc.palavras.length - 1);
        _pps = prog.pps;
        _carregando = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _carregando = false;
        _erro = 'Não foi possível ler este PDF: $e';
      });
    }
  }

  void _salvarProgressoAtual() {
    if (!_documento.possuiTexto) return;
    LeitorPdfRsvpService.salvarProgresso(
      widget.chaveProgresso,
      indicePalavra: _indiceAtual,
      pps: _pps,
    );
  }

  void _alternarReproducao() {
    if (!_documento.possuiTexto) return;
    if (_reproduzindo) {
      _pausar();
    } else {
      if (_indiceAtual >= _documento.palavras.length - 1) {
        setState(() => _indiceAtual = 0);
      }
      setState(() => _reproduzindo = true);
      _agendarProximaPalavra();
    }
  }

  void _pausar() {
    _timer?.cancel();
    _timer = null;
    if (mounted) {
      setState(() => _reproduzindo = false);
    }
    _salvarProgressoAtual();
  }

  void _agendarProximaPalavra() {
    _timer?.cancel();
    if (!_reproduzindo || !_documento.possuiTexto) return;
    final atual = _documento.palavras[_indiceAtual];
    final duracao = LeitorPdfRsvpService.calcularDuracaoPalavra(
      atual,
      pps: _pps,
      pausaPontuacao: _pausaPontuacao,
    );
    _timer = Timer(duracao, () {
      if (!mounted || !_reproduzindo) return;
      if (_indiceAtual < _documento.palavras.length - 1) {
        setState(() => _indiceAtual++);
        if (_indiceAtual % 25 == 0) _salvarProgressoAtual();
        _agendarProximaPalavra();
      } else {
        _pausar();
      }
    });
  }

  void _mover(int delta) {
    if (!_documento.possuiTexto) return;
    final novo = (_indiceAtual + delta).clamp(
      0,
      _documento.palavras.length - 1,
    );
    setState(() => _indiceAtual = novo);
    if (_reproduzindo) {
      _agendarProximaPalavra();
    } else {
      _salvarProgressoAtual();
    }
  }

  void _alterarPps(double novoPps) {
    final ajustado = (novoPps * 2).round() / 2.0;
    setState(() => _pps = ajustado.clamp(0.5, 15.0));
    _salvarProgressoAtual();
    if (_reproduzindo) _agendarProximaPalavra();
  }

  String _formatarTempoRestante() {
    if (!_documento.possuiTexto) return '0s';
    final restantes = _documento.palavras.length - 1 - _indiceAtual;
    if (restantes <= 0) return 'Concluído';
    final segs = (restantes / _pps).round();
    if (segs < 60) return '${segs}s restantes';
    final mins = segs ~/ 60;
    final s = segs % 60;
    if (mins < 60) return '${mins}m ${s.toString().padLeft(2, '0')}s';
    final hrs = mins ~/ 60;
    final m = mins % 60;
    return '${hrs}h ${m.toString().padLeft(2, '0')}m';
  }

  Widget _buildPalavraCentral(AppTheme theme, PalavraPdfRsvp palavra) {
    final texto = palavra.texto;
    final estiloBase = theme.getTextStyle(
      fontSize: _tamanhoFonte,
      fontWeight: FontWeight.w700,
      color: theme.textColor,
    );

    Widget conteudo;
    if (!_destacarFoco || texto.length <= 1) {
      conteudo = Text(texto, style: estiloBase, textAlign: TextAlign.center);
    } else {
      final focoIdx = palavra.indiceFocoOptico.clamp(0, texto.length - 1);
      final antes = texto.substring(0, focoIdx);
      final foco = texto.substring(focoIdx, focoIdx + 1);
      final depois = texto.substring(focoIdx + 1);
      conteudo = RichText(
        textAlign: TextAlign.center,
        text: TextSpan(
          style: estiloBase,
          children: [
            TextSpan(text: antes),
            TextSpan(
              text: foco,
              style: estiloBase.copyWith(color: theme.dangerColor),
            ),
            TextSpan(text: depois),
          ],
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Guia superior minimalista de foco
        Container(
          width: 2,
          height: 14,
          color: theme.borderColor.withValues(alpha: 0.7),
        ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: conteudo,
          ),
        ),
        const SizedBox(height: 12),
        Container(
          width: 2,
          height: 14,
          color: theme.borderColor.withValues(alpha: 0.7),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final ppm = (_pps * 60).round();

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.space): _alternarReproducao,
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () => _mover(-1),
        const SingleActivator(LogicalKeyboardKey.arrowRight): () => _mover(1),
        const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
            _alterarPps(_pps + 0.5),
        const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
            _alterarPps(_pps - 0.5),
      },
      child: Focus(
        focusNode: _focusNode,
        autofocus: true,
        child: Scaffold(
          backgroundColor: theme.backgroundColor,
          appBar: CustomAppBar(
            title: widget.titulo,
          ),
          body: SafeArea(
            child: Column(
              children: [
                BarraModoLeituraPdfWidget(
                  theme: theme,
                  modoTradicional: _modoTradicional,
                  onSelecionarModoTradicional: _alternarModoTradicional,
                ),
                Expanded(
                  child: _modoTradicional
                      ? Padding(
                          padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
                          child: LeitorPdfNousWidget(
                            theme: theme,
                            caminhoArquivo: widget.caminhoArquivo,
                            nomeArquivo: widget.titulo,
                            modoFullScreen: true,
                          ),
                        )
                      : _carregando
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: theme.textColor,
                              ),
                              const SizedBox(height: 14),
                              Text(
                                'Extraindo palavras do PDF...',
                                style: theme.getTextStyle(
                                  fontSize: 13,
                                  color: theme.secondaryTextColor,
                                ),
                              ),
                            ],
                          ),
                        )
                      : _erro != null
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Container(
                              constraints: const BoxConstraints(maxWidth: 440),
                              padding: const EdgeInsets.all(20),
                              decoration: BoxDecoration(
                                color: theme.cardBackgroundColor,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: theme.borderColor),
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.picture_as_pdf_outlined,
                                    size: 36,
                                    color: theme.dangerColor,
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    _erro!,
                                    textAlign: TextAlign.center,
                                    style: theme.getTextStyle(
                                      fontSize: 13.5,
                                      color: theme.textColor,
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  OutlinedButton.icon(
                                    onPressed: () =>
                                        _alternarModoTradicional(true),
                                    icon: Icon(
                                      Icons.menu_book_outlined,
                                      size: 18,
                                      color: theme.textColor,
                                    ),
                                    label: Text(
                                      'Ler no Modo Tradicional',
                                      style: theme.getTextStyle(
                                        color: theme.textColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        )
                      : _buildCorpoLeitor(theme, ppm),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCorpoLeitor(AppTheme theme, int ppm) {
    final palavra = _documento.palavras[_indiceAtual];
    final total = _documento.palavras.length;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Barra superior de status e ajustes rápidos
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: theme.cardBackgroundColor,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: theme.borderColor),
                ),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Página ${palavra.pagina} de ${_documento.totalPaginas}',
                          style: theme.getTextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.bold,
                            color: theme.textColor,
                          ),
                        ),
                        if (widget.autor.trim().isNotEmpty)
                          Text(
                            widget.autor.trim(),
                            style: theme.getTextStyle(
                              fontSize: 11,
                              color: theme.secondaryTextColor,
                            ),
                          ),
                      ],
                    ),
                    Wrap(
                      spacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _chipToggle(
                          theme: theme,
                          rotulo: 'Foco',
                          ativo: _destacarFoco,
                          onTap: () =>
                              setState(() => _destacarFoco = !_destacarFoco),
                        ),
                        _chipToggle(
                          theme: theme,
                          rotulo: 'Pausa pont.',
                          ativo: _pausaPontuacao,
                          onTap: () => setState(
                            () => _pausaPontuacao = !_pausaPontuacao,
                          ),
                        ),
                        _botaoPequeno(
                          theme: theme,
                          tooltip: 'Diminuir fonte',
                          icone: Icons.text_decrease_rounded,
                          onTap: () => setState(
                            () => _tamanhoFonte =
                                (_tamanhoFonte - 4).clamp(24.0, 72.0),
                          ),
                        ),
                        _botaoPequeno(
                          theme: theme,
                          tooltip: 'Aumentar fonte',
                          icone: Icons.text_increase_rounded,
                          onTap: () => setState(
                            () => _tamanhoFonte =
                                (_tamanhoFonte + 4).clamp(24.0, 72.0),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // Palco central — uma única palavra centralizada
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _alternarReproducao,
                  child: Center(
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 28),
                      decoration: BoxDecoration(
                        color: theme.cardBackgroundColor.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: theme.borderColor.withValues(alpha: 0.6),
                        ),
                      ),
                      child: _buildPalavraCentral(theme, palavra),
                    ),
                  ),
                ),
              ),

              // Barra de progresso e posição
              Row(
                children: [
                  Text(
                    'Palavra ${_indiceAtual + 1} / $total',
                    style: theme.getTextStyle(
                      fontSize: 11.5,
                      color: theme.secondaryTextColor,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    _formatarTempoRestante(),
                    style: theme.getTextStyle(
                      fontSize: 11.5,
                      color: theme.secondaryTextColor,
                    ),
                  ),
                ],
              ),
              SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  activeTrackColor: theme.textColor,
                  inactiveTrackColor: theme.borderColor,
                  thumbColor: theme.textColor,
                  trackHeight: 3,
                ),
                child: Slider(
                  value: _indiceAtual.toDouble(),
                  min: 0,
                  max: (total - 1).clamp(1, total).toDouble(),
                  onChanged: (v) {
                    setState(() => _indiceAtual = v.round());
                  },
                  onChangeEnd: (_) {
                    _salvarProgressoAtual();
                    if (_reproduzindo) _agendarProximaPalavra();
                  },
                ),
              ),

              // Controles de transporte (Voltar / Play-Pause / Avançar)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: theme.cardBackgroundColor,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: theme.borderColor),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _botaoTransporte(
                          theme: theme,
                          tooltip: 'Voltar 10 palavras',
                          icone: Icons.replay_10_rounded,
                          onTap: () => _mover(-10),
                        ),
                        const SizedBox(width: 8),
                        _botaoTransporte(
                          theme: theme,
                          tooltip: 'Palavra anterior',
                          icone: Icons.skip_previous_rounded,
                          onTap: () => _mover(-1),
                        ),
                        const SizedBox(width: 12),
                        InkWell(
                          onTap: _alternarReproducao,
                          borderRadius: BorderRadius.circular(28),
                          child: Container(
                            width: 54,
                            height: 54,
                            decoration: BoxDecoration(
                              color: theme.backgroundColor,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: theme.textColor,
                                width: 1.6,
                              ),
                            ),
                            child: Icon(
                              _reproduzindo
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              size: 30,
                              color: theme.textColor,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        _botaoTransporte(
                          theme: theme,
                          tooltip: 'Próxima palavra',
                          icone: Icons.skip_next_rounded,
                          onTap: () => _mover(1),
                        ),
                        const SizedBox(width: 8),
                        _botaoTransporte(
                          theme: theme,
                          tooltip: 'Avançar 10 palavras',
                          icone: Icons.forward_10_rounded,
                          onTap: () => _mover(10),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Divider(
                      height: 1,
                      color: theme.borderColor.withValues(alpha: 0.5),
                    ),
                    const SizedBox(height: 10),

                    // Controle de Ritmo (PPS - Palavras por Segundo)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        OutlinedButton(
                          onPressed: () => _alterarPps(_pps - 0.5),
                          style: OutlinedButton.styleFrom(
                            backgroundColor: theme.backgroundColor,
                            foregroundColor: theme.textColor,
                            side: BorderSide(color: theme.borderColor),
                            minimumSize: const Size(44, 36),
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                          ),
                          child: Text(
                            '- 0.5',
                            style: theme.getTextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: theme.textColor,
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Column(
                          children: [
                            Text(
                              '${_pps.toStringAsFixed(1)} PPS',
                              style: theme.getTextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: theme.textColor,
                              ),
                            ),
                            Text(
                              '$ppm palavras/min',
                              style: theme.getTextStyle(
                                fontSize: 10.5,
                                color: theme.secondaryTextColor,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(width: 14),
                        OutlinedButton(
                          onPressed: () => _alterarPps(_pps + 0.5),
                          style: OutlinedButton.styleFrom(
                            backgroundColor: theme.backgroundColor,
                            foregroundColor: theme.textColor,
                            side: BorderSide(color: theme.borderColor),
                            minimumSize: const Size(44, 36),
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                          ),
                          child: Text(
                            '+ 0.5',
                            style: theme.getTextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: theme.textColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: _presetsPps.map((p) {
                          final ativo = (_pps - p).abs() < 0.05;
                          return Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 3),
                            child: InkWell(
                              onTap: () => _alterarPps(p),
                              borderRadius: BorderRadius.circular(14),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: ativo
                                      ? theme.buttonColor.withValues(alpha: 0.2)
                                      : theme.backgroundColor
                                          .withValues(alpha: 0.35),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: ativo
                                        ? theme.textColor.withValues(alpha: 0.7)
                                        : theme.borderColor,
                                  ),
                                ),
                                child: Text(
                                  '${p.toStringAsFixed(1)} PPS',
                                  style: theme.getTextStyle(
                                    fontSize: 11,
                                    fontWeight: ativo
                                        ? FontWeight.bold
                                        : FontWeight.normal,
                                    color: ativo
                                        ? theme.textColor
                                        : theme.secondaryTextColor,
                                  ),
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _botaoTransporte({
    required AppTheme theme,
    required String tooltip,
    required IconData icone,
    required VoidCallback onTap,
  }) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onTap,
      style: IconButton.styleFrom(
        backgroundColor: theme.backgroundColor.withValues(alpha: 0.45),
        side: BorderSide(color: theme.borderColor),
      ),
      icon: Icon(icone, size: 22, color: theme.textColor),
    );
  }

  Widget _botaoPequeno({
    required AppTheme theme,
    required String tooltip,
    required IconData icone,
    required VoidCallback onTap,
  }) {
    return IconButton(
      tooltip: tooltip,
      padding: const EdgeInsets.all(6),
      constraints: const BoxConstraints(),
      onPressed: onTap,
      icon: Icon(icone, size: 17, color: theme.textColor),
    );
  }

  Widget _chipToggle({
    required AppTheme theme,
    required String rotulo,
    required bool ativo,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: ativo
              ? theme.buttonColor.withValues(alpha: 0.18)
              : theme.backgroundColor.withValues(alpha: 0.3),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: ativo
                ? theme.textColor.withValues(alpha: 0.7)
                : theme.borderColor,
          ),
        ),
        child: Text(
          rotulo,
          style: theme.getTextStyle(
            fontSize: 11,
            fontWeight: ativo ? FontWeight.bold : FontWeight.normal,
            color: ativo ? theme.textColor : theme.secondaryTextColor,
          ),
        ),
      ),
    );
  }
}
