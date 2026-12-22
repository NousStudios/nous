import 'package:flutter/foundation.dart';
import 'package:nous/src/features/delivery/models/configuracao_motorista.dart';
import 'package:nous/src/features/pdv/services/educacao_perfil_catalogo.dart';
import 'package:nous/src/features/pdv/models/agendamento_funcionamento.dart';
import 'package:nous/src/features/pdv/models/banner_loja.dart';
import 'package:nous/src/features/pdv/models/cargo_loja.dart';
import 'package:nous/src/features/pdv/models/categoria_loja.dart';
import 'package:nous/src/features/pdv/models/cliente.dart';
import 'package:nous/src/features/pdv/models/configuracoes_impressora.dart';
import 'package:nous/src/features/pdv/models/faixa_frete_km.dart';
import 'package:nous/src/features/pdv/models/fornecedor.dart';
import 'package:nous/src/features/pdv/models/gasto_diario.dart';
import 'package:nous/src/features/pdv/models/gasto_fixo.dart';
import 'package:nous/src/features/pdv/models/contrato_trabalho_membro.dart';
import 'package:nous/src/features/pdv/models/registro_ponto_membro.dart';
import 'package:nous/src/features/pdv/models/escala_trabalho_membro.dart';
import 'package:nous/src/features/pdv/models/grupo_componentes_loja.dart';
import 'package:nous/src/features/pdv/models/item_loja.dart';
import 'package:nous/src/features/pdv/models/membro_loja.dart';
import 'package:nous/src/features/pdv/models/mesa_loja.dart';
import 'package:nous/src/features/pdv/models/movimento_estoque.dart';
import 'package:nous/src/features/pdv/models/pagamento_funcionario.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/models/pedido_programado.dart';
import 'package:nous/src/features/pdv/models/registro_acao.dart';
import 'package:nous/src/features/pdv/models/turno_caixa.dart';

class Loja {
  final String id;
  final String cpfDonoOriginal;

  final String nome;
  final String cnpj;
  final String telefone;
  final String endereco;
  final String numero;
  final String cidade;
  final String cep;
  final String email;
  final String redesSociais;
  final String categorias;
  final String tags;
  final String logo;

  final List<CategoriaLoja> categoriasLoja;
  final List<ItemLoja> itensLoja;
  final List<GrupoComponentesLoja> gruposComponentesLoja;
  final List<Cliente> clientesLoja;
  final List<Fornecedor> fornecedoresLoja;
  final List<PedidoLoja> pedidosLoja;
  final List<RegistroAcao> acoes;
  final List<MembroLoja> membros;
  final List<CargoLoja> cargosPersonalizados;
  final Map<String, Map<String, bool>> permissoesCargosNativos;
  final List<MesaLoja> mesas;
  final List<MovimentoEstoque> movimentosEstoque;
  final List<PagamentoFuncionario> pagamentosFuncionarios;
  final List<TurnoCaixa> turnosCaixa;
  final List<PedidoProgramado> pedidosProgramados;
  final List<GastoDiario> gastosDiarios;
  final List<GastoFixo> gastosFixos;
  final List<ContratoTrabalhoMembro> contratosTrabalho;
  final List<RegistroPontoMembro> registrosPonto;
  final List<EscalaTrabalhoMembro> escalasTrabalho;

  final List<String> galeria;
  final List<String> arquivos;
  final List<String> musicas;
  final List<String> videos;
  final List<String> arquivosAudio;
  final Map<String, String> descricoesAnexos;

  final ConfiguracoesImpressora configuracoesImpressora;
  final int tempoConclusaoMinutos;
  final bool perguntarBaixaEstoqueAoVender;
  final List<FaixaFreteKm> faixasFreteKm;
  final List<BannerLoja> bannersLoja;
  final double pedidoMinimoEntrega;
  final bool permitirAgendamentoWeb;
  final Map<String, String> sonsAlertas;
  final Map<String, String> atalhosTeclado;
  final bool layoutExpandido;
  final String tipoLayoutMaior;
  final bool aberta;
  final AgendamentoFuncionamento agendamento;
  final String biografiaPublica;

  /// Retorna `true` se a loja está aberta agora (respeitando sobrescrita manual e agendamento automático).
  bool get abertaEfetiva {
    if (!agendamento.ativo) return aberta;
    final agora = DateTime.now();
    if (agendamento.temSobrescritaManualAtiva(agora)) return aberta;
    return agendamento.estaNoPeriodoAtivo(agora);
  }
  final List<String> linksPublicos;
  final String corFundoPerfilHex;
  final String corDestaquePerfilHex;
  final double? latitude;
  final double? longitude;
  final ConfiguracaoMotorista? configuracaoMotorista;
  final String subcategoriaEducacao;
  final String disciplinaEducacao;
  final List<String> disciplinasEducacao;

