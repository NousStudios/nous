import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/auth/services/google_oauth_service.dart';

class AdicionarEmailDialog {
  static Future<bool?> mostrar(
    BuildContext context, {
    required AppTheme theme,
  }) {
    return showDialog<bool>(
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
            child: SingleChildScrollView(
              child: _AdicionarEmailConteudo(theme: theme),
            ),
          ),
        );
      },
    );
  }
}

class _AdicionarEmailConteudo extends StatefulWidget {
  final AppTheme theme;

  const _AdicionarEmailConteudo({required this.theme});

  @override
  State<_AdicionarEmailConteudo> createState() =>
      _AdicionarEmailConteudoState();
}

class _AdicionarEmailConteudoState extends State<_AdicionarEmailConteudo> {
  final TextEditingController _emailManualController = TextEditingController();
  String? _aviso;
  String? _detalhesErro;
  bool _detalhesCopiados = false;
  bool _salvando = false;

  AppTheme get theme => widget.theme;

  @override
  void dispose() {
    _emailManualController.dispose();
    super.dispose();
  }

  Future<void> _autenticarComGoogle() async {
    setState(() {
      _salvando = true;
      _aviso = null;
      _detalhesErro = null;
      _detalhesCopiados = false;
    });

    final resultado = await GoogleOAuthService.autenticarComGoogle();

    if (!mounted) return;

    if (!resultado.sucesso || (resultado.email?.isEmpty ?? true)) {
      setState(() {
        _salvando = false;
        _aviso = resultado.erro ?? 'Falha ao autenticar com o Google.';
        _detalhesErro = resultado.detalhesTecnicos;
      });
      return;
    }

    final erro = await context.read<AuthProvider>().adicionarEmail(
          resultado.email!,
          verificadoGoogle: true,
        );

    if (!mounted) return;

    if (erro != null) {
      setState(() {
        _salvando = false;
        _aviso = erro;
      });
      return;
    }

    Navigator.of(context).pop(true);
  }

  Future<void> _adicionarManualmenteOffline() async {
    final emailDigitado = _emailManualController.text.trim().toLowerCase();
    if (emailDigitado.isEmpty ||
        !emailDigitado.contains('@') ||
        !emailDigitado.contains('.')) {
      setState(() {
        _aviso = 'Informe um e-mail válido (ex.: nome@dominio.com).';
        _detalhesErro = null;
      });
      return;
    }

    setState(() {
      _salvando = true;
      _aviso = null;
      _detalhesErro = null;
      _detalhesCopiados = false;
    });

    final erro = await context.read<AuthProvider>().adicionarEmail(
          emailDigitado,
          verificadoGoogle: false,
        );

    if (!mounted) return;

    if (erro != null) {
      setState(() {
        _salvando = false;
        _aviso = erro;
      });
      return;
    }

    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Vincular E-mail',
            textAlign: TextAlign.center,
            style: theme.getTextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: theme.textColor,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Autentique com sua conta Google ou cadastre manualmente para operar offline e validar depois.',
            textAlign: TextAlign.center,
            style: theme.getTextStyle(
              fontSize: 11,
              color: theme.secondaryTextColor,
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              icon: const Icon(Icons.login_rounded, size: 18),
              style: OutlinedButton.styleFrom(
                backgroundColor: theme.buttonColor,
                foregroundColor: theme.buttonTextColor,
                side: BorderSide(color: theme.borderColor),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: _salvando ? null : _autenticarComGoogle,
              label: _salvando
                  ? SizedBox(
                      height: 16,
                      width: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: theme.buttonTextColor,
                      ),
                    )
                  : Text(
                      'Continuar com Google',
                      style: theme.getTextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: theme.buttonTextColor,
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Divider(
                  color: theme.borderColor.withValues(alpha: 0.5),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Text(
                  'ou modo offline',
                  style: theme.getTextStyle(
                    fontSize: 11,
                    color: theme.secondaryTextColor,
                  ),
                ),
              ),
              Expanded(
                child: Divider(
                  color: theme.borderColor.withValues(alpha: 0.5),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _emailManualController,
            enabled: !_salvando,
            keyboardType: TextInputType.emailAddress,
            style: theme.getTextStyle(fontSize: 13, color: theme.textColor),
            cursorColor: theme.textColor,
            onSubmitted: (_) => _adicionarManualmenteOffline(),
            decoration: InputDecoration(
              labelText: 'E-mail manual (offline)',
              labelStyle: theme.getTextStyle(
                fontSize: 12,
                color: theme.secondaryTextColor,
              ),
              hintText: 'nome@exemplo.com',
              hintStyle: theme.getTextStyle(
                fontSize: 12,
                color: theme.secondaryTextColor,
              ),
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 11,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: theme.borderColor),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: theme.borderColor),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: theme.textColor),
              ),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              icon: const Icon(Icons.wifi_off_rounded, size: 16),
              style: OutlinedButton.styleFrom(
                foregroundColor: theme.textColor,
                side: BorderSide(color: theme.borderColor),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 11,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: _salvando ? null : _adicionarManualmenteOffline,
              label: Text(
                'Adicionar manualmente (offline)',
                style: theme.getTextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: theme.textColor,
                ),
              ),
            ),
          ),
          if (_aviso != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                _aviso!,
                textAlign: TextAlign.center,
                style: theme.getTextStyle(
                  fontSize: 12,
                  color: theme.dangerColor,
                ),
              ),
            ),
          if (_detalhesErro != null && _detalhesErro!.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: TextButton.icon(
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: _detalhesErro!));
                  if (!mounted) return;
                  setState(() => _detalhesCopiados = true);
                },
                icon: Icon(
                  _detalhesCopiados ? Icons.check_rounded : Icons.copy_rounded,
                  size: 14,
                  color: theme.secondaryTextColor,
                ),
                label: Text(
                  _detalhesCopiados
                      ? 'Detalhes copiados!'
                      : 'Copiar detalhes do erro',
                  style: theme.getTextStyle(
                    fontSize: 11,
                    color: theme.secondaryTextColor,
                  ),
                ),
              ),
            ),
          const SizedBox(height: 16),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: theme.textColor,
              side: BorderSide(color: theme.borderColor),
              padding: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 12,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: _salvando ? null : () => Navigator.of(context).pop(false),
            child: Text('Cancelar', style: theme.getTextStyle(fontSize: 12)),
          ),
        ],
      ),
    );
  }
}