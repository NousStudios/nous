import 'package:nous/src/features/delivery/models/configuracao_motorista.dart';
import 'package:nous/src/features/delivery/models/veiculo_motorista.dart';

/// Helpers puros de mesclagem LWW de campos de [UsuarioNous].
class UsuarioNousMesclagemHelper {
  UsuarioNousMesclagemHelper._();

  static bool deveUsarOutro(
    String atualizadoLocal,
    String atualizadoOutro,
    bool priorizarOutro,
  ) {
    final dtLocal = DateTime.tryParse(atualizadoLocal);
    final dtOutro = DateTime.tryParse(atualizadoOutro);
    if (dtOutro != null && dtLocal != null) {
      if (dtOutro.isAfter(dtLocal)) return true;
      if (dtLocal.isAfter(dtOutro)) return false;
      return priorizarOutro;
    }
    if (dtOutro != null && dtLocal == null) return true;
    if (dtLocal != null && dtOutro == null) return false;
    return priorizarOutro;
  }

  static String escolherCriadoEmMaisAntigo(String localVal, String outroVal) {
    final l = localVal.trim();
    final o = outroVal.trim();
    if (l.isEmpty) return o;
    if (o.isEmpty) return l;
    final dtL = DateTime.tryParse(l);
    final dtO = DateTime.tryParse(o);
    if (dtL != null && dtO != null) {
      return dtO.isBefore(dtL) ? o : l;
    }
    return l;
  }

  static ConfiguracaoMotorista? mesclarCnh(
    ConfiguracaoMotorista? local,
    ConfiguracaoMotorista? outro,
    bool usarOutro,
  ) {
    if (local == null) return outro;
    if (outro == null) return local;
    final dtL = local.atualizadaEm;
    final dtO = outro.atualizadaEm;
    if (dtO != null && dtL != null) {
      if (dtO.isAfter(dtL)) return outro;
      if (dtL.isAfter(dtO)) return local;
    }
    return usarOutro ? outro : local;
  }

  static List<VeiculoMotorista> mesclarVeiculos(
    List<VeiculoMotorista> locais,
    List<VeiculoMotorista> outros,
    bool usarOutro,
  ) {
    final mapa = <String, VeiculoMotorista>{};
    for (final v in locais) {
      if (v.id.isNotEmpty) mapa[v.id] = v;
    }
    for (final v in outros) {
      if (v.id.isEmpty) continue;
      final anterior = mapa[v.id];
      if (anterior == null) {
        mapa[v.id] = v;
      } else {
        final dtA = anterior.atualizadaEm;
        final dtV = v.atualizadaEm;
        if (dtV != null && dtA != null) {
          if (dtV.isAfter(dtA) || (dtV == dtA && usarOutro)) {
            mapa[v.id] = v;
          }
        } else if (dtV != null && dtA == null) {
          mapa[v.id] = v;
        } else if (usarOutro && dtA == null) {
          mapa[v.id] = v;
        }
      }
    }
    return mapa.values.toList();
  }
}
