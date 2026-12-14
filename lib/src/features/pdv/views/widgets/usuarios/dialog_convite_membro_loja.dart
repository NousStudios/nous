import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/utils/formatadores_br.dart';
import 'package:nous/src/core/utils/validadores_documentos_br.dart';
import 'package:nous/src/core/widgets/card_hover_nous.dart';
import 'package:nous/src/core/widgets/dialog_padrao_nous.dart';
import 'package:nous/src/features/auth/models/usuario_nous.dart';
import 'package:nous/src/features/auth/services/contas_nous_service.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/membro_loja.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/services/imagem_service.dart';
import 'package:nous/src/features/pdv/services/lojas_service.dart';

String _rotuloPapel(PapelMembro papel) {
  switch (papel) {
    case PapelMembro.dono:
      return 'Dono';
    case PapelMembro.socio:
      return 'Sócio';
    case PapelMembro.admin:
      return 'Admin';
    case PapelMembro.funcionario:
      return 'Funcionário';
  }
}

/// Diálogo universal para busca de pessoas (CPF, Nome ou @username) e
/// Perfis Profissionais (Nome ou CNPJ) para convite/vínculo na loja ou organização.
class DialogConviteMembroLoja extends StatefulWidget {
  final AppTheme theme;
  final List<MembroLoja> membrosAtuais;
  final Future<UsuarioNous?> Function(String cpf) buscarConta;
  final void Function(UsuarioNous conta, PapelMembro papel) onEnviar;
  final String? lojaAtualId;
  final List<Loja>? perfisDisponiveis;
  final void Function(Loja perfil, PapelMembro papel)?
      onEnviarPerfilProfissional;

  const DialogConviteMembroLoja({
    super.key,
    required this.theme,
    required this.membrosAtuais,
    required this.buscarConta,
    required this.onEnviar,
    this.lojaAtualId,
    this.perfisDisponiveis,
    this.onEnviarPerfilProfissional,
  });

  static Future<void> mostrar(
    BuildContext context, {
    required AppTheme theme,
    required List<MembroLoja> membrosAtuais,
    required Future<UsuarioNous?> Function(String cpf) buscarConta,
    required void Function(UsuarioNous conta, PapelMembro papel) onEnviar,
    String? lojaAtualId,
    List<Loja>? perfisDisponiveis,
    void Function(Loja perfil, PapelMembro papel)? onEnviarPerfilProfissional,
  }) {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => DialogConviteMembroLoja(
        theme: theme,
        membrosAtuais: membrosAtuais,
        buscarConta: buscarConta,
        onEnviar: onEnviar,
        lojaAtualId: lojaAtualId,
        perfisDisponiveis: perfisDisponiveis,
        onEnviarPerfilProfissional: onEnviarPerfilProfissional,
      ),
    );
  }

  @override
  State<DialogConviteMembroLoja> createState() =>
      _DialogConviteMembroLojaState();
}

class _DialogConviteMembroLojaState extends State<DialogConviteMembroLoja> {
  final _buscaController = TextEditingController();
  bool _buscando = false;
  List<UsuarioNous> _pessoasEncontradas = const [];
  List<Loja> _perfisEncontrados = const [];
  UsuarioNous? _pessoaSelecionada;
  Loja? _perfilSelecionado;
  PapelMembro _papelEscolhido = PapelMembro.funcionario;
  String? _erro;

  AppTheme get theme => widget.theme;

  @override
  void dispose() {
    _buscaController.dispose();
    super.dispose();
  }

  Future<List<Loja>> _obterPerfisBase() async {
    if (widget.perfisDisponiveis != null) {
      return widget.perfisDisponiveis!;
    }
    final mapa = <String, Loja>{};
    try {
      for (final l in context.read<PdvProvider>().lojas) {
        mapa[l.id] = l;
      }
    } catch (_) {}
    try {
      final todas = await LojasService.carregarTodasComerciaisParaVisitante();
      for (final l in todas) {
        mapa.putIfAbsent(l.id, () => l);
      }
    } catch (_) {}
    return mapa.values.toList();
  }

  bool _jaEhMembroPessoa(UsuarioNous conta) {
    final alvo = ValidadoresDocumentosBr.normalizarCpf(conta.cpf);
    return widget.membrosAtuais.any(
      (m) =>
          !m.ehPerfilProfissional &&
          ValidadoresDocumentosBr.normalizarCpf(m.cpf) == alvo,
    );
  }

