import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/themed_switch.dart';
import 'package:nous/src/features/pdv/models/cliente.dart';
import 'package:nous/src/features/pdv/models/configuracoes_impressora.dart';
import 'package:nous/src/features/pdv/views/widgets/impressora/dados_teste_impressora.dart';

/// Container na ficha do cliente para definir quais informações do cadastro
/// são impressas por padrão na comanda (inclusive em pedidos programados).
class ImpressaoClienteWidget extends StatefulWidget {
  final AppTheme theme;
  final Cliente cliente;
  final List<String> camposPadraoLoja;
  final ValueChanged<List<String>?> onSalvarCampos;

  const ImpressaoClienteWidget({
    super.key,
    required this.theme,
    required this.cliente,
    required this.camposPadraoLoja,
    required this.onSalvarCampos,
  });

  @override
  State<ImpressaoClienteWidget> createState() => _ImpressaoClienteWidgetState();
}

class _ImpressaoClienteWidgetState extends State<ImpressaoClienteWidget> {
  late bool _usarProprio;
  late List<String> _selecionados;
  bool _salvo = false;

  AppTheme get theme => widget.theme;

  @override
  void initState() {
    super.initState();
    _sincronizarComCliente();
  }

  void _sincronizarComCliente() {
    final configCli = widget.cliente.camposClienteComanda;
    _usarProprio = configCli != null;
    _selecionados = List.of(configCli ?? widget.camposPadraoLoja);
    _salvo = false;
  }

  bool _mesmasListas(List<String>? a, List<String>? b) {
    if (a == null && b == null) return true;
    if (a == null || b == null || a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  void didUpdateWidget(covariant ImpressaoClienteWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.cliente.id != widget.cliente.id ||
        !_mesmasListas(
          oldWidget.cliente.camposClienteComanda,
          widget.cliente.camposClienteComanda,
        ) ||
        (!_usarProprio &&
            !_mesmasListas(
              oldWidget.camposPadraoLoja,
              widget.camposPadraoLoja,
            ))) {
      _sincronizarComCliente();
    }
  }

  void _alternarCampo(String chave) {
    if (!_usarProprio) return;
    setState(() {
      if (_selecionados.contains(chave)) {
        _selecionados.remove(chave);
      } else {
        _selecionados.add(chave);
      }
      _salvo = false;
    });
  }

  void _marcarTodos() {
    if (!_usarProprio) return;
    setState(() {
      _selecionados = List.of(kCamposClienteComanda);
      _salvo = false;
    });
  }

  void _desmarcarTodos() {
    if (!_usarProprio) return;
    setState(() {
      _selecionados.clear();
      _salvo = false;
    });
  }

  void _salvar() {
    final valorFinal = _usarProprio ? List.of(_selecionados) : null;
    widget.onSalvarCampos(valorFinal);
    setState(() => _salvo = true);
  }

  Widget _buildCheckbox(String chave) {
    final marcado = _usarProprio
        ? _selecionados.contains(chave)
        : widget.camposPadraoLoja.contains(chave);
    final rotulo = kRotulosCamposCliente[chave] ?? chave;

    return Opacity(
      opacity: _usarProprio ? 1.0 : 0.55,
      child: InkWell(
        onTap: _usarProprio ? () => _alternarCampo(chave) : null,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 26,
                height: 26,
                child: Checkbox(
                  value: marcado,
                  activeColor: theme.buttonColor,
                  checkColor: theme.buttonTextColor,
                  side: BorderSide(color: theme.borderColor),
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  onChanged: _usarProprio ? (_) => _alternarCampo(chave) : null,
                ),
              ),
              const SizedBox(width: 4),
              Text(
                rotulo,
                style: theme.getTextStyle(
                  fontSize: 12,
                  color: theme.textColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.backgroundColor.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.borderColor.withValues(alpha: 0.6)),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(
              'Impressão na Comanda',
              textAlign: TextAlign.center,
              style: theme.getTextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: theme.textColor,
              ),
            ),
          ),
          Text(
            'Define quais informações deste cliente aparecem por padrão na impressora e nos pedidos programados.',
            textAlign: TextAlign.center,
            style: theme.getTextStyle(
              fontSize: 11,
              color: theme.secondaryTextColor,
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: theme.backgroundColor.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: _usarProprio
                    ? theme.textColor.withValues(alpha: 0.55)
                    : theme.borderColor.withValues(alpha: 0.5),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Configuração própria deste cliente',
                        style: theme.getTextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: theme.textColor,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _usarProprio
                            ? 'Substitui o padrão global da loja nos pedidos deste cliente.'
                            : 'Desativado: seguindo os campos configurados na impressora da loja.',
                        style: theme.getTextStyle(
                          fontSize: 10.5,
                          color: theme.secondaryTextColor,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                ThemedSwitch(
                  theme: theme,
                  value: _usarProprio,
                  onChanged: (val) {
                    setState(() {
                      _usarProprio = val;
                      if (val && widget.cliente.camposClienteComanda == null) {
                        _selecionados = List.of(widget.camposPadraoLoja);
                      }
                      _salvo = false;
                    });
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 2,
            alignment: WrapAlignment.center,
            children: [
              for (final chave in kCamposClienteComanda) _buildCheckbox(chave),
            ],
          ),
          if (_usarProprio) ...[
            const SizedBox(height: 6),
            Wrap(
              spacing: 10,
              alignment: WrapAlignment.center,
              children: [
                TextButton(
                  onPressed: _marcarTodos,
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  child: Text(
                    'Marcar todos',
                    style: theme.getTextStyle(
                      fontSize: 11,
                      color: theme.secondaryTextColor,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: _desmarcarTodos,
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  child: Text(
                    'Desmarcar todos',
                    style: theme.getTextStyle(
                      fontSize: 11,
                      color: theme.secondaryTextColor,
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 8),
          OutlinedButton(
            style: ButtonStyle(
              backgroundColor: WidgetStateProperty.resolveWith((states) {
                if (states.contains(WidgetState.hovered)) {
                  return theme.borderColor.withValues(alpha: 0.18);
                }
                return theme.buttonColor != Colors.transparent
                    ? theme.buttonColor
                    : Colors.transparent;
              }),
              foregroundColor: WidgetStateProperty.resolveWith((states) {
                return theme.buttonColor != Colors.transparent
                    ? theme.buttonTextColor
                    : theme.textColor;
              }),
              side: WidgetStateProperty.resolveWith((states) {
                if (states.contains(WidgetState.hovered)) {
                  return BorderSide(color: theme.textColor, width: 1.4);
                }
                return BorderSide(color: theme.borderColor, width: 1.0);
              }),
              padding: const WidgetStatePropertyAll(
                EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              ),
              shape: WidgetStatePropertyAll(
                RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            onPressed: _salvar,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  _salvo ? Icons.check : Icons.save_outlined,
                  size: 15,
                ),
                const SizedBox(width: 5),
                Text(
                  _salvo ? 'Salvo' : 'Salvar',
                  style: theme.getTextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
