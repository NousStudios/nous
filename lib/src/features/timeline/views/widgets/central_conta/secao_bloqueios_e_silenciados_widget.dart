import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/auth/models/usuario_nous.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/auth/services/contas_nous_service.dart';

/// Seção de gerenciamento de contas bloqueadas e silenciadas na Central da Conta.
class SecaoBloqueiosESilenciadosWidget extends StatefulWidget {
  final AppTheme theme;

  const SecaoBloqueiosESilenciadosWidget({
    super.key,
    required this.theme,
  });

  @override
  State<SecaoBloqueiosESilenciadosWidget> createState() =>
      _SecaoBloqueiosESilenciadosWidgetState();
}

class _SecaoBloqueiosESilenciadosWidgetState
    extends State<SecaoBloqueiosESilenciadosWidget> {
  Map<String, String> _nomesPorCpf = {};

  @override
  void initState() {
    super.initState();
    _carregarNomes();
  }

  Future<void> _carregarNomes() async {
    final contas = await ContasNousService.carregarTodas();
    if (!mounted) return;
    final mapa = <String, String>{};
    for (final c in contas) {
      final norm = c.cpf.replaceAll(RegExp(r'\D'), '');
      if (norm.isNotEmpty) mapa[norm] = c.nomeExibicao;
    }
    setState(() => _nomesPorCpf = mapa);
  }

  String _rotuloConta(String cpf) {
    final norm = cpf.replaceAll(RegExp(r'\D'), '');
    return _nomesPorCpf[norm] ?? cpf;
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final auth = context.watch<AuthProvider>();
    final UsuarioNous? conta = auth.contaAtual;
    final bloqueadas = conta?.contasBloqueadas ?? const <String>[];
    final silenciadas = conta?.contasSilenciadas ?? const <String>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Divider(color: theme.borderColor.withValues(alpha: 0.35)),
        const SizedBox(height: 8),
        Text(
          'Contas Bloqueadas e Silenciadas',
          style: theme.getTextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.bold,
            color: theme.textColor,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Gerencie quem está bloqueado ou silenciado no seu feed.',
          style: theme.getTextStyle(
            fontSize: 11.5,
            color: theme.secondaryTextColor,
          ),
        ),
        const SizedBox(height: 8),
        if (bloqueadas.isEmpty && silenciadas.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              'Nenhuma conta bloqueada ou silenciada.',
              style: theme.getTextStyle(
                fontSize: 12,
                color: theme.secondaryTextColor,
              ),
            ),
          ),
        for (final cpf in bloqueadas)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.block_rounded, color: theme.dangerColor, size: 20),
            title: Text(
              _rotuloConta(cpf),
              style: theme.getTextStyle(fontSize: 13, color: theme.textColor),
            ),
            subtitle: Text(
              'Bloqueada',
              style: theme.getTextStyle(
                fontSize: 11,
                color: theme.secondaryTextColor,
              ),
            ),
            trailing: TextButton(
              onPressed: () => auth.alternarBloquearUsuario(cpf),
              child: Text(
                'Desbloquear',
                style: theme.getTextStyle(
                  fontSize: 12,
                  color: theme.textColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        for (final cpf in silenciadas)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              Icons.volume_off_outlined,
              color: theme.secondaryTextColor,
              size: 20,
            ),
            title: Text(
              _rotuloConta(cpf),
              style: theme.getTextStyle(fontSize: 13, color: theme.textColor),
            ),
            subtitle: Text(
              'Silenciada',
              style: theme.getTextStyle(
                fontSize: 11,
                color: theme.secondaryTextColor,
              ),
            ),
            trailing: TextButton(
              onPressed: () => auth.alternarSilenciarUsuario(cpf),
              child: Text(
                'Dessilenciar',
                style: theme.getTextStyle(
                  fontSize: 12,
                  color: theme.textColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
