import 'package:flutter/material.dart';

/// Modelo de um item do catálogo de Serviços Públicos de Autogestão,
/// estruturado sob a Trindade Dialética: Solicitante ↔ Prestador ↔ Gerência.
class ServicoPublicoItem {
  final String id;
  final String titulo;
  final String subtitulo;
  final String descricao;
  final IconData icone;
  final List<String> recursosPrevistos;
  final String rotuloSolicitante;
  final String subtituloSolicitante;
  final IconData iconeSolicitante;
  final String rotuloPrestador;
  final String subtituloPrestador;
  final IconData iconePrestador;
  final String subtituloGerencia;
  final String rotuloRegistroOficial;

  const ServicoPublicoItem({
    required this.id,
    required this.titulo,
    required this.subtitulo,
    required this.descricao,
    required this.icone,
    required this.recursosPrevistos,
    required this.rotuloSolicitante,
    required this.subtituloSolicitante,
    required this.iconeSolicitante,
    required this.rotuloPrestador,
    required this.subtituloPrestador,
    required this.iconePrestador,
    this.subtituloGerencia =
        'Economia, remuneração, qualificações e problemas humanos ou técnicos',
    this.rotuloRegistroOficial = 'Registro / Comprovação Profissional',
  });

  static const List<ServicoPublicoItem> catalogo = [
    ServicoPublicoItem(
      id: 'educacao',
      titulo: 'Educação',
      subtitulo: 'Ensino autogerido, cursos, calendário e salas ao vivo',
      descricao:
          'Plataforma livre de ensino autogerido: cursos abertos ou financiados por pastas, cronograma compartilhado, fóruns, chamadas em grupo com tela compartilhada e transparência total.',
      icone: Icons.school_outlined,
      rotuloSolicitante: 'Aluno',
      subtituloSolicitante:
          'Meus cursos, catálogo disponível, calendário, aulas, fórum e notas',
      iconeSolicitante: Icons.menu_book_outlined,
      rotuloPrestador: 'Professor',
      subtituloPrestador:
          'Oferecer cursos, transmitir calendário, notas, relatórios e contrato',
      iconePrestador: Icons.cast_for_education_outlined,
      rotuloRegistroOficial: 'Formação / Diploma / Portfólio',
      recursosPrevistos: [
        'Cursos abertos, financiados por pastas ou diretos',
        'Calendário da turma, fórum e chamadas com tela compartilhada',
        'Notas individuais sob sigilo e relatórios públicos de turma',
        'Gerência aberta de contratos, qualificações e problemas da plataforma',
      ],
    ),
    ServicoPublicoItem(
      id: 'saude',
      titulo: 'Saúde',
      subtitulo: 'Atendimento transparente, consultas e telemedicina',
      descricao:
          'Rede autogerida de saúde com agendamento transparente, teleconsulta por vídeo, prontuário sob sigilo estrito e gerência aberta de contratos, filas e qualidade.',
      icone: Icons.medical_services_outlined,
      rotuloSolicitante: 'Paciente',
      subtituloSolicitante:
          'Marcar consultas, teleconsulta, receitas e prontuário sigiloso',
      iconeSolicitante: Icons.personal_injury_outlined,
      rotuloPrestador: 'Médico',
      subtituloPrestador:
          'Agenda, fila de pacientes, prontuário, clínica e timeline do cargo',
      iconePrestador: Icons.health_and_safety_outlined,
      rotuloRegistroOficial: 'CRM / COREN / CRP / CRO',
      recursosPrevistos: [
        'Agendamento presencial ou teleconsulta por vídeo',
        'Prontuário e receitas protegidos sob sigilo entre paciente e médico',
        'Clínicas e médicos vinculados como Perfis Profissionais',
        'Gerência transparente de filas, contratos e problemas da rede',
      ],
    ),
    ServicoPublicoItem(
      id: 'balcao_empregos',
      titulo: 'Balcão de Empregos',
      subtitulo: 'Vagas locais, cooperativas e ofícios',
      descricao:
          'Conexão direta entre trabalhadores, cooperativas e negócios locais com transparência de remuneração e formação profissional.',
      icone: Icons.work_outline,
      rotuloSolicitante: 'Trabalhador',
      subtituloSolicitante: 'Buscar vagas, ofícios e oportunidades locais',
      iconeSolicitante: Icons.person_search_outlined,
      rotuloPrestador: 'Coletivo / Ofertante',
      subtituloPrestador: 'Publicar vagas, contratos transparentes e cooperativas',
      iconePrestador: Icons.groups_outlined,
      rotuloRegistroOficial: 'Ofício / Portfólio / CNPJ',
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
      rotuloSolicitante: 'Tutor',
      subtituloSolicitante: 'Solicitar cuidado animal, vacinação e atendimento',
      iconeSolicitante: Icons.pets_outlined,
      rotuloPrestador: 'Veterinário',
      subtituloPrestador: 'Atender animais, clínicas e plantões comunitários',
      iconePrestador: Icons.medical_information_outlined,
      rotuloRegistroOficial: 'CRMV / Registro Profissional',
      recursosPrevistos: [
        'Hospitais e clínicas veterinárias mais próximas',
        'Profissionais disponíveis e plantões',
        'Campanhas de vacinação, castração e acolhimento',
      ],
    ),
    ServicoPublicoItem(
      id: 'transporte_publico',
      titulo: 'Transporte Público',
      subtitulo: 'Linhas, rotas e veículos ao vivo',
      descricao:
          'Visualização de linhas, horários, localização dos veículos em circulação e participação direta nas demandas de mobilidade.',
      icone: Icons.directions_bus_outlined,
      rotuloSolicitante: 'Passageiro',
      subtituloSolicitante: 'Solicitar rotas, linhas e relatar pontos',
      iconeSolicitante: Icons.hail_outlined,
      rotuloPrestador: 'Operador / Motorista',
      subtituloPrestador: 'Operar linhas, horários e manutenção coletiva',
      iconePrestador: Icons.directions_bus_filled_outlined,
      rotuloRegistroOficial: 'CNH / Habilitação de Transporte',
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
      rotuloSolicitante: 'Morador',
      subtituloSolicitante: 'Solicitar reparo de água, esgoto e drenagem',
      iconeSolicitante: Icons.home_outlined,
      rotuloPrestador: 'Técnico / Equipe',
      subtituloPrestador: 'Atender ocorrências e manutenção da rede',
      iconePrestador: Icons.engineering_outlined,
      rotuloRegistroOficial: 'CREA / Registro Técnico',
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
      rotuloSolicitante: 'Morador',
      subtituloSolicitante: 'Relatar ponto apagado, queda ou manutenção',
      iconeSolicitante: Icons.lightbulb_outline,
      rotuloPrestador: 'Eletricista / Equipe',
      subtituloPrestador: 'Executar reparos e projetos de energia limpa',
      iconePrestador: Icons.electrical_services_outlined,
      rotuloRegistroOficial: 'NR-10 / CREA / CFT',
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
      rotuloSolicitante: 'Cidadão',
      subtituloSolicitante: 'Pedir orientação jurídica ou mediação comunitária',
      iconeSolicitante: Icons.person_outline,
      rotuloPrestador: 'Advogado / Mediador',
      subtituloPrestador: 'Oferecer assistência jurídica e câmaras de mediação',
      iconePrestador: Icons.gavel_outlined,
      rotuloRegistroOficial: 'OAB / Certificado de Mediação',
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
      rotuloSolicitante: 'Cidadão',
      subtituloSolicitante: 'Registrar ocorrência ou pedido de apoio',
      iconeSolicitante: Icons.report_outlined,
      rotuloPrestador: 'Agente Comunitário',
      subtituloPrestador: 'Atuar na proteção comunitária e prevenção',
      iconePrestador: Icons.local_police_outlined,
      rotuloRegistroOficial: 'Credencial / Formação Comunitária',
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
      rotuloSolicitante: 'Família / Morador',
      subtituloSolicitante: 'Solicitar apoio habitacional ou regularização',
      iconeSolicitante: Icons.cottage_outlined,
      rotuloPrestador: 'Arquiteto / Mutirão',
      subtituloPrestador: 'Prestar assistência técnica e obras coletivas',
      iconePrestador: Icons.architecture_outlined,
      rotuloRegistroOficial: 'CAU / CREA / Cooperativa',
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
      rotuloSolicitante: 'Cidadão / Família',
      subtituloSolicitante: 'Solicitar acolhimento, cestas ou apoio social',
      iconeSolicitante: Icons.diversity_1_outlined,
      rotuloPrestador: 'Assistente / Voluntário',
      subtituloPrestador: 'Acompanhar demandas e redes de solidariedade',
      iconePrestador: Icons.handshake_outlined,
      rotuloRegistroOficial: 'CRESS / Registro Comunitário',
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
      rotuloSolicitante: 'Participante',
      subtituloSolicitante: 'Reservar quadras, eventos e oficinas culturais',
      iconeSolicitante: Icons.celebration_outlined,
      rotuloPrestador: 'Artista / Educador',
      subtituloPrestador: 'Promover oficinas, treinos e apresentações',
      iconePrestador: Icons.palette_outlined,
      rotuloRegistroOficial: 'Portfólio / CREF / Coletivo',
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
      rotuloSolicitante: 'Morador',
      subtituloSolicitante: 'Solicitar coleta seletiva, poda ou mutirão',
      iconeSolicitante: Icons.recycling_outlined,
      rotuloPrestador: 'Catador / Ambientalista',
      subtituloPrestador: 'Atuar em coleta, reciclagem e regeneração',
      iconePrestador: Icons.park_outlined,
      rotuloRegistroOficial: 'Cooperativa / CRBio / Registro',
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
      rotuloSolicitante: 'Cidadão',
      subtituloSolicitante: 'Sinalizar área de risco ou pedir apoio',
      iconeSolicitante: Icons.warning_amber_outlined,
      rotuloPrestador: 'Brigadista / Resgate',
      subtituloPrestador: 'Atuar em prevenção, vistoria e brigadas',
      iconePrestador: Icons.health_and_safety_outlined,
      rotuloRegistroOficial: 'Certificação de Brigada / Resgate',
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
      rotuloSolicitante: 'Consumidor / Bairro',
      subtituloSolicitante: 'Encomendar cestas, feiras e cozinhas solidárias',
      iconeSolicitante: Icons.shopping_basket_outlined,
      rotuloPrestador: 'Produtor / Horta',
      subtituloPrestador: 'Oferecer colheitas, sementes e abastecimento',
      iconePrestador: Icons.grass_outlined,
      rotuloRegistroOficial: 'CAF / Assentamento / Cooperativa',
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
      rotuloSolicitante: 'Usuário',
      subtituloSolicitante: 'Pedir suporte técnico, acesso ou oficina',
      iconeSolicitante: Icons.devices_outlined,
      rotuloPrestador: 'Desenvolvedor / Técnico',
      subtituloPrestador: 'Manter servidores, redes comunitárias e código',
      iconePrestador: Icons.terminal_outlined,
      rotuloRegistroOficial: 'Portfólio / Repositório / Técnico',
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
