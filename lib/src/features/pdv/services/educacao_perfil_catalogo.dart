import 'package:flutter/material.dart';

/// Opção de titulação acadêmica para Perfis de Educação / Professor.
class OpcaoTitulacaoEducacao {
  final String chave;
  final String rotulo;
  final String abreviacao;
  final int prioridade;

  const OpcaoTitulacaoEducacao({
    required this.chave,
    required this.rotulo,
    required this.abreviacao,
    required this.prioridade,
  });
}

/// Catálogo de subcategorias, disciplinas, ícones e formatação de nomes para Perfis de Educação.
class EducacaoPerfilCatalogo {
  EducacaoPerfilCatalogo._();

  static const String subcategoriaProfessor = 'professor';
  static const String subcategoriaInstituicao = 'instituicao';

  static const List<OpcaoTitulacaoEducacao> titulacoesDisponiveis = [
    OpcaoTitulacaoEducacao(
      chave: 'ensino_medio',
      rotulo: 'Ensino Médio Completo',
      abreviacao: 'E.M.',
      prioridade: 0,
    ),
    OpcaoTitulacaoEducacao(
      chave: 'tecnico',
      rotulo: 'Ensino Médio Técnico',
      abreviacao: 'Téc.',
      prioridade: 1,
    ),
    OpcaoTitulacaoEducacao(
      chave: 'sequencial',
      rotulo: 'Curso Sequencial',
      abreviacao: 'Seq.',
      prioridade: 2,
    ),
    OpcaoTitulacaoEducacao(
      chave: 'tecnologo',
      rotulo: 'Tecnólogo',
      abreviacao: 'Tecnól.',
      prioridade: 3,
    ),
    OpcaoTitulacaoEducacao(
      chave: 'licenciado',
      rotulo: 'Licenciado',
      abreviacao: 'Lic.',
      prioridade: 4,
    ),
    OpcaoTitulacaoEducacao(
      chave: 'bacharel',
      rotulo: 'Bacharel',
      abreviacao: 'Bach.',
      prioridade: 5,
    ),
    OpcaoTitulacaoEducacao(
      chave: 'especialista',
      rotulo: 'Especialista (Pós-graduação Lato Sensu)',
      abreviacao: 'Esp.',
      prioridade: 6,
    ),
    OpcaoTitulacaoEducacao(
      chave: 'mba',
      rotulo: 'MBA',
      abreviacao: 'MBA',
      prioridade: 7,
    ),
    OpcaoTitulacaoEducacao(
      chave: 'mestre',
      rotulo: 'Mestre (Mestrado Acadêmico/Profissional)',
      abreviacao: 'Me.',
      prioridade: 8,
    ),
    OpcaoTitulacaoEducacao(
      chave: 'doutor',
      rotulo: 'Doutor (Doutorado)',
      abreviacao: 'Dr.',
      prioridade: 9,
    ),
    OpcaoTitulacaoEducacao(
      chave: 'pos_doutor',
      rotulo: 'Pós-Doutor',
      abreviacao: 'Pós-Dr.',
      prioridade: 10,
    ),
    OpcaoTitulacaoEducacao(
      chave: 'livre_docente',
      rotulo: 'Livre-Docente',
      abreviacao: 'L.-D.',
      prioridade: 11,
    ),
  ];

  /// Principais disciplinas do Ensino Médio e Ensino Superior.
  static const List<String> disciplinasConsagradas = [
    'Filosofia',
    'Física',
    'Direito',
    'Computação',
    'Administração',
    'Matemática',
    'Biologia',
    'Química',
    'História',
    'Geografia',
    'Letras e Literatura',
    'Línguas Estrangeiras',
    'Sociologia',
    'Psicologia',
    'Economia',
    'Engenharia',
    'Pedagogia',
    'Artes',
    'Música',
    'Educação Física',
    'Arquitetura',
    'Medicina e Saúde',
  ];

  static bool ehFilosofia(String disciplina) {
    final norm = disciplina.trim().toLowerCase();
    return norm == 'filosofia' || norm.contains('filosofia');
  }

  /// Retorna o caminho do ícone PNG em `assets/icons/` quando disponível para a disciplina.
  static String? assetIconeParaDisciplina(String disciplina) {
    final d = disciplina.trim().toLowerCase();
    if (d.contains('filosofia')) {
      return 'assets/icons/filosofia 128.png';
    }
    if (d.contains('física') || d.contains('fisica')) {
      return 'assets/icons/atomo.png';
    }
    if (d.contains('direito') || d.contains('juríd') || d.contains('jurid')) {
      return 'assets/icons/balanca-de-justica 128.png';
    }
    if (d.contains('químic') || d.contains('quimic')) {
      return 'assets/icons/quimica 128.png';
    }
    if (d.contains('língua') ||
        d.contains('lingua') ||
        d.contains('idioma') ||
        d.contains('ingl') ||
        d.contains('trad')) {
      return 'assets/icons/trad 128.png';
    }
    return null;
  }

