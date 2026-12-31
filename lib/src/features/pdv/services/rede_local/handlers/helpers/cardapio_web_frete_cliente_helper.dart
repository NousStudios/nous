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

  /// Validação oficial dos dígitos verificadores do CNPJ (14 dígitos).
  static bool validarCnpj(String cnpjBruto) {
    final cnpj = somenteDigitos(cnpjBruto);
    if (cnpj.length != 14) return false;
    if (RegExp(r'^(\d)\1{13}$').hasMatch(cnpj)) return false;

    int calcDigito(List<int> pesos) {
      var soma = 0;
      for (var i = 0; i < pesos.length; i++) {
        soma += int.parse(cnpj[i]) * pesos[i];
      }
      final resto = soma % 11;
      return resto < 2 ? 0 : 11 - resto;
    }

    const pesos1 = [5, 4, 3, 2, 9, 8, 7, 6, 5, 4, 3, 2];
    const pesos2 = [6, 5, 4, 3, 2, 9, 8, 7, 6, 5, 4, 3, 2];
    final d1 = calcDigito(pesos1);
    final d2 = calcDigito(pesos2);
    return d1 == int.parse(cnpj[12]) && d2 == int.parse(cnpj[13]);
  }

  /// Aceita tanto CPF (11 dígitos) quanto CNPJ (14 dígitos) válidos.
  static bool validarCpfOuCnpj(String docBruto) {
    final d = somenteDigitos(docBruto);
    if (d.length == 11) return validarCpf(d);
    if (d.length == 14) return validarCnpj(d);
    return false;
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

  /// Procura cliente já cadastrado na própria loja (CPF/CNPJ → telefone → endereço).
  static int buscarIndiceClienteNaLoja(
    List<Cliente> clientes, {
    required String cpf,
    required String telefone,
    String endereco = '',
  }) {
    final docLimpo = somenteDigitos(cpf);
    if (docLimpo.length == 11 || docLimpo.length == 14) {
      final idxDoc = clientes.indexWhere(
        (c) => !c.excluido && somenteDigitos(c.cnpj) == docLimpo,
      );
      if (idxDoc != -1) return idxDoc;
    }

    final telLimpo = somenteDigitos(telefone);
    if (telLimpo.length >= 8) {
      final idxTel = clientes.indexWhere(
        (c) =>
            !c.excluido &&
            (telefonesIguais(c.telefone, telLimpo) ||
                c.telefonesAdicionais.any((t) => telefonesIguais(t, telLimpo))),
      );
      if (idxTel != -1) return idxTel;
    }

    final endNorm = _normalizarTexto(endereco);
    if (endNorm.length >= 12) {
      final idxEnd = clientes.indexWhere((c) {
        if (c.excluido) return false;
        if (c.endereco.trim().isNotEmpty &&
            _normalizarTexto(c.endereco) == endNorm) {
          return true;
        }
        return c.enderecosAdicionais.any(
          (e) =>
              e.endereco.trim().isNotEmpty &&
              _normalizarTexto(e.endereco) == endNorm,
        );
      });
      if (idxEnd != -1) return idxEnd;
    }

    return -1;
  }

  /// Verifica se o CPF ou CNPJ já existe em outra loja conhecida no mesmo balcão.
  /// Usado apenas internamente no servidor (nunca exposto à web).
  static Cliente? buscarClientePorCpfEmOutrasLojas(
    List<Loja> lojas, {
    required String lojaAtualId,
    required String cpf,
  }) {
    final docLimpo = somenteDigitos(cpf);
    if (docLimpo.length != 11 && docLimpo.length != 14) return null;
    for (final l in lojas) {
      if (l.id == lojaAtualId || l.excluido) continue;
      for (final c in l.clientesLoja) {
        if (c.excluido) continue;
        if (somenteDigitos(c.cnpj) == docLimpo) {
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

  /// Confirma se os 4 últimos dígitos informados coincidem com algum telefone
  /// cadastrado na ficha do cliente (proteção contra sobrescrita por terceiros).
  static bool ultimos4DigitosBatem(Cliente? cliente, String confirmacao) {
    if (cliente == null) return false;
    final confDig = somenteDigitos(confirmacao);
    if (confDig.length < 4) return false;
    final alvo = confDig.substring(confDig.length - 4);
    return cliente.todosTelefones.any((tel) {
      final d = somenteDigitos(tel);
      return d.length >= 4 && d.substring(d.length - 4) == alvo;
    });
  }

  /// Mascara um telefone preservando DDD e apenas os 2 últimos dígitos.
  static String mascararTelefone(String telefone) {
    final d = somenteDigitos(telefone);
    if (d.length < 4) return '';
    final ult2 = d.substring(d.length - 2);
    return d.length >= 10 ? '(${d.substring(0, 2)}) •••••-••$ult2' : '••••-••$ult2';
  }

  /// Localiza o endereço selecionado pelo cliente na ficha (por ID ou texto normalizado).
  static EnderecoCliente? resolverEnderecoSelecionado(
    Cliente? cliente, {
    String? enderecoId,
    String? endereco,
    String? numero,
  }) {
    if (cliente == null) return null;
    final lista = cliente.todosEnderecos;
    if (lista.isEmpty) return null;
    final idLimpo = (enderecoId ?? '').trim();
    if (idLimpo.isNotEmpty) {
      final porId = lista.where((e) => e.id == idLimpo).firstOrNull;
      if (porId != null) return porId;
    }
    final endLimpo = _limparSufixoCepEndereco((endereco ?? '').trim());
    if (endLimpo.isNotEmpty) {
      final chave = EnderecoCliente.gerarChaveNormalizada(
        endereco: endLimpo,
        numero: (numero ?? '').trim(),
      );
      final porChave =
          lista.where((e) => e.chaveNormalizada == chave).firstOrNull;
      if (porChave != null) return porChave;
    }
    return null;
  }

  /// Resolve os dados básicos de autopreenchimento a partir de um CPF ou CNPJ válido,
  /// combinando (nesta ordem de prioridade):
  /// 1. Ficha do cliente na própria loja
  /// 2. Ficha do cliente em outra loja sincronizada no balcão
  /// 3. Conta Nous registrada localmente/sincronizada na rede (quando CPF)
  ///
  /// Por privacidade, retorna apenas os campos do formulário de pedido e os
  /// endereços vinculados à ficha.
  static Future<Map<String, dynamic>?> buscarPerfilAutopreenchimentoPorCpf({
    required Loja loja,
    required List<Loja> todasLojas,
    required String cpfBruto,
  }) async {
    if (!validarCpfOuCnpj(cpfBruto)) return null;
    final docLimpo = somenteDigitos(cpfBruto);

    final idxLoja = loja.clientesLoja.indexWhere(
      (c) => !c.excluido && somenteDigitos(c.cnpj) == docLimpo,
    );
    final clienteLoja = idxLoja != -1 ? loja.clientesLoja[idxLoja] : null;
    final clienteOutraLoja = buscarClientePorCpfEmOutrasLojas(
      todasLojas,
      lojaAtualId: loja.id,
      cpf: docLimpo,
    );
    final contaNous = docLimpo.length == 11
        ? await ContasNousService.buscarPorCpf(docLimpo)
        : null;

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

    final cepPrincipal = primeiroNaoVazio([
      _extrairCepDeTexto(clienteLoja?.descricao ?? ''),
      _extrairCepDeTexto(clienteLoja?.endereco ?? ''),
      _extrairCepDeTexto(clienteOutraLoja?.descricao ?? ''),
      _extrairCepDeTexto(clienteOutraLoja?.endereco ?? ''),
      contaNous?.cepResidencial ?? '',
    ]);

    final enderecosMap = <Map<String, dynamic>>[];
    final chavesVistas = <String>{};

    void adicionarEnderecoLista({
      required String id,
      required String enderecoBruto,
      String numero = '',
      String complemento = '',
      String cep = '',
      String rotulo = '',
      bool principal = false,
      double? freteFixo,
    }) {
      final endLimpo = _limparSufixoCepEndereco(enderecoBruto);
      final numLimpo = numero.trim();
      if (endLimpo.isEmpty && numLimpo.isEmpty) return;
      final chave = EnderecoCliente.gerarChaveNormalizada(
        endereco: endLimpo,
        numero: numLimpo,
      );
      if (chave.isEmpty || chavesVistas.contains(chave)) return;
      chavesVistas.add(chave);
      enderecosMap.add({
        'id': id,
        'endereco': endLimpo,
        'numero': numLimpo,
        'complemento': complemento.trim(),
        'cep': cep.trim(),
        'rotulo': rotulo.trim(),
        'principal': principal,
        'freteFixo': ?freteFixo,
      });
    }

    if (clienteLoja != null) {
      adicionarEnderecoLista(
        id: 'principal',
        enderecoBruto: clienteLoja.endereco,
        numero: clienteLoja.numero,
        cep: primeiroNaoVazio([
          _extrairCepDeTexto(clienteLoja.endereco),
          _extrairCepDeTexto(clienteLoja.descricao),
          cepPrincipal,
        ]),
        rotulo: 'Principal',
        principal: true,
      );
      for (final extra in clienteLoja.enderecosAdicionais) {
        adicionarEnderecoLista(
          id: extra.id,
          enderecoBruto: extra.endereco,
          numero: extra.numero,
          complemento: extra.complemento,
          cep: extra.cep,
          rotulo: extra.rotulo,
          freteFixo: extra.freteFixo,
        );
      }
    }

    if (clienteOutraLoja != null) {
      adicionarEnderecoLista(
        id: 'rede_principal',
        enderecoBruto: clienteOutraLoja.endereco,
        numero: clienteOutraLoja.numero,
        cep: primeiroNaoVazio([
          _extrairCepDeTexto(clienteOutraLoja.endereco),
          _extrairCepDeTexto(clienteOutraLoja.descricao),
        ]),
        principal: enderecosMap.isEmpty,
      );
      for (final extra in clienteOutraLoja.enderecosAdicionais) {
        adicionarEnderecoLista(
          id: extra.id,
          enderecoBruto: extra.endereco,
          numero: extra.numero,
          complemento: extra.complemento,
          cep: extra.cep,
          rotulo: extra.rotulo,
          freteFixo: extra.freteFixo,
        );
      }
    }

    if (contaNous != null && contaNous.enderecoResidencial.trim().isNotEmpty) {
      adicionarEnderecoLista(
        id: 'conta_nous',
        enderecoBruto: contaNous.enderecoResidencial,
        numero: contaNous.numeroResidencial,
        cep: contaNous.cepResidencial,
        rotulo: 'Conta Nous',
        principal: enderecosMap.isEmpty,
      );
    }

    final primeiroEnd = enderecosMap.isNotEmpty ? enderecosMap.first : null;
    final origem = clienteLoja != null
        ? 'loja'
        : (clienteOutraLoja != null ? 'rede' : 'conta_nous');
    final telefonesLista = <String>{
      if (clienteLoja != null) ...clienteLoja.todosTelefones,
      if (clienteOutraLoja != null) ...clienteOutraLoja.todosTelefones,
    }.toList();
    final emailsLista = <String>{
      if (clienteLoja != null) ...clienteLoja.todosEmails,
      if (clienteOutraLoja != null) ...clienteOutraLoja.todosEmails,
      if (contaNous != null && contaNous.emails.isNotEmpty)
        ...contaNous.emails.map((e) => e.trim()).where((e) => e.isNotEmpty),
    }.toList();
    final emailPrincipal = emailsLista.isNotEmpty ? emailsLista.first : '';

    return {
      'encontrado': true,
      'contaNous': contaNous != null,
      'ehCnpj': docLimpo.length == 14,
      'origem': origem,
      'nome': nome,
      'telefone': telefone,
      'telefoneMascarado': mascararTelefone(telefone),
      'telefones': telefonesLista,
      'email': emailPrincipal,
      'emails': emailsLista,
      'endereco': (primeiroEnd?['endereco'] as String?) ?? '',
      'numero': (primeiroEnd?['numero'] as String?) ?? '',
      'complemento': (primeiroEnd?['complemento'] as String?) ?? '',
      'cep': primeiroNaoVazio([
        (primeiroEnd?['cep'] as String?) ?? '',
        cepPrincipal,
      ]),
      'enderecos': enderecosMap,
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
    EnderecoCliente? enderecoSelecionado,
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
        enderecoSelecionado: enderecoSelecionado,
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

    final regraFixa =
        clienteNaLoja?.resolverFreteParaEndereco(enderecoSelecionado);
    if (regraFixa != null) {
      return ResultadoFreteWeb(
        valor: regraFixa.valor,
        distanciaKm: kmArredondado,
        origem: regraFixa.origem,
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
    EnderecoCliente? enderecoSelecionado,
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

    final regraFixa =
        clienteNaLoja?.resolverFreteParaEndereco(enderecoSelecionado);
    if (regraFixa != null) {
      return ResultadoFreteWeb(
        valor: regraFixa.valor,
        origem: regraFixa.origem,
        foraDaArea: false,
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
