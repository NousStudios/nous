import 'package:nous/src/core/utils/texto_utils.dart';

/// Endereço salvo na ficha de um [Cliente] (principal ou adicional).
class EnderecoCliente {
  final String id;
  final String endereco;
  final String numero;
  final String complemento;
  final String cep;
  final String rotulo;
  final bool principal;

  /// Frete específico para este endereço:
  /// - `null`: herda a regra da ficha do cliente ou da tabela por km da loja;
  /// - `0.0`: isento de frete neste endereço (mesmo fora da área);
  /// - `> 0.0`: valor fixo de entrega para este endereço.
  final double? freteFixo;

  const EnderecoCliente({
    required this.id,
    this.endereco = '',
    this.numero = '',
    this.complemento = '',
    this.cep = '',
    this.rotulo = '',
    this.principal = false,
    this.freteFixo,
  });

  bool get vazio => endereco.trim().isEmpty && numero.trim().isEmpty;

  /// Texto curto para exibir em chips/seletores (prioriza rótulo se existir).
  String get tituloExibicao {
    final rot = rotulo.trim();
    if (rot.isNotEmpty) return rot;
    return principal ? 'Principal' : 'Adicional';
  }

  /// Texto legível concatenando rua, número, complemento e CEP.
  String get formatado {
    final base = [
      if (endereco.trim().isNotEmpty) endereco.trim(),
      if (numero.trim().isNotEmpty) 'nº ${numero.trim()}',
    ].join(', ');
    final extras = [
      if (complemento.trim().isNotEmpty) complemento.trim(),
      if (cep.trim().isNotEmpty) 'CEP ${cep.trim()}',
    ].join(' • ');
    if (base.isEmpty) return extras;
    if (extras.isEmpty) return base;
    return '$base ($extras)';
  }

  /// Chave normalizada para detectar endereços equivalentes e evitar duplicatas.
  static String gerarChaveNormalizada({
    required String endereco,
    String numero = '',
  }) {
    final endLimpo = endereco
        .replaceAll(
          RegExp(r'\s*\(CEP\s*[\d\-\.]+\)\s*$', caseSensitive: false),
          '',
        )
        .trim();
    final combinado = [
      endLimpo,
      if (numero.trim().isNotEmpty) numero.trim(),
    ].join(' ');
    return TextoUtils.normalizarParaBusca(combinado)
        .replaceAll(RegExp(r'[^a-z0-9]'), '');
  }

  String get chaveNormalizada =>
      gerarChaveNormalizada(endereco: endereco, numero: numero);

  EnderecoCliente copyWith({
    String? id,
    String? endereco,
    String? numero,
    String? complemento,
    String? cep,
    String? rotulo,
    bool? principal,
    double? freteFixo,
    bool limparFreteFixo = false,
  }) {
    return EnderecoCliente(
      id: id ?? this.id,
      endereco: endereco ?? this.endereco,
      numero: numero ?? this.numero,
      complemento: complemento ?? this.complemento,
      cep: cep ?? this.cep,
      rotulo: rotulo ?? this.rotulo,
      principal: principal ?? this.principal,
      freteFixo: limparFreteFixo ? null : (freteFixo ?? this.freteFixo),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'endereco': endereco,
      'numero': numero,
      'complemento': complemento,
      'cep': cep,
      'rotulo': rotulo,
      'principal': principal,
      if (freteFixo != null) 'freteFixo': freteFixo,
    };
  }

  factory EnderecoCliente.fromJson(Map<String, dynamic> json) {
    return EnderecoCliente(
      id: json['id']?.toString() ?? '',
      endereco: json['endereco']?.toString() ?? '',
      numero: json['numero']?.toString() ?? '',
      complemento: json['complemento']?.toString() ?? '',
      cep: json['cep']?.toString() ?? '',
      rotulo: json['rotulo']?.toString() ?? '',
      principal: json['principal'] == true || json['principal'] == 1,
      freteFixo: (json['freteFixo'] as num?)?.toDouble(),
    );
  }
}

class Cliente {
  final String id;
  final String nome;
  final String cnpj;
  final String telefone;
  final List<String> telefonesAdicionais;
  final String endereco;
  final String numero;
  final List<EnderecoCliente> enderecosAdicionais;
  final String email;
  final List<String> emailsAdicionais;
  final String redesSociais;
  final String descricao;
  final String foto;
  final double fretePadrao;
  final bool isentoFrete;