  List<String> get disciplinasEfetivasEducacao {
    if (disciplinasEducacao.isNotEmpty) {
      return disciplinasEducacao
          .map((d) => d.trim())
          .where((d) => d.isNotEmpty)
          .toList();
    }
    final principal = disciplinaEducacao.trim();
    return principal.isNotEmpty ? [principal] : const [];
  }
  final List<String> titulacoesEducacao;
  final List<String> diplomasEducacao;
  final String registroProfissionalEducacao;
  final bool atuacaoOnlineEducacao;
  final DateTime? dadosAtualizadosEm;
  final DateTime? atualizadaEm;
  final bool excluido;

  bool get ehRestaurante =>
      categorias.toLowerCase().contains('restaurante');

  bool get ehFretesEViagens {
    final cat = categorias.toLowerCase();
    return cat.contains('frete') || cat.contains('viagen');
  }

  bool get ehEducacao {
    final cat = categorias.toLowerCase();
    return cat.contains('educa') ||
        cat.contains('professor') ||
        cat.contains('escola');
  }

  bool get ehPerfilProfessor {
    if (!ehEducacao) return false;
    if (subcategoriaEducacao == EducacaoPerfilCatalogo.subcategoriaProfessor) {
      return true;
    }
    if (subcategoriaEducacao == EducacaoPerfilCatalogo.subcategoriaInstituicao) {
      return false;
    }
    final cat = categorias.toLowerCase();
    return cat.contains('professor') ||
        (!cat.contains('escola') && !cat.contains('institui'));
  }

  bool get ehInstituicaoEnsino {
    if (!ehEducacao) return false;
    if (subcategoriaEducacao == EducacaoPerfilCatalogo.subcategoriaInstituicao) {
      return true;
    }
    if (subcategoriaEducacao == EducacaoPerfilCatalogo.subcategoriaProfessor) {
      return false;
    }
    final cat = categorias.toLowerCase();
    return cat.contains('escola') || cat.contains('institui');
  }

  /// Nome exibido publicamente no app (com prefixo `Prof.` + maior titulação quando aplicável).
  String get nomeExibicaoPublica {
    if (ehEducacao && ehPerfilProfessor) {
      return EducacaoPerfilCatalogo.formatarNomeProfessor(
        nome,
        titulacoesEducacao,
      );
    }
    return nome;
  }

  bool get ehSaude {
    final cat = categorias.toLowerCase();
    return cat.contains('saúde') ||
        cat.contains('saude') ||
        cat.contains('clínica') ||
        cat.contains('clinica') ||
        cat.contains('médic') ||
        cat.contains('medic');
  }

  bool get ehServicoPublico {
    final cat = categorias.toLowerCase();
    return ehEducacao ||
        ehSaude ||
        cat.contains('serviço público') ||
        cat.contains('servico publico') ||
        cat.contains('coletivo');
  }

  /// Rótulo contextual da aba principal da vitrine pública deste perfil.
  String get rotuloAbaPrincipalVitrine {
    if (ehEducacao) return 'Cursos';
    if (ehSaude) return 'Consultas';
    if (ehFretesEViagens) return 'Fretes';
    if (ehServicoPublico) return 'Serviços';
    if (ehRestaurante) return 'Cardápio';
    return 'Compras';
  }

  /// Rótulo contextual do contador de ofertas no cabeçalho público.
  String get rotuloContagemItensVitrine {
    if (ehEducacao) return 'Cursos';
    if (ehSaude) return 'Agendas';
    if (ehRestaurante) return 'Pratos';
    return 'Itens';
  }

  List<MesaLoja> get mesasAtivas =>
      mesas.where((m) => !m.excluido).toList();

  List<ItemLoja> get itensAtivos =>
      itensLoja.where((i) => !i.excluido).toList();

  List<CategoriaLoja> get categoriasAtivas =>
      categoriasLoja.where((c) => !c.excluido).toList();

  List<GrupoComponentesLoja> get gruposComponentesAtivos =>
      gruposComponentesLoja.where((g) => !g.excluido).toList();

  List<Fornecedor> get fornecedoresAtivos =>
      fornecedoresLoja.where((f) => !f.excluido).toList();

  List<CargoLoja> get cargosAtivos =>
      cargosPersonalizados.where((c) => !c.excluido).toList();

  List<GastoFixo> get gastosFixosAtivos =>
      gastosFixos.where((g) => !g.excluido).toList();

  List<PedidoProgramado> get pedidosProgramadosAtivos =>
      pedidosProgramados.where((p) => !p.excluido).toList();

  /// Retorna o estado real do layout expandido respeitando o dispositivo ativo.
  /// Em celulares (Android e iOS), retorna sempre falso para prevenir desaparecimento de botões.
  bool get layoutExpandidoEfetivo {
    if (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS) {
      return false;
    }
    return layoutExpandido;
  }

