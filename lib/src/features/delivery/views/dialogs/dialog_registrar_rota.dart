import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/themed_text_field.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/delivery/models/corrida_frete.dart';
import 'package:nous/src/features/delivery/models/veiculo_motorista.dart';
import 'package:nous/src/features/delivery/services/delivery_service.dart';
import 'package:nous/src/features/pdv/models/cliente.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';

/// Modal equivalente ao "Nova Venda" para o perfil Fretes e Viagens.
/// Permite registrar rotas feitas por fora do Nous (ou para clientes fixos como lojas)
/// alimentando Relatórios, Clientes (inclusive À prazo) e Financeiro.
class DialogRegistrarRota extends StatefulWidget {
  final AppTheme theme;
  final Loja loja;

  const DialogRegistrarRota({
    super.key,
    required this.theme,
    required this.loja,
  });

  static Future<CorridaFrete?> mostrar(
    BuildContext context, {
    required AppTheme theme,
    required Loja loja,
  }) {
    return showDialog<CorridaFrete>(
      context: context,
      builder: (_) => DialogRegistrarRota(theme: theme, loja: loja),
    );
  }

  @override
  State<DialogRegistrarRota> createState() => _DialogRegistrarRotaState();
}

class _DialogRegistrarRotaState extends State<DialogRegistrarRota> {
  final _clienteBuscaCtrl = TextEditingController();
  final _origemCtrl = TextEditingController();
  final _destinoCtrl = TextEditingController();
  final _kmCtrl = TextEditingController();
  final _valorCtrl = TextEditingController();
  final _gastoValorCtrl = TextEditingController();
  final _gastoDescCtrl = TextEditingController();
  final _obsCtrl = TextEditingController();

  Cliente? _clienteSelecionado;
  TipoCorridaFrete _tipo = TipoCorridaFrete.freteAvulso;
  String _canal = 'Particular';
  String _formaPagamento = 'Pix';
  String _gastoCategoria = 'Combustível';
  VeiculoMotorista? _veiculoSelecionado;
  bool _salvando = false;

  static const _canais = ['Particular', 'iFood', '99', 'Uber', 'Outro'];
  static const _categoriasGasto = ['Combustível', 'Manutenção', 'Outros'];
  static const _formasPagamento = [
    'Pix',
    'Dinheiro',
    'Crédito',
    'Débito',
    'À Prazo',
  ];

  @override
  void initState() {
    super.initState();
    _veiculoSelecionado = widget.loja.configuracaoMotorista?.veiculoAtivo;
    if (widget.loja.endereco.isNotEmpty) {
      _origemCtrl.text =
          '${widget.loja.endereco}${widget.loja.numero.isNotEmpty ? ', ${widget.loja.numero}' : ''}';
    }
  }

  @override
  void dispose() {
    _clienteBuscaCtrl.dispose();
    _origemCtrl.dispose();
    _destinoCtrl.dispose();
    _kmCtrl.dispose();
    _valorCtrl.dispose();
    _gastoValorCtrl.dispose();
    _gastoDescCtrl.dispose();
    _obsCtrl.dispose();
    super.dispose();
  }

