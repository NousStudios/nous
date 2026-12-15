import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/services/educacao_perfil_catalogo.dart';

void main() {
  group('EducacaoPerfilCatalogo e Loja Educação', () {
    test('formatarNomeProfessor aplica Prof. e maior titulação sem duplicar', () {
      expect(
        EducacaoPerfilCatalogo.formatarNomeProfessor('Leonardo', const []),
        'Prof. Leonardo',
      );
      expect(
        EducacaoPerfilCatalogo.formatarNomeProfessor(
          'Prof. Leonardo',
          const ['mestre'],
        ),
        'Prof. Me. Leonardo',
      );
      expect(
        EducacaoPerfilCatalogo.formatarNomeProfessor(
          'Professor Dr. Leonardo',
          const ['especialista', 'mestre', 'doutor'],
        ),
        'Prof. Dr. Leonardo',
      );
      expect(
        EducacaoPerfilCatalogo.formatarNomeProfessor(
          'Maria Silva',
          const ['doutor', 'pos_doutor'],
        ),
        'Prof. Pós-Dr. Maria Silva',
      );
    });

    test('Loja serializa e desserializa novos campos educacionais', () {
      final loja = Loja(
        id: 'loja_edu_1',
        nome: 'Leonardo',
        cnpj: '',
        telefone: '',
        endereco: '',
        numero: '',
        email: '',
        categorias: 'Educação, Professor',
        tags: 'Filosofia libertária',
        subcategoriaEducacao: EducacaoPerfilCatalogo.subcategoriaProfessor,
        disciplinaEducacao: 'Filosofia',
        titulacoesEducacao: const ['mestre', 'doutor'],
        diplomasEducacao: const ['anexos/diploma.pdf'],
        registroProfissionalEducacao: 'Lattes 123456',
        atuacaoOnlineEducacao: true,
      );

      final json = loja.toJson();
      final restaurada = Loja.fromJson(json);

      expect(restaurada.ehEducacao, isTrue);
      expect(restaurada.ehPerfilProfessor, isTrue);
      expect(restaurada.ehInstituicaoEnsino, isFalse);
      expect(restaurada.disciplinaEducacao, 'Filosofia');
      expect(restaurada.titulacoesEducacao, const ['mestre', 'doutor']);
      expect(restaurada.diplomasEducacao, const ['anexos/diploma.pdf']);
      expect(restaurada.registroProfissionalEducacao, 'Lattes 123456');
      expect(restaurada.atuacaoOnlineEducacao, isTrue);
      expect(restaurada.nomeExibicaoPublica, 'Prof. Dr. Leonardo');
    });

    test('iconeParaDisciplina mapeia disciplinas consagradas', () {
      expect(EducacaoPerfilCatalogo.ehFilosofia('Filosofia'), isTrue);
      expect(
        EducacaoPerfilCatalogo.iconeParaDisciplina('Física'),
        Icons.blur_circular_rounded,
      );
      expect(
        EducacaoPerfilCatalogo.iconeParaDisciplina('Direito'),
        Icons.gavel_rounded,
      );
      expect(
        EducacaoPerfilCatalogo.iconeParaDisciplina('Computação'),
        Icons.terminal_rounded,
      );
    });
  });
}