  const Loja({
    required this.id,
    this.cpfDonoOriginal = '',
    required this.nome,
    required this.cnpj,
    required this.telefone,
    required this.endereco,
    required this.numero,
    this.cidade = '',
    this.cep = '',
    required this.email,
    this.redesSociais = '',
    required this.categorias,
    required this.tags,
    this.logo = '',
    this.categoriasLoja = const [],
    this.itensLoja = const [],
    this.gruposComponentesLoja = const [],
    this.clientesLoja = const [],
    this.fornecedoresLoja = const [],
    this.pedidosLoja = const [],
    this.acoes = const [],
    this.membros = const [],
    this.cargosPersonalizados = const [],
    this.permissoesCargosNativos = const {},
    this.mesas = const [],
    this.movimentosEstoque = const [],
    this.pagamentosFuncionarios = const [],
    this.turnosCaixa = const [],
    this.pedidosProgramados = const [],
    this.gastosDiarios = const [],
    this.gastosFixos = const [],
    this.contratosTrabalho = const [],
    this.registrosPonto = const [],
    this.escalasTrabalho = const [],
    this.galeria = const [],
    this.arquivos = const [],
    this.musicas = const [],
    this.videos = const [],
    this.arquivosAudio = const [],
    this.descricoesAnexos = const {},
    this.configuracoesImpressora = const ConfiguracoesImpressora(),
    this.tempoConclusaoMinutos = 0,
    this.perguntarBaixaEstoqueAoVender = true,
    this.faixasFreteKm = const [],
    this.bannersLoja = const [],
    this.pedidoMinimoEntrega = 0.0,
    this.permitirAgendamentoWeb = false,
    this.sonsAlertas = const {},
    this.atalhosTeclado = const {},
    this.layoutExpandido = false,
    this.tipoLayoutMaior = 'painel_duplo',
    this.aberta = false,
    this.agendamento = const AgendamentoFuncionamento(),
    this.biografiaPublica = '',
    this.linksPublicos = const [],
    this.corFundoPerfilHex = '',
    this.corDestaquePerfilHex = '',
    this.latitude,
    this.longitude,
    this.configuracaoMotorista,
    this.subcategoriaEducacao = '',
    this.disciplinaEducacao = '',
    this.disciplinasEducacao = const [],
    this.titulacoesEducacao = const [],
    this.diplomasEducacao = const [],
    this.registroProfissionalEducacao = '',
    this.atuacaoOnlineEducacao = false,
    this.dadosAtualizadosEm,
    this.atualizadaEm,
    this.excluido = false,
  });