  static IconData iconeParaDisciplina(String disciplina) {
    final d = disciplina.trim().toLowerCase();
    if (d.contains('física') || d.contains('fisica')) {
      return Icons.blur_circular_rounded;
    }
    if (d.contains('direito') || d.contains('juríd') || d.contains('jurid')) {
      return Icons.gavel_rounded;
    }
    if (d.contains('computa') ||
        d.contains('program') ||
        d.contains('software') ||
        d.contains('ti') ||
        d.contains('dados')) {
      return Icons.terminal_rounded;
    }
    if (d.contains('administra') || d.contains('gestão') || d.contains('gestao')) {
      return Icons.business_center_outlined;
    }
    if (d.contains('matemát') || d.contains('matemat') || d.contains('cálculo')) {
      return Icons.calculate_outlined;
    }
    if (d.contains('biolog') || d.contains('genét')) {
      return Icons.biotech_outlined;
    }
    if (d.contains('químic') || d.contains('quimic')) {
      return Icons.science_outlined;
    }
    if (d.contains('histór') || d.contains('histor')) {
      return Icons.history_edu_outlined;
    }
    if (d.contains('geograf')) {
      return Icons.public_outlined;
    }
    if (d.contains('letra') || d.contains('literat') || d.contains('portugu')) {
      return Icons.menu_book_outlined;
    }
    if (d.contains('língua') || d.contains('lingua') || d.contains('idioma') || d.contains('ingl')) {
      return Icons.translate_rounded;
    }
    if (d.contains('sociolog')) {
      return Icons.groups_outlined;
    }
    if (d.contains('psicolog')) {
      return Icons.psychology_outlined;
    }
    if (d.contains('econom') || d.contains('finan')) {
      return Icons.trending_up_rounded;
    }
    if (d.contains('engenh')) {
      return Icons.engineering_outlined;
    }
    if (d.contains('pedagog') || d.contains('ensino')) {
      return Icons.cast_for_education_outlined;
    }
    if (d.contains('arte') || d.contains('desenho')) {
      return Icons.palette_outlined;
    }
    if (d.contains('músic') || d.contains('music')) {
      return Icons.music_note_outlined;
    }
    if (d.contains('educação física') || d.contains('esport')) {
      return Icons.fitness_center_outlined;
    }
    if (d.contains('arquitet')) {
      return Icons.architecture_outlined;
    }
    if (d.contains('medicin') || d.contains('saúde') || d.contains('saude')) {
      return Icons.medical_services_outlined;
    }
    if (d.contains('filosofia')) {
      return Icons.auto_stories_outlined;
    }
    return Icons.menu_book_outlined;
  }

  /// Formata o nome do professor com o prefixo `Prof.` e sua maior titulação ativa.
  /// Evita duplicação caso o usuário já tenha digitado `Prof.` ou `Professor(a)`.
  static String formatarNomeProfessor(
    String nomeBase,
    List<String> titulacoesAtivas,
  ) {
    final limpo = _removerPrefixoExistente(nomeBase.trim());
    if (limpo.isEmpty) return nomeBase.trim();

    OpcaoTitulacaoEducacao? maior;
    for (final opcao in titulacoesDisponiveis) {
      if (titulacoesAtivas.contains(opcao.chave)) {
        if (maior == null || opcao.prioridade > maior.prioridade) {
          maior = opcao;
        }
      }
    }

    if (maior == null) {
      return 'Prof. $limpo';
    }
    return 'Prof. ${maior.abreviacao} $limpo';
  }

  static String _removerPrefixoExistente(String nome) {
    var atual = nome;
    final regex = RegExp(
      r'^(prof\.?|professor|professora|l\.-d\.?|pós-dr\.?|pos-dr\.?|dr\.?|dra\.?|me\.?|mba|esp\.?|bach\.?|lic\.?|tecnól\.?|tecnol\.?|téc\.?|tec\.?)\s+',
      caseSensitive: false,
    );
    while (regex.hasMatch(atual)) {
      atual = atual.replaceFirst(regex, '').trimLeft();
    }
    return atual;
  }
}
