import 'dart:io';

import 'package:flutter/material.dart';
import 'package:nous/src/features/pdv/models/cliente.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/services/dados_locais_service.dart';
import 'package:nous/src/features/pdv/services/helpers/normalizador_endereco_cliente_helper.dart';
import 'package:nous/src/features/pdv/views/widgets/clientes/lista_enderecos_adicionais_widget.dart';

/// Controller modular (`ChangeNotifier`) para o estado e operações da janela
/// [ClientesDialog], mantendo o widget de tela enxuto e focado apenas em layout.
class ClientesDialogController extends ChangeNotifier {
  final ValueChanged<Cliente> onSalvar;
  final Future<void> Function(
    String clienteId,
    double valor,
    String formaPagamento, {
    String comentario,
  }) onPagar;
  final ValueChanged<String> onExcluir;
  final void Function(String mensagem)? onNotificar;

  final nomeController = TextEditingController();
  final cnpjController = TextEditingController();
  final telefoneController = TextEditingController();
  final enderecoController = TextEditingController();
  final numeroController = TextEditingController();
  final emailController = TextEditingController();
  final redesSociaisController = TextEditingController();
  final descricaoController = TextEditingController();
  final pagamentoController = TextEditingController();
  final pesquisaController = TextEditingController();

  final List<EnderecoAdicionalFormItem> enderecosAdicionais = [];
  final List<TextEditingController> telefonesAdicionais = [];
  final List<TextEditingController> emailsAdicionais = [];

  List<Cliente> clientes;
  List<PedidoLoja> pedidos;
  Cliente? editando;
  String foto = '';
  String? aviso;
  String? avisoPagamento;
  String _ultimoDocConsultado = '';
  double? freteDigitado;
  bool? isentoFreteDigitado;
  bool _pagando = false;
  bool _descartado = false;

  ClientesDialogController({
    required List<Cliente> clientesIniciais,
    required List<PedidoLoja> pedidosIniciais,
    required this.onSalvar,
    required this.onPagar,
    required this.onExcluir,
    this.onNotificar,
    String? clienteInicialId,
  })  : clientes = List.of(clientesIniciais),
        pedidos = List.of(pedidosIniciais) {
    if (clienteInicialId != null && clienteInicialId.isNotEmpty) {
      final idx = clientes.indexWhere((c) => c.id == clienteInicialId);
      if (idx != -1) {
        _preencherCampos(clientes[idx]);
      }
    }
    cnpjController.addListener(_aoAlterarDocumento);
  }

  Cliente? get clienteAtual {
    final alvo = editando;
    if (alvo == null) return null;
    return clientes.where((c) => c.id == alvo.id).firstOrNull ?? alvo;
  }

  EnderecoLegadoSeparado? get sugestaoEnderecoLegado {
    return NormalizadorEnderecoClienteHelper.analisar(
      endereco: enderecoController.text,
      numeroAtual: numeroController.text,
    );
  }

  String _assinaturaClientes(List<Cliente> lista) => lista
      .map((c) =>
          '${c.id}:${c.excluido}:${c.nome}:${c.telefone}:${c.telefonesAdicionais.length}:${c.email}:${c.emailsAdicionais.length}:${c.endereco}:${c.numero}:${c.enderecosAdicionais.length}:${c.fretePadrao}:${c.isentoFrete}:${c.atualizadaEm?.toIso8601String() ?? ''}')
      .join('|');

  String _assinaturaPedidos(List<PedidoLoja> lista) => lista
      .map((p) =>
          '${p.id}:${p.excluido}:${p.status.name}:${p.valor.toStringAsFixed(2)}:${p.quitado}:${p.valorPago.toStringAsFixed(2)}:${p.pagamentosFiado.length}')
      .join('|');

  void sincronizarListas({
    required List<Cliente> novosClientes,
    required List<PedidoLoja> novosPedidos,
  }) {
    if (clientes.length != novosClientes.length ||
        _assinaturaClientes(novosClientes) != _assinaturaClientes(clientes)) {
      clientes = List.of(novosClientes);
    }
    if (pedidos.length != novosPedidos.length ||
        _assinaturaPedidos(novosPedidos) != _assinaturaPedidos(pedidos)) {
      pedidos = List.of(novosPedidos);
    }
  }

  void _notificar() {
    if (!_descartado) notifyListeners();
  }

  void _preencherCampos(Cliente c) {
    editando = c;
    freteDigitado = null;
    isentoFreteDigitado = null;
    foto = c.foto;
    aviso = null;
    avisoPagamento = null;
    _ultimoDocConsultado = c.cnpj.replaceAll(RegExp(r'[^0-9]'), '');
    pagamentoController.clear();
    nomeController.text = c.nome;
    cnpjController.text = c.cnpj;
    telefoneController.text = c.telefone;
    enderecoController.text = c.endereco;
    numeroController.text = c.numero;
    emailController.text = c.email;
    redesSociaisController.text = c.redesSociais;
    descricaoController.text = c.descricao;
    _carregarEnderecosAdicionais(c.enderecosAdicionais);
    _carregarListaControllers(telefonesAdicionais, c.telefonesAdicionais);
    _carregarListaControllers(emailsAdicionais, c.emailsAdicionais);
  }