  Loja copyWith({
    String? cpfDonoOriginal,
    String? nome,
    String? cnpj,
    String? telefone,
    String? endereco,
    String? numero,
    String? cidade,
    String? cep,
    String? email,
    String? redesSociais,
    String? categorias,
    String? tags,
    String? logo,
    List<CategoriaLoja>? categoriasLoja,
    List<ItemLoja>? itensLoja,
    List<GrupoComponentesLoja>? gruposComponentesLoja,
    List<Cliente>? clientesLoja,
    List<Fornecedor>? fornecedoresLoja,
    List<PedidoLoja>? pedidosLoja,
    List<RegistroAcao>? acoes,
    List<MembroLoja>? membros,
    List<CargoLoja>? cargosPersonalizados,
    Map<String, Map<String, bool>>? permissoesCargosNativos,
    List<MesaLoja>? mesas,
    List<MovimentoEstoque>? movimentosEstoque,
    List<PagamentoFuncionario>? pagamentosFuncionarios,
    List<TurnoCaixa>? turnosCaixa,
    List<PedidoProgramado>? pedidosProgramados,
    List<GastoDiario>? gastosDiarios,
    List<GastoFixo>? gastosFixos,
    List<ContratoTrabalhoMembro>? contratosTrabalho,
    List<RegistroPontoMembro>? registrosPonto,
    List<EscalaTrabalhoMembro>? escalasTrabalho,
    List<String>? galeria,
    List<String>? arquivos,
    List<String>? musicas,
    List<String>? videos,
    List<String>? arquivosAudio,
    Map<String, String>? descricoesAnexos,
    ConfiguracoesImpressora? configuracoesImpressora,
    int? tempoConclusaoMinutos,
    bool? perguntarBaixaEstoqueAoVender,
    List<FaixaFreteKm>? faixasFreteKm,
    List<BannerLoja>? bannersLoja,
    double? pedidoMinimoEntrega,
    bool? permitirAgendamentoWeb,
    Map<String, String>? sonsAlertas,
    Map<String, String>? atalhosTeclado,
    bool? layoutExpandido,
    String? tipoLayoutMaior,
    bool? aberta,
    AgendamentoFuncionamento? agendamento,
    String? biografiaPublica,
    List<String>? linksPublicos,
    String? corFundoPerfilHex,
    String? corDestaquePerfilHex,
    double? latitude,
    double? longitude,
    ConfiguracaoMotorista? configuracaoMotorista,
    String? subcategoriaEducacao,
    String? disciplinaEducacao,
    List<String>? disciplinasEducacao,
    List<String>? titulacoesEducacao,
    List<String>? diplomasEducacao,
    String? registroProfissionalEducacao,
    bool? atuacaoOnlineEducacao,
    DateTime? dadosAtualizadosEm,
    DateTime? atualizadaEm,
    bool? excluido,
  }) {
    return Loja(
      id: id,
      cpfDonoOriginal: cpfDonoOriginal ?? this.cpfDonoOriginal,
      nome: nome ?? this.nome,
      cnpj: cnpj ?? this.cnpj,
      telefone: telefone ?? this.telefone,
      endereco: endereco ?? this.endereco,
      numero: numero ?? this.numero,
      cidade: cidade ?? this.cidade,
      cep: cep ?? this.cep,
      email: email ?? this.email,
      redesSociais: redesSociais ?? this.redesSociais,
      categorias: categorias ?? this.categorias,
      tags: tags ?? this.tags,
      logo: logo ?? this.logo,
      categoriasLoja: categoriasLoja ?? this.categoriasLoja,
      itensLoja: itensLoja ?? this.itensLoja,
      gruposComponentesLoja:
          gruposComponentesLoja ?? this.gruposComponentesLoja,
      clientesLoja: clientesLoja ?? this.clientesLoja,
      fornecedoresLoja: fornecedoresLoja ?? this.fornecedoresLoja,
      pedidosLoja: pedidosLoja ?? this.pedidosLoja,
      acoes: acoes ?? this.acoes,
      membros: membros ?? this.membros,
      cargosPersonalizados: cargosPersonalizados ?? this.cargosPersonalizados,
      permissoesCargosNativos:
          permissoesCargosNativos ?? this.permissoesCargosNativos,
      mesas: mesas ?? this.mesas,
      movimentosEstoque: movimentosEstoque ?? this.movimentosEstoque,
      pagamentosFuncionarios:
          pagamentosFuncionarios ?? this.pagamentosFuncionarios,
      turnosCaixa: turnosCaixa ?? this.turnosCaixa,
      pedidosProgramados: pedidosProgramados ?? this.pedidosProgramados,
      gastosDiarios: gastosDiarios ?? this.gastosDiarios,
      gastosFixos: gastosFixos ?? this.gastosFixos,
      contratosTrabalho: contratosTrabalho ?? this.contratosTrabalho,
      registrosPonto: registrosPonto ?? this.registrosPonto,
      escalasTrabalho: escalasTrabalho ?? this.escalasTrabalho,
      galeria: galeria ?? this.galeria,
      arquivos: arquivos ?? this.arquivos,
      musicas: musicas ?? this.musicas,
      videos: videos ?? this.videos,
      arquivosAudio: arquivosAudio ?? this.arquivosAudio,
      descricoesAnexos: descricoesAnexos ?? this.descricoesAnexos,
      configuracoesImpressora:
          configuracoesImpressora ?? this.configuracoesImpressora,
      tempoConclusaoMinutos:
          tempoConclusaoMinutos ?? this.tempoConclusaoMinutos,
      perguntarBaixaEstoqueAoVender:
          perguntarBaixaEstoqueAoVender ?? this.perguntarBaixaEstoqueAoVender,
      faixasFreteKm: faixasFreteKm ?? this.faixasFreteKm,
      bannersLoja: bannersLoja ?? this.bannersLoja,
      pedidoMinimoEntrega: pedidoMinimoEntrega ?? this.pedidoMinimoEntrega,
      permitirAgendamentoWeb:
          permitirAgendamentoWeb ?? this.permitirAgendamentoWeb,
      sonsAlertas: sonsAlertas ?? this.sonsAlertas,
      atalhosTeclado: atalhosTeclado ?? this.atalhosTeclado,
      layoutExpandido: layoutExpandido ?? this.layoutExpandido,
      tipoLayoutMaior: tipoLayoutMaior ?? this.tipoLayoutMaior,
      aberta: aberta ?? this.aberta,
      agendamento: agendamento ?? this.agendamento,
      biografiaPublica: biografiaPublica ?? this.biografiaPublica,
      linksPublicos: linksPublicos ?? this.linksPublicos,
      corFundoPerfilHex: corFundoPerfilHex ?? this.corFundoPerfilHex,
      corDestaquePerfilHex: corDestaquePerfilHex ?? this.corDestaquePerfilHex,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      configuracaoMotorista:
          configuracaoMotorista ?? this.configuracaoMotorista,
      subcategoriaEducacao: subcategoriaEducacao ?? this.subcategoriaEducacao,
      disciplinaEducacao: disciplinaEducacao ?? this.disciplinaEducacao,
      disciplinasEducacao: disciplinasEducacao ?? this.disciplinasEducacao,
      titulacoesEducacao: titulacoesEducacao ?? this.titulacoesEducacao,
      diplomasEducacao: diplomasEducacao ?? this.diplomasEducacao,
      registroProfissionalEducacao:
          registroProfissionalEducacao ?? this.registroProfissionalEducacao,
      atuacaoOnlineEducacao:
          atuacaoOnlineEducacao ?? this.atuacaoOnlineEducacao,
      dadosAtualizadosEm: dadosAtualizadosEm ?? this.dadosAtualizadosEm,
      atualizadaEm: atualizadaEm ?? this.atualizadaEm,
      excluido: excluido ?? this.excluido,
    );
  }

