import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/utils/formatadores_br.dart';
import 'package:nous/src/core/utils/validadores_documentos_br.dart';
import 'package:nous/src/core/widgets/card_hover_nous.dart';
import 'package:nous/src/core/widgets/custom_app_bar.dart';
import 'package:nous/src/core/widgets/dialog_padrao_nous.dart';
import 'package:nous/src/core/widgets/estado_vazio_container.dart';
import 'package:nous/src/core/widgets/themed_text_field.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/autogestao/models/atuacao_cargo_publico.dart';
import 'package:nous/src/features/autogestao/models/demanda_servico_publico.dart';
import 'package:nous/src/features/autogestao/models/pasta_social.dart';
import 'package:nous/src/features/autogestao/models/prestador_servico_publico.dart';
import 'package:nous/src/features/autogestao/models/servico_publico_item.dart';
import 'package:nous/src/features/autogestao/services/atuacao_cargos_service.dart';
import 'package:nous/src/features/autogestao/services/pastas_sociais_service.dart';
import 'package:nous/src/features/autogestao/services/servicos_publicos_service.dart';
import 'package:nous/src/features/autogestao/views/dialogs/dialog_habilitar_prestador.dart';

/// Tela operacional padrão de Solicitante ou Prestador para as áreas de
/// Serviços Públicos que herdam o motor universal da Trindade.
class ServicoGenericoOperacaoView extends StatefulWidget {
  final ServicoPublicoItem servico;
  final bool modoPrestador;

  const ServicoGenericoOperacaoView({
    super.key,
    required this.servico,
    required this.modoPrestador,
  });

  @override
  State<ServicoGenericoOperacaoView> createState() =>
      _ServicoGenericoOperacaoViewState();
}