  Future<void> _salvar() async {
    if (_salvando) return;
    final valor =
        double.tryParse(_valorCtrl.text.trim().replaceAll(',', '.')) ?? 0.0;
    if (valor <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: widget.theme.cardBackgroundColor,
          content: Text(
            'Informe um valor válido maior que zero.',
            style: widget.theme.getTextStyle(color: widget.theme.dangerColor),
          ),
        ),
      );
      return;
    }

    setState(() => _salvando = true);
    try {
      final km =
          double.tryParse(_kmCtrl.text.trim().replaceAll(',', '.')) ?? 0.0;
      final gastoValor =
          double.tryParse(_gastoValorCtrl.text.trim().replaceAll(',', '.')) ??
              0.0;
      final pdv = context.read<PdvProvider>();
      final auth = context.read<AuthProvider>();

      final corrida = await DeliveryService.registrarRotaExterna(
        pdv: pdv,
        lojaMotorista: widget.loja,
        motoristaCpf: auth.cpf,
        motoristaNome: auth.contaAtual?.nome ?? widget.loja.nome,
        tipo: _tipo,
        canalOrigem: _canal,
        clienteSelecionado: _clienteSelecionado,
        clienteNomeAvulso: _clienteBuscaCtrl.text.trim(),
        origemEndereco: _origemCtrl.text.trim(),
        destinoEndereco: _destinoCtrl.text.trim(),
        distanciaKm: km < 0 ? 0.0 : km,
        valor: valor,
        formaPagamento: _formaPagamento,
        veiculo: _veiculoSelecionado,
        observacoes: _obsCtrl.text.trim(),
        gastoValor: gastoValor < 0 ? 0.0 : gastoValor,
        gastoCategoria: _gastoCategoria,
        gastoDescricao: _gastoDescCtrl.text.trim(),
      ).timeout(const Duration(seconds: 25));

      if (!mounted) return;
      Navigator.of(context).pop(corrida);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: widget.theme.cardBackgroundColor,
          content: Text(
            'Não foi possível salvar a rota: $e',
            style: widget.theme.getTextStyle(color: widget.theme.dangerColor),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _salvando = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final veiculos =
        widget.loja.configuracaoMotorista?.veiculosAtivos ?? const [];
    final clientes = widget.loja.clientesLoja;
    final termo = _clienteBuscaCtrl.text.trim().toLowerCase();
    final sugestoesClientes = termo.isEmpty
        ? clientes.take(4).toList()
        : clientes
            .where((c) => c.nome.toLowerCase().contains(termo))
            .take(5)
            .toList();

    return Dialog(
      backgroundColor: theme.cardBackgroundColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: theme.borderColor),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 460,
          maxHeight: MediaQuery.sizeOf(context).height * 0.90,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Registrar Rota',
                textAlign: TextAlign.center,
                style: theme.getTextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: theme.textColor,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Cliente / Contratante (ex.: Loja Providence)',
                style: theme.getTextStyle(
                  fontSize: 11,
                  color: theme.secondaryTextColor,
                ),
              ),
              const SizedBox(height: 6),
              ThemedTextField(
                theme: theme,
                controller: _clienteBuscaCtrl,
                label: 'Buscar cliente cadastrado ou digitar nome',
                onChanged: (_) => setState(() => _clienteSelecionado = null),
              ),
              if (_clienteSelecionado == null &&
                  sugestoesClientes.isNotEmpty) ...[
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: sugestoesClientes.map((cli) {
                    return ActionChip(
                      backgroundColor: theme.backgroundColor,
                      side: BorderSide(color: theme.borderColor),
                      label: Text(
                        cli.nome,
                        style: theme.getTextStyle(
                          fontSize: 11,
                          color: theme.textColor,
                        ),
                      ),
                      onPressed: () {
                        setState(() {
                          _clienteSelecionado = cli;
                          _clienteBuscaCtrl.text = cli.nome;
                          if (cli.endereco.isNotEmpty) {
                            _origemCtrl.text =
                                '${cli.endereco}${cli.numero.isNotEmpty ? ', ${cli.numero}' : ''}';
                          }
                          if (_valorCtrl.text.trim().isEmpty &&
                              cli.fretePadrao > 0) {
                            _valorCtrl.text = cli.fretePadrao
                                .toStringAsFixed(2)
                                .replaceAll('.', ',');
                          }
                        });
                      },
                    );
                  }).toList(),
                ),
              ],
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  ChoiceChip(
                    label: Text(
                      'Entrega / Frete',
                      style: theme.getTextStyle(
                        fontSize: 11,
                        color: _tipo == TipoCorridaFrete.freteAvulso
                            ? theme.buttonTextColor
                            : theme.textColor,
                      ),
                    ),
                    selected: _tipo == TipoCorridaFrete.freteAvulso,
                    selectedColor: theme.buttonColor,
                    backgroundColor: theme.backgroundColor,
                    onSelected: (_) =>
                        setState(() => _tipo = TipoCorridaFrete.freteAvulso),
                  ),
                  ChoiceChip(
                    label: Text(
                      'Viagem',
                      style: theme.getTextStyle(
                        fontSize: 11,
                        color: _tipo == TipoCorridaFrete.viagemPassageiro
                            ? theme.buttonTextColor
                            : theme.textColor,
                      ),
                    ),
                    selected: _tipo == TipoCorridaFrete.viagemPassageiro,
                    selectedColor: theme.buttonColor,
                    backgroundColor: theme.backgroundColor,
                    onSelected: (_) => setState(
                      () => _tipo = TipoCorridaFrete.viagemPassageiro,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'Origem / Canal',
                style: theme.getTextStyle(
                  fontSize: 11,
                  color: theme.secondaryTextColor,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: _canais.map((c) {
                  final sel = _canal == c;
                  return ChoiceChip(
                    label: Text(
                      c,
                      style: theme.getTextStyle(
                        fontSize: 11,
                        color: sel ? theme.buttonTextColor : theme.textColor,
                      ),
                    ),
                    selected: sel,
                    selectedColor: theme.buttonColor,
                    backgroundColor: theme.backgroundColor,
                    onSelected: (_) => setState(() => _canal = c),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: ThemedTextField(
                      theme: theme,
                      controller: _valorCtrl,
                      label: 'Valor (R\$)',
                      tipoDeTeclado:
                          const TextInputType.numberWithOptions(decimal: true),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ThemedTextField(
                      theme: theme,
                      controller: _kmCtrl,
                      label: 'Distância (Km)',
                      tipoDeTeclado:
                          const TextInputType.numberWithOptions(decimal: true),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ThemedTextField(
                theme: theme,
                controller: _origemCtrl,
                label: 'Local de retirada / origem (opcional)',
              ),
              const SizedBox(height: 10),
              ThemedTextField(
                theme: theme,
                controller: _destinoCtrl,
                label: 'Local de entrega / destino (opcional)',
              ),
              if (veiculos.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  'Veículo utilizado',
                  style: theme.getTextStyle(
                    fontSize: 11,
                    color: theme.secondaryTextColor,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: veiculos.map((v) {
                    final sel = _veiculoSelecionado?.id == v.id;
                    return ChoiceChip(
                      label: Text(
                        v.modelo,
                        style: theme.getTextStyle(
                          fontSize: 11,
                          color: sel ? theme.buttonTextColor : theme.textColor,
                        ),
                      ),
                      selected: sel,
                      selectedColor: theme.buttonColor,
                      backgroundColor: theme.backgroundColor,
                      onSelected: (_) =>
                          setState(() => _veiculoSelecionado = v),
                    );
                  }).toList(),
                ),
              ],
              const SizedBox(height: 12),
              Text(
                'Forma de Pagamento',
                style: theme.getTextStyle(
                  fontSize: 11,
                  color: theme.secondaryTextColor,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: _formasPagamento.map((fp) {
                  final sel = _formaPagamento == fp;
                  return ChoiceChip(
                    label: Text(
                      fp,
                      style: theme.getTextStyle(
                        fontSize: 11,
                        color: sel ? theme.buttonTextColor : theme.textColor,
                      ),
                    ),
                    selected: sel,
                    selectedColor: theme.buttonColor,
                    backgroundColor: theme.backgroundColor,
                    onSelected: (_) => setState(() => _formaPagamento = fp),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              Text(
                'Gastos da Rota (opcional)',
                style: theme.getTextStyle(
                  fontSize: 11,
                  color: theme.secondaryTextColor,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: _categoriasGasto.map((cat) {
                  final sel = _gastoCategoria == cat;
                  return ChoiceChip(
                    label: Text(
                      cat,
                      style: theme.getTextStyle(
                        fontSize: 11,
                        color: sel ? theme.buttonTextColor : theme.textColor,
                      ),
                    ),
                    selected: sel,
                    selectedColor: theme.buttonColor,
                    backgroundColor: theme.backgroundColor,
                    onSelected: (_) => setState(() => _gastoCategoria = cat),
                  );
                }).toList(),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: ThemedTextField(
                      theme: theme,
                      controller: _gastoValorCtrl,
                      label: 'Gasto (R\$)',
                      tipoDeTeclado:
                          const TextInputType.numberWithOptions(decimal: true),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 3,
                    child: ThemedTextField(
                      theme: theme,
                      controller: _gastoDescCtrl,
                      label: 'Detalhe do gasto (opcional)',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ThemedTextField(
                theme: theme,
                controller: _obsCtrl,
                label: 'Observações (opcional)',
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed:
                          _salvando ? null : () => Navigator.of(context).pop(),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: theme.borderColor),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      child: Text(
                        'Cancelar',
                        style: theme.getTextStyle(
                          color: theme.secondaryTextColor,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _salvando ? null : _salvar,
                      style: OutlinedButton.styleFrom(
                        backgroundColor: theme.buttonColor,
                        foregroundColor: theme.buttonTextColor,
                        side: BorderSide(color: theme.borderColor),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      child: Text(
                        _salvando ? 'Salvando...' : 'Salvar Rota',
                        style: theme.getTextStyle(
                          fontWeight: FontWeight.bold,
                          color: theme.buttonTextColor,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