  bool _jaEhMembroPerfil(Loja perfil) {
    return widget.membrosAtuais.any(
      (m) => m.ehPerfilProfissional && m.perfilVinculadoId == perfil.id,
    );
  }

  Future<void> _buscar() async {
    final termo = _buscaController.text.trim();
    final digitos = termo.replaceAll(RegExp(r'\D'), '');

    if (termo.length < 2) {
      setState(() {
        _erro = 'Digite um CPF, CNPJ, nome ou @usuário (mín. 2 caracteres).';
        _pessoasEncontradas = const [];
        _perfisEncontrados = const [];
        _pessoaSelecionada = null;
        _perfilSelecionado = null;
      });
      return;
    }

    setState(() {
      _buscando = true;
      _erro = null;
      _pessoaSelecionada = null;
      _perfilSelecionado = null;
    });

    final pessoasMap = <String, UsuarioNous>{};

    // 1. Busca exata por CPF quando o termo tem 11 dígitos
    if (digitos.length == 11) {
      try {
        final exata = await widget.buscarConta(digitos);
        if (exata != null) {
          pessoasMap[ValidadoresDocumentosBr.normalizarCpf(exata.cpf)] = exata;
        }
      } catch (_) {}
    }

    // 2. Busca por nome, apelido, @username ou trecho de CPF nas contas locais
    try {
      final locais = await ContasNousService.buscarPorTermo(termo);
      for (final c in locais) {
        pessoasMap.putIfAbsent(
          ValidadoresDocumentosBr.normalizarCpf(c.cpf),
          () => c,
        );
      }
    } catch (_) {}

    // 3. Busca em Perfis Profissionais / Organizações (por Nome, CNPJ, CPF dono ou Categoria)
    final termoLower = termo.toLowerCase();
    final todosPerfis = await _obterPerfisBase();
    final perfis = todosPerfis.where((l) {
      if (l.excluido) return false;
      if (widget.lojaAtualId != null && l.id == widget.lojaAtualId) {
        return false;
      }
      final cnpjLimpo = l.cnpj.replaceAll(RegExp(r'\D'), '');
      final cpfDonoLimpo = l.cpfDonoOriginal.replaceAll(RegExp(r'\D'), '');
      final bateCnpj = digitos.length >= 4 && cnpjLimpo.contains(digitos);
      final bateCpfDono =
          digitos.length >= 4 && cpfDonoLimpo.contains(digitos);
      final bateNome = l.nome.toLowerCase().contains(termoLower);
      final bateCat = l.categorias.toLowerCase().contains(termoLower);
      return bateCnpj || bateCpfDono || bateNome || bateCat;
    }).toList();

    if (!mounted) return;

    final pessoas = pessoasMap.values.toList();
    if (pessoas.isEmpty && perfis.isEmpty) {
      setState(() {
        _buscando = false;
        _pessoasEncontradas = const [];
        _perfisEncontrados = const [];
        _erro =
            'Nenhuma pessoa ou perfil profissional encontrado para "$termo".';
      });
      return;
    }

    UsuarioNous? autoPessoa;
    Loja? autoPerfil;
    String? aviso;
    if (pessoas.length == 1 && perfis.isEmpty) {
      autoPessoa = pessoas.first;
      if (_jaEhMembroPessoa(autoPessoa)) {
        aviso = 'Este cidadão já faz parte desta equipe.';
      }
    } else if (perfis.length == 1 && pessoas.isEmpty) {
      autoPerfil = perfis.first;
      if (_jaEhMembroPerfil(autoPerfil)) {
        aviso = 'Este perfil profissional já está vinculado aqui.';
      }
    }

    setState(() {
      _buscando = false;
      _pessoasEncontradas = pessoas;
      _perfisEncontrados = perfis;
      _pessoaSelecionada = autoPessoa;
      _perfilSelecionado = autoPerfil;
      _erro = aviso;
    });
  }

  void _selecionarPessoa(UsuarioNous conta) {
    setState(() {
      _pessoaSelecionada = conta;
      _perfilSelecionado = null;
      _erro = _jaEhMembroPessoa(conta)
          ? 'Este cidadão já faz parte desta equipe.'
          : null;
    });
  }

