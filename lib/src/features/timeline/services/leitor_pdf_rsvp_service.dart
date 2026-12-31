import 'dart:io';
import 'dart:isolate';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';

/// Uma palavra extraída de um documento PDF para leitura no modo RSVP (PPS).
class PalavraPdfRsvp {
  final String texto;
  final int pagina;
  final int indiceGlobal;
  final bool fimDeFrase;
  final bool pausaLeve;

  const PalavraPdfRsvp({
    required this.texto,
    required this.pagina,
    required this.indiceGlobal,
    required this.fimDeFrase,
    required this.pausaLeve,
  });

  /// Calcula o índice da letra de foco óptico (ORP) para leitura dinâmica confortável.
  int get indiceFocoOptico {
    final len = texto.length;
    if (len <= 1) return 0;
    if (len <= 5) return 1;
    if (len <= 9) return 2;
    if (len <= 13) return 3;
    return 4;
  }
}

/// Resultado da extração de texto de um PDF para o Player Universal.
class DocumentoPdfRsvp {
  final List<PalavraPdfRsvp> palavras;
  final int totalPaginas;

  const DocumentoPdfRsvp({
    required this.palavras,
    required this.totalPaginas,
  });

  bool get possuiTexto => palavras.isNotEmpty;
}

/// Estado salvo de leitura (posição e velocidade PPS) por documento.
class ProgressoLeituraPdf {
  final int indicePalavra;
  final double pps;

  const ProgressoLeituraPdf({
    required this.indicePalavra,
    required this.pps,
  });
}

/// Motor offline de extração de texto PDF palavra por palavra e persistência de progresso.
class LeitorPdfRsvpService {
  LeitorPdfRsvpService._();

  static const String _prefixoPref = 'nous_rsvp_pdf_';
  static String _cpfAtivo = '';

  static void definirCpfAtivo(String? cpf) {
    _cpfAtivo = (cpf ?? '').replaceAll(RegExp(r'\D'), '');
  }

  static String _chaveComEscopo(String sufixo, String chaveDoc) {
    final escopo = _cpfAtivo.length == 11 ? _cpfAtivo : 'visitante';
    return '$_prefixoPref${sufixo}_${escopo}_$chaveDoc';
  }

  /// Extrai todas as palavras de um arquivo PDF local em Isolate (sem travar a UI).
  static Future<DocumentoPdfRsvp> extrairDoArquivo(String caminhoArquivo) async {
    final file = File(caminhoArquivo);
    if (!await file.exists()) {
      return const DocumentoPdfRsvp(palavras: [], totalPaginas: 0);
    }
    final bytes = await file.readAsBytes();
    try {
      return await Isolate.run(() => extrairDeBytes(bytes));
    } catch (_) {
      return extrairDeBytes(bytes);
    }
  }

  /// Conta rapidamente o total de páginas de um PDF em segundo plano.
  static Future<int> contarPaginasArquivo(String caminhoArquivo) async {
    final file = File(caminhoArquivo);
    if (!await file.exists()) return 0;
    final bytes = await file.readAsBytes();
    try {
      return await Isolate.run(() => _contarPaginasBytes(bytes));
    } catch (_) {
      return _contarPaginasBytes(bytes);
    }
  }

  static int _contarPaginasBytes(List<int> bytes) {
    final doc = PdfDocument(inputBytes: bytes);
    try {
      return doc.pages.count;
    } finally {
      doc.dispose();
    }
  }

  /// Extrai todas as palavras de um PDF em memória (usado também nos testes).
  static DocumentoPdfRsvp extrairDeBytes(List<int> bytes) {
    final PdfDocument doc = PdfDocument(inputBytes: bytes);
    try {
      final totalPaginas = doc.pages.count;
      final extractor = PdfTextExtractor(doc);
      final palavras = <PalavraPdfRsvp>[];
      var indice = 0;

      for (var p = 0; p < totalPaginas; p++) {
        final tokens = _extrairTokensMelhorEstrategia(extractor, p);
        for (final t in tokens) {
          final fimFrase = RegExp(r'[.!?…]["”»\)\]]*$').hasMatch(t);
          final pausaLeve = !fimFrase && RegExp(r'[,;:—–-]$').hasMatch(t);
          palavras.add(
            PalavraPdfRsvp(
              texto: t,
              pagina: p + 1,
              indiceGlobal: indice++,
              fimDeFrase: fimFrase,
              pausaLeve: pausaLeve,
            ),
          );
        }
      }

      return DocumentoPdfRsvp(
        palavras: palavras,
        totalPaginas: totalPaginas,
      );
    } finally {
      doc.dispose();
    }
  }

