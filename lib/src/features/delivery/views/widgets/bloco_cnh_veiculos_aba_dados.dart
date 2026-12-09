import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/utils/validadores_documentos_br.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/delivery/models/configuracao_motorista.dart';
import 'package:nous/src/features/delivery/views/widgets/secao_cnh_veiculos_widget.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';

/// Bloco da aba Dados para lojas Fretes e Viagens, permitindo editar CNH e
/// gerenciar a lista de veículos + veículo em uso com salvamento direto.
class BlocoCnhVeiculosAbaDados extends StatefulWidget {
  final AppTheme theme;
  final String lojaId;
  final ConfiguracaoMotorista configuracaoInicial;
  final bool habilitado;

  const BlocoCnhVeiculosAbaDados({
    super.key,
    required this.theme,
    required this.lojaId,
    required this.configuracaoInicial,
    this.habilitado = true,
  });

  @override
  State<BlocoCnhVeiculosAbaDados> createState() =>
      _BlocoCnhVeiculosAbaDadosState();
}

class _BlocoCnhVeiculosAbaDadosState extends State<BlocoCnhVeiculosAbaDados> {
  late final TextEditingController _cnhNumeroCtrl;
  late final TextEditingController _cnhCategoriaCtrl;
  late final TextEditingController _cnhValidadeCtrl;
  late final TextEditingController _cnhPrimeiraHabCtrl;
  late final TextEditingController _cnhOrgaoCtrl;
  late final TextEditingController _cnhUfEmissaoCtrl;
  late final TextEditingController _cnhDataEmissaoCtrl;
  late final TextEditingController _cnhSegurancaCtrl;
  late final TextEditingController _sexoCondutorCtrl;

  @override
  void initState() {
    super.initState();
    final conta = context.read<AuthProvider>().contaAtual;
    final sexoInicial = widget.configuracaoInicial.sexoCondutor.trim().isNotEmpty
        ? widget.configuracaoInicial.sexoCondutor
        : (conta?.sexo ?? '');
    _cnhNumeroCtrl =
        TextEditingController(text: widget.configuracaoInicial.cnhNumero);
    _cnhCategoriaCtrl =
        TextEditingController(text: widget.configuracaoInicial.cnhCategoria);
    _cnhValidadeCtrl =
        TextEditingController(text: widget.configuracaoInicial.cnhValidade);
    _cnhPrimeiraHabCtrl = TextEditingController(
        text: widget.configuracaoInicial.cnhPrimeiraHabilitacao);
    _cnhOrgaoCtrl =
        TextEditingController(text: widget.configuracaoInicial.cnhOrgaoEmissor);
    _cnhUfEmissaoCtrl =
        TextEditingController(text: widget.configuracaoInicial.cnhUfEmissao);
    _cnhDataEmissaoCtrl =
        TextEditingController(text: widget.configuracaoInicial.cnhDataEmissao);
    _cnhSegurancaCtrl = TextEditingController(
        text: widget.configuracaoInicial.cnhNumeroSeguranca);
    _sexoCondutorCtrl = TextEditingController(text: sexoInicial);
  }

