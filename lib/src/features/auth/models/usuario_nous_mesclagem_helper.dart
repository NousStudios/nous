import 'package:nous/src/features/delivery/models/configuracao_motorista.dart';
import 'package:nous/src/features/delivery/models/veiculo_motorista.dart';
import 'package:nous/src/features/pdv/models/cliente.dart';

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

  static String normalizarTelefone(String tel) {
    var dig = tel.replaceAll(RegExp(r'\D'), '');
    if (dig.length >= 12 && dig.startsWith('55')) {
      dig = dig.substring(2);
    }
    return dig;
  }

  static bool mesmoTelefone(String a, String b) {
    final dA = normalizarTelefone(a);
    final dB = normalizarTelefone(b);
    if (dA.isEmpty || dB.isEmpty) return false;
    if (dA == dB) return true;
    // Se ambos têm DDD (>= 10 dígitos), exige igualdade completa para não confundir DDDs (ex.: 11 vs 21).
    if (dA.length >= 10 && dB.length >= 10) {
      return dA == dB;
    }
    if (dA.length >= 8 && dB.length >= 8) {
      return dA.substring(dA.length - 8) == dB.substring(dB.length - 8);
    }
    return false;
  }

  static List<String> consolidarTelefones(
    String principal,
    List<String> adicionais,
  ) {
    final lista = <String>[];
    void addSeNovo(String valor) {
      final limpo = valor.trim();
      if (limpo.isEmpty) return;
      if (lista.any((existente) => mesmoTelefone(existente, limpo))) return;
      lista.add(limpo);
    }

    addSeNovo(principal);
    for (final t in adicionais) {
      addSeNovo(t);
    }
    return lista;
  }

  static List<EnderecoCliente> consolidarEnderecos({
    required String cepResidencial,
    required String enderecoResidencial,
    required String numeroResidencial,
    required List<EnderecoCliente> adicionais,
  }) {
    final lista = <EnderecoCliente>[];
    final chaves = <String>{};
    final endLimpo = enderecoResidencial.trim();
    if (endLimpo.isNotEmpty) {
      final principal = EnderecoCliente(
        id: 'residencial',
        cep: cepResidencial.trim(),
        endereco: endLimpo,
        numero: numeroResidencial.trim(),
        rotulo: 'Residencial',
        principal: true,
      );
      chaves.add(principal.chaveNormalizada);
      lista.add(principal);
    }
    for (final e in adicionais) {
      if (e.vazio) continue;
      if (chaves.add(e.chaveNormalizada)) {
        lista.add(e);
      }
    }
    return lista;
  }

  static List<String> mesclarTelefonesAdicionais(
    String telLocal,
    List<String> adicLocal,
    String telOutro,
    List<String> adicOutro,
    bool usarOutro,
  ) {
    final principalFinal = usarOutro
        ? (telOutro.trim().isNotEmpty ? telOutro.trim() : telLocal.trim())
        : (telLocal.trim().isNotEmpty ? telLocal.trim() : telOutro.trim());
    final ordem = usarOutro
        ? [...adicOutro, ...adicLocal, if (telLocal.trim().isNotEmpty) telLocal]
        : [...adicLocal, ...adicOutro, if (telOutro.trim().isNotEmpty) telOutro];
    final resultado = <String>[];
    for (final t in ordem) {
      final limpo = t.trim();
      if (limpo.isEmpty) continue;
      if (principalFinal.isNotEmpty && mesmoTelefone(principalFinal, limpo)) {
        continue;
      }
      if (resultado.any((x) => mesmoTelefone(x, limpo))) continue;
      resultado.add(limpo);
    }
    return resultado;
  }

  static List<EnderecoCliente> mesclarEnderecos(
    List<EnderecoCliente> locais,
    List<EnderecoCliente> outros,
    bool usarOutro,
  ) {
    final resultado = <EnderecoCliente>[];
    final chaves = <String>{};
    final ordem = usarOutro ? [...outros, ...locais] : [...locais, ...outros];
    for (final e in ordem) {
      if (e.vazio) continue;
      if (chaves.add(e.chaveNormalizada)) {
        resultado.add(e);
      }
    }
    return resultado;
  }

  static List<String> mesclarEmails(
    List<String> locais,
    List<String> outros,
    bool usarOutro,
  ) {
    if (usarOutro && outros.isNotEmpty) {
      return outros;
    }
    final resultado = <String>[];
    final vistos = <String>{};
    for (final e in [...locais, ...outros]) {
      final limpo = e.trim();
      final chave = limpo.toLowerCase();
      if (chave.isEmpty || !vistos.add(chave)) continue;
      resultado.add(limpo);
    }
    return resultado;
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
