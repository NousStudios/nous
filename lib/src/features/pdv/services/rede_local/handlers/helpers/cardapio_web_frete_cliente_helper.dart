import 'package:latlong2/latlong.dart';
import 'package:nous/src/features/auth/services/contas_nous_service.dart';
import 'package:nous/src/features/busca/services/mapa_geo_service.dart';
import 'package:nous/src/features/delivery/services/calculo_tarifa_frete_helper.dart';
import 'package:nous/src/features/pdv/models/cliente.dart';
import 'package:nous/src/features/pdv/models/faixa_frete_km.dart';
import 'package:nous/src/features/pdv/models/loja.dart';

/// Resultado do cálculo soberano de frete para pedidos do Catálogo Web.
class ResultadoFreteWeb {
  final double valor;
  final double? distanciaKm;

  /// `'retirada'`, `'isento_cliente'`, `'ficha_cliente'`, `'tabela_km'`, `'fora_da_area'` ou `'a_combinar'`.
  final String origem;
  final bool foraDaArea;
  final bool clienteReconhecido;

  /// `'rota_real'` (OSRM/OpenStreetMap) ou `'estimada_urbana'` (fallback offline × 1.32).
  final String? distanciaTipo;
  final double? duracaoSegundos;
  final double? origemLat;
  final double? origemLng;
  final double? destinoLat;
  final double? destinoLng;

  /// Pontos simplificados `[[lat, lng], ...]` para animar a rota no mapa do modal.
  final List<List<double>>? rotaPontos;

  const ResultadoFreteWeb({
    required this.valor,
    this.distanciaKm,
    required this.origem,
    this.foraDaArea = false,
    this.clienteReconhecido = false,
    this.distanciaTipo,
    this.duracaoSegundos,
    this.origemLat,
    this.origemLng,
    this.destinoLat,
    this.destinoLng,
    this.rotaPontos,
  });

