import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/custom_app_bar.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/services/compras_usuario_service.dart';
import 'package:nous/src/features/pdv/views/widgets/compras/secao_historico_compras_widget.dart';

/// Tela dedicada exibindo exclusivamente o Histórico de Compras e atividades na rede Nous.
class HistoricoComprasCompletoView extends StatefulWidget {
  final void Function(RegistroCompraUsuario reg)? onAbrirDetalhes;

  const HistoricoComprasCompletoView({
    super.key,
    this.onAbrirDetalhes,
  });

  @override
  State<HistoricoComprasCompletoView> createState() =>
      _HistoricoComprasCompletoViewState();
}

class _HistoricoComprasCompletoViewState
    extends State<HistoricoComprasCompletoView> {
  bool _carregando = true;
  List<RegistroCompraUsuario> _historico = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _carregarDados());
  }

  Future<void> _carregarDados() async {
    if (!mounted) return;
    final auth = context.read<AuthProvider>();
    final pdv = context.read<PdvProvider>();
    final cpf = auth.contaAtual?.cpf ?? auth.cpf;

    final historico = auth.modoVisitante
        ? <RegistroCompraUsuario>[]
        : await ComprasUsuarioService.carregarHistoricoCompras(
            cpfUsuario: cpf,
            pdv: pdv,
          );
    if (!mounted) return;
    setState(() {
      _historico = historico;
      _carregando = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    return ValueListenableBuilder<AppTheme>(
      valueListenable: ThemeController.currentTheme,
      builder: (context, theme, _) {
        return Scaffold(
          backgroundColor: theme.backgroundColor,
          appBar: const CustomAppBar(
            title: 'Histórico de Compras',
            showBackButton: true,
          ),
          body: _carregando
              ? Center(
                  child: CircularProgressIndicator(color: theme.textColor),
                )
              : Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 600),
                    child: RefreshIndicator(
                      color: theme.textColor,
                      onRefresh: _carregarDados,
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
                        children: [
                          SecaoHistoricoComprasWidget(
                            theme: theme,
                            modoVisitante: auth.modoVisitante,
                            historico: _historico,
                            onAbrirDetalhes: (reg) =>
                                widget.onAbrirDetalhes?.call(reg),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
        );
      },
    );
  }
}
