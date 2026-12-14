import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/utils/validadores_documentos_br.dart';
import 'package:nous/src/core/widgets/card_hover_nous.dart';
import 'package:nous/src/core/widgets/dialog_padrao_nous.dart';
import 'package:nous/src/core/widgets/themed_text_field.dart';
import 'package:nous/src/features/autogestao/models/pasta_social.dart';
import 'package:nous/src/features/autogestao/models/prestador_servico_publico.dart';
import 'package:nous/src/features/autogestao/models/servico_publico_item.dart';
import 'package:nous/src/features/autogestao/services/servicos_publicos_service.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/services/imagem_service.dart';
import 'package:nous/src/features/pdv/views/cadastrar_loja_view.dart';

/// Modal reutilizável para habilitar ou atualizar um prestador de Serviço Público
/// (Professor, Médico, Técnico, etc.), vinculando seu Perfil Profissional,
/// documentos comprobatórios e modalidade econômica transparente.
class DialogHabilitarPrestador extends StatefulWidget {
  final AppTheme theme;
  final ServicoPublicoItem servico;
  final String cpfUsuario;
  final String nomeUsuario;
  final List<PastaSocial> pastasDisponiveis;
  final PrestadorServicoPublico? existente;

  const DialogHabilitarPrestador({
    super.key,
    required this.theme,
    required this.servico,
    required this.cpfUsuario,
    required this.nomeUsuario,
    required this.pastasDisponiveis,
    this.existente,
  });

  static Future<PrestadorServicoPublico?> mostrar(
    BuildContext context, {
    required AppTheme theme,
    required ServicoPublicoItem servico,
    required String cpfUsuario,
    required String nomeUsuario,
    required List<PastaSocial> pastasDisponiveis,
    PrestadorServicoPublico? existente,
  }) {
    return showDialog<PrestadorServicoPublico>(
      context: context,
      builder: (_) => DialogHabilitarPrestador(
        theme: theme,
        servico: servico,
        cpfUsuario: cpfUsuario,
        nomeUsuario: nomeUsuario,
        pastasDisponiveis: pastasDisponiveis,
        existente: existente,
      ),
    );
  }

  @override
  State<DialogHabilitarPrestador> createState() =>
      _DialogHabilitarPrestadorState();
}

class _DialogHabilitarPrestadorState extends State<DialogHabilitarPrestador> {
  final _cargoCtrl = TextEditingController();
  final _especialidadeCtrl = TextEditingController();
  final _registroCtrl = TextEditingController();
  final _qualificacaoCtrl = TextEditingController();
  final _valorCtrl = TextEditingController();
  final _contratoCtrl = TextEditingController();

