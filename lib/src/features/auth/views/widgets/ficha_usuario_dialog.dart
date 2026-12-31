import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:nous/src/core/services/guarda_acao_ui.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/auth/models/usuario_nous.dart';
import 'package:nous/src/features/pdv/services/cep_service.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/auth/services/cpf_validator.dart';
import 'package:nous/src/features/auth/views/widgets/adicionar_email_dialog.dart';
import 'package:nous/src/features/auth/views/widgets/contas/acoes_conta_usuario.dart';
import 'package:nous/src/features/auth/views/widgets/ficha/cabecalho_ficha_usuario.dart';
import 'package:nous/src/features/auth/views/widgets/ficha/solicitar_acesso_dado_dialog.dart';
import 'package:nous/src/features/auth/views/widgets/ficha_usuario/bloco_biometrias_usuario.dart';
import 'package:nous/src/features/auth/views/widgets/ficha_usuario/bloco_dados_pessoais_usuario.dart';
import 'package:nous/src/features/auth/views/widgets/ficha_usuario/bloco_documentos_posses_usuario.dart';
import 'package:nous/src/features/auth/views/widgets/ficha_usuario/bloco_emails_usuario.dart';
import 'package:nous/src/features/auth/views/widgets/ficha_usuario/bloco_enderecos_edicao_usuario.dart';
import 'package:nous/src/features/auth/views/widgets/ficha_usuario/bloco_lojas_usuario.dart';
import 'package:nous/src/features/auth/views/widgets/ficha_usuario/bloco_registro_conta_usuario.dart';
import 'package:nous/src/features/auth/views/widgets/ficha_usuario/bloco_registros_identidade_usuario.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/membro_loja.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/services/imagem_service.dart';
import 'package:nous/src/features/pdv/views/widgets/opcoes_imagem_dialog.dart';