  void _selecionarPerfil(Loja perfil) {
    setState(() {
      _perfilSelecionado = perfil;
      _pessoaSelecionada = null;
      _erro = _jaEhMembroPerfil(perfil)
          ? 'Este perfil profissional já está vinculado aqui.'
          : null;
    });
  }

  void _enviar() {
    if (_pessoaSelecionada != null) {
      widget.onEnviar(_pessoaSelecionada!, _papelEscolhido);
      return;
    }
    if (_perfilSelecionado != null &&
        widget.onEnviarPerfilProfissional != null) {
      widget.onEnviarPerfilProfissional!(_perfilSelecionado!, _papelEscolhido);
    }
  }

  InputDecoration _decoracaoCampo(String dica) {
    OutlineInputBorder borda(Color cor) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: cor),
        );
    return InputDecoration(
      hintText: dica,
      hintStyle:
          theme.getTextStyle(fontSize: 12, color: theme.secondaryTextColor),
      prefixIcon: Icon(Icons.search, size: 18, color: theme.secondaryTextColor),
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      enabledBorder: borda(theme.borderColor),
      focusedBorder: borda(theme.textColor),
    );
  }

  Widget _botaoDePapel(PapelMembro papel) {
    final selecionado = papel == _papelEscolhido;
    final corAtiva = theme.buttonColor != Colors.transparent
        ? theme.buttonColor
        : theme.borderColor.withValues(alpha: 0.25);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTap: () => setState(() => _papelEscolhido = papel),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: selecionado ? corAtiva : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: selecionado
                    ? theme.textColor
                    : theme.borderColor.withValues(alpha: 0.6),
                width: selecionado ? 1.5 : 1.0,
              ),
            ),
            child: Text(
              _rotuloPapel(papel),
              style: theme.getTextStyle(
                fontSize: 11.5,
                fontWeight: selecionado ? FontWeight.bold : FontWeight.normal,
                color: selecionado
                    ? (theme.buttonColor != Colors.transparent
                        ? theme.buttonTextColor
                        : theme.textColor)
                    : theme.textColor,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _cardPessoa(UsuarioNous conta) {
    final selecionado = _pessoaSelecionada?.cpf == conta.cpf;
    final temFoto = ImagemService.existe(conta.foto);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: CardHoverNous(
        theme: theme,
        selecionado: selecionado,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        onTap: () => _selecionarPessoa(conta),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: temFoto
                  ? ImagemService.construirImagem(
                      conta.foto,
                      width: 36,
                      height: 36,
                      fit: BoxFit.cover,
                      fallback: Icon(Icons.person, color: theme.textColor),
                    )
                  : Container(
                      width: 36,
                      height: 36,
                      color: theme.borderColor.withValues(alpha: 0.25),
                      child: Icon(Icons.person, size: 20, color: theme.textColor),
                    ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    conta.nomeExibicao,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.getTextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: theme.textColor,
                    ),
                  ),
                  Text(
                    conta.nomeDeUsuario.isNotEmpty
                        ? '@${conta.nomeDeUsuario} • Cidadão Nous'
                        : 'Cidadão Nous',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.getTextStyle(
                      fontSize: 11,
                      color: theme.secondaryTextColor,
                    ),
                  ),
                ],
              ),
            ),
            if (selecionado)
              Icon(Icons.check_circle, size: 18, color: theme.textColor),
          ],
        ),
      ),
    );
  }

  Widget _cardPerfil(Loja perfil) {
    final selecionado = _perfilSelecionado?.id == perfil.id;
    final temLogo = ImagemService.existe(perfil.logo);
    final cnpjFmt =
        perfil.cnpj.isNotEmpty ? ' • ${FormatadoresBr.cnpj(perfil.cnpj)}' : '';
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: CardHoverNous(
        theme: theme,
        selecionado: selecionado,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        onTap: () => _selecionarPerfil(perfil),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: temLogo
                  ? ImagemService.construirImagem(
                      perfil.logo,
                      width: 36,
                      height: 36,
                      fit: BoxFit.cover,
                      fallback: Icon(
                        Icons.storefront_outlined,
                        color: theme.textColor,
                      ),
                    )
                  : Container(
                      width: 36,
                      height: 36,
                      color: theme.borderColor.withValues(alpha: 0.25),
                      child: Icon(
                        Icons.business_outlined,
                        size: 20,
                        color: theme.textColor,
                      ),
                    ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    perfil.nome,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.getTextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: theme.textColor,
                    ),
                  ),
                  Text(
                    'Perfil Profissional (${perfil.categorias})$cnpjFmt',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.getTextStyle(
                      fontSize: 11,
                      color: theme.secondaryTextColor,
                    ),
                  ),
                ],
              ),
            ),
            if (selecionado)
              Icon(Icons.check_circle, size: 18, color: theme.textColor),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final temSelecaoValida = (_pessoaSelecionada != null ||
            (_perfilSelecionado != null &&
                widget.onEnviarPerfilProfissional != null)) &&
        _erro == null;

    return DialogPadraoNous(
      theme: theme,
      maxWidth: 460,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Convidar Cidadão ou Perfil Profissional',
            textAlign: TextAlign.center,
            style: theme.getTextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: theme.textColor,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Pesquise por CPF, CNPJ, Nome ou @usuário para convidar pessoas ou vincular outro Perfil Profissional (ex.: médico à clínica).',
            textAlign: TextAlign.center,
            style: theme.getTextStyle(
              fontSize: 11.5,
              color: theme.secondaryTextColor,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _buscaController,
                  cursorColor: theme.textColor,
                  style: theme.getTextStyle(fontSize: 13),
                  onSubmitted: (_) => _buscar(),
                  decoration: _decoracaoCampo('CPF, CNPJ, nome ou @usuário'),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  backgroundColor: theme.buttonColor,
                  foregroundColor: theme.buttonTextColor,
                  side: BorderSide(color: theme.borderColor),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: _buscando ? null : _buscar,
                child: Text(
                  _buscando ? '...' : 'Buscar',
                  style: theme.getTextStyle(
                    fontSize: 12,
                    color: theme.buttonTextColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_erro != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                _erro!,
                textAlign: TextAlign.center,
                style: theme.getTextStyle(
                  fontSize: 12,
                  color: theme.dangerColor,
                ),
              ),
            ),
          if (_pessoasEncontradas.isNotEmpty) ...[
            Text(
              'Pessoas encontradas (${_pessoasEncontradas.length})',
              style: theme.getTextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: theme.secondaryTextColor,
              ),
            ),
            const SizedBox(height: 6),
            for (final c in _pessoasEncontradas.take(5)) _cardPessoa(c),
            const SizedBox(height: 8),
          ],
          if (_perfisEncontrados.isNotEmpty &&
              widget.onEnviarPerfilProfissional != null) ...[
            Text(
              'Perfis Profissionais encontrados (${_perfisEncontrados.length})',
              style: theme.getTextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: theme.secondaryTextColor,
              ),
            ),
            const SizedBox(height: 6),
            for (final p in _perfisEncontrados.take(5)) _cardPerfil(p),
            const SizedBox(height: 8),
          ],
          if (_pessoaSelecionada != null || _perfilSelecionado != null) ...[
            const SizedBox(height: 4),
            Text(
              'Papel na equipe / organização',
              textAlign: TextAlign.center,
              style: theme.getTextStyle(
                fontSize: 11.5,
                color: theme.secondaryTextColor,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.center,
              runSpacing: 6,
              children: [
                for (final papel in PapelMembro.values) _botaoDePapel(papel),
              ],
            ),
            const SizedBox(height: 12),
          ],
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 8,
            runSpacing: 8,
            children: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(
                  'Cancelar',
                  style: theme.getTextStyle(color: theme.secondaryTextColor),
                ),
              ),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  backgroundColor:
                      temSelecaoValida ? theme.buttonColor : Colors.transparent,
                  foregroundColor: temSelecaoValida
                      ? theme.buttonTextColor
                      : theme.secondaryTextColor,
                  side: BorderSide(color: theme.borderColor),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: temSelecaoValida ? _enviar : null,
                child: Text(
                  _perfilSelecionado != null
                      ? 'Vincular / Convidar Perfil'
                      : 'Enviar convite',
                  style: theme.getTextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: temSelecaoValida
                        ? theme.buttonTextColor
                        : theme.secondaryTextColor,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