  Map<String, dynamic> toJson({bool incluirColecoesExtraidas = true}) {
    return {
      'id': id,
      'cpfDonoOriginal': cpfDonoOriginal,
      'nome': nome,
      'cnpj': cnpj,
      'telefone': telefone,
      'endereco': endereco,
      'numero': numero,
      'cidade': cidade,
      'cep': cep,
      'email': email,
      'redesSociais': redesSociais,
      'categorias': categorias,
      'tags': tags,
      'logo': logo,
      'categoriasLoja': categoriasLoja.map((c) => c.toJson()).toList(),
      'itensLoja': itensLoja.map((i) => i.toJson()).toList(),
      'gruposComponentesLoja':
          gruposComponentesLoja.map((g) => g.toJson()).toList(),
      'clientesLoja': incluirColecoesExtraidas
          ? clientesLoja.map((c) => c.toJson()).toList()
          : const <Map<String, dynamic>>[],
      'fornecedoresLoja':
          fornecedoresLoja.map((f) => f.toJson()).toList(),
      'pedidosLoja': incluirColecoesExtraidas
          ? pedidosLoja.map((p) => p.toJson()).toList()
          : const <Map<String, dynamic>>[],
      'acoes': incluirColecoesExtraidas
          ? acoes.map((a) => a.toJson()).toList()
          : const <Map<String, dynamic>>[],
      'membros': membros.map((m) => m.toJson()).toList(),
      'cargosPersonalizados':
          cargosPersonalizados.map((c) => c.toJson()).toList(),
      'permissoesCargosNativos': permissoesCargosNativos.map(
        (cargo, perms) => MapEntry(cargo, perms),
      ),
      'mesas': mesas.map((m) => m.toJson()).toList(),
      'movimentosEstoque': incluirColecoesExtraidas
          ? movimentosEstoque.map((m) => m.toJson()).toList()
          : const <Map<String, dynamic>>[],
      'pagamentosFuncionarios': incluirColecoesExtraidas
          ? pagamentosFuncionarios.map((p) => p.toJson()).toList()
          : const <Map<String, dynamic>>[],
      'turnosCaixa': incluirColecoesExtraidas
          ? turnosCaixa.map((t) => t.toJson()).toList()
          : const <Map<String, dynamic>>[],
      'pedidosProgramados':
          pedidosProgramados.map((p) => p.toJson()).toList(),
      'gastosDiarios': incluirColecoesExtraidas
          ? gastosDiarios.map((g) => g.toJson()).toList()
          : const <Map<String, dynamic>>[],
      'gastosFixos': gastosFixos.map((g) => g.toJson()).toList(),
      'contratosTrabalho': contratosTrabalho.map((c) => c.toJson()).toList(),
      'registrosPonto': incluirColecoesExtraidas
          ? registrosPonto.map((r) => r.toJson()).toList()
          : const <Map<String, dynamic>>[],
      'escalasTrabalho': escalasTrabalho.map((e) => e.toJson()).toList(),
      'galeria': galeria,
      'arquivos': arquivos,
      'musicas': musicas,
      'videos': videos,
      'arquivosAudio': arquivosAudio,
      'descricoesAnexos': descricoesAnexos,
      'configuracoesImpressora': configuracoesImpressora.toJson(),
      'tempoConclusaoMinutos': tempoConclusaoMinutos,
      'perguntarBaixaEstoqueAoVender': perguntarBaixaEstoqueAoVender,
      'faixasFreteKm': faixasFreteKm.map((f) => f.toJson()).toList(),
      'bannersLoja': bannersLoja.map((b) => b.toJson()).toList(),
      'pedidoMinimoEntrega': pedidoMinimoEntrega,
      'permitirAgendamentoWeb': permitirAgendamentoWeb,
      'sonsAlertas': sonsAlertas,
      'atalhosTeclado': atalhosTeclado,
      'layoutExpandido': layoutExpandido,
      'tipoLayoutMaior': tipoLayoutMaior,
      'aberta': aberta,
      'agendamento': agendamento.toJson(),
      'biografiaPublica': biografiaPublica,
      'linksPublicos': linksPublicos,
      'corFundoPerfilHex': corFundoPerfilHex,
      'corDestaquePerfilHex': corDestaquePerfilHex,
      if (latitude != null) 'latitude': latitude,
      if (longitude != null) 'longitude': longitude,
      if (configuracaoMotorista != null)
        'configuracaoMotorista': configuracaoMotorista!.toJson(),
      'subcategoriaEducacao': subcategoriaEducacao,
      'disciplinaEducacao': disciplinaEducacao,
      'disciplinasEducacao': disciplinasEducacao,
      'titulacoesEducacao': titulacoesEducacao,
      'diplomasEducacao': diplomasEducacao,
      'registroProfissionalEducacao': registroProfissionalEducacao,
      'atuacaoOnlineEducacao': atuacaoOnlineEducacao,
      if (dadosAtualizadosEm != null)
        'dadosAtualizadosEm': dadosAtualizadosEm!.toIso8601String(),
      if (atualizadaEm != null)
        'atualizadaEm': atualizadaEm!.toIso8601String(),
      'excluido': excluido,
    };
  }