  /// Compara estratégias do Syncfusion (linhas/palavras, layoutText e extração simples)
  /// e escolhe a que preserva mais separações reais entre palavras sem colar frases.
  static List<String> _extrairTokensMelhorEstrategia(
    PdfTextExtractor extractor,
    int pageIndex,
  ) {
    final candidatos = <List<String>>[];

    // Estratégia 1: extractTextLines com wordCollection (melhor para PDFs com kerning)
    try {
      final linhas = extractor.extractTextLines(
        startPageIndex: pageIndex,
        endPageIndex: pageIndex,
      );
      if (linhas.isNotEmpty) {
        final buffer = StringBuffer();
        for (final linha in linhas) {
          final palavrasLinha = linha.wordCollection;
          if (palavrasLinha.isNotEmpty) {
            for (var i = 0; i < palavrasLinha.length; i++) {
              final w = palavrasLinha[i].text.trim();
              if (w.isEmpty) continue;
              if (i > 0) buffer.write(' ');
              buffer.write(w);
            }
            buffer.writeln();
          } else if (linha.text.trim().isNotEmpty) {
            buffer.writeln(linha.text);
          }
        }
        final t1 = tokenizarTexto(buffer.toString());
        if (t1.isNotEmpty) candidatos.add(t1);
      }
    } catch (_) {}

    // Estratégia 2: extractText com layoutText=true
    try {
      final txtLayout = extractor.extractText(
        startPageIndex: pageIndex,
        endPageIndex: pageIndex,
        layoutText: true,
      );
      final t2 = tokenizarTexto(txtLayout);
      if (t2.isNotEmpty) candidatos.add(t2);
    } catch (_) {}

    // Estratégia 3: extractText padrão
    try {
      final txtPadrao = extractor.extractText(
        startPageIndex: pageIndex,
        endPageIndex: pageIndex,
      );
      final t3 = tokenizarTexto(txtPadrao);
      if (t3.isNotEmpty) candidatos.add(t3);
    } catch (_) {}

    if (candidatos.isEmpty) return const [];

    // Escolhe a estratégia com mais palavras (penalizando tokens gigantes colados)
    List<String> melhor = candidatos.first;
    var melhorPontuacao = _pontuarTokens(melhor);
    for (var i = 1; i < candidatos.length; i++) {
      final p = _pontuarTokens(candidatos[i]);
      if (p > melhorPontuacao) {
        melhor = candidatos[i];
        melhorPontuacao = p;
      }
    }
    return melhor;
  }

  static double _pontuarTokens(List<String> tokens) {
    if (tokens.isEmpty) return 0;
    var palavrasNormais = 0;
    var tokensColados = 0;
    for (final t in tokens) {
      if (t.length >= 24 && !t.contains('http')) {
        tokensColados++;
      } else {
        palavrasNormais++;
      }
    }
    return palavrasNormais - (tokensColados * 8.0);
  }

  /// Normaliza quebras de linha, espaços invisíveis e hifenizações de PDF em palavras limpas.
  static List<String> tokenizarTexto(String textoBruto) {
    if (textoBruto.trim().isEmpty) return const [];
    final normalizado = textoBruto
        .replaceAll(RegExp(r'[\u00A0\u2007\u202F\u200B\uFEFF\t]'), ' ')
        .replaceAll(RegExp(r'-\s*\r?\n\s*'), '')
        // Separa pontuação seguida imediatamente de letra maiúscula/minúscula sem espaço
        // (comum em PDFs cuja matriz de texto omite espaço após ponto/vírgula/ponto-e-vírgula)
        .replaceAllMapped(
          RegExp(r'([a-zA-ZÀ-ÿ])([.!?;:])([A-ZÀ-ÖØ-Þa-zà-öø-ÿ])'),
          (m) => '${m[1]}${m[2]} ${m[3]}',
        )
        .replaceAllMapped(
          RegExp(r'([a-zA-ZÀ-ÿ])(,)([A-Za-zÀ-ÿ])'),
          (m) => '${m[1]}${m[2]} ${m[3]}',
        );
    final limpo = normalizado.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (limpo.isEmpty) return const [];
    return limpo.split(' ').where((w) => w.trim().isNotEmpty).toList();
  }

  /// Calcula a duração de exibição de uma palavra para o ritmo [pps] escolhido.
  static Duration calcularDuracaoPalavra(
    PalavraPdfRsvp palavra, {
    required double pps,
    required bool pausaPontuacao,
  }) {
    final ppsSeguro = pps.clamp(0.5, 15.0);
    var ms = (1000.0 / ppsSeguro);
    if (palavra.texto.length > 10) {
      ms *= 1.18;
    }
    if (pausaPontuacao) {
      if (palavra.fimDeFrase) {
        ms *= 1.9;
      } else if (palavra.pausaLeve) {
        ms *= 1.35;
      }
    }
    return Duration(milliseconds: ms.round().clamp(45, 5000));
  }

  static Future<ProgressoLeituraPdf> carregarProgresso(String chaveDoc) async {
    final prefs = await SharedPreferences.getInstance();
    final idx = prefs.getInt(_chaveComEscopo('idx', chaveDoc)) ?? 0;
    final pps = prefs.getDouble(_chaveComEscopo('pps', chaveDoc)) ?? 3.0;
    return ProgressoLeituraPdf(
      indicePalavra: idx < 0 ? 0 : idx,
      pps: pps.clamp(0.5, 15.0),
    );
  }

  static Future<void> salvarProgresso(
    String chaveDoc, {
    required int indicePalavra,
    required double pps,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_chaveComEscopo('idx', chaveDoc), indicePalavra);
    await prefs.setDouble(
      _chaveComEscopo('pps', chaveDoc),
      pps.clamp(0.5, 15.0),
    );
  }
}
