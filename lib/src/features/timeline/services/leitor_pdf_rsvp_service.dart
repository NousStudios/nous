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
        final textoPagina = extractor.extractText(
          startPageIndex: p,
          endPageIndex: p,
        );
        final tokens = tokenizarTexto(textoPagina);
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

  /// Normaliza quebras de linha e hifenizações simples de PDF em palavras limpas.
  static List<String> tokenizarTexto(String textoBruto) {
    if (textoBruto.trim().isEmpty) return const [];
    final semHifenQuebra = textoBruto.replaceAll(RegExp(r'-\s*\r?\n\s*'), '');
    final limpo = semHifenQuebra.replaceAll(RegExp(r'\s+'), ' ').trim();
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
    final idx = prefs.getInt('${_prefixoPref}idx_$chaveDoc') ?? 0;
    final pps = prefs.getDouble('${_prefixoPref}pps_$chaveDoc') ?? 3.0;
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
    await prefs.setInt('${_prefixoPref}idx_$chaveDoc', indicePalavra);
    await prefs.setDouble('${_prefixoPref}pps_$chaveDoc', pps.clamp(0.5, 15.0));
  }
}
