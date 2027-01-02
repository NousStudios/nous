import 'dart:convert';
import 'dart:io';

import 'package:nous/src/features/autogestao/educacao/models/curso_autogerido.dart';
import 'package:nous/src/features/autogestao/educacao/services/educacao_service.dart';
import 'package:nous/src/features/autogestao/models/atuacao_cargo_publico.dart';
import 'package:nous/src/features/autogestao/models/demanda_servico_publico.dart';
import 'package:nous/src/features/autogestao/models/prestador_servico_publico.dart';
import 'package:nous/src/features/autogestao/models/problema_servico_publico.dart';
import 'package:nous/src/features/autogestao/saude/models/consulta_saude.dart';
import 'package:nous/src/features/autogestao/saude/services/saude_service.dart';
import 'package:nous/src/features/autogestao/services/atuacao_cargos_service.dart';
import 'package:nous/src/features/autogestao/services/servicos_publicos_service.dart';
import 'package:nous/src/features/pdv/services/rede_local/handlers/servidor_ws_message_handler.dart';

/// Helper especialista do Servidor WS para sincronização local-first de
/// Serviços Públicos (Educação, Saúde, Gerência, Demandas e Timeline de Cargos),
/// aplicando sanitização de sigilo por CPF destinatário em consultas e notas.
class ServidorWsAutogestaoServicosHelper {
  ServidorWsAutogestaoServicosHelper._();

  static void _retransmitirConsultaComSigilo(
    ConsultaSaude consulta,
    ServidorWsContext ctx, {
    WebSocket? exceto,
  }) {
    for (final cliente in List<WebSocket>.from(ctx.clientesWs)) {
      if (cliente == exceto) continue;
      final cpfTerm = ctx.terminaisWs[cliente]?.cpf;
      final sanitizada = consulta.sanitizarParaVisualizador(cpfTerm);
      try {
        cliente.add(jsonEncode({
          'tipo': 'consulta_saude_salva',
          'consulta': sanitizada.toJson(),
        }));
      } catch (_) {}
    }
  }

  static void _retransmitirCursoComSigilo(
    CursoAutogerido curso,
    ServidorWsContext ctx, {
    WebSocket? exceto,
  }) {
    for (final cliente in List<WebSocket>.from(ctx.clientesWs)) {
      if (cliente == exceto) continue;
      final cpfTerm = ctx.terminaisWs[cliente]?.cpf;
      final sanitizado = curso.sanitizarParaVisualizador(cpfTerm);
      try {
        cliente.add(jsonEncode({
          'tipo': 'curso_autogerido_salvo',
          'curso': sanitizado.toJson(),
        }));
      } catch (_) {}
    }
  }