  String _perfilId = '';
  String _pastaId = '';
  TipoVinculoServicoPublico _vinculo = TipoVinculoServicoPublico.voluntario;
  final List<String> _documentos = [];
  String? _erro;
  bool _salvando = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existente;
    if (e != null) {
      _cargoCtrl.text = e.cargo;
      _especialidadeCtrl.text = e.especialidade;
      _registroCtrl.text = e.numeroRegistroOficial;
      _qualificacaoCtrl.text = e.qualificacaoResumo;
      if (e.valorRemuneracaoMensal > 0) {
        _valorCtrl.text = e.valorRemuneracaoMensal.toStringAsFixed(2);
      }
      _contratoCtrl.text = e.contratoResumo;
      _perfilId = e.perfilProfissionalId;
      _pastaId = e.pastaFinanciadoraId;
      _vinculo = e.tipoVinculo;
      _documentos.addAll(e.documentosComprobatorios);
    } else {
      _cargoCtrl.text = widget.servico.rotuloPrestador;
    }
  }

  @override
  void dispose() {
    _cargoCtrl.dispose();
    _especialidadeCtrl.dispose();
    _registroCtrl.dispose();
    _qualificacaoCtrl.dispose();
    _valorCtrl.dispose();
    _contratoCtrl.dispose();
    super.dispose();
  }

  List<Loja> _meusPerfis(BuildContext context) {
    final cpfLimpo = ValidadoresDocumentosBr.normalizarCpf(widget.cpfUsuario);
    try {
      return context.watch<PdvProvider>().lojas.where((l) {
        if (l.excluido || l.id == 'loja_nous_coletiva') return false;
        return ValidadoresDocumentosBr.normalizarCpf(l.cpfDonoOriginal) ==
                cpfLimpo ||
            l.membros.any(
              (m) => ValidadoresDocumentosBr.normalizarCpf(m.cpf) == cpfLimpo,
            );
      }).toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> _anexarDocumento() async {
    try {
      final arquivo = await openFile(
        acceptedTypeGroups: const [
          XTypeGroup(
            label: 'Documentos e Imagens',
            extensions: ['pdf', 'png', 'jpg', 'jpeg', 'webp'],
          ),
        ],
      );
      if (arquivo == null) return;
      final salvo = await ImagemService.salvarAnexoLocal(
        arquivo.path,
        'documentos_prestadores',
      );
      if (!mounted) return;
      setState(() => _documentos.add(salvo ?? arquivo.name));
    } catch (_) {
      if (!mounted) return;
      setState(
        () => _erro = 'Não foi possível anexar o documento neste dispositivo.',
      );
    }
  }

  String _categoriaPadraoParaPerfil() {
    if (widget.servico.id == 'educacao') return 'Educação / Professor';
    if (widget.servico.id == 'saude') return 'Saúde / Clínica';
    return 'Serviço Público / Coletivo';
  }

  double _parseValorBr(String raw) {
    var limpo = raw.trim().replaceAll('R\$', '').replaceAll(' ', '');
    if (limpo.isEmpty) return 0.0;
    if (limpo.contains(',')) {
      limpo = limpo.replaceAll('.', '').replaceAll(',', '.');
    }
    final v = double.tryParse(limpo) ?? 0.0;
    return v < 0 ? 0.0 : v;
  }

  Future<void> _salvar(List<Loja> meusPerfis) async {
    final cargo = _cargoCtrl.text.trim();
    final registro = _registroCtrl.text.trim();
    if (cargo.isEmpty) {
      setState(() => _erro = 'Informe o cargo ou função.');
      return;
    }
    if (registro.isEmpty && _documentos.isEmpty) {
      setState(() {
        _erro =
            'Apresente seu ${widget.servico.rotuloRegistroOficial} ou anexe um documento comprobatório.';
      });
      return;
    }

    setState(() {
      _salvando = true;
      _erro = null;
    });

    try {
      final perfil = meusPerfis.where((l) => l.id == _perfilId).firstOrNull;
      final pasta = widget.pastasDisponiveis
          .where((p) => p.id == _pastaId)
          .firstOrNull;
      final valor = _parseValorBr(_valorCtrl.text);
      final agora = DateTime.now();

      final prestador = PrestadorServicoPublico(
        id: widget.existente?.id ??
            'prest_${widget.servico.id}_${ValidadoresDocumentosBr.normalizarCpf(widget.cpfUsuario)}',
        servicoPublicoId: widget.servico.id,
        cpf: ValidadoresDocumentosBr.normalizarCpf(widget.cpfUsuario),
        nome: widget.nomeUsuario,
        perfilProfissionalId: perfil?.id ?? '',
        perfilProfissionalNome: perfil?.nome ?? '',
        cnpj: perfil?.cnpj ?? '',
        cargo: cargo,
        especialidade: _especialidadeCtrl.text.trim(),
        numeroRegistroOficial: registro,
        documentosComprobatorios: List<String>.from(_documentos),
        qualificacaoResumo: _qualificacaoCtrl.text.trim(),
        tipoVinculo: _vinculo,
        pastaFinanciadoraId: pasta?.id ?? '',
        pastaFinanciadoraNome: pasta?.nome ?? '',
        valorRemuneracaoMensal:
            _vinculo == TipoVinculoServicoPublico.voluntario ? 0.0 : valor,
        contratoResumo: _contratoCtrl.text.trim(),
        avaliacoes: widget.existente?.avaliacoes ?? const [],
        ativo: true,
        criadoEm: widget.existente?.criadoEm ?? agora,
        atualizadaEm: agora,
      );

      await ServicosPublicosService.salvarPrestador(
        prestador,
        registrarCargoTimeline: widget.existente == null,
      );

      if (mounted) Navigator.of(context).pop(prestador);
    } catch (_) {
      if (mounted) {
        setState(() => _erro = 'Erro ao salvar habilitação. Tente novamente.');
      }
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final meusPerfis = _meusPerfis(context);
    if (widget.existente == null && _perfilId.isEmpty && meusPerfis.isNotEmpty) {
      _perfilId = meusPerfis.first.id;
    }

    return DialogPadraoNous(
      theme: theme,
      maxWidth: 520,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.existente == null
                ? 'Habilitar-se como ${widget.servico.rotuloPrestador}'
                : 'Atualizar Cadastro de ${widget.servico.rotuloPrestador}',
            textAlign: TextAlign.center,
            style: theme.getTextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: theme.textColor,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Seu cargo será fixado no Perfil Público e suas qualificações e contrato ficarão transparentes na Gerência.',
            textAlign: TextAlign.center,
            style: theme.getTextStyle(
              fontSize: 12,
              color: theme.secondaryTextColor,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Perfil Profissional vinculado',
                  style: theme.getTextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: theme.textColor,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: () async {
                  final antesIds = meusPerfis.map((p) => p.id).toSet();
                  await Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => CadastrarLojaView(
                        categoriaInicial: _categoriaPadraoParaPerfil(),
                      ),
                    ),
                  );
                  if (!context.mounted) return;
                  final depois = context.read<PdvProvider>().lojas.where((l) {
                    if (l.excluido || l.id == 'loja_nous_coletiva') {
                      return false;
                    }
                    final norm = ValidadoresDocumentosBr.normalizarCpf(
                      widget.cpfUsuario,
                    );
                    return ValidadoresDocumentosBr.normalizarCpf(
                                l.cpfDonoOriginal) ==
                            norm ||
                        l.membros.any(
                          (m) =>
                              !m.ehPerfilProfissional &&
                              ValidadoresDocumentosBr.normalizarCpf(m.cpf) ==
                                  norm,
                        );
                  }).toList();
                  final novo = depois
                      .where((p) => !antesIds.contains(p.id))
                      .firstOrNull;
                  if (novo != null) {
                    setState(() => _perfilId = novo.id);
                  }
                },
                icon: Icon(Icons.add, size: 15, color: theme.textColor),
                label: Text(
                  'Novo Perfil',
                  style: theme.getTextStyle(fontSize: 11.5, color: theme.textColor),
                ),
              ),
            ],
          ),
          if (meusPerfis.isEmpty)
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: theme.backgroundColor.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: theme.borderColor.withValues(alpha: 0.5),
                ),
              ),
              child: Text(
                'Nenhum Perfil Profissional encontrado ainda. Você pode criar um em "Novo Perfil" acima ou vincular depois.',
                style: theme.getTextStyle(
                  fontSize: 11.5,
                  color: theme.secondaryTextColor,
                ),
              ),
            )
          else
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: meusPerfis.map((p) {
                final sel = _perfilId == p.id;
                return CardHoverNous(
                  theme: theme,
                  selecionado: sel,
                  borderRadius: 10,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  onTap: () => setState(() => _perfilId = p.id),
                  child: Text(
                    p.nome,
                    style: theme.getTextStyle(
                      fontSize: 11.5,
                      fontWeight: sel ? FontWeight.bold : FontWeight.normal,
                      color: theme.textColor,
                    ),
                  ),
                );
              }).toList(),
            ),
          const SizedBox(height: 12),
          ThemedTextField(
            theme: theme,
            controller: _cargoCtrl,
            label: 'Cargo público (ex.: Professor, Médico Clínico)',
            obrigatorio: true,
          ),
          const SizedBox(height: 10),
          ThemedTextField(
            theme: theme,
            controller: _especialidadeCtrl,
            label: 'Área / Especialidade (ex.: Matemática, Pediatria)',
          ),
          const SizedBox(height: 10),
          ThemedTextField(
            theme: theme,
            controller: _registroCtrl,
            label: widget.servico.rotuloRegistroOficial,
            obrigatorio: true,
            onChanged: (_) => setState(() {}),
          ),
          if (_registroCtrl.text.trim().isNotEmpty) ...[
            const SizedBox(height: 4),
            Builder(
              builder: (_) {
                final check = ValidadoresDocumentosBr.validarRegistroConselho(
                  _registroCtrl.text,
                );
                return Row(
                  children: [
                    Icon(
                      check.formatoOficialReconhecido
                          ? Icons.verified_outlined
                          : Icons.info_outline,
                      size: 13,
                      color: theme.secondaryTextColor,
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        check.resumo,
                        style: theme.getTextStyle(
                          fontSize: 11,
                          color: theme.secondaryTextColor,
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
          const SizedBox(height: 10),
          ThemedTextField(
            theme: theme,
            controller: _qualificacaoCtrl,
            label: 'Resumo da formação e capacitação',
            linhas: 2,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: theme.textColor,
                  side: BorderSide(color: theme.borderColor),
                ),
                onPressed: _anexarDocumento,
                icon: const Icon(Icons.attach_file, size: 16),
                label: Text(
                  'Anexar Documento (${_documentos.length})',
                  style: theme.getTextStyle(fontSize: 12, color: theme.textColor),
                ),
              ),
              for (int i = 0; i < _documentos.length; i++)
                CardHoverNous(
                  theme: theme,
                  borderRadius: 8,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 5,
                  ),
                  onTap: () => setState(() => _documentos.removeAt(i)),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Doc ${i + 1}',
                        style: theme.getTextStyle(
                          fontSize: 11,
                          color: theme.textColor,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(Icons.close, size: 13, color: theme.dangerColor),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Modalidade econômica e contrato',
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
            children: TipoVinculoServicoPublico.values.map((v) {
              final sel = _vinculo == v;
              final rotulo = switch (v) {
                TipoVinculoServicoPublico.voluntario => 'Voluntário',
                TipoVinculoServicoPublico.remuneradoPasta => 'Pasta Social',
                TipoVinculoServicoPublico.remuneradoDireto => 'Direto',
                TipoVinculoServicoPublico.misto => 'Misto',
              };
              return CardHoverNous(
                theme: theme,
                selecionado: sel,
                borderRadius: 10,
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                onTap: () => setState(() => _vinculo = v),
                child: Text(
                  rotulo,
                  style: theme.getTextStyle(
                    fontSize: 11.5,
                    fontWeight: sel ? FontWeight.bold : FontWeight.normal,
                    color: theme.textColor,
                  ),
                ),
              );
            }).toList(),
          ),
          if (_vinculo != TipoVinculoServicoPublico.voluntario) ...[
            const SizedBox(height: 10),
            ThemedTextField(
              theme: theme,
              controller: _valorCtrl,
              label: 'Remuneração / bolsa mensal declarada (R\$)',
              tipoDeTeclado:
                  const TextInputType.numberWithOptions(decimal: true),
            ),
            if (widget.pastasDisponiveis.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                'Pasta financiadora (opcional)',
                style: theme.getTextStyle(
                  fontSize: 11.5,
                  color: theme.secondaryTextColor,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: widget.pastasDisponiveis.map((pasta) {
                  final sel = _pastaId == pasta.id;
                  return CardHoverNous(
                    theme: theme,
                    selecionado: sel,
                    borderRadius: 10,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    onTap: () => setState(
                      () => _pastaId = sel ? '' : pasta.id,
                    ),
                    child: Text(
                      pasta.nome,
                      style: theme.getTextStyle(
                        fontSize: 11.5,
                        color: theme.textColor,
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ],
          const SizedBox(height: 10),
          ThemedTextField(
            theme: theme,
            controller: _contratoCtrl,
            label: 'Termos públicos do contrato ou disponibilidade',
            linhas: 2,
          ),
          if (_erro != null) ...[
            const SizedBox(height: 8),
            Text(
              _erro!,
              style: theme.getTextStyle(fontSize: 12, color: theme.dangerColor),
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
                onPressed: _salvando ? null : () => _salvar(meusPerfis),
                child: Text(
                  _salvando ? 'Salvando...' : 'Salvar Habilitação',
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