  @override
  void didUpdateWidget(covariant BlocoCnhVeiculosAbaDados oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.lojaId != widget.lojaId ||
        oldWidget.configuracaoInicial.atualizadaEm !=
            widget.configuracaoInicial.atualizadaEm) {
      _cnhNumeroCtrl.text = widget.configuracaoInicial.cnhNumero;
      _cnhCategoriaCtrl.text = widget.configuracaoInicial.cnhCategoria;
      _cnhValidadeCtrl.text = widget.configuracaoInicial.cnhValidade;
      _cnhPrimeiraHabCtrl.text =
          widget.configuracaoInicial.cnhPrimeiraHabilitacao;
      _cnhOrgaoCtrl.text = widget.configuracaoInicial.cnhOrgaoEmissor;
      _cnhUfEmissaoCtrl.text = widget.configuracaoInicial.cnhUfEmissao;
      _cnhDataEmissaoCtrl.text = widget.configuracaoInicial.cnhDataEmissao;
      _cnhSegurancaCtrl.text = widget.configuracaoInicial.cnhNumeroSeguranca;
      if (widget.configuracaoInicial.sexoCondutor.trim().isNotEmpty) {
        _sexoCondutorCtrl.text = widget.configuracaoInicial.sexoCondutor;
      }
    }
  }

  @override
  void dispose() {
    _cnhNumeroCtrl.dispose();
    _cnhCategoriaCtrl.dispose();
    _cnhValidadeCtrl.dispose();
    _cnhPrimeiraHabCtrl.dispose();
    _cnhOrgaoCtrl.dispose();
    _cnhUfEmissaoCtrl.dispose();
    _cnhDataEmissaoCtrl.dispose();
    _cnhSegurancaCtrl.dispose();
    _sexoCondutorCtrl.dispose();
    super.dispose();
  }

  Future<void> _sincronizarComUsuario(
    BuildContext context,
    ConfiguracaoMotorista nova,
  ) async {
    final auth = context.read<AuthProvider>();
    final sexo = _sexoCondutorCtrl.text.trim();
    await auth.atualizarDadosPessoais(
      sexo: sexo.isNotEmpty ? sexo : null,
      cnhCondutor: nova,
      veiculos: nova.veiculos,
    );
  }

  Future<void> _salvarCnh(BuildContext context, ConfiguracaoMotorista atual) async {
    final numero = ValidadoresDocumentosBr.apenasDigitos(_cnhNumeroCtrl.text);
    final validade = _cnhValidadeCtrl.text.trim();
    final primeiraHab = _cnhPrimeiraHabCtrl.text.trim();
    final dataEmissao = _cnhDataEmissaoCtrl.text.trim();

    String? erro;
    if (numero.isNotEmpty && !ValidadoresDocumentosBr.validarCnh(numero)) {
      erro = 'Número da CNH inválido. Informe os 11 dígitos válidos (SENATRAN).';
    } else if (validade.isNotEmpty &&
        !ValidadoresDocumentosBr.validarDataBr(validade)) {
      erro = 'Validade da CNH inválida. Use o formato dd/mm/aaaa.';
    } else if (dataEmissao.isNotEmpty &&
        !ValidadoresDocumentosBr.validarDataBr(dataEmissao)) {
      erro = 'Data de emissão da CNH inválida. Use o formato dd/mm/aaaa.';
    } else if (primeiraHab.isNotEmpty &&
        !ValidadoresDocumentosBr.validarDataBr(primeiraHab)) {
      erro = 'Data da 1ª Habilitação inválida. Use o formato dd/mm/aaaa.';
    }

    if (erro != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: widget.theme.cardBackgroundColor,
          content: Text(
            erro,
            style: widget.theme.getTextStyle(color: widget.theme.dangerColor),
          ),
        ),
      );
      return;
    }

    final nova = atual.copyWith(
      cnhNumero: numero,
      cnhCategoria: _cnhCategoriaCtrl.text.trim().toUpperCase(),
      cnhValidade: validade,
      cnhPrimeiraHabilitacao: primeiraHab,
      cnhOrgaoEmissor: _cnhOrgaoCtrl.text.trim().toUpperCase(),
      cnhUfEmissao: _cnhUfEmissaoCtrl.text.trim().toUpperCase(),
      cnhDataEmissao: dataEmissao,
      cnhNumeroSeguranca:
          ValidadoresDocumentosBr.apenasDigitos(_cnhSegurancaCtrl.text),
      sexoCondutor: _sexoCondutorCtrl.text.trim(),
      atualizadaEm: DateTime.now().toUtc(),
    );
    await context
        .read<PdvProvider>()
        .atualizarConfiguracaoMotorista(widget.lojaId, nova);
    if (!context.mounted) return;
    await _sincronizarComUsuario(context, nova);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: widget.theme.cardBackgroundColor,
        content: Text(
          'Dados de CNH salvos!',
          style: widget.theme.getTextStyle(color: widget.theme.textColor),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final loja = context.watch<PdvProvider>().buscarPorId(widget.lojaId);
    final config = loja?.configuracaoMotorista ?? widget.configuracaoInicial;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SecaoCnhVeiculosWidget(
          theme: widget.theme,
          cnhNumeroController: _cnhNumeroCtrl,
          cnhCategoriaController: _cnhCategoriaCtrl,
          cnhValidadeController: _cnhValidadeCtrl,
          cnhPrimeiraHabilitacaoController: _cnhPrimeiraHabCtrl,
          cnhOrgaoEmissorController: _cnhOrgaoCtrl,
          cnhUfEmissaoController: _cnhUfEmissaoCtrl,
          cnhDataEmissaoController: _cnhDataEmissaoCtrl,
          cnhNumeroSegurancaController: _cnhSegurancaCtrl,
          sexoCondutorController: _sexoCondutorCtrl,
          configuracao: config,
          habilitado: widget.habilitado,
          onAlterouConfiguracao: (nova) async {
            final atualizada = nova.copyWith(
              cnhNumero: ValidadoresDocumentosBr.apenasDigitos(
                  _cnhNumeroCtrl.text),
              cnhCategoria: _cnhCategoriaCtrl.text.trim().toUpperCase(),
              cnhValidade: _cnhValidadeCtrl.text.trim(),
              cnhPrimeiraHabilitacao: _cnhPrimeiraHabCtrl.text.trim(),
              cnhOrgaoEmissor: _cnhOrgaoCtrl.text.trim().toUpperCase(),
              cnhUfEmissao: _cnhUfEmissaoCtrl.text.trim().toUpperCase(),
              cnhDataEmissao: _cnhDataEmissaoCtrl.text.trim(),
              cnhNumeroSeguranca: ValidadoresDocumentosBr.apenasDigitos(
                  _cnhSegurancaCtrl.text),
              sexoCondutor: _sexoCondutorCtrl.text.trim(),
            );
            await context
                .read<PdvProvider>()
                .atualizarConfiguracaoMotorista(widget.lojaId, atualizada);
            if (context.mounted) {
              await _sincronizarComUsuario(context, atualizada);
            }
          },
        ),
        if (widget.habilitado) ...[
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: OutlinedButton.icon(
              onPressed: () => _salvarCnh(context, config),
              icon: Icon(
                Icons.badge_outlined,
                size: 16,
                color: widget.theme.textColor,
              ),
              label: Text(
                'Salvar CNH',
                style: widget.theme.getTextStyle(
                  fontSize: 12,
                  color: widget.theme.textColor,
                ),
              ),
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: widget.theme.borderColor),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
