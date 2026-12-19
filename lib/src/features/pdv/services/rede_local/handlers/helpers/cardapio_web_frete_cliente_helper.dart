import 'package:latlong2/latlong.dart';
import 'package:nous/src/features/delivery/services/calculo_tarifa_frete_helper.dart';
import 'package:nous/src/features/pdv/models/cliente.dart';
import 'package:nous/src/features/pdv/models/faixa_frete_km.dart';
import 'package:nous/src/features/pdv/models/loja.dart';

/// Resultado do cálculo soberano de frete para pedidos do Catálogo Web.
class ResultadoFreteWeb {
  final double valor;
  final double? distanciaKm;

  /// `'retirada'`, `'ficha_cliente'`, `'tabela_km'`, `'fora_da_area'` ou `'a_combinar'`.
  final String origem;
  final bool foraDaArea;
  final bool clienteReconhecido;

  const ResultadoFreteWeb({
    required this.valor,
    this.distanciaKm,
    required this.origem,
    this.foraDaArea = false,
    this.clienteReconhecido = false,
  });

  Map<String, dynamic> toJson() => {
        'frete': valor,
        if (distanciaKm != null) 'distanciaKm': distanciaKm,
        'origem': origem,
        'foraDaArea': foraDaArea,
        'clienteReconhecido': clienteReconhecido,
      };
}

/// Regras de normalização de CPF/telefone/endereço, busca segura de cliente
/// e cálculo de frete por distância (com prioridade para `Cliente.fretePadrao`).
class CardapioWebFreteClienteHelper {
  CardapioWebFreteClienteHelper._();

  static String somenteDigitos(String texto) =>
      texto.replaceAll(RegExp(r'\D'), '');

  /// Validação oficial dos dígitos verificadores do CPF.
  static bool validarCpf(String cpfBruto) {
    final cpf = somenteDigitos(cpfBruto);
    if (cpf.length != 11) return false;
    if (RegExp(r'^(\d)\1{10}$').hasMatch(cpf)) return false;

    int calcDigito(int pesoInicial) {
      var soma = 0;
      for (var i = 0; i < pesoInicial - 1; i++) {
        soma += int.parse(cpf[i]) * (pesoInicial - i);
      }
      final resto = (soma * 10) % 11;
      return resto == 10 ? 0 : resto;
    }

    final d1 = calcDigito(10);
    final d2 = calcDigito(11);
    return d1 == int.parse(cpf[9]) && d2 == int.parse(cpf[10]);
  }

  static String _normalizarTexto(String texto) => texto
      .toLowerCase()
      .replaceAll(RegExp(r'\s+'), ' ')
      .replaceAll(RegExp(r'[^\w\s]'), '')
      .trim();

  static bool telefonesIguais(String a, String b) {
    final da = somenteDigitos(a);
    final db = somenteDigitos(b);
    if (da.length < 8 || db.length < 8) return false;
    if (da == db) return true;
    final finA = da.length >= 8 ? da.substring(da.length - 8) : da;
    final finB = db.length >= 8 ? db.substring(db.length - 8) : db;
    if (finA != finB) return false;
    // Se ambos têm DDD (10 ou 11 dígitos), exige DDD igual
    if (da.length >= 10 && db.length >= 10) {
      return da.substring(0, 2) == db.substring(0, 2);
    }
    return true;
  }