class _ServicoGenericoOperacaoViewState
    extends State<ServicoGenericoOperacaoView> {
  final ScrollController _scrollController = ScrollController();
  List<DemandaServicoPublico> _demandas = const [];
  List<PastaSocial> _pastas = const [];
  PrestadorServicoPublico? _meuCadastro;

  @override
  void initState() {
    super.initState();
    ServicosPublicosService.versaoAtualizacao.addListener(_carregar);
    _carregar();
  }

  @override
  void dispose() {
    ServicosPublicosService.versaoAtualizacao.removeListener(_carregar);
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _carregar() async {
    final cpf = context.read<AuthProvider>().contaAtual?.cpf ?? '';
    final res = await Future.wait([
      ServicosPublicosService.listarDemandas(
        servicoPublicoId: widget.servico.id,
      ),
      PastasSociaisService.listarTodas(),
      ServicosPublicosService.obterPrestadorDoUsuario(
        servicoPublicoId: widget.servico.id,
        cpf: cpf,
      ),
    ]);
    if (!mounted) return;
    setState(() {
      _demandas = res[0] as List<DemandaServicoPublico>;
      _pastas = res[1] as List<PastaSocial>;
      _meuCadastro = res[2] as PrestadorServicoPublico?;
    });
  }

  Future<void> _criarDemanda(AppTheme theme) async {
    final tituloCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final localCtrl = TextEditingController();

    String? erroDialog;
    final confirmou = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDialog) => DialogPadraoNous(
          theme: theme,
          maxWidth: 460,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Solicitar em ${widget.servico.titulo}',
                textAlign: TextAlign.center,
                style: theme.getTextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: theme.textColor,
                ),
              ),
              const SizedBox(height: 12),
              ThemedTextField(
                theme: theme,
                controller: tituloCtrl,
                label: 'O que você precisa?',
                obrigatorio: true,
              ),
              const SizedBox(height: 10),
              ThemedTextField(
                theme: theme,
                controller: descCtrl,
                label: 'Detalhes do pedido ou atendimento',
                linhas: 3,
                obrigatorio: true,
              ),
              const SizedBox(height: 10),
              ThemedTextField(
                theme: theme,
                controller: localCtrl,
                label: 'Bairro / Local (opcional)',
              ),
              if (erroDialog != null) ...[
                const SizedBox(height: 8),
                Text(
                  erroDialog!,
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
                    onPressed: () => Navigator.of(ctx).pop(false),
                    child: Text(
                      'Cancelar',
                      style: theme.getTextStyle(
                        color: theme.secondaryTextColor,
                      ),
                    ),
                  ),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      backgroundColor: theme.buttonColor,
                      foregroundColor: theme.buttonTextColor,
                      side: BorderSide(color: theme.borderColor),
                    ),
                    onPressed: () {
                      if (tituloCtrl.text.trim().isEmpty ||
                          descCtrl.text.trim().isEmpty) {
                        setStateDialog(() {
                          erroDialog =
                              'Preencha o título e os detalhes da solicitação.';
                        });
                        return;
                      }
                      Navigator.of(ctx).pop(true);
                    },
                    child: Text(
                      'Publicar Solicitação',
                      style: theme.getTextStyle(color: theme.buttonTextColor),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    if (confirmou == true &&
        tituloCtrl.text.trim().isNotEmpty &&
        descCtrl.text.trim().isNotEmpty &&
        mounted) {
      final usuario = context.read<AuthProvider>().contaAtual;
      final agora = DateTime.now();
      await ServicosPublicosService.salvarDemanda(
        DemandaServicoPublico(
          id: 'dem_${agora.microsecondsSinceEpoch}',
          servicoPublicoId: widget.servico.id,
          titulo: tituloCtrl.text.trim(),
          descricao: descCtrl.text.trim(),
          localResumo: localCtrl.text.trim(),
          solicitanteCpf:
              ValidadoresDocumentosBr.normalizarCpf(usuario?.cpf ?? ''),
          solicitanteNome: usuario?.nomeExibicao ?? 'Cidadão Nous',
          criadaEm: agora,
          atualizadaEm: agora,
        ),
      );
    }
    tituloCtrl.dispose();
    descCtrl.dispose();
    localCtrl.dispose();
  }

  Future<void> _habilitarPrestador(AppTheme theme) async {
    final usuario = context.read<AuthProvider>().contaAtual;
    await DialogHabilitarPrestador.mostrar(
      context,
      theme: theme,
      servico: widget.servico,
      cpfUsuario: usuario?.cpf ?? '',
      nomeUsuario: usuario?.nomeExibicao ?? 'Cidadão Nous',
      pastasDisponiveis: _pastas,
      existente: _meuCadastro,
    );
  }

  Future<void> _assumirDemanda(DemandaServicoPublico d) async {
    final u = context.read<AuthProvider>().contaAtual;
    await ServicosPublicosService.salvarDemanda(
      d.copyWith(
        prestadorCpf: ValidadoresDocumentosBr.normalizarCpf(u?.cpf ?? ''),
        prestadorNome: u?.nomeExibicao ?? 'Prestador Nous',
        perfilProfissionalId: _meuCadastro?.perfilProfissionalId ?? '',
        status: StatusDemandaServico.emAtendimento,
        atualizadaEm: DateTime.now(),
      ),
    );
  }

  Future<void> _concluirDemanda(DemandaServicoPublico d) async {
    final u = context.read<AuthProvider>().contaAtual;
    await ServicosPublicosService.salvarDemanda(
      d.copyWith(
        status: StatusDemandaServico.concluida,
        resumoConclusao: 'Atendimento concluído em ${FormatadoresBr.data(DateTime.now())}.',
        atualizadaEm: DateTime.now(),
      ),
    );
    await AtuacaoCargosService.registrarAtuacao(
      cpfProfissional: u?.cpf ?? '',
      nomeProfissional: u?.nomeExibicao ?? 'Prestador Nous',
      perfilProfissionalId: _meuCadastro?.perfilProfissionalId ?? '',
      perfilProfissionalNome: _meuCadastro?.perfilProfissionalNome ?? '',
      cargoTitulo: _meuCadastro?.cargo ?? widget.servico.rotuloPrestador,
      areaServicoId: widget.servico.id,
      areaServicoTitulo: widget.servico.titulo,
      tipo: TipoAtuacaoCargo.servicoPrestado,
      resumoPublico: 'Atendimento concluído: "${d.titulo}".',
      referenciaEntidadeId: d.id,
    );
  }

  @override
  Widget build(BuildContext context) {
    final papel = widget.modoPrestador
        ? widget.servico.rotuloPrestador
        : widget.servico.rotuloSolicitante;

    return ValueListenableBuilder<AppTheme>(
      valueListenable: ThemeController.currentTheme,
      builder: (context, theme, _) {
        final cpfLogado = ValidadoresDocumentosBr.normalizarCpf(
          context.watch<AuthProvider>().contaAtual?.cpf ?? '',
        );

        return Scaffold(
          backgroundColor: theme.backgroundColor,
          appBar: CustomAppBar(
            title: '$papel • ${widget.servico.titulo}',
            showBackButton: true,
          ),
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 780),
                child: Scrollbar(
                  controller: _scrollController,
                  child: ListView(
                    controller: _scrollController,
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                    children: [
                      if (widget.modoPrestador)
                        CardHoverNous(
                          theme: theme,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _meuCadastro == null
                                    ? 'Habilite-se como ${widget.servico.rotuloPrestador}'
                                    : 'Atuando como ${_meuCadastro!.cargo} (${_meuCadastro!.rotuloVinculo})',
                                style: theme.getTextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.bold,
                                  color: theme.textColor,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                _meuCadastro == null
                                    ? 'Vincule seu Perfil Profissional e apresente seus documentos para atender demandas e registrar sua atuação na Timeline de Cargos.'
                                    : 'Registro: ${_meuCadastro!.numeroRegistroOficial}',
                                style: theme.getTextStyle(
                                  fontSize: 12,
                                  color: theme.secondaryTextColor,
                                ),
                              ),
                              const SizedBox(height: 10),
                              ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: theme.buttonColor,
                                  foregroundColor: theme.buttonTextColor,
                                ),
                                onPressed: () => _habilitarPrestador(theme),
                                icon: const Icon(Icons.badge_outlined, size: 16),
                                label: Text(
                                  _meuCadastro == null
                                      ? 'Habilitar Cadastro'
                                      : 'Editar Cadastro / Contrato',
                                  style: theme.getTextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.bold,
                                    color: theme.buttonTextColor,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: theme.buttonColor,
                            foregroundColor: theme.buttonTextColor,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                          onPressed: () => _criarDemanda(theme),
                          icon: const Icon(Icons.add, size: 18),
                          label: Text(
                            'Nova Solicitação de ${widget.servico.titulo}',
                            style: theme.getTextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.bold,
                              color: theme.buttonTextColor,
                            ),
                          ),
                        ),
                      const SizedBox(height: 16),
                      Text(
                        widget.modoPrestador
                            ? 'Demandas da Comunidade (${_demandas.length})'
                            : 'Solicitações Ativas (${_demandas.length})',
                        style: theme.getTextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.bold,
                          color: theme.textColor,
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (_demandas.isEmpty)
                        EstadoVazioContainer(
                          theme: theme,
                          mensagem:
                              'Nenhuma solicitação registrada em ${widget.servico.titulo} ainda.',
                        )
                      else
                        ..._demandas.map((d) {
                          final souPrestadorDesta = cpfLogado.isNotEmpty &&
                              ValidadoresDocumentosBr.normalizarCpf(
                                    d.prestadorCpf,
                                  ) ==
                                  cpfLogado;
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: CardHoverNous(
                              theme: theme,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          d.titulo,
                                          style: theme.getTextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.bold,
                                            color: theme.textColor,
                                          ),
                                        ),
                                      ),
                                      Text(
                                        d.rotuloStatus,
                                        style: theme.getTextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w600,
                                          color: theme.secondaryTextColor,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    d.descricao,
                                    style: theme.getTextStyle(
                                      fontSize: 12.5,
                                      color: theme.textColor,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Solicitado por ${d.solicitanteNome} em ${FormatadoresBr.data(d.criadaEm)}${d.localResumo.isNotEmpty ? ' • ${d.localResumo}' : ''}',
                                    style: theme.getTextStyle(
                                      fontSize: 11.5,
                                      color: theme.secondaryTextColor,
                                    ),
                                  ),
                                  if (widget.modoPrestador &&
                                      _meuCadastro != null &&
                                      d.status == StatusDemandaServico.aberta) ...[
                                    const SizedBox(height: 8),
                                    OutlinedButton(
                                      style: OutlinedButton.styleFrom(
                                        backgroundColor: theme.buttonColor,
                                        foregroundColor: theme.buttonTextColor,
                                      ),
                                      onPressed: () => _assumirDemanda(d),
                                      child: Text(
                                        'Assumir Atendimento',
                                        style: theme.getTextStyle(
                                          fontSize: 12,
                                          color: theme.buttonTextColor,
                                        ),
                                      ),
                                    ),
                                  ],
                                  if (widget.modoPrestador &&
                                      souPrestadorDesta &&
                                      d.status ==
                                          StatusDemandaServico.emAtendimento) ...[
                                    const SizedBox(height: 8),
                                    OutlinedButton(
                                      style: OutlinedButton.styleFrom(
                                        backgroundColor: theme.buttonColor,
                                        foregroundColor: theme.buttonTextColor,
                                      ),
                                      onPressed: () => _concluirDemanda(d),
                                      child: Text(
                                        'Concluir e Registrar no Cargo',
                                        style: theme.getTextStyle(
                                          fontSize: 12,
                                          color: theme.buttonTextColor,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          );
                        }),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
