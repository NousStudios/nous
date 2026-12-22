import 'dart:math' as math;

import 'package:latlong2/latlong.dart';
import 'package:nous/src/features/busca/services/mapa_geo_service.dart';
import 'package:nous/src/features/delivery/models/veiculo_motorista.dart';
import 'package:nous/src/features/pdv/models/loja.dart';

/// Resultado transparente do cálculo de uma corrida de frete ou viagem.
class ResumoTarifaFrete {
  final double distanciaDeslocamentoKm;
  final double distanciaViagemKm;
  final double valorMotoristaLiquido;
  final double taxaPlataformaPercentual;
  final double taxaPlataformaValor;
  final double valorTotalCliente;

  const ResumoTarifaFrete({
    required this.distanciaDeslocamentoKm,
    required this.distanciaViagemKm,
    required this.valorMotoristaLiquido,
    this.taxaPlataformaPercentual = 1.0,
    required this.taxaPlataformaValor,
    required this.valorTotalCliente,
  });

  double get distanciaTotalKm => distanciaDeslocamentoKm + distanciaViagemKm;
}

/// Helper puro para cálculo justo de tarifas em Fretes e Viagens:
/// média de valor/km dos perfis cadastrados, deslocamento até o embarque e taxa Nous de 1%.
class CalculoTarifaFreteHelper {
  CalculoTarifaFreteHelper._();

  static const double taxaPlataformaPercentualPadrao = 1.0;
  static const double valorPorKmFallback = 2.5;
  static const Distance _distanciaGeo = Distance();

  static double _arredondar2(double valor) =>
      (valor * 100.0).roundToDouble() / 100.0;

  /// Distância geométrica pura em linha reta (uso interno/ordenação rápida).
  static double calcularDistanciaKm(LatLng origem, LatLng destino) {
    final km = _distanciaGeo.as(LengthUnit.Kilometer, origem, destino);
    return km.isFinite && km >= 0 ? km : 0.0;
  }

  /// Distância urbana estimada em km (linha reta × 1.32) para cálculos
  /// síncronos imediatos ou fallback quando a rota online estiver indisponível.
  static double calcularDistanciaEstimadaUrbanaKm(
    LatLng origem,
    LatLng destino,
  ) {
    final km = calcularDistanciaKm(origem, destino) *
        MapaGeoService.fatorTortuosidadeUrbana;
    return km.isFinite && km >= 0 ? km : 0.0;
  }

  /// Distância real pelas ruas via OSRM com cache SQLite persistente e
  /// fallback automático para estimativa urbana realista (linha reta × 1.32).
  static Future<double> calcularDistanciaViariaRealKm(
    LatLng origem,
    LatLng destino, {
    Duration timeout = const Duration(seconds: 5),
  }) async {
    final rota = await MapaGeoService.calcularRota(
      origem: origem,
      destino: destino,
      origemLabel: 'Origem',
      destinoLabel: 'Destino',
      incluirPassos: false,
      timeout: timeout,
    );
    final km = rota.distanciaMetros / 1000.0;
    return km.isFinite && km >= 0 ? km : calcularDistanciaEstimadaUrbanaKm(origem, destino);
  }

  /// Calcula a média aritmética do valor/km estipulado pelos perfis profissionais
  /// de Fretes e Viagens conhecidos (filtrando pela modalidade quando houver perfis dela).
  static double calcularMediaValorPorKm(
    Iterable<Loja> perfis, {
    TipoVeiculo? modalidade,
  }) {
    final todos = <double>[];
    final daModalidade = <double>[];

    for (final loja in perfis) {
      if (!loja.ehFretesEViagens) continue;
      final cfg = loja.configuracaoMotorista;
      if (cfg == null || cfg.valorPorKm <= 0) continue;
      todos.add(cfg.valorPorKm);
      if (modalidade != null && cfg.veiculoAtivo?.tipo == modalidade) {
        daModalidade.add(cfg.valorPorKm);
      }
    }

    final base = daModalidade.isNotEmpty ? daModalidade : todos;
    if (base.isEmpty) return valorPorKmFallback;
    final soma = base.reduce((a, b) => a + b);
    return _arredondar2(soma / base.length);
  }

  /// Calcula o valor líquido do profissional (considerando deslocamento + viagem),
  /// soma a taxa de 1% do software Nous e retorna o total transparente para o cliente.
  static ResumoTarifaFrete calcularTarifa({
    required double distanciaViagemKm,
    double distanciaDeslocamentoKm = 0.0,
    required double valorPorKm,
    double valorMinimo = 0.0,
    double taxasExtras = 0.0,
  }) {
    final kmViagem = math.max(0.0, distanciaViagemKm);
    final kmDesloc = math.max(0.0, distanciaDeslocamentoKm);
    final kmTotal = kmViagem + kmDesloc;

    var brutoMotorista = kmTotal * math.max(0.0, valorPorKm);
    if (brutoMotorista < valorMinimo) {
      brutoMotorista = valorMinimo;
    }
    brutoMotorista += math.max(0.0, taxasExtras);

    final valorMotorista = _arredondar2(brutoMotorista);
    var taxaNous = _arredondar2(
      valorMotorista * (taxaPlataformaPercentualPadrao / 100.0),
    );
    if (valorMotorista > 0 && taxaNous <= 0) {
      taxaNous = 0.01;
    }
    final totalCliente = _arredondar2(valorMotorista + taxaNous);

    return ResumoTarifaFrete(
      distanciaDeslocamentoKm: kmDesloc,
      distanciaViagemKm: kmViagem,
      valorMotoristaLiquido: valorMotorista,
      taxaPlataformaPercentual: taxaPlataformaPercentualPadrao,
      taxaPlataformaValor: taxaNous,
      valorTotalCliente: totalCliente,
    );
  }

  /// Decompõe um valor total informado pelo cliente ou negociado pelo motorista
  /// em valor líquido do profissional e taxa de 1% do Nous.
  static ResumoTarifaFrete decomporValorTotal({
    required double valorTotalCliente,
    double distanciaViagemKm = 0.0,
    double distanciaDeslocamentoKm = 0.0,
  }) {
    final total = _arredondar2(math.max(0.0, valorTotalCliente));
    final liquido = _arredondar2(
      total / (1.0 + taxaPlataformaPercentualPadrao / 100.0),
    );
    final taxa = _arredondar2(total - liquido);
    return ResumoTarifaFrete(
      distanciaDeslocamentoKm: math.max(0.0, distanciaDeslocamentoKm),
      distanciaViagemKm: math.max(0.0, distanciaViagemKm),
      valorMotoristaLiquido: liquido,
      taxaPlataformaPercentual: taxaPlataformaPercentualPadrao,
      taxaPlataformaValor: taxa,
      valorTotalCliente: total,
    );
  }
}
