import 'package:flutter/foundation.dart';
import 'package:nous/src/core/utils/validadores_documentos_br.dart';
import 'package:nous/src/features/auth/services/contas_nous_service.dart';
import 'package:nous/src/features/autogestao/educacao/models/curso_autogerido.dart';
import 'package:nous/src/features/autogestao/saude/models/consulta_saude.dart';
import 'package:nous/src/features/busca/models/projeto_comunitario.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/services/lojas_service.dart';
import 'package:nous/src/features/timeline/models/publicacao_social.dart';
import 'package:nous/src/features/timeline/services/timeline_service.dart';

/// Publica automaticamente Projetos Comunitários, Cursos e Agendas de Saúde
/// como publicações naturais no fluxo da Timeline / Feed Descoberta, convertendo
/// a Área/Serviço em `#tag` e preservando todas as `#tags` escritas pelo autor.
class PublicacaoEntidadeSocialHelper {
  PublicacaoEntidadeSocialHelper._();

  /// Normaliza um nome de área/tema para formato válido de `#tag` (ex.: `Saúde` -> `saude`).
  static String normalizarTag(String texto) {
    const comAcento = 'áàâãäéèêëíìîïóòôõöúùûüçñÁÀÂÃÄÉÈÊËÍÌÎÏÓÒÔÕÖÚÙÛÜÇÑ';
    const semAcento = 'aaaaaeeeeiiiiooooouuuucnAAAAAEEEEIIIIOOOOOUUUUCN';
    var limpo = texto.trim().toLowerCase();
    for (var i = 0; i < comAcento.length; i++) {
      limpo = limpo.replaceAll(comAcento[i], semAcento[i].toLowerCase());
    }
    limpo = limpo
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    return limpo;
  }

  static Future<String> _fotoAutor(String cpf) async {
    final norm = ValidadoresDocumentosBr.normalizarCpf(cpf);
    if (norm.length != 11) return '';
    try {
      final conta = await ContasNousService.buscarPorCpf(norm);
      return conta?.foto ?? '';
    } catch (_) {
      return '';
    }
  }

  /// Cria uma publicação natural para o [projeto] com a `#tag` da área/categoria
  /// e todas as `#tags` incluídas na descrição.
  static Future<void> publicarProjetoAutomaticamente(
    ProjetoComunitario projeto,
  ) async {
    final cpf = ValidadoresDocumentosBr.normalizarCpf(projeto.criadorCpf);
    if (cpf.isEmpty) return;

    final tagArea = normalizarTag(projeto.categoria);
    final tagsTexto = <String>{
      if (tagArea.isNotEmpty) '#$tagArea',
      '#agora',
    };
    final desc = projeto.descricao.trim();
    final cabecalhoTags = tagsTexto.join(' ');
    final textoFinal = [
      'Projeto na Ágora: ${projeto.titulo}',
      if (desc.isNotEmpty) desc,
      cabecalhoTags,
    ].join('\n\n');

    try {
      final foto = await _fotoAutor(cpf);
      await TimelineService.criarPublicacao(
        autorCpf: cpf,
        autorNome:
            projeto.criadorNome.isEmpty ? 'Cidadão Nous' : projeto.criadorNome,
        autorFoto: foto,
        tipo: TipoFeedSocial.escritos,
        texto: textoFinal,
        entidadeCompartilhadaTipo: 'projeto',
        entidadeCompartilhadaId: projeto.id,
      );
    } catch (e) {
      debugPrint(
        '[PublicacaoEntidadeSocialHelper] Erro ao publicar projeto: $e',
      );
    }
  }

