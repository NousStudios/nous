import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:nous/src/core/theme/contrast_helper.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/chat/services/chat_autoatendimento_service.dart';
import 'package:nous/src/features/pdv/models/cliente.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/views/widgets/clientes/lista_contatos_adicionais_widget.dart';
import 'package:nous/src/features/pdv/views/widgets/clientes/lista_enderecos_adicionais_widget.dart';

/// Modal soberano para que o próprio cliente visualize e edite seus dados de entrega e contato
/// na ficha de cliente da loja, sem ter acesso ou permissão sobre dados financeiros restritos.
class DialogEditarFichaClienteLoja extends StatefulWidget {
  final AppTheme theme;
  final String lojaId;
  final Cliente cliente;
  final VoidCallback? onSalvo;

  const DialogEditarFichaClienteLoja({
    super.key,
    required this.theme,
    required this.lojaId,
    required this.cliente,
    this.onSalvo,
  });

  static Future<void> mostrar({
    required BuildContext context,
    required AppTheme theme,
    required String lojaId,
    required Cliente cliente,
    VoidCallback? onSalvo,
  }) {
    return showDialog(
      context: context,
      builder: (_) => DialogEditarFichaClienteLoja(
        theme: theme,
        lojaId: lojaId,
        cliente: cliente,
        onSalvo: onSalvo,
      ),
    );
  }

  @override
  State<DialogEditarFichaClienteLoja> createState() =>
      _DialogEditarFichaClienteLojaState();
}