  static Future<bool> tentarProcessar(
    String tipo,
    WebSocket ws,
    Map<String, dynamic> dados,
    String msgRaw,
    ServidorWsContext ctx,
  ) async {
    final cpfSolicitante = ctx.terminaisWs[ws]?.cpf;

    // 1. Timeline de Cargos
    if (tipo == 'atuacao_cargo_salva') {
      final raw = dados['atuacao'];
      if (raw is Map<String, dynamic>) {
        await AtuacaoCargosService.mesclarRemotas([
          AtuacaoCargoPublico.fromJson(raw),
        ]);
        ctx.retransmitirParaOutros(msgRaw, exceto: ws);
      }
      return true;
    }
    if (tipo == 'solicitar_atuacoes_cargo_sync') {
      final lista = await AtuacaoCargosService.listarTodas(
        incluirExcluidas: true,
      );
      ws.add(jsonEncode({
        'tipo': 'atuacoes_cargo_sync_lote',
        'atuacoes': lista.map((e) => e.toJson()).toList(),
      }));
      return true;
    }
    if (tipo == 'atuacoes_cargo_sync_enviar') {
      final raw = dados['atuacoes'] as List<dynamic>? ?? const [];
      final lista = raw
          .whereType<Map>()
          .map(
            (e) => AtuacaoCargoPublico.fromJson(Map<String, dynamic>.from(e)),
          )
          .toList();
      if (lista.isNotEmpty) {
        await AtuacaoCargosService.mesclarRemotas(lista);
        ctx.retransmitirParaOutros(
          jsonEncode({'tipo': 'atuacoes_cargo_sync_lote', 'atuacoes': raw}),
          exceto: ws,
        );
      }
      return true;
    }

    // 2. Serviços Públicos — Prestadores, Problemas e Demandas
    if (tipo == 'prestador_servico_salvo') {
      final raw = dados['prestador'];
      if (raw is Map<String, dynamic>) {
        await ServicosPublicosService.mesclarPrestadoresRemotos([
          PrestadorServicoPublico.fromJson(raw),
        ]);
        ctx.retransmitirParaOutros(msgRaw, exceto: ws);
      }
      return true;
    }
    if (tipo == 'problema_servico_salvo') {
      final raw = dados['problema'];
      if (raw is Map<String, dynamic>) {
        await ServicosPublicosService.mesclarProblemasRemotos([
          ProblemaServicoPublico.fromJson(raw),
        ]);
        ctx.retransmitirParaOutros(msgRaw, exceto: ws);
      }
      return true;
    }
    if (tipo == 'demanda_servico_salva') {
      final raw = dados['demanda'];
      if (raw is Map<String, dynamic>) {
        await ServicosPublicosService.mesclarDemandasRemotas([
          DemandaServicoPublico.fromJson(raw),
        ]);
        ctx.retransmitirParaOutros(msgRaw, exceto: ws);
      }
      return true;
    }
    if (tipo == 'solicitar_servicos_publicos_sync') {
      final prest = await ServicosPublicosService.listarPrestadores(
        incluirExcluidos: true,
      );
      final probs = await ServicosPublicosService.listarProblemas(
        incluirExcluidos: true,
      );
      final dems = await ServicosPublicosService.listarDemandas(
        incluirExcluidos: true,
      );
      ws.add(jsonEncode({
        'tipo': 'servicos_publicos_sync_lote',
        'prestadores': prest.map((e) => e.toJson()).toList(),
        'problemas': probs.map((e) => e.toJson()).toList(),
        'demandas': dems.map((e) => e.toJson()).toList(),
      }));
      return true;
    }
    if (tipo == 'servicos_publicos_sync_enviar') {
      final prestRaw = dados['prestadores'] as List<dynamic>? ?? const [];
      final probsRaw = dados['problemas'] as List<dynamic>? ?? const [];
      final demsRaw = dados['demandas'] as List<dynamic>? ?? const [];
      await ServicosPublicosService.mesclarPrestadoresRemotos(
        prestRaw
            .whereType<Map>()
            .map(
              (e) => PrestadorServicoPublico.fromJson(
                Map<String, dynamic>.from(e),
              ),
            )
            .toList(),
      );
      await ServicosPublicosService.mesclarProblemasRemotos(
        probsRaw
            .whereType<Map>()
            .map(
              (e) => ProblemaServicoPublico.fromJson(
                Map<String, dynamic>.from(e),
              ),
            )
            .toList(),
      );
      await ServicosPublicosService.mesclarDemandasRemotas(
        demsRaw
            .whereType<Map>()
            .map(
              (e) => DemandaServicoPublico.fromJson(
                Map<String, dynamic>.from(e),
              ),
            )
            .toList(),
      );
      ctx.retransmitirParaOutros(
        jsonEncode({
          'tipo': 'servicos_publicos_sync_lote',
          'prestadores': prestRaw,
          'problemas': probsRaw,
          'demandas': demsRaw,
        }),
        exceto: ws,
      );
      return true;
    }

    // 3. Educação (notas individuais protegidas por CPF destinatário)
    if (tipo == 'curso_autogerido_salvo') {
      final raw = dados['curso'];
      if (raw is Map<String, dynamic> &&
          cpfSolicitante != null &&
          cpfSolicitante.isNotEmpty) {
        final curso = CursoAutogerido.fromJson(raw);
        final existente = await EducacaoService.obterPorId(curso.id);
        final cpfNorm = cpfSolicitante.replaceAll(RegExp(r'\D'), '');
        if (existente != null &&
            existente.professorCpf.replaceAll(RegExp(r'\D'), '') != cpfNorm &&
            !existente.alunosMatriculadosCpfs.any(
              (a) => a.replaceAll(RegExp(r'\D'), '') == cpfNorm,
            )) {
          return true;
        }
        await EducacaoService.mesclarRemotos([curso]);
        final consolidado =
            await EducacaoService.obterPorId(curso.id) ?? curso;
        _retransmitirCursoComSigilo(consolidado, ctx, exceto: ws);
      }
      return true;
    }
    if (tipo == 'solicitar_cursos_sync') {
      final lista = await EducacaoService.listarCursos(incluirExcluidos: true);
      ws.add(jsonEncode({
        'tipo': 'cursos_sync_lote',
        'cursos': lista
            .map((c) => c.sanitizarParaVisualizador(cpfSolicitante).toJson())
            .toList(),
      }));
      return true;
    }
    if (tipo == 'cursos_sync_enviar') {
      final raw = dados['cursos'] as List<dynamic>? ?? const [];
      final lista = raw
          .whereType<Map>()
          .map((e) => CursoAutogerido.fromJson(Map<String, dynamic>.from(e)))
          .map((c) => c.sanitizarParaVisualizador(cpfSolicitante))
          .toList();
      if (lista.isNotEmpty) {
        await EducacaoService.mesclarRemotos(lista);
        for (final c in lista) {
          _retransmitirCursoComSigilo(c, ctx, exceto: ws);
        }
      }
      return true;
    }

    // 4. Saúde (prontuários clínicos protegidos por CPF destinatário)
    if (tipo == 'agenda_saude_salva') {
      final raw = dados['agenda'];
      if (raw is Map<String, dynamic>) {
        await SaudeService.mesclarAgendasRemotas([
          AgendaDisponibilidadeSaude.fromJson(raw),
        ]);
        ctx.retransmitirParaOutros(msgRaw, exceto: ws);
      }
      return true;
    }
    if (tipo == 'consulta_saude_salva') {
      final raw = dados['consulta'];
      if (raw is Map<String, dynamic>) {
        final consulta = ConsultaSaude.fromJson(raw);
        // Fail-closed: exige identificação e participação clínica tanto para criar quanto para atualizar.
        if (cpfSolicitante == null ||
            cpfSolicitante.isEmpty ||
            !consulta.podeVerDadosClinicos(cpfSolicitante)) {
          return true;
        }
        final todas = await SaudeService.listarTodasConsultasInterno(
          incluirExcluidas: true,
        );
        final existente = todas.where((c) => c.id == consulta.id).firstOrNull;
        if (existente != null &&
            !existente.podeVerDadosClinicos(cpfSolicitante)) {
          return true;
        }
        await SaudeService.mesclarConsultasRemotas([consulta]);
        final consolidada = (await SaudeService.listarTodasConsultasInterno(
              incluirExcluidas: true,
            ))
                .where((c) => c.id == consulta.id)
                .firstOrNull ??
            consulta;
        _retransmitirConsultaComSigilo(consolidada, ctx, exceto: ws);
      }
      return true;
    }
    if (tipo == 'solicitar_saude_sync') {
      final agendas = await SaudeService.listarAgendas(incluirExcluidas: true);
      final consultas = await SaudeService.listarTodasConsultasInterno(
        incluirExcluidas: true,
      );
      ws.add(jsonEncode({
        'tipo': 'saude_sync_lote',
        'agendas': agendas.map((a) => a.toJson()).toList(),
        'consultas': consultas
            .map((c) => c.sanitizarParaVisualizador(cpfSolicitante).toJson())
            .toList(),
      }));
      return true;
    }
    if (tipo == 'saude_sync_enviar') {
      final agendasRaw = dados['agendas'] as List<dynamic>? ?? const [];
      final consultasRaw = dados['consultas'] as List<dynamic>? ?? const [];
      final agendas = agendasRaw
          .whereType<Map>()
          .map(
            (e) => AgendaDisponibilidadeSaude.fromJson(
              Map<String, dynamic>.from(e),
            ),
          )
          .toList();
      final consultasBrutas = consultasRaw
          .whereType<Map>()
          .map((e) => ConsultaSaude.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      // Fail-closed: aceita somente consultas nas quais o socket remetente é parte autorizada.
      final todasExistentes = await SaudeService.listarTodasConsultasInterno(
        incluirExcluidas: true,
      );
      final mapaExistentes = {for (final e in todasExistentes) e.id: e};
      final consultas = consultasBrutas.where((c) {
        if (cpfSolicitante == null || cpfSolicitante.isEmpty) return false;
        if (!c.podeVerDadosClinicos(cpfSolicitante)) return false;
        final existente = mapaExistentes[c.id];
        if (existente != null && !existente.podeVerDadosClinicos(cpfSolicitante)) {
          return false;
        }
        return true;
      }).toList();
      await SaudeService.mesclarAgendasRemotas(agendas);
      if (consultas.isNotEmpty) {
        await SaudeService.mesclarConsultasRemotas(consultas);
      }
      if (agendasRaw.isNotEmpty) {
        ctx.retransmitirParaOutros(
          jsonEncode({'tipo': 'saude_sync_lote', 'agendas': agendasRaw}),
          exceto: ws,
        );
      }
      for (final c in consultas) {
        _retransmitirConsultaComSigilo(c, ctx, exceto: ws);
      }
      return true;
    }

    return false;
  }
}