  /// Cria uma publicação natural para o [curso] no Feed Descoberta (`#educacao` + tema + tags).
  static Future<void> publicarCursoAutomaticamente(
    CursoAutogerido curso,
  ) async {
    final cpf = ValidadoresDocumentosBr.normalizarCpf(curso.professorCpf);
    if (cpf.isEmpty) return;

    Loja? perfilEducacao;
    try {
      final lojas = await LojasService.carregar(cpf);
      if (curso.perfilProfissionalId.isNotEmpty) {
        perfilEducacao = lojas
            .where((l) => !l.excluido && l.id == curso.perfilProfissionalId)
            .firstOrNull;
      }
      perfilEducacao ??= lojas
          .where((l) => !l.excluido && l.ehEducacao)
          .firstOrNull;
    } catch (_) {}

    final tagTema = normalizarTag(curso.tema);
    final tagDisciplina = perfilEducacao != null
        ? normalizarTag(perfilEducacao.disciplinaEducacao)
        : '';
    final tags = <String>{
      '#educacao',
      '#curso',
      if (tagTema.isNotEmpty) '#$tagTema',
      if (tagDisciplina.isNotEmpty) '#$tagDisciplina',
    }.join(' ');
    final desc = curso.descricao.trim();
    final textoFinal = [
      'Novo Curso: ${curso.titulo}',
      if (desc.isNotEmpty) desc,
      tags,
    ].join('\n\n');

    try {
      final existentes = await TimelineService.listarPublicacoesDescoberta();
      final jaExiste = existentes.any(
        (p) =>
            p.entidadeCompartilhadaTipo == 'curso' &&
            p.entidadeCompartilhadaId == curso.id,
      );
      if (jaExiste) return;

      final nomeAutor = perfilEducacao != null
          ? perfilEducacao.nomeExibicaoPublica
          : (curso.professorNome.isEmpty
                ? 'Professor Nous'
                : curso.professorNome);
      final fotoPerfil = perfilEducacao?.logo ?? '';
      final foto = fotoPerfil.isNotEmpty ? fotoPerfil : await _fotoAutor(cpf);

      await TimelineService.criarPublicacao(
        autorCpf: cpf,
        autorNome: nomeAutor,
        autorFoto: foto,
        lojaIdTag: perfilEducacao?.id ?? curso.perfilProfissionalId,
        tipo: TipoFeedSocial.escritos,
        texto: textoFinal,
        entidadeCompartilhadaTipo: 'curso',
        entidadeCompartilhadaId: curso.id,
      );
    } catch (e) {
      debugPrint(
        '[PublicacaoEntidadeSocialHelper] Erro ao publicar curso: $e',
      );
    }
  }

  /// Cria uma publicação natural para a [agenda] de Saúde (`#saude` + especialidade).
  static Future<void> publicarAgendaSaudeAutomaticamente(
    AgendaDisponibilidadeSaude agenda,
  ) async {
    final cpf = ValidadoresDocumentosBr.normalizarCpf(agenda.medicoCpf);
    if (cpf.isEmpty) return;

    final tagEsp = normalizarTag(agenda.especialidade);
    final tags = <String>{
      '#saude',
      '#atendimento',
      if (tagEsp.isNotEmpty) '#$tagEsp',
    }.join(' ');
    final textoFinal = [
      'Agenda de Saúde: ${agenda.especialidade} (${agenda.rotuloModalidade})',
      'Horários: ${agenda.diasHorariosResumo} • ${agenda.rotuloFinanciamento}',
      tags,
    ].join('\n\n');

    try {
      final foto = await _fotoAutor(cpf);
      await TimelineService.criarPublicacao(
        autorCpf: cpf,
        autorNome:
            agenda.medicoNome.isEmpty ? 'Profissional de Saúde' : agenda.medicoNome,
        autorFoto: foto,
        tipo: TipoFeedSocial.escritos,
        texto: textoFinal,
        entidadeCompartilhadaTipo: 'agenda_saude',
        entidadeCompartilhadaId: agenda.id,
      );
    } catch (e) {
      debugPrint(
        '[PublicacaoEntidadeSocialHelper] Erro ao publicar agenda: $e',
      );
    }
  }
}