class _DialogEditarFichaClienteLojaState
    extends State<DialogEditarFichaClienteLoja> {
  late final TextEditingController _nomeController;
  late final TextEditingController _telefoneController;
  late final TextEditingController _enderecoController;
  late final TextEditingController _numeroController;
  late final TextEditingController _emailController;
  late final TextEditingController _redesSociaisController;
  final List<TextEditingController> _telefonesAdicionais = [];
  final List<TextEditingController> _emailsAdicionais = [];
  final List<EnderecoAdicionalFormItem> _enderecosAdicionais = [];
  bool _salvando = false;

  @override
  void initState() {
    super.initState();
    _nomeController = TextEditingController(text: widget.cliente.nome);
    _telefoneController = TextEditingController(text: widget.cliente.telefone);
    _enderecoController = TextEditingController(text: widget.cliente.endereco);
    _numeroController = TextEditingController(text: widget.cliente.numero);
    _emailController = TextEditingController(text: widget.cliente.email);
    _redesSociaisController =
        TextEditingController(text: widget.cliente.redesSociais);
    for (final t in widget.cliente.telefonesAdicionais) {
      _telefonesAdicionais.add(TextEditingController(text: t));
    }
    for (final e in widget.cliente.emailsAdicionais) {
      _emailsAdicionais.add(TextEditingController(text: e));
    }
    for (final end in widget.cliente.enderecosAdicionais) {
      _enderecosAdicionais.add(
        EnderecoAdicionalFormItem(
          id: end.id.isNotEmpty
              ? end.id
              : 'end_${DateTime.now().microsecondsSinceEpoch}_${_enderecosAdicionais.length}',
          rotulo: end.rotulo,
          endereco: end.endereco,
          numero: end.numero,
          complemento: end.complemento,
          cep: end.cep,
        ),
      );
    }
  }

  @override
  void dispose() {
    _nomeController.dispose();
    _telefoneController.dispose();
    _enderecoController.dispose();
    _numeroController.dispose();
    _emailController.dispose();
    _redesSociaisController.dispose();
    for (final c in _telefonesAdicionais) {
      c.dispose();
    }
    for (final c in _emailsAdicionais) {
      c.dispose();
    }
    for (final e in _enderecosAdicionais) {
      e.dispose();
    }
    super.dispose();
  }

  Future<void> _salvar() async {
    final nome = _nomeController.text.trim();
    if (nome.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: widget.theme.dangerColor,
          content: Text(
            'O nome não pode ficar vazio.',
            style: widget.theme.getTextStyle(
              color: getReadableTextColor(widget.theme.dangerColor),
            ),
          ),
        ),
      );
      return;
    }

    setState(() => _salvando = true);
    try {
      final extrasEnd = <EnderecoCliente>[];
      for (final item in _enderecosAdicionais) {
        final end = item.endereco.text.trim();
        final num = item.numero.text.trim();
        final comp = item.complemento.text.trim();
        final cep = item.cep.text.trim();
        if (end.isEmpty && num.isEmpty && comp.isEmpty && cep.isEmpty) continue;
        final original = widget.cliente.enderecosAdicionais
            .where((e) => e.id == item.id)
            .firstOrNull;
        extrasEnd.add(
          EnderecoCliente(
            id: item.id,
            rotulo: item.rotulo.text.trim(),
            endereco: end,
            numero: num,
            complemento: comp,
            cep: cep,
            principal: false,
            freteFixo: original?.freteFixo,
          ),
        );
      }
      final atualizado = widget.cliente.copyWith(
        nome: nome,
        telefone: _telefoneController.text.trim(),
        telefonesAdicionais: _telefonesAdicionais
            .map((c) => c.text.trim())
            .where((s) => s.isNotEmpty)
            .toList(),
        endereco: _enderecoController.text.trim(),
        numero: _numeroController.text.trim(),
        enderecosAdicionais: extrasEnd,
        email: _emailController.text.trim(),
        emailsAdicionais: _emailsAdicionais
            .map((c) => c.text.trim())
            .where((s) => s.isNotEmpty)
            .toList(),
        redesSociais: _redesSociaisController.text.trim(),
        atualizadaEm: DateTime.now().toUtc(),
      );

      final pdv = context.read<PdvProvider>();
      await ChatAutoatendimentoService.atualizarFichaCliente(
        lojaId: widget.lojaId,
        clienteAtualizado: atualizado,
        pdv: pdv,
      );

      if (mounted) {
        widget.onSalvo?.call();
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: widget.theme.cardBackgroundColor,
            content: Text(
              'Seus dados nesta loja foram atualizados com sucesso!',
              style: widget.theme.getTextStyle(color: widget.theme.textColor),
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: widget.theme.dangerColor,
            content: Text(
              'Erro ao salvar dados: $e',
              style: widget.theme.getTextStyle(
                color: getReadableTextColor(widget.theme.dangerColor),
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  Widget _buildCampoTexto({
    required TextEditingController controller,
    required String label,
    required IconData icone,
    TextInputType keyboardType = TextInputType.text,
  }) {
    final theme = widget.theme;
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      style: theme.getTextStyle(fontSize: 13, color: theme.textColor),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: theme.getTextStyle(fontSize: 12, color: theme.secondaryTextColor),
        prefixIcon: Icon(icone, size: 18, color: theme.secondaryTextColor),
        filled: true,
        fillColor: theme.backgroundColor,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: theme.borderColor.withValues(alpha: 0.5)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: theme.borderColor.withValues(alpha: 0.4)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: theme.buttonColor, width: 1.5),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final tamanho = MediaQuery.sizeOf(context);

    return Dialog(
      backgroundColor: theme.cardBackgroundColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: theme.borderColor.withValues(alpha: 0.5)),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 440,
          maxHeight: tamanho.height * 0.88,
        ),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Cabeçalho
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: theme.buttonColor.withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.badge_outlined,
                      color: theme.buttonColor,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Meus Dados na Loja',
                          style: theme.getTextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: theme.textColor,
                          ),
                        ),
                        Text(
                          'Atualize seu endereço e contato para entregas',
                          style: theme.getTextStyle(
                            fontSize: 11,
                            color: theme.secondaryTextColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.close, color: theme.secondaryTextColor, size: 20),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Divider(color: theme.borderColor.withValues(alpha: 0.3)),
              const SizedBox(height: 10),

              // Formulário rolável
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      _buildCampoTexto(
                        controller: _nomeController,
                        label: 'Nome Completo / Exibição',
                        icone: Icons.person_outline,
                      ),
                      const SizedBox(height: 12),
                      _buildCampoTexto(
                        controller: _telefoneController,
                        label: 'Telefone / WhatsApp',
                        icone: Icons.phone_outlined,
                        keyboardType: TextInputType.phone,
                      ),
                      ListaTelefonesAdicionaisWidget(
                        theme: theme,
                        controllers: _telefonesAdicionais,
                        onAdicionar: () => setState(() {
                          _telefonesAdicionais.add(TextEditingController());
                        }),
                        onRemover: (i) => setState(() {
                          _telefonesAdicionais.removeAt(i).dispose();
                        }),
                      ),
                      const SizedBox(height: 12),
                      _buildCampoTexto(
                        controller: _enderecoController,
                        label: 'Endereço (Rua, Avenida, Bairro)',
                        icone: Icons.location_on_outlined,
                      ),
                      const SizedBox(height: 12),
                      _buildCampoTexto(
                        controller: _numeroController,
                        label: 'Número e Complemento (Apto, Bloco)',
                        icone: Icons.home_outlined,
                      ),
                      ListaEnderecosAdicionaisWidget(
                        theme: theme,
                        itens: _enderecosAdicionais,
                        onAdicionar: () => setState(() {
                          _enderecosAdicionais.add(
                            EnderecoAdicionalFormItem(
                              id: 'end_${DateTime.now().microsecondsSinceEpoch}_${_enderecosAdicionais.length}',
                            ),
                          );
                        }),
                        onRemover: (i) => setState(() {
                          _enderecosAdicionais.removeAt(i).dispose();
                        }),
                      ),
                      const SizedBox(height: 12),
                      _buildCampoTexto(
                        controller: _emailController,
                        label: 'E-mail',
                        icone: Icons.email_outlined,
                        keyboardType: TextInputType.emailAddress,
                      ),
                      ListaEmailsAdicionaisWidget(
                        theme: theme,
                        controllers: _emailsAdicionais,
                        onAdicionar: () => setState(() {
                          _emailsAdicionais.add(TextEditingController());
                        }),
                        onRemover: (i) => setState(() {
                          _emailsAdicionais.removeAt(i).dispose();
                        }),
                      ),
                      const SizedBox(height: 12),
                      _buildCampoTexto(
                        controller: _redesSociaisController,
                        label: 'Rede Social / Ponto de Referência',
                        icone: Icons.tag_outlined,
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 14),
              Divider(color: theme.borderColor.withValues(alpha: 0.3)),
              const SizedBox(height: 10),

              // Botões inferiores
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: _salvando ? null : () => Navigator.pop(context),
                    child: Text(
                      'Cancelar',
                      style: theme.getTextStyle(color: theme.secondaryTextColor),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: _salvando ? null : _salvar,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: theme.buttonColor,
                      foregroundColor: theme.buttonTextColor,
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    child: _salvando
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(
                            'Salvar Dados',
                            style: theme.getTextStyle(
                              fontWeight: FontWeight.bold,
                              color: theme.buttonTextColor,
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