  /// Campos de dados do cliente impressos por padrão na comanda deste cliente.
  /// `null` indica que o cliente segue o padrão global da loja; lista vazia
  /// indica que o usuário optou explicitamente por não exibir nenhum campo.
  final List<String>? camposClienteComanda;
  final DateTime? atualizadaEm;
  final bool excluido;

  const Cliente({
    required this.id,
    required this.nome,
    this.cnpj = '',
    this.telefone = '',
    this.telefonesAdicionais = const [],
    this.endereco = '',
    this.numero = '',
    this.enderecosAdicionais = const [],
    this.email = '',
    this.emailsAdicionais = const [],
    this.redesSociais = '',
    this.descricao = '',
    this.foto = '',
    this.fretePadrao = 0.0,
    this.isentoFrete = false,
    this.camposClienteComanda,
    this.atualizadaEm,
    this.excluido = false,
  });

  /// Retorna todos os telefones cadastrados (principal primeiro, sem duplicatas).
  List<String> get todosTelefones {
    final resultado = <String>[];
    final vistos = <String>{};
    void adicionar(String bruto) {
      final limpo = bruto.trim();
      if (limpo.isEmpty) return;
      var dig = limpo.replaceAll(RegExp(r'\D'), '');
      if (dig.length >= 12 && dig.startsWith('55')) {
        dig = dig.substring(2);
      }
      final chave = dig.length >= 8 ? dig : TextoUtils.normalizarParaBusca(limpo);
      if (vistos.add(chave)) resultado.add(limpo);
    }

    adicionar(telefone);
    for (final t in telefonesAdicionais) {
      adicionar(t);
    }
    return resultado;
  }

  /// Retorna todos os e-mails cadastrados (principal primeiro, sem duplicatas).
  List<String> get todosEmails {
    final resultado = <String>[];
    final vistos = <String>{};
    void adicionar(String bruto) {
      final limpo = bruto.trim();
      if (limpo.isEmpty) return;
      final chave = limpo.toLowerCase();
      if (vistos.add(chave)) resultado.add(limpo);
    }

    adicionar(email);
    for (final e in emailsAdicionais) {
      adicionar(e);
    }
    return resultado;
  }

  /// Resolve se existe um frete fixo ou isenção aplicável para o [enderecoAlvo].
  /// Retorna `({double valor, bool isento, String origem})?` ou `null` quando o
  /// frete deve seguir a tabela por km da loja / a combinar.
  ({double valor, bool isento, String origem})? resolverFreteParaEndereco([
    EnderecoCliente? enderecoAlvo,
  ]) {
    final freteEnd = enderecoAlvo?.freteFixo;
    if (freteEnd != null) {
      if (freteEnd <= 0.0) {
        return (valor: 0.0, isento: true, origem: 'isento_endereco');
      }
      return (valor: freteEnd, isento: false, origem: 'ficha_endereco');
    }
    if (isentoFrete) {
      return (valor: 0.0, isento: true, origem: 'isento_cliente');
    }
    if (fretePadrao > 0) {
      return (valor: fretePadrao, isento: false, origem: 'ficha_cliente');
    }
    return null;
  }

  /// Acrescenta um telefone à ficha caso ainda não exista equivalente.
  /// Se o telefone principal estiver vazio, preenche o principal primeiro.
  Cliente adicionarTelefoneSeNovo(
    String novoTelefone, {
    DateTime? atualizadaEm,
  }) {
    final limpo = novoTelefone.trim();
    if (limpo.isEmpty) return this;
    var digNovo = limpo.replaceAll(RegExp(r'\D'), '');
    if (digNovo.length >= 12 && digNovo.startsWith('55')) {
      digNovo = digNovo.substring(2);
    }
    if (digNovo.length < 8) return this;

    bool mesmoNumero(String existente) {
      var dEx = existente.replaceAll(RegExp(r'\D'), '');
      if (dEx.length >= 12 && dEx.startsWith('55')) {
        dEx = dEx.substring(2);
      }
      if (dEx.length < 8) return false;
      if (dEx == digNovo) return true;
      if (dEx.length >= 10 && digNovo.length >= 10) {
        return dEx == digNovo;
      }
      return dEx.substring(dEx.length - 8) == digNovo.substring(digNovo.length - 8);
    }

    if (telefone.trim().isEmpty) {
      final extrasFiltrados =
          telefonesAdicionais.where((t) => !mesmoNumero(t)).toList();
      return copyWith(
        telefone: limpo,
        telefonesAdicionais: extrasFiltrados,
        atualizadaEm: atualizadaEm ?? this.atualizadaEm,
      );
    }

    if (mesmoNumero(telefone) || telefonesAdicionais.any(mesmoNumero)) {
      return this;
    }

    return copyWith(
      telefonesAdicionais: [...telefonesAdicionais, limpo],
      atualizadaEm: atualizadaEm ?? this.atualizadaEm,
    );
  }

