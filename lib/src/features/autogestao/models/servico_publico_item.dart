import 'package:flutter/material.dart';

/// Modelo de um item do catálogo de Serviços Públicos de Autogestão.
class ServicoPublicoItem {
  final String id;
  final String titulo;
  final String subtitulo;
  final String descricao;
  final IconData icone;
  final List<String> recursosPrevistos;

  const ServicoPublicoItem({
    required this.id,
    required this.titulo,
    required this.subtitulo,
    required this.descricao,
    required this.icone,
    required this.recursosPrevistos,
  });

  static const List<ServicoPublicoItem> catalogo = [
    ServicoPublicoItem(
      id: 'educacao',
      titulo: 'Educação',
      subtitulo: 'Ensino público, cursos e salas ao vivo',
      descricao:
          'Acesso ao histórico de ensino, cursos abertos, escolas comunitárias e salas de aula online com transmissão e dinâmicas colaborativas.',
      icone: Icons.school_outlined,
      recursosPrevistos: [
        'Cursos abertos e trilhas de aprendizagem',
        'Salas de aula com transmissão e chamadas em grupo',
        'Acompanhamento de vagas e unidades de ensino',
        'Propostas de melhoria escolar via projetos comunitários',
      ],
    ),
    ServicoPublicoItem(
      id: 'saude',
      titulo: 'Saúde',
      subtitulo: 'SUS transparente, filas e atendimento',
      descricao:
          'Transparência em tempo real da rede de saúde: agendamento de consultas, posição na fila de espera, escala de médicos e unidades próximas.',
      icone: Icons.medical_services_outlined,
      recursosPrevistos: [
        'Agendamento de consultas e exames',
        'Fila de espera pública e posição em tempo real',
        'Profissionais e médicos em plantão por unidade',
        'Disponibilidade de medicamentos e leitos',
      ],
    ),
    ServicoPublicoItem(
      id: 'balcao_empregos',
      titulo: 'Balcão de Empregos',
      subtitulo: 'Vagas locais, cooperativas e ofícios',
      descricao:
          'Conexão direta entre trabalhadores, cooperativas e negócios locais com transparência de remuneração e formação profissional.',
      icone: Icons.work_outline,
      recursosPrevistos: [
        'Vagas abertas na região sem intermediários',
        'Cadastro de ofícios, serviços e cooperativas',
        'Qualificação e oficinas profissionalizantes',
      ],
    ),
    ServicoPublicoItem(
      id: 'veterinario',
      titulo: 'Veterinário',
      subtitulo: 'Cuidado animal, hospitais e clínicas',
      descricao:
          'Rede pública e comunitária de atendimento veterinário, clínicas próximas, profissionais disponíveis, castração e acolhimento.',
      icone: Icons.pets_outlined,
      recursosPrevistos: [
        'Hospitais e clínicas veterinárias mais próximas',
        'Profissionais disponíveis e plantões',
        'Campanhas de vacinação, castração e acolhimento',
        'Apoio digno em procedimentos e eutanásia assistida',
      ],
    ),
    ServicoPublicoItem(
      id: 'transporte_publico',
      titulo: 'Transporte Público',
      subtitulo: 'Linhas, rotas e veículos ao vivo',
      descricao:
          'Visualização de linhas, horários, localização dos veículos em circulação e participação direta nas demandas de mobilidade.',
      icone: Icons.directions_bus_outlined,
      recursosPrevistos: [
        'Mapa de linhas e veículos em circulação',
        'Previsão de chegada e ocupação em tempo real',
        'Relato comunitário de pontos e horários',
      ],
    ),
    ServicoPublicoItem(
      id: 'saneamento_basico',
      titulo: 'Saneamento Básico',
      subtitulo: 'Água tratada, esgoto e drenagem',
      descricao:
          'Monitoramento da qualidade da água, abastecimento, manutenção de redes de esgoto e obras de drenagem urbana.',
      icone: Icons.water_drop_outlined,
      recursosPrevistos: [
        'Mapa de abastecimento e qualidade da água',
        'Registro de vazamentos e manutenção de rede',
        'Acompanhamento de obras de drenagem e esgoto',
      ],
    ),
    ServicoPublicoItem(
      id: 'rede_eletrica',
      titulo: 'Rede Elétrica',
      subtitulo: 'Energia, iluminação e manutenção',
      descricao:
          'Gestão transparente de iluminação pública, ocorrências de queda de energia, manutenção preventiva e geração limpa comunitária.',
      icone: Icons.bolt_outlined,
      recursosPrevistos: [
        'Mapa de iluminação pública e pontos apagados',
        'Alertas de queda e manutenção programada',
        'Projetos de energia solar comunitária',
      ],
    ),
    ServicoPublicoItem(
      id: 'justica',
      titulo: 'Justiça',
      subtitulo: 'Mediação, direitos e assistência jurídica',
      descricao:
          'Acesso facilitado à defensoria, mediação comunitária de conflitos, transparência de processos e orientação sobre direitos.',
      icone: Icons.balance_outlined,
      recursosPrevistos: [
        'Orientação jurídica popular e defensoria',
        'Câmaras de mediação comunitária',
        'Acompanhamento transparente de demandas',
      ],
    ),
    ServicoPublicoItem(
      id: 'policia',
      titulo: 'Polícia e Segurança',
      subtitulo: 'Proteção comunitária e ocorrências',
      descricao:
          'Canal de segurança pública cidadã com transparência de rondas, prevenção, registro de ocorrências e controle social.',
      icone: Icons.shield_outlined,
      recursosPrevistos: [
        'Acionamento rápido e registro de ocorrências',
        'Indicadores abertos de segurança do bairro',
        'Conselhos comunitários de prevenção',
      ],
    ),
    ServicoPublicoItem(
      id: 'moradia',
      titulo: 'Moradia',
      subtitulo: 'Habitação digna e regularização',
      descricao:
          'Transparência em filas habitacionais, regularização fundiária, mutirões construtivos e projetos de moradia popular.',
      icone: Icons.home_work_outlined,
      recursosPrevistos: [
        'Fila transparente de programas habitacionais',
        'Regularização fundiária e assistência técnica',
        'Cooperativas e mutirões de reforma e construção',
      ],
    ),
    ServicoPublicoItem(
      id: 'assistencia_social',
      titulo: 'Assistência Social',
      subtitulo: 'Acolhimento, apoio e proteção',
      descricao:
          'Rede de apoio a famílias em vulnerabilidade, centros de referência, distribuição solidária e acompanhamento social.',
      icone: Icons.volunteer_activism_outlined,
      recursosPrevistos: [
        'Centros de acolhimento e CRAS próximos',
        'Cestas, benefícios e redes de solidariedade',
        'Acompanhamento de demandas familiares',
      ],
    ),
    ServicoPublicoItem(
      id: 'cultura_esporte_lazer',
      titulo: 'Cultura, Esporte e Lazer',
      subtitulo: 'Praças, eventos, arte e quadras',
      descricao:
          'Agenda cultural aberta, uso comunitário de quadras e centros culturais, oficinas esportivas e fomento a artistas locais.',
      icone: Icons.theater_comedy_outlined,
      recursosPrevistos: [
        'Agenda de eventos, oficinas e apresentações',
        'Reserva aberta de quadras e espaços culturais',
        'Fomento transparente para projetos culturais',
      ],
    ),
    ServicoPublicoItem(
      id: 'meio_ambiente',
      titulo: 'Meio Ambiente e Limpeza',
      subtitulo: 'Coleta, reciclagem e áreas verdes',
      descricao:
          'Rotas de coleta seletiva, pontos de reciclagem, cuidado com nascentes, arborização urbana e preservação ambiental.',
      icone: Icons.eco_outlined,
      recursosPrevistos: [
        'Horários de coleta e pontos de reciclagem',
        'Mapa de arborização e proteção de áreas verdes',
        'Mutirões de limpeza e compostagem comunitária',
      ],
    ),
    ServicoPublicoItem(
      id: 'defesa_civil_bombeiros',
      titulo: 'Defesa Civil e Bombeiros',
      subtitulo: 'Emergências, alertas e resgate',
      descricao:
          'Alertas climáticos em tempo real, prevenção de riscos, brigadas voluntárias e canal direto de apoio em emergências.',
      icone: Icons.local_fire_department_outlined,
      recursosPrevistos: [
        'Alertas de chuva, risco e áreas protegidas',
        'Rede de brigadas e voluntários locais',
        'Mapeamento preventivo de pontos críticos',
      ],
    ),
    ServicoPublicoItem(
      id: 'agricultura_abastecimento',
      titulo: 'Agricultura e Abastecimento',
      subtitulo: 'Feiras, hortas e segurança alimentar',
      descricao:
          'Apoio a produtores familiares, hortas urbanas comunitárias, feiras diretas e distribuição justa de alimentos.',
      icone: Icons.agriculture_outlined,
      recursosPrevistos: [
        'Mapa de hortas comunitárias e feiras locais',
        'Compra coletiva direta do produtor',
        'Cozinhas solidárias e bancos de alimentos',
      ],
    ),
    ServicoPublicoItem(
      id: 'tecnologia_conectividade',
      titulo: 'Tecnologia e Conectividade',
      subtitulo: 'Internet pública, inclusão e infraestrutura',
      descricao:
          'Pontos de Wi-Fi público, redes comunitárias locais, oficinas digitais e manutenção de infraestrutura tecnológica aberta.',
      icone: Icons.wifi_tethering_outlined,
      recursosPrevistos: [
        'Mapa de pontos de internet pública e comunitária',
        'Laboratórios abertos e inclusão digital',
        'Infraestrutura local-first e servidores comunitários',
      ],
    ),
  ];

  static ServicoPublicoItem? porId(String id) {
    for (final item in catalogo) {
      if (item.id == id) return item;
    }
    return null;
  }
}
