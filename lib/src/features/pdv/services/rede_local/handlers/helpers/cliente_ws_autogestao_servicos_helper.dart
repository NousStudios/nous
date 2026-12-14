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

/// Helper especialista do Cliente WS para recepção e mesclagem local-first
/// dos eventos de Serviços Públicos, Educação, Saúde e Timeline de Cargos.
class ClienteWsAutogestaoServicosHelper {
  ClienteWsAutogestaoServicosHelper._();

  static Future<bool> tentarProcessar(
    String tipo,
    Map<String, dynamic> dados,
  ) async {
    if (tipo == 'atuacao_cargo_salva') {
      final raw = dados['atuacao'];
      if (raw is Map<String, dynamic>) {
        await AtuacaoCargosService.mesclarRemotas([
          AtuacaoCargoPublico.fromJson(raw),
        ]);
      }
      return true;
    }
    if (tipo == 'atuacoes_cargo_sync_lote') {
      final raw = dados['atuacoes'] as List<dynamic>? ?? const [];
      await AtuacaoCargosService.mesclarRemotas(
        raw
            .whereType<Map>()
            .map(
              (e) => AtuacaoCargoPublico.fromJson(Map<String, dynamic>.from(e)),
            )
            .toList(),
      );
      return true;
    }

    if (tipo == 'prestador_servico_salvo') {
      final raw = dados['prestador'];
      if (raw is Map<String, dynamic>) {
        await ServicosPublicosService.mesclarPrestadoresRemotos([
          PrestadorServicoPublico.fromJson(raw),
        ]);
      }
      return true;
    }
    if (tipo == 'problema_servico_salvo') {
      final raw = dados['problema'];
      if (raw is Map<String, dynamic>) {
        await ServicosPublicosService.mesclarProblemasRemotos([
          ProblemaServicoPublico.fromJson(raw),
        ]);
      }
      return true;
    }
    if (tipo == 'demanda_servico_salva') {
      final raw = dados['demanda'];
      if (raw is Map<String, dynamic>) {
        await ServicosPublicosService.mesclarDemandasRemotas([
          DemandaServicoPublico.fromJson(raw),
        ]);
      }
      return true;
    }
    if (tipo == 'servicos_publicos_sync_lote') {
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
      return true;
    }

    if (tipo == 'curso_autogerido_salvo') {
      final raw = dados['curso'];
      if (raw is Map<String, dynamic>) {
        await EducacaoService.mesclarRemotos([CursoAutogerido.fromJson(raw)]);
      }
      return true;
    }
    if (tipo == 'cursos_sync_lote') {
      final raw = dados['cursos'] as List<dynamic>? ?? const [];
      await EducacaoService.mesclarRemotos(
        raw
            .whereType<Map>()
            .map((e) => CursoAutogerido.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
      );
      return true;
    }

    if (tipo == 'agenda_saude_salva') {
      final raw = dados['agenda'];
      if (raw is Map<String, dynamic>) {
        await SaudeService.mesclarAgendasRemotas([
          AgendaDisponibilidadeSaude.fromJson(raw),
        ]);
      }
      return true;
    }
    if (tipo == 'consulta_saude_salva') {
      final raw = dados['consulta'];
      if (raw is Map<String, dynamic>) {
        await SaudeService.mesclarConsultasRemotas([
          ConsultaSaude.fromJson(raw),
        ]);
      }
      return true;
    }
    if (tipo == 'saude_sync_lote') {
      final agendasRaw = dados['agendas'] as List<dynamic>? ?? const [];
      final consultasRaw = dados['consultas'] as List<dynamic>? ?? const [];
      await SaudeService.mesclarAgendasRemotas(
        agendasRaw
            .whereType<Map>()
            .map(
              (e) => AgendaDisponibilidadeSaude.fromJson(
                Map<String, dynamic>.from(e),
              ),
            )
            .toList(),
      );
      await SaudeService.mesclarConsultasRemotas(
        consultasRaw
            .whereType<Map>()
            .map((e) => ConsultaSaude.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
      );
      return true;
    }

    return false;
  }
}