  /// Acrescenta um e-mail à ficha caso ainda não exista equivalente.
  /// Se o e-mail principal estiver vazio, preenche o principal primeiro.
  Cliente adicionarEmailSeNovo(
    String novoEmail, {
    DateTime? atualizadaEm,
  }) {
    final limpo = novoEmail.trim();
    if (limpo.isEmpty || !limpo.contains('@')) return this;
    final norm = limpo.toLowerCase();

    if (email.trim().isEmpty) {
      final extrasFiltrados = emailsAdicionais
          .where((e) => e.trim().toLowerCase() != norm)
          .toList();
      return copyWith(
        email: limpo,
        emailsAdicionais: extrasFiltrados,
        atualizadaEm: atualizadaEm ?? this.atualizadaEm,
      );
    }

    if (email.trim().toLowerCase() == norm ||
        emailsAdicionais.any((e) => e.trim().toLowerCase() == norm)) {
      return this;
    }

    return copyWith(
      emailsAdicionais: [...emailsAdicionais, limpo],
      atualizadaEm: atualizadaEm ?? this.atualizadaEm,
    );
  }

  /// Retorna o endereço principal (se preenchido) seguido de todos os endereços adicionais deduplicados.
  List<EnderecoCliente> get todosEnderecos {
    final lista = <EnderecoCliente>[];
    final chaves = <String>{};
    if (endereco.trim().isNotEmpty || numero.trim().isNotEmpty) {
      final principal = EnderecoCliente(
        id: 'principal',
        endereco: endereco.trim(),
        numero: numero.trim(),
        principal: true,
      );
      chaves.add(principal.chaveNormalizada);
      lista.add(principal);
    }
    for (final e in enderecosAdicionais) {
      if (e.vazio) continue;
      if (chaves.add(e.chaveNormalizada)) {
        lista.add(e);
      }
    }
    return lista;
  }

  /// Acrescenta um novo endereço à ficha caso ainda não exista equivalente.
  /// Se o endereço principal estiver vazio, preenche-o primeiro.
  Cliente adicionarEnderecoSeNovo({
    required String endereco,
    String numero = '',
    String complemento = '',
    String cep = '',
    String rotulo = '',
    String? id,
    DateTime? atualizadaEm,
  }) {
    final endLimpo = endereco
        .replaceAll(
          RegExp(r'\s*\(CEP\s*[\d\-\.]+\)\s*$', caseSensitive: false),
          '',
        )
        .trim();
    final numLimpo = numero.trim();
    final compLimpo = complemento.trim();
    final cepLimpo = cep.trim();
    if (endLimpo.isEmpty && numLimpo.isEmpty) return this;

    if (this.endereco.trim().isEmpty && this.numero.trim().isEmpty) {
      return copyWith(
        endereco: endLimpo,
        numero: numLimpo,
        atualizadaEm: atualizadaEm ?? this.atualizadaEm,
      );
    }

    final chaveNova = EnderecoCliente.gerarChaveNormalizada(
      endereco: endLimpo,
      numero: numLimpo,
    );
    final chavePrincipal = EnderecoCliente.gerarChaveNormalizada(
      endereco: this.endereco,
      numero: this.numero,
    );
    if (chaveNova.isEmpty || chaveNova == chavePrincipal) {
      return this;
    }

    final extras = List<EnderecoCliente>.from(enderecosAdicionais);
    final idxExistente =
        extras.indexWhere((e) => e.chaveNormalizada == chaveNova);
    if (idxExistente != -1) {
      final atual = extras[idxExistente];
      final atualizado = atual.copyWith(
        complemento:
            atual.complemento.trim().isEmpty ? compLimpo : atual.complemento,
        cep: atual.cep.trim().isEmpty ? cepLimpo : atual.cep,
        rotulo: atual.rotulo.trim().isEmpty ? rotulo.trim() : atual.rotulo,
      );
      if (atualizado.complemento == atual.complemento &&
          atualizado.cep == atual.cep &&
          atualizado.rotulo == atual.rotulo) {
        return this;
      }
      extras[idxExistente] = atualizado;
      return copyWith(
        enderecosAdicionais: extras,
        atualizadaEm: atualizadaEm ?? this.atualizadaEm,
      );
    }

    extras.add(
      EnderecoCliente(
        id: id ??
            'end_${DateTime.now().microsecondsSinceEpoch}_${extras.length}',
        endereco: endLimpo,
        numero: numLimpo,
        complemento: compLimpo,
        cep: cepLimpo,
        rotulo: rotulo.trim(),
        principal: false,
      ),
    );
    return copyWith(
      enderecosAdicionais: extras,
      atualizadaEm: atualizadaEm ?? this.atualizadaEm,
    );
  }