  /// Procura cliente já cadastrado na própria loja (CPF → telefone → endereço).
  static int buscarIndiceClienteNaLoja(
    List<Cliente> clientes, {
    required String cpf,
    required String telefone,
    String endereco = '',
  }) {
    final cpfLimpo = somenteDigitos(cpf);
    if (cpfLimpo.length == 11) {
      final idxCpf = clientes.indexWhere(
        (c) => !c.excluido && somenteDigitos(c.cnpj) == cpfLimpo,
      );
      if (idxCpf != -1) return idxCpf;
    }

    final telLimpo = somenteDigitos(telefone);
    if (telLimpo.length >= 8) {
      final idxTel = clientes.indexWhere(
        (c) => !c.excluido && telefonesIguais(c.telefone, telLimpo),
      );
      if (idxTel != -1) return idxTel;
    }

    final endNorm = _normalizarTexto(endereco);
    if (endNorm.length >= 12) {
      final idxEnd = clientes.indexWhere(
        (c) =>
            !c.excluido &&
            c.endereco.trim().isNotEmpty &&
            _normalizarTexto(c.endereco) == endNorm,
      );
      if (idxEnd != -1) return idxEnd;
    }

    return -1;
  }

  /// Verifica se o CPF já existe em outra loja conhecida no mesmo balcão.
  /// Usado apenas internamente no servidor (nunca exposto à web).
  static Cliente? buscarClientePorCpfEmOutrasLojas(
    List<Loja> lojas, {
    required String lojaAtualId,
    required String cpf,
  }) {
    final cpfLimpo = somenteDigitos(cpf);
    if (cpfLimpo.length != 11) return null;
    for (final l in lojas) {
      if (l.id == lojaAtualId || l.excluido) continue;
      for (final c in l.clientesLoja) {
        if (c.excluido) continue;
        if (somenteDigitos(c.cnpj) == cpfLimpo) {
          return c;
        }
      }
    }
    return null;
  }

  /// Calcula o frete do pedido web respeitando a prioridade:
  /// 1. Retirada = 0
  /// 2. `cliente.fretePadrao > 0` (ficha da loja)
  /// 3. Tabela de faixas por km da loja (se loja e cliente tiverem coordenadas)
  /// 4. Fallback `a_combinar` (0.0)
  static ResultadoFreteWeb calcularFrete({
    required Loja loja,
    required Cliente? clienteNaLoja,
    required String tipoEntrega,
    double? latitudeCliente,
    double? longitudeCliente,
  }) {
    final reconhecido = clienteNaLoja != null;
    if (tipoEntrega == 'retirada') {
      return ResultadoFreteWeb(
        valor: 0.0,
        origem: 'retirada',
        clienteReconhecido: reconhecido,
      );
    }

    if (clienteNaLoja != null && clienteNaLoja.fretePadrao > 0) {
      return ResultadoFreteWeb(
        valor: clienteNaLoja.fretePadrao,
        origem: 'ficha_cliente',
        clienteReconhecido: true,
      );
    }

    final lojaLat = loja.latitude;
    final lojaLng = loja.longitude;
    if (lojaLat != null &&
        lojaLng != null &&
        latitudeCliente != null &&
        longitudeCliente != null) {
      final km = CalculoTarifaFreteHelper.calcularDistanciaKm(
        LatLng(lojaLat, lojaLng),
        LatLng(latitudeCliente, longitudeCliente),
      );
      final kmArredondado = (km * 10.0).roundToDouble() / 10.0;

      if (loja.faixasFreteKm.isNotEmpty) {
        final faixa = FaixaFreteKm.resolverParaDistancia(
          loja.faixasFreteKm,
          kmArredondado,
        );
        if (faixa != null) {
          return ResultadoFreteWeb(
            valor: faixa.valor,
            distanciaKm: kmArredondado,
            origem: 'tabela_km',
            clienteReconhecido: reconhecido,
          );
        }
        return ResultadoFreteWeb(
          valor: 0.0,
          distanciaKm: kmArredondado,
          origem: 'fora_da_area',
          foraDaArea: true,
          clienteReconhecido: reconhecido,
        );
      }

      return ResultadoFreteWeb(
        valor: 0.0,
        distanciaKm: kmArredondado,
        origem: 'a_combinar',
        clienteReconhecido: reconhecido,
      );
    }

    return ResultadoFreteWeb(
      valor: 0.0,
      origem: 'a_combinar',
      clienteReconhecido: reconhecido,
    );
  }
}