  factory Loja.fromJson(Map<String, dynamic> json) {
    return Loja(
      id: json['id'] as String,
      cpfDonoOriginal: json['cpfDonoOriginal'] as String? ?? '',
      nome: json['nome'] as String,
      cnpj: json['cnpj'] as String,
      telefone: json['telefone'] as String,
      endereco: json['endereco'] as String,
      numero: json['numero'] as String,
      cidade: json['cidade'] as String? ?? '',
      cep: json['cep'] as String? ?? '',
      email: json['email'] as String,
      redesSociais: json['redesSociais'] as String? ?? '',
      categorias: json['categorias'] as String,
      tags: json['tags'] as String,
      logo: json['logo'] as String? ?? '',
      categoriasLoja: (json['categoriasLoja'] as List<dynamic>? ?? const [])
          .map((item) => CategoriaLoja.fromJson(item as Map<String, dynamic>))
          .toList(),
      itensLoja: (json['itensLoja'] as List<dynamic>? ?? const [])
          .map((item) => ItemLoja.fromJson(item as Map<String, dynamic>))
          .toList(),
      gruposComponentesLoja:
          (json['gruposComponentesLoja'] as List<dynamic>? ?? const [])
              .map((item) =>
                  GrupoComponentesLoja.fromJson(item as Map<String, dynamic>))
              .toList(),
      clientesLoja: (json['clientesLoja'] as List<dynamic>? ?? const [])
          .map((item) => Cliente.fromJson(item as Map<String, dynamic>))
          .toList(),
      fornecedoresLoja:
          (json['fornecedoresLoja'] as List<dynamic>? ?? const [])
              .map((item) => Fornecedor.fromJson(item as Map<String, dynamic>))
              .toList(),
      pedidosLoja: (json['pedidosLoja'] as List<dynamic>? ?? const [])
          .map((item) => PedidoLoja.fromJson(item as Map<String, dynamic>))
          .toList(),
      acoes: (json['acoes'] as List<dynamic>? ?? const [])
          .map((item) => RegistroAcao.fromJson(item as Map<String, dynamic>))
          .toList(),
      membros: (json['membros'] as List<dynamic>? ?? const [])
          .map((item) => MembroLoja.fromJson(item as Map<String, dynamic>))
          .toList(),
      cargosPersonalizados:
          (json['cargosPersonalizados'] as List<dynamic>? ?? const [])
              .map((item) => CargoLoja.fromJson(item as Map<String, dynamic>))
              .toList(),
      permissoesCargosNativos:
          (json['permissoesCargosNativos'] as Map<String, dynamic>?)?.map(
                (cargo, perms) => MapEntry(
                  cargo,
                  (perms as Map<String, dynamic>?)?.map(
                        (k, v) => MapEntry(k, v as bool? ?? false),
                      ) ??
                      const {},
                ),
              ) ??
              const {},
      mesas: (json['mesas'] as List<dynamic>? ?? const [])
          .map((item) => MesaLoja.fromJson(item as Map<String, dynamic>))
          .toList(),
      movimentosEstoque:
          (json['movimentosEstoque'] as List<dynamic>? ?? const [])
              .map((item) =>
                  MovimentoEstoque.fromJson(item as Map<String, dynamic>))
              .toList(),
      pagamentosFuncionarios:
          (json['pagamentosFuncionarios'] as List<dynamic>? ?? const [])
              .map((item) =>
                  PagamentoFuncionario.fromJson(item as Map<String, dynamic>))
              .toList(),
      turnosCaixa: (json['turnosCaixa'] as List<dynamic>? ?? const [])
          .map((item) => TurnoCaixa.fromJson(item as Map<String, dynamic>))
          .toList(),
      pedidosProgramados:
          (json['pedidosProgramados'] as List<dynamic>? ?? const [])
              .map((item) =>
                  PedidoProgramado.fromJson(item as Map<String, dynamic>))
              .toList(),
      gastosDiarios: (json['gastosDiarios'] as List<dynamic>? ?? const [])
          .map((item) => GastoDiario.fromJson(item as Map<String, dynamic>))
          .toList(),
      gastosFixos: (json['gastosFixos'] as List<dynamic>? ?? const [])
          .map((item) => GastoFixo.fromJson(item as Map<String, dynamic>))
          .toList(),
      contratosTrabalho: (json['contratosTrabalho'] as List<dynamic>? ?? const [])
          .map((item) => ContratoTrabalhoMembro.fromJson(item as Map<String, dynamic>))
          .toList(),
      registrosPonto: (json['registrosPonto'] as List<dynamic>? ?? const [])
          .map((item) => RegistroPontoMembro.fromJson(item as Map<String, dynamic>))
          .toList(),
      escalasTrabalho: (json['escalasTrabalho'] as List<dynamic>? ?? const [])
          .map((item) => EscalaTrabalhoMembro.fromJson(item as Map<String, dynamic>))
          .toList(),
      galeria: (json['galeria'] as List<dynamic>? ?? const [])
          .map((item) => item.toString())
          .toList(),
      arquivos: (json['arquivos'] as List<dynamic>? ?? const [])
          .map((item) => item.toString())
          .toList(),
      musicas: (json['musicas'] as List<dynamic>? ?? const [])
          .map((item) => item.toString())
          .toList(),
      videos: (json['videos'] as List<dynamic>? ?? const [])
          .map((item) => item.toString())
          .toList(),
      arquivosAudio: (json['arquivosAudio'] as List<dynamic>? ?? const [])
          .map((item) => item.toString())
          .toList(),
      descricoesAnexos:
          (json['descricoesAnexos'] as Map<String, dynamic>? ?? const {})
              .map((k, v) => MapEntry(k.toString(), v.toString())),
      configuracoesImpressora: json['configuracoesImpressora'] == null
          ? const ConfiguracoesImpressora()
          : ConfiguracoesImpressora.fromJson(
              json['configuracoesImpressora'] as Map<String, dynamic>,
            ),
      tempoConclusaoMinutos:
          (json['tempoConclusaoMinutos'] as num?)?.toInt() ?? 0,
      perguntarBaixaEstoqueAoVender:
          json['perguntarBaixaEstoqueAoVender'] as bool? ?? true,
      faixasFreteKm: (json['faixasFreteKm'] as List<dynamic>?)
              ?.whereType<Map>()
              .map((e) => FaixaFreteKm.fromJson(Map<String, dynamic>.from(e)))
              .toList() ??
          const [],
      bannersLoja: (json['bannersLoja'] as List<dynamic>?)
              ?.whereType<Map>()
              .map((e) => BannerLoja.fromJson(Map<String, dynamic>.from(e)))
              .toList() ??
          const [],
      pedidoMinimoEntrega:
          (json['pedidoMinimoEntrega'] as num?)?.toDouble() ?? 0.0,
      permitirAgendamentoWeb: json['permitirAgendamentoWeb'] as bool? ?? false,
      sonsAlertas:
          (json['sonsAlertas'] as Map<dynamic, dynamic>? ?? const {})
              .map((k, v) => MapEntry(k.toString(), v.toString())),
      atalhosTeclado:
          (json['atalhosTeclado'] as Map<dynamic, dynamic>? ?? const {})
              .map((k, v) => MapEntry(k.toString(), v.toString())),
      layoutExpandido: json['layoutExpandido'] as bool? ?? false,
      tipoLayoutMaior: json['tipoLayoutMaior'] as String? ?? 'painel_duplo',
      aberta: json['aberta'] as bool? ?? false,
      agendamento: json['agendamento'] is Map<String, dynamic>
          ? AgendamentoFuncionamento.fromJson(
              json['agendamento'] as Map<String, dynamic>,
            )
          : const AgendamentoFuncionamento(),
      biografiaPublica: json['biografiaPublica'] as String? ?? '',
      linksPublicos: (json['linksPublicos'] as List<dynamic>? ?? const [])
          .map((item) => item.toString())
          .where((item) => item.isNotEmpty)
          .toList(),
      corFundoPerfilHex: json['corFundoPerfilHex'] as String? ?? '',
      corDestaquePerfilHex: json['corDestaquePerfilHex'] as String? ?? '',
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      configuracaoMotorista: json['configuracaoMotorista'] is Map<String, dynamic>
          ? ConfiguracaoMotorista.fromJson(
              json['configuracaoMotorista'] as Map<String, dynamic>,
            )
          : null,
      subcategoriaEducacao: json['subcategoriaEducacao'] as String? ?? '',
      disciplinaEducacao: json['disciplinaEducacao'] as String? ?? '',
      disciplinasEducacao: () {
        final lista = (json['disciplinasEducacao'] as List<dynamic>?)
                ?.map((e) => e.toString().trim())
                .where((e) => e.isNotEmpty)
                .toList() ??
            const <String>[];
        if (lista.isNotEmpty) return lista;
        final disc = (json['disciplinaEducacao'] as String? ?? '').trim();
        return disc.isNotEmpty ? <String>[disc] : const <String>[];
      }(),
      titulacoesEducacao:
          (json['titulacoesEducacao'] as List<dynamic>? ?? const [])
              .map((item) => item.toString())
              .where((item) => item.isNotEmpty)
              .toList(),
      diplomasEducacao:
          (json['diplomasEducacao'] as List<dynamic>? ?? const [])
              .map((item) => item.toString())
              .where((item) => item.isNotEmpty)
              .toList(),
      registroProfissionalEducacao:
          json['registroProfissionalEducacao'] as String? ?? '',
      atuacaoOnlineEducacao:
          json['atuacaoOnlineEducacao'] as bool? ?? false,
      dadosAtualizadosEm: json['dadosAtualizadosEm'] != null
          ? DateTime.tryParse(json['dadosAtualizadosEm'] as String)
          : null,
      atualizadaEm: json['atualizadaEm'] != null
          ? DateTime.tryParse(json['atualizadaEm'] as String)
          : null,
      excluido: json['excluido'] as bool? ?? false,
    );
  }