  Cliente copyWith({
    String? nome,
    String? cnpj,
    String? telefone,
    List<String>? telefonesAdicionais,
    String? endereco,
    String? numero,
    List<EnderecoCliente>? enderecosAdicionais,
    String? email,
    List<String>? emailsAdicionais,
    String? redesSociais,
    String? descricao,
    String? foto,
    double? fretePadrao,
    bool? isentoFrete,
    List<String>? camposClienteComanda,
    bool limparCamposClienteComanda = false,
    DateTime? atualizadaEm,
    bool? excluido,
  }) {
    return Cliente(
      id: id,
      nome: nome ?? this.nome,
      cnpj: cnpj ?? this.cnpj,
      telefone: telefone ?? this.telefone,
      telefonesAdicionais: telefonesAdicionais ?? this.telefonesAdicionais,
      endereco: endereco ?? this.endereco,
      numero: numero ?? this.numero,
      enderecosAdicionais: enderecosAdicionais ?? this.enderecosAdicionais,
      email: email ?? this.email,
      emailsAdicionais: emailsAdicionais ?? this.emailsAdicionais,
      redesSociais: redesSociais ?? this.redesSociais,
      descricao: descricao ?? this.descricao,
      foto: foto ?? this.foto,
      fretePadrao: fretePadrao ?? this.fretePadrao,
      isentoFrete: isentoFrete ?? this.isentoFrete,
      camposClienteComanda: limparCamposClienteComanda
          ? null
          : (camposClienteComanda ?? this.camposClienteComanda),
      atualizadaEm: atualizadaEm ?? this.atualizadaEm,
      excluido: excluido ?? this.excluido,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'nome': nome,
      'cnpj': cnpj,
      'telefone': telefone,
      if (telefonesAdicionais.isNotEmpty)
        'telefonesAdicionais': telefonesAdicionais,
      'endereco': endereco,
      'numero': numero,
      if (enderecosAdicionais.isNotEmpty)
        'enderecosAdicionais':
            enderecosAdicionais.map((e) => e.toJson()).toList(),
      'email': email,
      if (emailsAdicionais.isNotEmpty) 'emailsAdicionais': emailsAdicionais,
      'redesSociais': redesSociais,
      'descricao': descricao,
      'foto': foto,
      'fretePadrao': fretePadrao,
      'isentoFrete': isentoFrete,
      if (camposClienteComanda != null)
        'camposClienteComanda': camposClienteComanda,
      if (atualizadaEm != null) 'atualizadaEm': atualizadaEm!.toIso8601String(),
      'excluido': excluido,
    };
  }