  Map<String, dynamic> toJson() => {
        'frete': valor,
        if (distanciaKm != null) 'distanciaKm': distanciaKm,
        'origem': origem,
        'foraDaArea': foraDaArea,
        'clienteReconhecido': clienteReconhecido,
        if (distanciaTipo != null) 'distanciaTipo': distanciaTipo,
        if (duracaoSegundos != null) 'duracaoSegundos': duracaoSegundos,
        if (origemLat != null && origemLng != null)
          'origemCoord': {'lat': origemLat, 'lng': origemLng},
        if (destinoLat != null && destinoLng != null)
          'destinoCoord': {'lat': destinoLat, 'lng': destinoLng},
        if (rotaPontos != null && rotaPontos!.length >= 2)
          'rotaPontos': rotaPontos,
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

  static String _extrairCepDeTexto(String texto) {
    final m = RegExp(r'\b(\d{5}-?\d{3})\b').firstMatch(texto);
    if (m == null) return '';
    final d = somenteDigitos(m.group(1) ?? '');
    if (d.length != 8) return '';
    return '${d.substring(0, 5)}-${d.substring(5)}';
  }

  static String _limparSufixoCepEndereco(String endereco) {
    return endereco
        .replaceAll(RegExp(r'\s*\(CEP\s*[\d\-\.]+\)\s*$', caseSensitive: false), '')
        .trim();
  }

  /// Resolve os dados básicos de autopreenchimento a partir de um CPF válido,
  /// combinando (nesta ordem de prioridade):
  /// 1. Ficha do cliente na própria loja
  /// 2. Ficha do cliente em outra loja sincronizada no balcão
  /// 3. Conta Nous registrada localmente/sincronizada na rede
  ///
  /// Por privacidade, retorna apenas os campos do formulário de pedido.
  static Future<Map<String, dynamic>?> buscarPerfilAutopreenchimentoPorCpf({
    required Loja loja,
    required List<Loja> todasLojas,
    required String cpfBruto,
  }) async {
    if (!validarCpf(cpfBruto)) return null;
    final cpfLimpo = somenteDigitos(cpfBruto);

    final idxLoja = loja.clientesLoja.indexWhere(
      (c) => !c.excluido && somenteDigitos(c.cnpj) == cpfLimpo,
    );
    final clienteLoja = idxLoja != -1 ? loja.clientesLoja[idxLoja] : null;
    final clienteOutraLoja = buscarClientePorCpfEmOutrasLojas(
      todasLojas,
      lojaAtualId: loja.id,
      cpf: cpfLimpo,
    );
    final contaNous = await ContasNousService.buscarPorCpf(cpfLimpo);

    if (clienteLoja == null && clienteOutraLoja == null && contaNous == null) {
      return null;
    }

    String primeiroNaoVazio(List<String> opcoes) {
      for (final o in opcoes) {
        final t = o.trim();
        if (t.isNotEmpty) return t;
      }
      return '';
    }

    final endContaNous = contaNous != null
        ? [
            contaNous.enderecoResidencial.trim(),
            contaNous.numeroResidencial.trim(),
          ].where((p) => p.isNotEmpty).join(', ')
        : '';

    final nome = primeiroNaoVazio([
      clienteLoja?.nome ?? '',
      clienteOutraLoja?.nome ?? '',
      contaNous?.nome ?? '',
      contaNous?.nomeExibicao ?? '',
    ]);

    final telefone = primeiroNaoVazio([
      clienteLoja?.telefone ?? '',
      clienteOutraLoja?.telefone ?? '',
    ]);

    final enderecoBruto = primeiroNaoVazio([
      clienteLoja?.endereco ?? '',
      clienteOutraLoja?.endereco ?? '',
      endContaNous,
    ]);
    final endereco = _limparSufixoCepEndereco(enderecoBruto);

    final cep = primeiroNaoVazio([
      _extrairCepDeTexto(clienteLoja?.descricao ?? ''),
      _extrairCepDeTexto(clienteLoja?.endereco ?? ''),
      _extrairCepDeTexto(clienteOutraLoja?.descricao ?? ''),
      _extrairCepDeTexto(clienteOutraLoja?.endereco ?? ''),
      contaNous?.cepResidencial ?? '',
    ]);

    final origem = clienteLoja != null
        ? 'loja'
        : (clienteOutraLoja != null ? 'rede' : 'conta_nous');

    return {
      'encontrado': true,
      'contaNous': contaNous != null,
      'origem': origem,
      'nome': nome,
      'telefone': telefone,
      'endereco': endereco,
      'cep': cep,
    };
  }

  /// Resolve as coordenadas da loja e do cliente por geocodificação (com cache
  /// SQLite via [MapaGeoService]) quando GPS não foi enviado pelo navegador.
  static Future<({LatLng? loja, LatLng? cliente})> resolverCoordenadas({
    required Loja loja,
    required String tipoEntrega,
    required String enderecoCliente,
    String cepCliente = '',
    double? latitudeCliente,
    double? longitudeCliente,
  }) async {
    if (tipoEntrega == 'retirada') {
      return (loja: null, cliente: null);
    }

    LatLng? lojaCoord = (loja.latitude != null && loja.longitude != null)
        ? LatLng(loja.latitude!, loja.longitude!)
        : null;

    if (lojaCoord == null) {
      final partesLoja = [
        [loja.endereco.trim(), loja.numero.trim()]
            .where((s) => s.isNotEmpty)
            .join(', '),
        loja.cidade.trim(),
        loja.cep.trim(),
      ].where((s) => s.isNotEmpty).join(', ');
      if (partesLoja.isNotEmpty) {
        try {
          lojaCoord = await MapaGeoService.geocodificarEndereco(
            partesLoja,
            cidadeFallback: loja.cidade.trim().isNotEmpty ? loja.cidade : null,
          ).timeout(const Duration(seconds: 5), onTimeout: () => null);
        } catch (_) {}
      }
    }

    LatLng? cliCoord = (latitudeCliente != null && longitudeCliente != null)
        ? LatLng(latitudeCliente, longitudeCliente)
        : null;

    if (cliCoord == null && lojaCoord != null) {
      final endLimpo = _limparSufixoCepEndereco(enderecoCliente)
          .replaceAll(RegExp(r'\([^)]*\)'), ' ')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
      final cepLimpo = cepCliente.trim();
      final consultaCli = [
        endLimpo,
        if (cepLimpo.isNotEmpty) cepLimpo,
      ].where((s) => s.isNotEmpty).join(', ');
      if (consultaCli.isNotEmpty) {
        try {
          cliCoord = await MapaGeoService.geocodificarEndereco(
            consultaCli,
            referencia: lojaCoord,
            cidadeFallback: loja.cidade.trim().isNotEmpty ? loja.cidade : null,
          ).timeout(const Duration(seconds: 5), onTimeout: () => null);
        } catch (_) {}
      }
    }

    return (loja: lojaCoord, cliente: cliCoord);
  }

  /// Simplifica a lista de coordenadas da rota para manter o payload JSON leve
  /// (máximo ~120 pontos, preservando sempre o início e o fim).
  static List<List<double>> _simplificarPontosRota(
    List<LatLng> pontos, {
    int maxPontos = 120,
  }) {
    if (pontos.length <= maxPontos) {
      return pontos
          .map((p) => [
                double.parse(p.latitude.toStringAsFixed(5)),
                double.parse(p.longitude.toStringAsFixed(5)),
              ])
          .toList();
    }
    final resultado = <List<double>>[];
    final passo = (pontos.length - 1) / (maxPontos - 1);
    for (var i = 0; i < maxPontos; i++) {
      final idx = (i * passo).round().clamp(0, pontos.length - 1);
      final p = pontos[idx];
      resultado.add([
        double.parse(p.latitude.toStringAsFixed(5)),
        double.parse(p.longitude.toStringAsFixed(5)),
      ]);
    }
    return resultado;
  }

  /// Calcula o frete com **rota real pelas ruas** (OSRM + cache SQLite) e
  /// fallback automático para estimativa urbana realista (linha reta × 1.32).
  /// Também devolve a polilinha da rota para a animação no mapa do Catálogo Web.
  static Future<ResultadoFreteWeb> calcularFreteComRota({
    required Loja loja,
    required Cliente? clienteNaLoja,
    required String tipoEntrega,
    double? latitudeLoja,
    double? longitudeLoja,
    double? latitudeCliente,
    double? longitudeCliente,
    bool incluirGeometria = false,
  }) async {
    final reconhecido = clienteNaLoja != null;
    if (tipoEntrega == 'retirada') {
      return ResultadoFreteWeb(
        valor: 0.0,
        origem: 'retirada',
        clienteReconhecido: reconhecido,
      );
    }

    final lojaLat = latitudeLoja ?? loja.latitude;
    final lojaLng = longitudeLoja ?? loja.longitude;
    final temCoords = lojaLat != null &&
        lojaLng != null &&
        latitudeCliente != null &&
        longitudeCliente != null;

    if (!temCoords) {
      return calcularFrete(
        loja: loja,
        clienteNaLoja: clienteNaLoja,
        tipoEntrega: tipoEntrega,
        latitudeLoja: latitudeLoja,
        longitudeLoja: longitudeLoja,
        latitudeCliente: latitudeCliente,
        longitudeCliente: longitudeCliente,
      );
    }

    final origem = LatLng(lojaLat, lojaLng);
    final destino = LatLng(latitudeCliente, longitudeCliente);
    final rota = await MapaGeoService.calcularRota(
      origem: origem,
      destino: destino,
      origemLabel: loja.nome,
      destinoLabel: 'Entrega',
      incluirPassos: false,
      timeout: const Duration(seconds: 5),
    );
    final kmReal = rota.distanciaMetros / 1000.0;
    final kmArredondado = (kmReal * 10.0).roundToDouble() / 10.0;
    final tipoDist =
        rota.ehRotaRealOnline ? 'rota_real' : 'estimada_urbana';
    final geometria =
        incluirGeometria ? _simplificarPontosRota(rota.pontos) : null;

    if (clienteNaLoja != null && clienteNaLoja.isentoFrete) {
      return ResultadoFreteWeb(
        valor: 0.0,
        distanciaKm: kmArredondado,
        origem: 'isento_cliente',
        foraDaArea: false,
        clienteReconhecido: true,
        distanciaTipo: tipoDist,
        duracaoSegundos: rota.duracaoSegundos,
        origemLat: lojaLat,
        origemLng: lojaLng,
        destinoLat: latitudeCliente,
        destinoLng: longitudeCliente,
        rotaPontos: geometria,
      );
    }

    if (clienteNaLoja != null && clienteNaLoja.fretePadrao > 0) {
      return ResultadoFreteWeb(
        valor: clienteNaLoja.fretePadrao,
        distanciaKm: kmArredondado,
        origem: 'ficha_cliente',
        clienteReconhecido: true,
        distanciaTipo: tipoDist,
        duracaoSegundos: rota.duracaoSegundos,
        origemLat: lojaLat,
        origemLng: lojaLng,
        destinoLat: latitudeCliente,
        destinoLng: longitudeCliente,
        rotaPontos: geometria,
      );
    }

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
          distanciaTipo: tipoDist,
          duracaoSegundos: rota.duracaoSegundos,
          origemLat: lojaLat,
          origemLng: lojaLng,
          destinoLat: latitudeCliente,
          destinoLng: longitudeCliente,
          rotaPontos: geometria,
        );
      }
      return ResultadoFreteWeb(
        valor: 0.0,
        distanciaKm: kmArredondado,
        origem: 'fora_da_area',
        foraDaArea: true,
        clienteReconhecido: reconhecido,
        distanciaTipo: tipoDist,
        duracaoSegundos: rota.duracaoSegundos,
        origemLat: lojaLat,
        origemLng: lojaLng,
        destinoLat: latitudeCliente,
        destinoLng: longitudeCliente,
        rotaPontos: geometria,
      );
    }

    return ResultadoFreteWeb(
      valor: 0.0,
      distanciaKm: kmArredondado,
      origem: 'a_combinar',
      clienteReconhecido: reconhecido,
      distanciaTipo: tipoDist,
      duracaoSegundos: rota.duracaoSegundos,
      origemLat: lojaLat,
      origemLng: lojaLng,
      destinoLat: latitudeCliente,
      destinoLng: longitudeCliente,
      rotaPontos: geometria,
    );
  }

  /// Calcula o frete do pedido web respeitando a prioridade (versão síncrona
  /// usando estimativa urbana realista `linha reta × 1.32`):
  /// 1. Retirada = 0
  /// 2. `cliente.fretePadrao > 0` (ficha da loja)
  /// 3. Tabela de faixas por km da loja (se loja e cliente tiverem coordenadas)
  /// 4. Fallback `a_combinar` (0.0)
  static ResultadoFreteWeb calcularFrete({
    required Loja loja,
    required Cliente? clienteNaLoja,
    required String tipoEntrega,
    double? latitudeLoja,
    double? longitudeLoja,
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

    if (clienteNaLoja != null && clienteNaLoja.isentoFrete) {
      return ResultadoFreteWeb(
        valor: 0.0,
        origem: 'isento_cliente',
        foraDaArea: false,
        clienteReconhecido: true,
      );
    }

    if (clienteNaLoja != null && clienteNaLoja.fretePadrao > 0) {
      return ResultadoFreteWeb(
        valor: clienteNaLoja.fretePadrao,
        origem: 'ficha_cliente',
        clienteReconhecido: true,
      );
    }

    final lojaLat = latitudeLoja ?? loja.latitude;
    final lojaLng = longitudeLoja ?? loja.longitude;
    if (lojaLat != null &&
        lojaLng != null &&
        latitudeCliente != null &&
        longitudeCliente != null) {
      final km = CalculoTarifaFreteHelper.calcularDistanciaEstimadaUrbanaKm(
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
            distanciaTipo: 'estimada_urbana',
            origemLat: lojaLat,
            origemLng: lojaLng,
            destinoLat: latitudeCliente,
            destinoLng: longitudeCliente,
          );
        }
        return ResultadoFreteWeb(
          valor: 0.0,
          distanciaKm: kmArredondado,
          origem: 'fora_da_area',
          foraDaArea: true,
          clienteReconhecido: reconhecido,
          distanciaTipo: 'estimada_urbana',
          origemLat: lojaLat,
          origemLng: lojaLng,
          destinoLat: latitudeCliente,
          destinoLng: longitudeCliente,
        );
      }

      return ResultadoFreteWeb(
        valor: 0.0,
        distanciaKm: kmArredondado,
        origem: 'a_combinar',
        clienteReconhecido: reconhecido,
        distanciaTipo: 'estimada_urbana',
        origemLat: lojaLat,
        origemLng: lojaLng,
        destinoLat: latitudeCliente,
        destinoLng: longitudeCliente,
      );
    }

    return ResultadoFreteWeb(
      valor: 0.0,
      origem: 'a_combinar',
      clienteReconhecido: reconhecido,
    );
  }
}