  TurnoCaixa? get turnoCaixaAberto =>
      turnosCaixa.where((t) => !t.excluido && t.aberto).firstOrNull;

  /// Retorna uma visão pública e segura da Loja (Cardápio Digital Público),
  /// ocultando estritamente dados financeiros, listas de fornecedores, clientes com fiado,
  /// auditorias e histórico de pedidos de terceiros.
  List<BannerLoja> get bannersAtivos =>
      bannersLoja.where((b) => b.ativo && !b.excluido && b.temConteudo).toList();

  Loja toVisaoPublica() {
    return copyWith(
      categoriasLoja: categoriasAtivas,
      itensLoja: itensAtivos,
      gruposComponentesLoja: gruposComponentesAtivos,
      cargosPersonalizados: cargosAtivos,
      bannersLoja: bannersAtivos,
      clientesLoja: const [],
      fornecedoresLoja: const [],
      pedidosLoja: const [],
      acoes: const [],
      movimentosEstoque: const [],
      pagamentosFuncionarios: const [],
      turnosCaixa: const [],
      pedidosProgramados: const [],
      gastosDiarios: const [],
      gastosFixos: const [],
      contratosTrabalho: const [],
      registrosPonto: const [],
      escalasTrabalho: const [],
      membros: const [],
      configuracoesImpressora: const ConfiguracoesImpressora(),
      configuracaoMotorista: configuracaoMotorista?.toVisaoPublica(),
    );
  }

