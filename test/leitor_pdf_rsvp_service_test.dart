import 'package:flutter_test/flutter_test.dart';
import 'package:nous/src/features/autogestao/educacao/models/curso_autogerido.dart';
import 'package:nous/src/features/timeline/services/leitor_pdf_rsvp_service.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';

void main() {
  group('LeitorPdfRsvpService e Bibliografia', () {
    test('extrai palavras de um PDF real gerado em memória com páginas corretas', () async {
      final doc = PdfDocument();
      final page1 = doc.pages.add();
      page1.graphics.drawString(
        'Educacao autogestionaria livre, solidaria.',
        PdfStandardFont(PdfFontFamily.helvetica, 14),
      );
      final page2 = doc.pages.add();
      page2.graphics.drawString(
        'Conhecimento aberto para todos!',
        PdfStandardFont(PdfFontFamily.helvetica, 14),
      );
      final bytes = await doc.save();
      doc.dispose();

      final extraido = LeitorPdfRsvpService.extrairDeBytes(bytes);

      expect(extraido.possuiTexto, isTrue);
      expect(extraido.totalPaginas, 2);
      expect(extraido.palavras.length, 8);
      expect(extraido.palavras.first.pagina, 1);
      expect(extraido.palavras.last.pagina, 2);
      expect(extraido.palavras[3].fimDeFrase, isTrue);
      expect(extraido.palavras[2].pausaLeve, isTrue);
    });

    test('calcularDuracaoPalavra respeita PPS e pausa de pontuação', () {
      const normal = PalavraPdfRsvp(
        texto: 'livro',
        pagina: 1,
        indiceGlobal: 0,
        fimDeFrase: false,
        pausaLeve: false,
      );
      const fim = PalavraPdfRsvp(
        texto: 'livro.',
        pagina: 1,
        indiceGlobal: 1,
        fimDeFrase: true,
        pausaLeve: false,
      );

      final dNormal = LeitorPdfRsvpService.calcularDuracaoPalavra(
        normal,
        pps: 2.0,
        pausaPontuacao: true,
      );
      final dFim = LeitorPdfRsvpService.calcularDuracaoPalavra(
        fim,
        pps: 2.0,
        pausaPontuacao: true,
      );

      expect(dNormal.inMilliseconds, 500);
      expect(dFim.inMilliseconds, greaterThan(dNormal.inMilliseconds));
    });

    test('CursoAutogerido serializa e filtra bibliografiaAtiva', () {
      final agora = DateTime(2026, 12, 15);
      final curso = CursoAutogerido(
        id: 'c1',
        titulo: 'Filosofia',
        descricao: 'Curso teste',
        professorCpf: '11122233344',
        professorNome: 'Leonardo',
        bibliografia: [
          LivroBibliografiaCurso(
            id: 'b1',
            titulo: 'Apoio Mútuo',
            autor: 'Kropotkin',
            caminhoRelativo: 'anexos/bibliografia/apoio.pdf',
            totalPalavras: 45000,
            totalPaginas: 210,
            adicionadoEm: agora,
          ),
          LivroBibliografiaCurso(
            id: 'b2',
            titulo: 'Removido',
            caminhoRelativo: 'anexos/bibliografia/old.pdf',
            adicionadoEm: agora,
            excluido: true,
          ),
        ],
        criadoEm: agora,
        atualizadaEm: agora,
      );

      final restaurado = CursoAutogerido.fromJson(curso.toJson());
      expect(restaurado.bibliografia.length, 2);
      expect(restaurado.bibliografiaAtiva.length, 1);
      expect(restaurado.bibliografiaAtiva.first.titulo, 'Apoio Mútuo');
      expect(restaurado.bibliografiaAtiva.first.totalPalavras, 45000);
    });
  });
}
