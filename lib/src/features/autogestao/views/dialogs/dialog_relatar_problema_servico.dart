import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/card_hover_nous.dart';
import 'package:nous/src/core/widgets/dialog_padrao_nous.dart';
import 'package:nous/src/core/widgets/themed_text_field.dart';
import 'package:nous/src/features/autogestao/models/problema_servico_publico.dart';
import 'package:nous/src/features/autogestao/models/servico_publico_item.dart';
import 'package:nous/src/features/autogestao/services/servicos_publicos_service.dart';

/// Modal para qualquer cidadão relatar problemas humanos, técnicos (plataforma),
/// econômicos ou de infraestrutura dentro da Gerência de um Serviço Público.
class DialogRelatarProblemaServico extends StatefulWidget {
  final AppTheme theme;
  final ServicoPublicoItem servico;
  final String autorCpf;
  final String autorNome;
  final String papelInicial;

  const DialogRelatarProblemaServico({
    super.key,
    required this.theme,
    required this.servico,
    required this.autorCpf,
    required this.autorNome,
    this.papelInicial = 'Cidadão',
  });

  static Future<ProblemaServicoPublico?> mostrar(
    BuildContext context, {
    required AppTheme theme,
    required ServicoPublicoItem servico,
    required String autorCpf,
    required String autorNome,
    String papelInicial = 'Cidadão',
  }) {
    return showDialog<ProblemaServicoPublico>(
      context: context,
      builder: (_) => DialogRelatarProblemaServico(
        theme: theme,
        servico: servico,
        autorCpf: autorCpf,
        autorNome: autorNome,
        papelInicial: papelInicial,
      ),
    );
  }

  @override
  State<DialogRelatarProblemaServico> createState() =>
      _DialogRelatarProblemaServicoState();
}

class _DialogRelatarProblemaServicoState
    extends State<DialogRelatarProblemaServico> {
  final _tituloCtrl = TextEditingController();
  final _descricaoCtrl = TextEditingController();
  CategoriaProblemaServico _categoria = CategoriaProblemaServico.humano;
  late String _papelSelecionado;
  String? _erro;
  bool _salvando = false;

  @override
  void initState() {
    super.initState();
    _papelSelecionado = widget.papelInicial;
  }

  @override
  void dispose() {
    _tituloCtrl.dispose();
    _descricaoCtrl.dispose();
    super.dispose();
  }

  String _rotuloCategoria(CategoriaProblemaServico c) => switch (c) {
        CategoriaProblemaServico.humano => 'Humano / Relação',
        CategoriaProblemaServico.tecnico => 'Técnico / Plataforma',
        CategoriaProblemaServico.economico => 'Econômico / Remuneração',
        CategoriaProblemaServico.infraestrutura => 'Infraestrutura',
      };

  Future<void> _salvar() async {
    final titulo = _tituloCtrl.text.trim();
    final desc = _descricaoCtrl.text.trim();
    if (titulo.length < 4 || desc.length < 10) {
      setState(() {
        _erro =
            'Informe um título claro e uma descrição detalhada (mín. 10 caracteres).';
      });
      return;
    }
    setState(() {
      _salvando = true;
      _erro = null;
    });
    try {
      final criado = await ServicosPublicosService.relatarProblema(
        servicoPublicoId: widget.servico.id,
        categoria: _categoria,
        titulo: titulo,
        descricao: desc,
        autorCpf: widget.autorCpf,
        autorNome: widget.autorNome,
        papelAutor: _papelSelecionado,
      );
      if (mounted) Navigator.of(context).pop(criado);
    } catch (_) {
      if (mounted) {
        setState(() => _erro = 'Não foi possível publicar o relato agora.');
      }
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final papeis = <String>{
      widget.servico.rotuloSolicitante,
      widget.servico.rotuloPrestador,
      'Gerência / Comunidade',
    }.toList();

    return DialogPadraoNous(
      theme: theme,
      maxWidth: 500,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Relatar Problema em ${widget.servico.titulo}',
            textAlign: TextAlign.center,
            style: theme.getTextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: theme.textColor,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'O relato fica aberto na Gerência para solução coletiva ou votação como Projeto na Ágora.',
            textAlign: TextAlign.center,
            style: theme.getTextStyle(
              fontSize: 12,
              color: theme.secondaryTextColor,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Tipo do problema',
            style: theme.getTextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: theme.textColor,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: CategoriaProblemaServico.values.map((cat) {
              final ativo = _categoria == cat;
              return CardHoverNous(
                theme: theme,
                selecionado: ativo,
                borderRadius: 10,
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                onTap: () => setState(() => _categoria = cat),
                child: Text(
                  _rotuloCategoria(cat),
                  style: theme.getTextStyle(
                    fontSize: 11.5,
                    fontWeight: ativo ? FontWeight.bold : FontWeight.normal,
                    color: theme.textColor,
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
          Text(
            'Seu papel neste relato',
            style: theme.getTextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: theme.textColor,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: papeis.map((p) {
              final ativo = _papelSelecionado == p;
              return CardHoverNous(
                theme: theme,
                selecionado: ativo,
                borderRadius: 10,
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                onTap: () => setState(() => _papelSelecionado = p),
                child: Text(
                  p,
                  style: theme.getTextStyle(
                    fontSize: 11.5,
                    fontWeight: ativo ? FontWeight.bold : FontWeight.normal,
                    color: theme.textColor,
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
          ThemedTextField(
            theme: theme,
            controller: _tituloCtrl,
            label: 'Título do problema',
            obrigatorio: true,
          ),
          const SizedBox(height: 10),
          ThemedTextField(
            theme: theme,
            controller: _descricaoCtrl,
            label: 'Descreva o que aconteceu e o impacto',
            obrigatorio: true,
            linhas: 4,
          ),
          if (_erro != null) ...[
            const SizedBox(height: 8),
            Text(
              _erro!,
              style: theme.getTextStyle(
                fontSize: 12,
                color: theme.dangerColor,
              ),
            ),
          ],
          const SizedBox(height: 14),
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
                  backgroundColor: theme.buttonColor,
                  foregroundColor: theme.buttonTextColor,
                  side: BorderSide(color: theme.borderColor),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: _salvando ? null : _salvar,
                child: Text(
                  _salvando ? 'Registrando...' : 'Publicar na Gerência',
                  style: theme.getTextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                    color: theme.buttonTextColor,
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