  void _aoAlterarDocumento() {
    final digitos = cnpjController.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digitos.length != 11 && digitos.length != 14) {
      if (digitos.isEmpty) _ultimoDocConsultado = '';
      return;
    }
    if (digitos == _ultimoDocConsultado) return;
    _ultimoDocConsultado = digitos;
    _consultarEAutopreencher(digitos);
  }

  Future<void> _consultarEAutopreencher(String digitos) async {
    final dados = await DadosLocaisService.buscarPorDocumento(digitos);
    if (_descartado || dados == null) return;
    final atuais = cnpjController.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (atuais != digitos) return;

    if (dados.nome.isNotEmpty && nomeController.text.trim().isEmpty) {
      nomeController.text = dados.nome;
    }
    if (dados.telefone.isNotEmpty && telefoneController.text.trim().isEmpty) {
      telefoneController.text = dados.telefone;
    }
    if (dados.telefonesAdicionais.isNotEmpty && telefonesAdicionais.isEmpty) {
      _carregarListaControllers(
        telefonesAdicionais,
        dados.telefonesAdicionais,
      );
    }
    if (dados.endereco.isNotEmpty && enderecoController.text.trim().isEmpty) {
      enderecoController.text = dados.endereco;
    }
    if (dados.numero.isNotEmpty && numeroController.text.trim().isEmpty) {
      numeroController.text = dados.numero;
    }
    if (dados.enderecosAdicionais.isNotEmpty &&
        enderecosAdicionais.isEmpty) {
      _carregarEnderecosAdicionais(dados.enderecosAdicionais);
    }
    if (dados.email.isNotEmpty && emailController.text.trim().isEmpty) {
      emailController.text = dados.email;
    }
    if (dados.emailsAdicionais.isNotEmpty && emailsAdicionais.isEmpty) {
      _carregarListaControllers(emailsAdicionais, dados.emailsAdicionais);
    }
    if (dados.redesSociais.isNotEmpty) {
      redesSociaisController.text = dados.redesSociais;
    }
    if (dados.descricao.isNotEmpty && descricaoController.text.isEmpty) {
      descricaoController.text = dados.descricao;
    }
    if (dados.foto.isNotEmpty && File(dados.foto).existsSync()) {
      foto = dados.foto;
    }
    aviso = 'Dados preenchidos a partir de ${dados.origem}.';
    onNotificar?.call(
      'Dados encontrados e preenchidos a partir de ${dados.origem}.',
    );
    _notificar();
  }

  void _limparListaControllers(List<TextEditingController> lista) {
    for (final c in lista) {
      c.dispose();
    }
    lista.clear();
  }

  void _carregarListaControllers(
    List<TextEditingController> destino,
    List<String> valores,
  ) {
    _limparListaControllers(destino);
    for (final v in valores) {
      destino.add(TextEditingController(text: v));
    }
  }

  void _limparEnderecosAdicionais() {
    for (final item in enderecosAdicionais) {
      item.dispose();
    }
    enderecosAdicionais.clear();
  }

  void _carregarEnderecosAdicionais(List<EnderecoCliente> lista) {
    _limparEnderecosAdicionais();
    for (final e in lista) {
      enderecosAdicionais.add(
        EnderecoAdicionalFormItem(
          id: e.id.isNotEmpty
              ? e.id
              : 'end_${DateTime.now().microsecondsSinceEpoch}_${enderecosAdicionais.length}',
          rotulo: e.rotulo,
          endereco: e.endereco,
          numero: e.numero,
          complemento: e.complemento,
          cep: e.cep,
          freteFixo: e.freteFixo != null
              ? e.freteFixo!.toStringAsFixed(2).replaceAll('.', ',')
              : '',
        ),
      );
    }
  }

  void adicionarEnderecoAdicional() {
    enderecosAdicionais.add(
      EnderecoAdicionalFormItem(
        id: 'end_${DateTime.now().microsecondsSinceEpoch}_${enderecosAdicionais.length}',
      ),
    );
    _notificar();
  }

  void removerEnderecoAdicional(int index) {
    if (index < 0 || index >= enderecosAdicionais.length) return;
    enderecosAdicionais.removeAt(index).dispose();
    _notificar();
  }

  void adicionarTelefoneAdicional() {
    telefonesAdicionais.add(TextEditingController());
    _notificar();
  }

  void removerTelefoneAdicional(int index) {
    if (index < 0 || index >= telefonesAdicionais.length) return;
    telefonesAdicionais.removeAt(index).dispose();
    _notificar();
  }

  void adicionarEmailAdicional() {
    emailsAdicionais.add(TextEditingController());
    _notificar();
  }

  void removerEmailAdicional(int index) {
    if (index < 0 || index >= emailsAdicionais.length) return;
    emailsAdicionais.removeAt(index).dispose();
    _notificar();
  }

  void aplicarSeparacaoEnderecoLegado() {
    final sep = sugestaoEnderecoLegado;
    if (sep == null || !sep.houveAlteracao) return;
    enderecoController.text = sep.enderecoLimpo;
    if (sep.numero.isNotEmpty) {
      numeroController.text = sep.numero;
    }
    final extras = <String>[
      if (sep.complemento.isNotEmpty) 'Comp.: ${sep.complemento}',
      if (sep.cep.isNotEmpty) 'CEP: ${sep.cep}',
    ];
    if (extras.isNotEmpty) {
      final descAtual = descricaoController.text.trim();
      final novos = extras
          .where((x) => !descAtual.toLowerCase().contains(x.toLowerCase()))
          .join(' • ');
      if (novos.isNotEmpty) {
        descricaoController.text =
            descAtual.isEmpty ? novos : '$descAtual • $novos';
      }
    }
    aviso = 'Endereço separado! Revise os campos e clique em Salvar.';
    _notificar();
  }

  void alterarFoto(String novaFoto) {
    foto = novaFoto;
    _notificar();
  }

  void atualizarPesquisa() => _notificar();

  void abrirEdicao(Cliente cliente) {
    _preencherCampos(cliente);
    _notificar();
  }

  void cancelarEdicao() {
    editando = null;
    aviso = null;
    _limparCampos();
    _notificar();
  }

  void _limparCampos() {
    foto = '';
    _ultimoDocConsultado = '';
    nomeController.clear();
    cnpjController.clear();
    telefoneController.clear();
    enderecoController.clear();
    numeroController.clear();
    emailController.clear();
    redesSociaisController.clear();
    descricaoController.clear();
    pagamentoController.clear();
    _limparEnderecosAdicionais();
    _limparListaControllers(telefonesAdicionais);
    _limparListaControllers(emailsAdicionais);
    avisoPagamento = null;
    freteDigitado = null;
    isentoFreteDigitado = null;
  }

  List<EnderecoCliente> _construirEnderecosAdicionais() {
    final resultado = <EnderecoCliente>[];
    for (final item in enderecosAdicionais) {
      final end = item.endereco.text.trim();
      final num = item.numero.text.trim();
      final comp = item.complemento.text.trim();
      final cep = item.cep.text.trim();
      final rot = item.rotulo.text.trim();
      final freteTxt = item.freteFixo.text.trim().replaceAll(',', '.');
      final freteFixo = freteTxt.isEmpty ? null : double.tryParse(freteTxt);
      if (end.isEmpty && num.isEmpty && comp.isEmpty && cep.isEmpty) continue;
      resultado.add(
        EnderecoCliente(
          id: item.id,
          endereco: end,
          numero: num,
          complemento: comp,
          cep: cep,
          rotulo: rot,
          principal: false,
          freteFixo: freteFixo != null && freteFixo >= 0 ? freteFixo : null,
        ),
      );
    }
    return resultado;
  }

  String _capitalizarPalavras(String texto) {
    if (texto.trim().isEmpty) return '';
    return texto.split(' ').map((palavra) {
      if (palavra.isEmpty) return '';
      if (palavra.length == 1) return palavra.toUpperCase();
      return palavra[0].toUpperCase() + palavra.substring(1);
    }).join(' ');
  }

  void salvar() {
    final nome = _capitalizarPalavras(nomeController.text.trim());
    if (nome.isEmpty) {
      aviso = 'Informe o nome do cliente.';
      _notificar();
      return;
    }

    final base = editando;
    final isentoFrete = isentoFreteDigitado ?? (base?.isentoFrete ?? false);
    final freteFinal =
        isentoFrete ? 0.0 : (freteDigitado ?? (base?.fretePadrao ?? 0.0));
    final extrasEnd = _construirEnderecosAdicionais();
    final extrasTel = telefonesAdicionais
        .map((c) => c.text.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    final extrasEmail = emailsAdicionais
        .map((c) => c.text.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    final agoraUtc = DateTime.now().toUtc();

    final cliente = base != null
        ? base.copyWith(
            nome: nome,
            cnpj: cnpjController.text.trim(),
            telefone: telefoneController.text.trim(),
            telefonesAdicionais: extrasTel,
            endereco: enderecoController.text.trim(),
            numero: numeroController.text.trim(),
            enderecosAdicionais: extrasEnd,
            email: emailController.text.trim(),
            emailsAdicionais: extrasEmail,
            redesSociais: redesSociaisController.text.trim(),
            descricao: descricaoController.text.trim(),
            foto: foto,
            fretePadrao: freteFinal,
            isentoFrete: isentoFrete,
            atualizadaEm: agoraUtc,
          )
        : Cliente(
            id: DateTime.now().millisecondsSinceEpoch.toString(),
            nome: nome,
            cnpj: cnpjController.text.trim(),
            telefone: telefoneController.text.trim(),
            telefonesAdicionais: extrasTel,
            endereco: enderecoController.text.trim(),
            numero: numeroController.text.trim(),
            enderecosAdicionais: extrasEnd,
            email: emailController.text.trim(),
            emailsAdicionais: extrasEmail,
            redesSociais: redesSociaisController.text.trim(),
            descricao: descricaoController.text.trim(),
            foto: foto,
            fretePadrao: freteFinal,
            isentoFrete: isentoFrete,
            atualizadaEm: agoraUtc,
          );

    onSalvar(cliente);
    final indice = clientes.indexWhere((c) => c.id == cliente.id);
    if (indice == -1) {
      clientes.add(cliente);
    } else {
      clientes[indice] = cliente;
    }
    editando = null;
    aviso = null;
    _limparCampos();
    _notificar();
  }

  void salvarFreteCliente(
    Cliente cliente,
    double novoFrete, {
    bool? isentoFrete,
  }) {
    final isentoFinal = isentoFrete ?? cliente.isentoFrete;
    final atualizado = cliente.copyWith(
      fretePadrao: isentoFinal ? 0.0 : novoFrete,
      isentoFrete: isentoFinal,
      atualizadaEm: DateTime.now().toUtc(),
    );
    _persistirRapido(atualizado);
  }

  void salvarCamposImpressaoCliente(Cliente cliente, List<String>? campos) {
    final atualizado = cliente.copyWith(
      camposClienteComanda: campos,
      limparCamposClienteComanda: campos == null,
      atualizadaEm: DateTime.now().toUtc(),
    );
    _persistirRapido(atualizado);
  }

  void _persistirRapido(Cliente atualizado) {
    onSalvar(atualizado);
    final idx = clientes.indexWhere((c) => c.id == atualizado.id);
    if (idx != -1) clientes[idx] = atualizado;
    if (editando?.id == atualizado.id) editando = atualizado;
    _notificar();
  }

  Future<void> aplicarPagamento(
    String clienteId,
    double valor,
    String formaPagamento, {
    String comentario = '',
  }) async {
    if (_pagando) return;
    _pagando = true;
    final assinaturaAntes = _assinaturaPedidos(pedidos);
    try {
      await onPagar(
        clienteId,
        valor,
        formaPagamento,
        comentario: comentario,
      );
      if (_descartado) return;
      if (_assinaturaPedidos(pedidos) == assinaturaAntes) {
        pedidos = aplicarPagamentoAPrazo(
          pedidos,
          clienteId,
          valor,
          clienteNome: editando?.nome,
          formaPagamento: formaPagamento,
          comentario: comentario,
        );
      }
      pagamentoController.clear();
      avisoPagamento = null;
      _notificar();
    } finally {
      _pagando = false;
    }
  }

  void definirAvisoPagamento(String? msg) {
    avisoPagamento = msg;
    _notificar();
  }

  void removerClienteExcluido(String clienteId) {
    onExcluir(clienteId);
    clientes.removeWhere((c) => c.id == clienteId);
    editando = null;
    aviso = null;
    _limparCampos();
    _notificar();
  }

  double devido(String clienteId, {String? nome}) {
    return PedidoLoja.calcularDividaCliente(
      pedidos,
      clienteId: clienteId,
      clienteNome: nome,
    );
  }

  List<PedidoLoja> historico(String clienteId, {String? nome}) {
    final lista = pedidos
        .where((p) =>
            !p.excluido &&
            p.pertenceAoCliente(clienteId, clienteNomeAlvo: nome))
        .toList();
    lista.sort((a, b) => b.dataHora.compareTo(a.dataHora));
    return lista;
  }

  @override
  void dispose() {
    _descartado = true;
    cnpjController.removeListener(_aoAlterarDocumento);
    nomeController.dispose();
    cnpjController.dispose();
    telefoneController.dispose();
    enderecoController.dispose();
    numeroController.dispose();
    emailController.dispose();
    redesSociaisController.dispose();
    descricaoController.dispose();
    pagamentoController.dispose();
    pesquisaController.dispose();
    _limparEnderecosAdicionais();
    _limparListaControllers(telefonesAdicionais);
    _limparListaControllers(emailsAdicionais);
    super.dispose();
  }
}