  Map<String, String> get atalhosTecladoEfetivos => {
        'F1': 'Desativado',
        'F2': 'Desativado',
        'F3': 'Desativado',
        'F4': 'Desativado',
        'F5': 'Desativado',
        'F6': 'Desativado',
        'F7': 'Desativado',
        'F8': 'Desativado',
        'F9': 'Desativado',
        'F10': 'Desativado',
        'F11': 'Tela Cheia',
        'F12': 'Desativado',
        'Esc': 'Voltar / Fechar Janela',
        ...atalhosTeclado,
      };

  static Map<String, bool> permissoesPadraoPorPapel(String papel) {
    if (papel == 'dono' || papel == 'socio') {
      return {
        for (final p in PermissaoLojaConst.todas) p.chave: true,
      };
    }
    if (papel == 'admin') {
      return {
        PermissaoLojaConst.editarAbaLoja: true,
        PermissaoLojaConst.usarImpressora: true,
        PermissaoLojaConst.editarDadosLoja: false,
        PermissaoLojaConst.editarLocalizacaoMapa: false,
        PermissaoLojaConst.usarFinanceiro: true,
        PermissaoLojaConst.registrarPagamento: true,
        PermissaoLojaConst.gerenciarMembros: false,
        PermissaoLojaConst.resetarTransacoes: false,
        PermissaoLojaConst.excluirLoja: false,
      };
    }
    if (papel == 'funcionario') {
      return {
        PermissaoLojaConst.editarAbaLoja: false,
        PermissaoLojaConst.usarImpressora: false,
        PermissaoLojaConst.editarDadosLoja: false,
        PermissaoLojaConst.editarLocalizacaoMapa: false,
        PermissaoLojaConst.usarFinanceiro: true,
        PermissaoLojaConst.registrarPagamento: false,
        PermissaoLojaConst.gerenciarMembros: false,
        PermissaoLojaConst.resetarTransacoes: false,
        PermissaoLojaConst.excluirLoja: false,
      };
    }
    return {};
  }

  bool temPermissaoPapel(String papel, String chavePermissao) {
    if (papel == 'dono') return true;
    if (papel == 'socio') return true;
    final customizadas = permissoesCargosNativos[papel];
    if (customizadas != null && customizadas.containsKey(chavePermissao)) {
      return customizadas[chavePermissao] ?? false;
    }
    final padrao = permissoesPadraoPorPapel(papel);
    return padrao[chavePermissao] ?? false;
  }
}