  factory Cliente.fromJson(Map<String, dynamic> json) {
    final extrasBrutos = json['enderecosAdicionais'] as List<dynamic>?;
    final telefonesExtrasBrutos =
        json['telefonesAdicionais'] as List<dynamic>?;
    final emailsExtrasBrutos = json['emailsAdicionais'] as List<dynamic>?;
    final camposComandaBrutos = json['camposClienteComanda'] as List<dynamic>?;
    return Cliente(
      id: json['id']?.toString() ?? '',
      nome: json['nome']?.toString() ?? '',
      cnpj: json['cnpj']?.toString() ?? '',
      telefone: json['telefone']?.toString() ?? '',
      telefonesAdicionais: telefonesExtrasBrutos
              ?.where((e) => e != null)
              .map((e) => e.toString())
              .where((e) => e.trim().isNotEmpty)
              .toList() ??
          const [],
      endereco: json['endereco']?.toString() ?? '',
      numero: json['numero']?.toString() ?? '',
      enderecosAdicionais: extrasBrutos
              ?.whereType<Map>()
              .map((e) => EnderecoCliente.fromJson(Map<String, dynamic>.from(e)))
              .toList() ??
          const [],
      email: json['email']?.toString() ?? '',
      emailsAdicionais: emailsExtrasBrutos
              ?.where((e) => e != null)
              .map((e) => e.toString())
              .where((e) => e.trim().isNotEmpty)
              .toList() ??
          const [],
      redesSociais: json['redesSociais']?.toString() ?? '',
      descricao: json['descricao']?.toString() ?? '',
      foto: json['foto']?.toString() ?? '',
      fretePadrao: (json['fretePadrao'] as num?)?.toDouble() ?? 0.0,
      isentoFrete: json['isentoFrete'] == true || json['isentoFrete'] == 1,
      camposClienteComanda: camposComandaBrutos
          ?.where((e) => e != null)
          .map((e) => e.toString())
          .toList(),
      atualizadaEm: json['atualizadaEm'] != null
          ? DateTime.tryParse(json['atualizadaEm'].toString())
          : null,
      excluido: json['excluido'] == true || json['excluido'] == 1,
    );
  }

  bool correspondeABusca(String termo) {
    if (termo.isEmpty) return true;
    final termoLimpo = termo.trim();
    if (termoLimpo.isEmpty) return true;

    final termoDigitos = termo.replaceAll(RegExp(r'[^0-9]'), '');

    if (TextoUtils.contemIgnorandoAcentos(nome, termoLimpo)) return true;
    if (TextoUtils.contemIgnorandoAcentos(endereco, termoLimpo)) return true;
    if (TextoUtils.contemIgnorandoAcentos(numero, termoLimpo)) return true;
    for (final e in enderecosAdicionais) {
      if (TextoUtils.contemIgnorandoAcentos(e.endereco, termoLimpo) ||
          TextoUtils.contemIgnorandoAcentos(e.numero, termoLimpo) ||
          TextoUtils.contemIgnorandoAcentos(e.complemento, termoLimpo) ||
          TextoUtils.contemIgnorandoAcentos(e.cep, termoLimpo) ||
          TextoUtils.contemIgnorandoAcentos(e.rotulo, termoLimpo)) {
        return true;
      }
    }
    if (TextoUtils.contemIgnorandoAcentos(email, termoLimpo)) return true;
    for (final e in emailsAdicionais) {
      if (TextoUtils.contemIgnorandoAcentos(e, termoLimpo)) return true;
    }
    if (TextoUtils.contemIgnorandoAcentos(redesSociais, termoLimpo)) return true;
    if (TextoUtils.contemIgnorandoAcentos(descricao, termoLimpo)) return true;
    if (TextoUtils.contemIgnorandoAcentos(cnpj, termoLimpo)) return true;
    if (TextoUtils.contemIgnorandoAcentos(telefone, termoLimpo)) return true;
    for (final t in telefonesAdicionais) {
      if (TextoUtils.contemIgnorandoAcentos(t, termoLimpo)) return true;
    }

    if (termoDigitos.isNotEmpty) {
      final docDigitos = cnpj.replaceAll(RegExp(r'[^0-9]'), '');
      if (docDigitos.contains(termoDigitos)) return true;
      final telDigitos = telefone.replaceAll(RegExp(r'[^0-9]'), '');
      if (telDigitos.contains(termoDigitos)) return true;
      for (final t in telefonesAdicionais) {
        final tDig = t.replaceAll(RegExp(r'[^0-9]'), '');
        if (tDig.contains(termoDigitos)) return true;
      }
    }

    return false;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Cliente && runtimeType == other.runtimeType && id == other.id;

  @override
  int get hashCode => id.hashCode;
}