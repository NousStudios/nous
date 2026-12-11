import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// Converte arquivos de imagem em documentos PDF prontos para envio ou download.
class ImagemParaPdfService {
  ImagemParaPdfService._();

  /// Gera os bytes de um PDF A4 contendo a imagem informada em [caminhoImagem].
  static Future<Uint8List> converterArquivoParaPdf(String caminhoImagem) async {
    final arquivo = File(caminhoImagem);
    if (!await arquivo.exists()) {
      throw StateError('Arquivo de imagem não encontrado: $caminhoImagem');
    }
    final bytesImagem = await arquivo.readAsBytes();
    return converterBytesParaPdf(bytesImagem);
  }

  /// Gera os bytes de um PDF A4 a partir dos bytes brutos de uma imagem (PNG/JPG).
  static Future<Uint8List> converterBytesParaPdf(Uint8List bytesImagem) async {
    final doc = pw.Document();
    final image = pw.MemoryImage(bytesImagem);

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        build: (_) => pw.Center(
          child: pw.Image(image, fit: pw.BoxFit.contain),
        ),
      ),
    );

    return doc.save();
  }

  /// Gera um nome sugerido `.pdf` baseado no nome original da imagem.
  static String gerarNomePdf(String caminhoImagem) {
    final base = p.basenameWithoutExtension(caminhoImagem).trim();
    if (base.isEmpty) {
      return 'imagem_${DateTime.now().millisecondsSinceEpoch}.pdf';
    }
    return '$base.pdf';
  }
}