class FichaUsuarioDialog {
  static Future<void> mostrar(
    BuildContext context, {
    required AppTheme theme,
    required UsuarioNous usuario,
    bool? somenteLeitura,
  }) {
    return GuardaAcaoUi.executarUnico<void>(
      'dialog_ficha_${usuario.cpf}',
      () => showDialog<void>(
        context: context,
        builder: (dialogContext) {
          return Dialog(
            backgroundColor: theme.cardBackgroundColor,
            insetPadding: const EdgeInsets.all(16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: theme.borderColor),
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 500,
                maxHeight: MediaQuery.sizeOf(dialogContext).height * 0.90,
              ),
              child: _FichaUsuarioConteudo(
                theme: theme,
                usuarioInicial: usuario,
                somenteLeitura: somenteLeitura,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _FichaUsuarioConteudo extends StatefulWidget {
  final AppTheme theme;
  final UsuarioNous usuarioInicial;
  final bool? somenteLeitura;

  const _FichaUsuarioConteudo({
    required this.theme,
    required this.usuarioInicial,
    this.somenteLeitura,
  });

  @override
  State<_FichaUsuarioConteudo> createState() => _FichaUsuarioConteudoState();
}

class _FichaUsuarioConteudoState extends State<_FichaUsuarioConteudo> {
  late UsuarioNous _usuario;
  bool _editandoDados = false;
  bool _ocultarDados = true;

  late final TextEditingController _nomeController;
  late final TextEditingController _apelidoController;
  late final TextEditingController _dataNascController;
  late final TextEditingController _nomeMaeController;
  late final TextEditingController _nomePaiController;
  late final TextEditingController _localNascController;
  late final TextEditingController _tipoSanguineoController;
  late final TextEditingController _estadoCivilController;
  late final TextEditingController _sexoController;
  late final TextEditingController _cepResidencialController;
  late final TextEditingController _enderecoResidencialController;
  late final TextEditingController _numeroResidencialController;
  late final TextEditingController _telefoneController;
  final List<TextEditingController> _telefonesAdicionaisControllers = [];
  final List<EnderecoUsuarioFormItem> _enderecosAdicionaisItens = [];
  bool _buscandoCep = false;
  String _ultimoCepConsultado = '';

  AppTheme get theme => widget.theme;

  @override
  void initState() {
    super.initState();
    _usuario = widget.usuarioInicial;
    _nomeController =
        TextEditingController(text: widget.usuarioInicial.nome);
    _apelidoController =
        TextEditingController(text: widget.usuarioInicial.apelido);
    _dataNascController =
        TextEditingController(text: widget.usuarioInicial.dataNascimento);
    _nomeMaeController =
        TextEditingController(text: widget.usuarioInicial.nomeMae);
    _nomePaiController =
        TextEditingController(text: widget.usuarioInicial.nomePai);
    _localNascController =
        TextEditingController(text: widget.usuarioInicial.localNascimento);
    _tipoSanguineoController =
        TextEditingController(text: widget.usuarioInicial.tipoSanguineo);
    _estadoCivilController =
        TextEditingController(text: widget.usuarioInicial.estadoCivil);
    _sexoController =
        TextEditingController(text: widget.usuarioInicial.sexo);
    _cepResidencialController =
        TextEditingController(text: widget.usuarioInicial.cepResidencial);
    _enderecoResidencialController =
        TextEditingController(text: widget.usuarioInicial.enderecoResidencial);
    _numeroResidencialController =
        TextEditingController(text: widget.usuarioInicial.numeroResidencial);
    _telefoneController =
        TextEditingController(text: widget.usuarioInicial.telefone);
    _ultimoCepConsultado =
        CepService.normalizarDigitos(widget.usuarioInicial.cepResidencial);
  }

  void _limparListasEdicao() {
    for (final c in _telefonesAdicionaisControllers) {
      c.dispose();
    }
    _telefonesAdicionaisControllers.clear();
    for (final item in _enderecosAdicionaisItens) {
      item.dispose();
    }
    _enderecosAdicionaisItens.clear();
  }

  @override
  void dispose() {
    _limparListasEdicao();
    _telefoneController.dispose();
    _nomeController.dispose();
    _apelidoController.dispose();
    _dataNascController.dispose();
    _nomeMaeController.dispose();
    _nomePaiController.dispose();
    _localNascController.dispose();
    _tipoSanguineoController.dispose();
    _estadoCivilController.dispose();
    _sexoController.dispose();
    _cepResidencialController.dispose();
    _enderecoResidencialController.dispose();
    _numeroResidencialController.dispose();
    super.dispose();
  }

  Future<void> _salvarNome(String novoNome) async {
    final auth = context.read<AuthProvider>();
    await auth.atualizarNome(novoNome);
    if (!mounted) return;
    setState(() {
      _usuario = _usuario.copyWith(nome: novoNome.trim());
    });
  }

  Future<void> _salvarApelido(String novoApelido) async {
    final auth = context.read<AuthProvider>();
    await auth.atualizarApelido(novoApelido);
    if (!mounted) return;
    setState(() {
      _usuario = _usuario.copyWith(apelido: novoApelido.trim());
    });
  }

  void _iniciarEdicao(UsuarioNous atual) {
    _dataNascController.text = atual.dataNascimento;
    _nomeMaeController.text = atual.nomeMae;
    _nomePaiController.text = atual.nomePai;
    _localNascController.text = atual.localNascimento;
    _tipoSanguineoController.text = atual.tipoSanguineo;
    _estadoCivilController.text = atual.estadoCivil;
    _sexoController.text = atual.sexo;
    _cepResidencialController.text = atual.cepResidencial;
    _enderecoResidencialController.text = atual.enderecoResidencial;
    _numeroResidencialController.text = atual.numeroResidencial;
    _telefoneController.text = atual.telefone;
    _limparListasEdicao();
    for (final t in atual.telefonesAdicionais) {
      _telefonesAdicionaisControllers.add(TextEditingController(text: t));
    }
    for (final e in atual.enderecosAdicionais) {
      _enderecosAdicionaisItens.add(EnderecoUsuarioFormItem.fromEndereco(e));
    }
    _ultimoCepConsultado = CepService.normalizarDigitos(atual.cepResidencial);
    setState(() => _editandoDados = true);
  }

  Future<void> _aoAlterarCepAdicional(int index, String valor) async {
    if (index < 0 || index >= _enderecosAdicionaisItens.length) return;
    final item = _enderecosAdicionaisItens[index];
    final digitos = CepService.normalizarDigitos(valor);
    if (digitos.length != 8 || digitos == item.ultimoCepConsultado) return;
    item.ultimoCepConsultado = digitos;
    final res = await CepService.buscar(digitos);
    if (!mounted || res == null || !_enderecosAdicionaisItens.contains(item)) {
      return;
    }
    if (CepService.normalizarDigitos(item.cep.text) != digitos) return;
    final partes = <String>[
      if (res.logradouro.isNotEmpty) res.logradouro,
      if (res.bairro.isNotEmpty) res.bairro,
      if (res.cidade.isNotEmpty)
        res.uf.isNotEmpty ? '${res.cidade} - ${res.uf}' : res.cidade,
    ];
    if (partes.isNotEmpty) {
      setState(() => item.endereco.text = partes.join(', '));
    }
  }

  Future<void> _adicionarEmail() async {
    final ok = await AdicionarEmailDialog.mostrar(context, theme: theme);
    if (ok == true && mounted) {
      final auth = context.read<AuthProvider>();
      final atual = auth.contaAtual;
      if (atual != null) {
        context.read<PdvProvider>().sincronizarDadosUsuarioEmLojas(atual);
        setState(() => _usuario = atual);
      }
    }
  }

  Future<void> _removerEmail(String email) async {
    final auth = context.read<AuthProvider>();
    final atual = auth.contaAtual ?? _usuario;
    if (atual.emails.length <= 1) {
      AcoesContaUsuario.mostrarErro(
        context,
        theme,
        'É obrigatório manter pelo menos 1 e-mail associado ao CPF.',
      );
      return;
    }
    final confirmar = await AcoesContaUsuario.confirmarExclusaoEmail(
      context,
      theme,
      email,
    );
    if (!confirmar || !mounted) return;
    final erro = await auth.removerEmail(email, exigirMinimoUm: true);
    if (!mounted) return;
    if (erro != null) {
      AcoesContaUsuario.mostrarErro(context, theme, erro);
      return;
    }
    final novaConta = auth.contaAtual;
    if (novaConta != null) {
      context.read<PdvProvider>().sincronizarDadosUsuarioEmLojas(novaConta);
      setState(() => _usuario = novaConta);
    }
  }

  Future<void> _aoAlterarCep(String valor) async {
    final digitos = CepService.normalizarDigitos(valor);
    if (digitos.length != 8 || digitos == _ultimoCepConsultado) {
      return;
    }
    _ultimoCepConsultado = digitos;
    if (mounted) setState(() => _buscandoCep = true);

    final resultado = await CepService.buscar(digitos);
    if (!mounted) return;
    setState(() => _buscandoCep = false);

    if (resultado == null) return;
    final partes = <String>[
      if (resultado.logradouro.isNotEmpty) resultado.logradouro,
      if (resultado.bairro.isNotEmpty) resultado.bairro,
      if (resultado.cidade.isNotEmpty)
        resultado.uf.isNotEmpty
            ? '${resultado.cidade} - ${resultado.uf}'
            : resultado.cidade,
    ];
    if (partes.isNotEmpty) {
      _enderecoResidencialController.text = partes.join(', ');
    }
  }

  Future<void> _salvarDadosPessoais() async {
    final auth = context.read<AuthProvider>();
    final dataNasc = _dataNascController.text.trim();
    final mae = _nomeMaeController.text.trim();
    final pai = _nomePaiController.text.trim();
    final local = _localNascController.text.trim();
    final sangue = _tipoSanguineoController.text.trim();
    final estadoCiv = _estadoCivilController.text.trim();
    final sexo = _sexoController.text.trim();
    final cepRes = _cepResidencialController.text.trim();
    final enderecoRes = _enderecoResidencialController.text.trim();
    final numeroRes = _numeroResidencialController.text.trim();
    final telefone = _telefoneController.text.trim();
    final telefonesAdic = _telefonesAdicionaisControllers
        .map((c) => c.text.trim())
        .where((t) => t.isNotEmpty)
        .toList();
    final enderecosAdic = _enderecosAdicionaisItens
        .map((item) => item.toEndereco())
        .where((e) => !e.vazio)
        .toList();

    await auth.atualizarDadosPessoais(
      dataNascimento: dataNasc,
      nomeMae: mae,
      nomePai: pai,
      localNascimento: local,
      tipoSanguineo: sangue,
      estadoCivil: estadoCiv,
      sexo: sexo,
      cepResidencial: cepRes,
      enderecoResidencial: enderecoRes,
      numeroResidencial: numeroRes,
      telefone: telefone,
      telefonesAdicionais: telefonesAdic,
      enderecosAdicionais: enderecosAdic,
    );

    if (!mounted) return;
    final contaAtualizada = auth.contaAtual ??
        _usuario.copyWith(
          dataNascimento: dataNasc,
          nomeMae: mae,
          nomePai: pai,
          localNascimento: local,
          tipoSanguineo: sangue,
          estadoCivil: estadoCiv,
          sexo: sexo,
          cepResidencial: cepRes,
          enderecoResidencial: enderecoRes,
          numeroResidencial: numeroRes,
          telefone: telefone,
          telefonesAdicionais: telefonesAdic,
          enderecosAdicionais: enderecosAdic,
        );
    context.read<PdvProvider>().sincronizarDadosUsuarioEmLojas(contaAtualizada);
    setState(() {
      _usuario = contaAtualizada;
      _editandoDados = false;
    });
  }

  BoxDecoration get _decoracaoDoBloco => BoxDecoration(
        color: theme.backgroundColor.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.borderColor.withValues(alpha: 0.6)),
      );

  Future<void> _solicitarAcessoAoDado(String rotulo, String chave) {
    return SolicitarAcessoDadoDialog.mostrar(
      context,
      theme: theme,
      usuarioAlvo: _usuario,
      rotulo: rotulo,
      chave: chave,
    );
  }

  Future<void> _aoClicarFoto() async {
    final temFoto =
        _usuario.foto.isNotEmpty && ImagemService.existe(_usuario.foto);

    if (temFoto) {
      await OpcoesImagemDialog.mostrar(
        context,
        theme: theme,
        titulo: 'Foto de Perfil',
        onEscolherNova: () => _selecionarNovaFoto(),
        onRemover: () => _salvarFoto(''),
      );
    } else {
      await _selecionarNovaFoto();
    }
  }

  Future<void> _selecionarNovaFoto() async {
    const typeGroup = XTypeGroup(
      label: 'Imagens',
      extensions: <String>['jpg', 'jpeg', 'png', 'webp'],
    );
    final file = await openFile(acceptedTypeGroups: <XTypeGroup>[typeGroup]);
    if (file != null && mounted) {
      final salvo = await ImagemService.salvarImagemLocal(file.path);
      if (salvo != null && mounted) {
        await _salvarFoto(salvo);
      }
    }
  }

  Future<void> _salvarFoto(String novaFoto) async {
    final auth = context.read<AuthProvider>();
    await auth.atualizarFoto(novaFoto);
    if (!mounted) return;
    context
        .read<PdvProvider>()
        .sincronizarFotoUsuarioEmClientes(_usuario.cpf, novaFoto);

    setState(() {
      _usuario = _usuario.copyWith(foto: novaFoto);
    });
  }

  @override
  Widget build(BuildContext context) {
    final pdv = context.watch<PdvProvider>();
    final auth = context.watch<AuthProvider>();
    final ehProprioUsuario = (widget.somenteLeitura == false) ||
        (widget.somenteLeitura == null &&
            auth.contaAtual != null &&
            CpfValidator.onlyDigits(auth.contaAtual!.cpf) ==
                CpfValidator.onlyDigits(_usuario.cpf));
    final contaDoCache = auth.buscarContaPorCpf(_usuario.cpf);
    final contaAtualizada = ehProprioUsuario
        ? (auth.contaAtual ?? _usuario)
        : (contaDoCache ?? _usuario);
    final fotoResolvida =
        ImagemService.resolverCaminhoExistente(contaAtualizada.foto);

    final clienteMesmoCpf = pdv.buscarClientePorCpf(contaAtualizada.cpf);
    final cpfAlvoDigitos = CpfValidator.onlyDigits(contaAtualizada.cpf);
    final List<Loja> lojasAdmin;
    final List<Loja> lojasParticipa;
    if (ehProprioUsuario) {
      lojasAdmin = pdv.lojasQueAdministro;
      lojasParticipa = pdv.lojasQueParticipo;
    } else {
      lojasAdmin = pdv.lojas.where((l) {
        if (l.excluido) return false;
        if (CpfValidator.onlyDigits(l.cpfDonoOriginal) == cpfAlvoDigitos) {
          return true;
        }
        return l.membros.any(
          (m) =>
              CpfValidator.onlyDigits(m.cpf) == cpfAlvoDigitos &&
              (m.papel == PapelMembro.dono ||
                  m.papel == PapelMembro.socio ||
                  m.papel == PapelMembro.admin),
        );
      }).toList();
      final idsAdmin = lojasAdmin.map((l) => l.id).toSet();
      lojasParticipa = pdv.lojas.where((l) {
        if (l.excluido || idsAdmin.contains(l.id)) return false;
        return l.membros.any(
          (m) => CpfValidator.onlyDigits(m.cpf) == cpfAlvoDigitos,
        );
      }).toList();
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CabecalhoFichaUsuario(
            theme: theme,
            usuario: contaAtualizada,
            ehProprioUsuario: ehProprioUsuario,
            cpfVisualizador: auth.contaAtual?.cpf ?? '',
            ocultarDados: _ocultarDados,
            fotoResolvida: fotoResolvida,
            apelidoController: _apelidoController,
            nomeController: _nomeController,
            nomePrivadoDono: _usuario.dadoEstaPrivado('nome'),
            nomeReveladoDono: auth.dadoEstaReveladoParaDono('nome'),
            cpfReveladoDono: auth.dadoEstaReveladoParaDono('cpf'),
            onAlternarOcultarDados: () =>
                setState(() => _ocultarDados = !_ocultarDados),
            onAoClicarFoto: _aoClicarFoto,
            onSalvarApelido: _salvarApelido,
            onSalvarNome: _salvarNome,
            onAlternarRevelacaoNome: () =>
                auth.alternarRevelacaoParaDono('nome'),
            onAlternarRevelacaoCpf: () =>
                auth.alternarRevelacaoParaDono('cpf'),
            onSolicitarAcesso: _solicitarAcessoAoDado,
          ),

          const SizedBox(height: 16),

          // Bloco Dados Pessoais
          BlocoDadosPessoaisUsuario(
            theme: theme,
            usuario: contaAtualizada,
            ehProprioUsuario: ehProprioUsuario,
            cpfVisualizador: auth.contaAtual?.cpf,
            ocultarDados: _ocultarDados,
            editandoDados: _editandoDados,
            telefone: clienteMesmoCpf?.telefone,
            endereco:
                clienteMesmoCpf != null && clienteMesmoCpf.endereco.isNotEmpty
                    ? (clienteMesmoCpf.numero.isNotEmpty
                        ? '${clienteMesmoCpf.endereco}, ${clienteMesmoCpf.numero}'
                        : clienteMesmoCpf.endereco)
                    : null,
            redesSociais: clienteMesmoCpf?.redesSociais,
            dataNascController: _dataNascController,
            nomeMaeController: _nomeMaeController,
            nomePaiController: _nomePaiController,
            localNascController: _localNascController,
            tipoSanguineoController: _tipoSanguineoController,
            estadoCivilController: _estadoCivilController,
            sexoController: _sexoController,
            cepResidencialController: _cepResidencialController,
            enderecoResidencialController: _enderecoResidencialController,
            numeroResidencialController: _numeroResidencialController,
            telefoneController: _telefoneController,
            telefonesAdicionaisControllers: _telefonesAdicionaisControllers,
            enderecosAdicionaisItens: _enderecosAdicionaisItens,
            onAdicionarTelefone: () => setState(
              () => _telefonesAdicionaisControllers.add(TextEditingController()),
            ),
            onRemoverTelefone: (idx) {
              if (idx < 0 || idx >= _telefonesAdicionaisControllers.length) {
                return;
              }
              setState(() {
                _telefonesAdicionaisControllers.removeAt(idx).dispose();
              });
            },
            onAdicionarEndereco: () => setState(
              () => _enderecosAdicionaisItens.add(
                EnderecoUsuarioFormItem(
                  id: 'end_${DateTime.now().microsecondsSinceEpoch}',
                ),
              ),
            ),
            onRemoverEndereco: (idx) {
              if (idx < 0 || idx >= _enderecosAdicionaisItens.length) return;
              setState(() {
                _enderecosAdicionaisItens.removeAt(idx).dispose();
              });
            },
            onAlterarCepAdicional: _aoAlterarCepAdicional,
            buscandoCep: _buscandoCep,
            onAlterarCep: _aoAlterarCep,
            onIniciarEdicao: () => _iniciarEdicao(contaAtualizada),
            onCancelarEdicao: () => setState(() => _editandoDados = false),
            onSalvarEdicao: _salvarDadosPessoais,
            onSolicitarAcesso: _solicitarAcessoAoDado,
          ),

          const SizedBox(height: 12),

          // Bloco E-mails Associados
          BlocoEmailsUsuario(
            theme: theme,
            usuario: contaAtualizada,
            emailAtivo: auth.emailAtivo,
            ehProprioUsuario: ehProprioUsuario,
            ocultarDados: _ocultarDados,
            decoracao: _decoracaoDoBloco,
            onAdicionarEmail: ehProprioUsuario ? _adicionarEmail : null,
            onRemoverEmail: ehProprioUsuario ? _removerEmail : null,
          ),

          const SizedBox(height: 12),

          // Bloco Documentos e Posses
          BlocoDocumentosPossesUsuario(
            theme: theme,
            usuario: contaAtualizada,
            ehProprioUsuario: ehProprioUsuario,
            cpfVisualizador: auth.contaAtual?.cpf,
            ocultarDados: _ocultarDados,
            lojasDoUsuario: [...lojasAdmin, ...lojasParticipa],
            decoracao: _decoracaoDoBloco,
            onAtualizarUsuario: ehProprioUsuario
                ? (atualizado) async {
                    await auth.atualizarDadosPessoais(
                      possesExtras: atualizado.possesExtras,
                      documentosExtras: atualizado.documentosExtras,
                      cnhCondutor: atualizado.cnhCondutor,
                      veiculos: atualizado.veiculos,
                    );
                    for (final loja in lojasAdmin.where((l) => l.ehFretesEViagens)) {
                      final cfg = loja.configuracaoMotorista;
                      if (cfg != null) {
                        await pdv.atualizarConfiguracaoMotorista(
                          loja.id,
                          cfg.copyWith(
                            veiculos: atualizado.veiculos,
                            atualizadaEm: DateTime.now().toUtc(),
                          ),
                        );
                      }
                    }
                    if (mounted) {
                      setState(() => _usuario = auth.contaAtual ?? atualizado);
                    }
                  }
                : null,
          ),

          const SizedBox(height: 12),

          // Bloco Lojas / Participações
          BlocoLojasUsuario(
            theme: theme,
            cpfUsuario: contaAtualizada.cpf,
            lojasAdmin: lojasAdmin,
            lojasParticipa: lojasParticipa,
            decoracao: _decoracaoDoBloco,
          ),

          const SizedBox(height: 12),

          // Bloco Registro Soberano & Validação de Identidade
          BlocoRegistroContaUsuario(
            theme: theme,
            usuario: contaAtualizada,
            decoracao: _decoracaoDoBloco,
          ),

          const SizedBox(height: 12),

          // Bloco Registros da Identidade (Saúde, Patrimônio, Jurídico, Documentos)
          BlocoRegistrosIdentidadeUsuario(
            theme: theme,
            usuario: contaAtualizada,
            ehProprioUsuario: ehProprioUsuario,
            cpfVisualizador: auth.contaAtual?.cpf,
            decoracao: _decoracaoDoBloco,
          ),

          if (ehProprioUsuario) ...[
            const SizedBox(height: 12),
            BlocoBiometriasUsuario(
              theme: theme,
              cpfUsuario: contaAtualizada.cpf,
              ehProprioUsuario: ehProprioUsuario,
              decoracao: _decoracaoDoBloco,
            ),
          ],

          const SizedBox(height: 20),

          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(
              'Fechar',
              style: theme.getTextStyle(color: theme.secondaryTextColor),
            ),
          ),
        ],
      ),
    );
  }
}
