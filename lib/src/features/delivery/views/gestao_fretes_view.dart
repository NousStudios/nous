import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/themed_switch.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/busca/views/busca_mapa_view.dart';
import 'package:nous/src/features/delivery/models/configuracao_motorista.dart';
import 'package:nous/src/features/delivery/models/corrida_frete.dart';
import 'package:nous/src/features/delivery/models/veiculo_motorista.dart';
import 'package:nous/src/features/delivery/services/corridas_repositorio.dart';
import 'package:nous/src/features/delivery/services/delivery_service.dart';
import 'package:nous/src/features/delivery/views/dialogs/dialog_nova_rota_motorista.dart';
import 'package:nous/src/features/delivery/views/dialogs/dialog_registrar_rota.dart';
import 'package:nous/src/features/delivery/views/dialogs/dialogs_config_motorista.dart';
import 'package:nous/src/features/delivery/views/relatorios_fretes_view.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/views/widgets/estado_vazio_container.dart';

class GestaoFretesView extends StatefulWidget {
  final AppTheme theme;
  final String lojaId;
  final VoidCallback onMensagens;
  final VoidCallback? onClientes;
  final bool temNovasMensagens;
  final VoidCallback onRelatorios;
  final VoidCallback onFinanceiro;
  final VoidCallback onPerfilPublico;
  final VoidCallback onIrParaDados;

  const GestaoFretesView({
    super.key,
    required this.theme,
    required this.lojaId,
    required this.onMensagens,
    this.onClientes,
    required this.temNovasMensagens,
    required this.onRelatorios,
    required this.onFinanceiro,
    required this.onPerfilPublico,
    required this.onIrParaDados,
  });

  @override
  State<GestaoFretesView> createState() => _GestaoFretesViewState();
}

class _GestaoFretesViewState extends State<GestaoFretesView> {
  final ScrollController _barraTopoScroll = ScrollController();
  final ScrollController _configValoresScroll = ScrollController();
  List<CorridaFrete> _corridasAbertas = const [];
  CorridaFrete? _corridaAtiva;
  bool _carregandoCorridas = false;

  @override
  void initState() {
    super.initState();
    DeliveryService.atualizacoesCorridasNotifier.addListener(_carregarCorridas);
    DeliveryService.novaOfertaNotifier.addListener(_aoChegarNovaOferta);
    _carregarCorridas();
  }

  @override
  void dispose() {
    DeliveryService.atualizacoesCorridasNotifier
        .removeListener(_carregarCorridas);
    DeliveryService.novaOfertaNotifier.removeListener(_aoChegarNovaOferta);
    _barraTopoScroll.dispose();
    _configValoresScroll.dispose();
    super.dispose();
  }

  void _aoChegarNovaOferta() {
    final oferta = DeliveryService.novaOfertaNotifier.value;
    if (oferta == null || !mounted) return;
    final loja = context.read<PdvProvider>().buscarPorId(widget.lojaId);
    if (loja == null || !(loja.configuracaoMotorista?.online ?? false)) return;
    DeliveryService.novaOfertaNotifier.value = null;
    _abrirOfertaRota(oferta, loja);
  }

  Future<void> _abrirOfertaRota(CorridaFrete corrida, Loja? loja) async {
    if (loja == null) return;
    final resultado = await DialogNovaRotaMotorista.mostrar(
      context,
      theme: widget.theme,
      corrida: corrida,
    );
    if (resultado == null || !mounted) return;
    final auth = context.read<AuthProvider>();
    final cpf = auth.cpf;
    final nome = auth.contaAtual?.nome ?? loja.nome;

    if (resultado.acao == AcaoOfertaRota.aceitar) {
      await DeliveryService.aceitarCorrida(
        corrida: corrida,
        lojaMotorista: loja,
        motoristaCpf: cpf,
        motoristaNome: nome,
      );
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const BuscaMapaView()),
      );
    } else if (resultado.acao == AcaoOfertaRota.negociar &&
        resultado.valorNegociado != null) {
      await DeliveryService.proporNovoValor(
        corrida: corrida,
        novoValor: resultado.valorNegociado!,
        lojaMotorista: loja,
        motoristaCpf: cpf,
        motoristaNome: nome,
      );
    }
  }

  Future<void> _carregarCorridas() async {
    setState(() => _carregandoCorridas = true);
    DeliveryService.solicitarSincronizacaoCorridasRede();
    final abertas = await CorridasRepositorio.listarAbertas(limit: 20);
    final ativas = await CorridasRepositorio.listarPaginado(
      statusIn: const [
        StatusCorridaFrete.aceita,
        StatusCorridaFrete.coletando,
        StatusCorridaFrete.emRota,
      ],
      limit: 5,
    );
    if (!mounted) return;
    setState(() {
      _corridasAbertas = abertas;
      _corridaAtiva = ativas.firstOrNull;
      _carregandoCorridas = false;
    });
  }

  Future<void> _atualizarConfig(ConfiguracaoMotorista nova) async {
    await context
        .read<PdvProvider>()
        .atualizarConfiguracaoMotorista(widget.lojaId, nova);
  }

  bool _cnhVencida(String validade) {
    final limpa = validade.trim();
    if (limpa.isEmpty) return false;
    final partes = limpa.split('/');
    if (partes.length == 2) {
      final mes = int.tryParse(partes[0]);
      final ano = int.tryParse(partes[1]);
      if (mes != null && ano != null && mes >= 1 && mes <= 12) {
        final fimMes = DateTime(ano, mes + 1, 0, 23, 59, 59);
        return DateTime.now().isAfter(fimMes);
      }
    } else if (partes.length == 3) {
      final dia = int.tryParse(partes[0]);
      final mes = int.tryParse(partes[1]);
      final ano = int.tryParse(partes[2]);
      if (dia != null && mes != null && ano != null) {
        final data = DateTime(ano, mes, dia, 23, 59, 59);
        return DateTime.now().isAfter(data);
      }
    }
    return false;
  }

  Future<void> _alternarOnline(
    ConfiguracaoMotorista config,
    bool valor,
  ) async {
    if (valor && config.veiculosAtivos.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: widget.theme.cardBackgroundColor,
          content: Text(
            'Cadastre pelo menos um veículo na aba Dados antes de ficar online.',
            style: widget.theme.getTextStyle(color: widget.theme.dangerColor),
          ),
        ),
      );
      return;
    }
    final veiculo = config.veiculoAtivo;
    if (valor &&
        veiculo != null &&
        veiculo.tipo != TipoVeiculo.bicicleta) {
      if (config.cnhNumero.trim().isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: widget.theme.cardBackgroundColor,
            content: Text(
              'Informe o número da sua CNH na aba Dados para operar veículo motorizado.',
              style: widget.theme.getTextStyle(color: widget.theme.dangerColor),
            ),
          ),
        );
        return;
      }
      if (_cnhVencida(config.cnhValidade)) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: widget.theme.cardBackgroundColor,
            content: Text(
              'Sua CNH está vencida (${config.cnhValidade}). Atualize na aba Dados.',
              style: widget.theme.getTextStyle(color: widget.theme.dangerColor),
            ),
          ),
        );
        return;
      }
    }
    await _atualizarConfig(
      config.copyWith(
        online: valor,
        atualizadaEm: DateTime.now().toUtc(),
      ),
    );
    if (!mounted) return;
    final lojaAtual = context.read<PdvProvider>().buscarPorId(widget.lojaId);
    final auth = context.read<AuthProvider>();
    if (lojaAtual != null) {
      DeliveryService.transmitirStatusMotorista(
        cpf: auth.cpf,
        nome: auth.contaAtual?.nome ?? lojaAtual.nome,
        loja: lojaAtual,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final loja = context.watch<PdvProvider>().buscarPorId(widget.lojaId);
    final config =
        loja?.configuracaoMotorista ?? const ConfiguracaoMotorista();
    final veiculoAtivo = config.veiculoAtivo;
    final ehMoto = veiculoAtivo?.tipo == TipoVeiculo.moto;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _barraSuperiorAcoes(theme),
        const SizedBox(height: 16),
        _blocoDisponibilidade(theme, config),
        const SizedBox(height: 12),
        _blocoVeiculoAtivo(theme, config, veiculoAtivo),
        const SizedBox(height: 12),
        _blocoEquipamento(theme, config, ehMoto),
        const SizedBox(height: 16),
        _listaValoresPreferencias(theme, config),
        const SizedBox(height: 18),
        _blocoSolicitacoes(theme, loja),
      ],
    );
  }

  Widget _barraSuperiorAcoes(AppTheme theme) {
    final botoes = [
      (
        label: 'Rota atual',
        icone: Icons.route_rounded,
        badge: _corridaAtiva != null,
        onTap: () {
          if (_corridaAtiva == null) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                backgroundColor: theme.cardBackgroundColor,
                content: Text(
                  'Nenhuma rota ativa no momento.',
                  style: theme.getTextStyle(color: theme.textColor),
                ),
              ),
            );
            return;
          }
          Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const BuscaMapaView()),
          );
        },
      ),
      (
        label: 'Registrar Rota',
        icone: Icons.add_road_rounded,
        badge: false,
        onTap: () async {
          final loja = context.read<PdvProvider>().buscarPorId(widget.lojaId);
          if (loja == null) return;
          final registrada = await DialogRegistrarRota.mostrar(
            context,
            theme: theme,
            loja: loja,
          );
          if (registrada != null && mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                backgroundColor: theme.cardBackgroundColor,
                content: Text(
                  'Rota ${registrada.codigoExibicao} registrada em Relatórios e Financeiro!',
                  style: theme.getTextStyle(color: theme.textColor),
                ),
              ),
            );
          }
        },
      ),
      if (widget.onClientes != null)
        (
          label: 'Clientes',
          icone: Icons.people_outline_rounded,
          badge: false,
          onTap: widget.onClientes!,
        ),
      (
        label: 'Relatórios',
        icone: Icons.bar_chart_rounded,
        badge: false,
        onTap: () {
          final nome =
              context.read<PdvProvider>().buscarPorId(widget.lojaId)?.nome ??
                  'Fretes e Viagens';
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => RelatoriosFretesView(nomeLoja: nome),
            ),
          );
        },
      ),
      (
        label: 'Mensagens',
        icone: Icons.chat_bubble_outline_rounded,
        badge: widget.temNovasMensagens,
        onTap: widget.onMensagens,
      ),
      (
        label: 'Perfil',
        icone: Icons.public_rounded,
        badge: false,
        onTap: widget.onPerfilPublico,
      ),
      (
        label: 'Financeiro',
        icone: Icons.account_balance_wallet_outlined,
        badge: false,
        onTap: widget.onFinanceiro,
      ),
    ];

    return SizedBox(
      height: 58,
      child: ListView.separated(
        controller: _barraTopoScroll,
        scrollDirection: Axis.horizontal,
        itemCount: botoes.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final b = botoes[index];
          return InkWell(
            onTap: b.onTap,
            borderRadius: BorderRadius.circular(10),
            child: Container(
              constraints: const BoxConstraints(minWidth: 96),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: theme.cardBackgroundColor.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: theme.borderColor),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Icon(b.icone, size: 18, color: theme.textColor),
                      if (b.badge)
                        Positioned(
                          right: -4,
                          top: -4,
                          child: Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: theme.dangerColor,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(width: 8),
                  Text(
                    b.label,
                    style: theme.getTextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: theme.textColor,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _blocoDisponibilidade(AppTheme theme, ConfiguracaoMotorista config) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
      decoration: BoxDecoration(
        color: theme.cardBackgroundColor.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: config.online
              ? theme.textColor
              : theme.borderColor.withValues(alpha: 0.7),
          width: config.online ? 1.5 : 1,
        ),
      ),
      child: Column(
        children: [
          Text(
            'Disponibilidade',
            style: theme.getTextStyle(
              fontSize: 12,
              color: theme.secondaryTextColor,
            ),
          ),
          const SizedBox(height: 14),
          InkWell(
            onTap: () => _alternarOnline(config, !config.online),
            borderRadius: BorderRadius.circular(24),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
              decoration: BoxDecoration(
                color: config.online
                    ? theme.buttonColor
                    : theme.backgroundColor.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: theme.borderColor),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    config.online ? 'Você está Online' : 'Ficar Online',
                    style: theme.getTextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: config.online
                          ? theme.buttonTextColor
                          : theme.textColor,
                    ),
                  ),
                  const SizedBox(width: 12),
                  ThemedSwitch(
                    theme: theme,
                    value: config.online,
                    onChanged: (val) => _alternarOnline(config, val),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _blocoVeiculoAtivo(
    AppTheme theme,
    ConfiguracaoMotorista config,
    VeiculoMotorista? veiculoAtivo,
  ) {
    final veiculos = config.veiculosAtivos;
    return InkWell(
      onTap: () async {
        if (veiculos.isEmpty) {
          widget.onIrParaDados();
          return;
        }
        final escolhido = await DialogsConfigMotorista.selecionarVeiculoAtivo(
          context,
          theme: theme,
          veiculos: veiculos,
          ativoId: veiculoAtivo?.id ?? '',
        );
        if (escolhido != null) {
          await _atualizarConfig(
            config.copyWith(
              veiculoAtivoId: escolhido,
              atualizadaEm: DateTime.now().toUtc(),
            ),
          );
        }
      },
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: theme.cardBackgroundColor.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: theme.borderColor.withValues(alpha: 0.7)),
        ),
        child: Row(
          children: [
            Icon(
              veiculoAtivo?.tipo.icone ?? Icons.two_wheeler_rounded,
              size: 24,
              color: theme.textColor,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Veículo em uso',
                    style: theme.getTextStyle(
                      fontSize: 11,
                      color: theme.secondaryTextColor,
                    ),
                  ),
                  Text(
                    veiculoAtivo != null
                        ? veiculoAtivo.resumoExibicao
                        : 'Nenhum veículo cadastrado (toque para adicionar)',
                    style: theme.getTextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: theme.textColor,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              veiculos.length > 1
                  ? Icons.swap_horiz_rounded
                  : Icons.chevron_right_rounded,
              color: theme.secondaryTextColor,
            ),
          ],
        ),
      ),
    );
  }

  Widget _blocoEquipamento(
    AppTheme theme,
    ConfiguracaoMotorista config,
    bool ehMoto,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: theme.cardBackgroundColor.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.borderColor.withValues(alpha: 0.7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Equipamento',
            style: theme.getTextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: theme.secondaryTextColor,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Icon(
                Icons.backpack_outlined,
                size: 18,
                color: theme.textColor,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Estou com bag de entregas',
                  style: theme.getTextStyle(
                    fontSize: 13,
                    color: theme.textColor,
                  ),
                ),
              ),
              ThemedSwitch(
                theme: theme,
                value: config.temBag,
                onChanged: (val) => _atualizarConfig(
                  config.copyWith(
                    temBag: val,
                    atualizadaEm: DateTime.now().toUtc(),
                  ),
                ),
              ),
            ],
          ),
          if (ehMoto || config.temCapaceteExtra) ...[
            const SizedBox(height: 4),
            Row(
              children: [
                Icon(
                  Icons.sports_motorsports_outlined,
                  size: 18,
                  color: theme.textColor,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Carrego capacete extra (passageiros)',
                    style: theme.getTextStyle(
                      fontSize: 13,
                      color: theme.textColor,
                    ),
                  ),
                ),
                ThemedSwitch(
                  theme: theme,
                  value: config.temCapaceteExtra,
                  onChanged: (val) => _atualizarConfig(
                    config.copyWith(
                      temCapaceteExtra: val,
                      atualizadaEm: DateTime.now().toUtc(),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _listaValoresPreferencias(
    AppTheme theme,
    ConfiguracaoMotorista config,
  ) {
    final valorKmTexto = config.valorPorKm > 0
        ? 'R\$ ${config.valorPorKm.toStringAsFixed(2).replaceAll('.', ',')}'
        : 'Definir valor';
    final condTexto = config.taxasCondominios.isEmpty
        ? 'Nome dos condomínios...'
        : '${config.taxasCondominios.length} cadastrado(s)';
    final bairrosTexto = config.bairrosPreferenciais.isEmpty
        ? 'Definir bairros...'
        : config.bairrosPreferenciais.join(', ');

    final cards = [
      (
        titulo: 'R\$ por Km',
        valor: valorKmTexto,
        onTap: () async {
          final nova = await DialogsConfigMotorista.editarValorKm(
            context,
            theme: theme,
            atual: config,
          );
          if (nova != null) await _atualizarConfig(nova);
        },
      ),
      (
        titulo: 'Taxa para Condomínios',
        valor: condTexto,
        onTap: () async {
          final nova = await DialogsConfigMotorista.editarTaxasCondominios(
            context,
            theme: theme,
            atual: config,
          );
          if (nova != null) await _atualizarConfig(nova);
        },
      ),
      (
        titulo: 'Bairros Preferenciais',
        valor: bairrosTexto,
        onTap: () async {
          final nova = await DialogsConfigMotorista.editarBairrosPreferenciais(
            context,
            theme: theme,
            atual: config,
          );
          if (nova != null) await _atualizarConfig(nova);
        },
      ),
    ];

    return SizedBox(
      height: 76,
      child: ListView.separated(
        controller: _configValoresScroll,
        scrollDirection: Axis.horizontal,
        itemCount: cards.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          final c = cards[index];
          return InkWell(
            onTap: c.onTap,
            borderRadius: BorderRadius.circular(10),
            child: Container(
              width: 175,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: theme.cardBackgroundColor.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: theme.borderColor),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    c.titulo,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.getTextStyle(
                      fontSize: 11,
                      color: theme.secondaryTextColor,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    c.valor,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.getTextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: theme.textColor,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _blocoSolicitacoes(AppTheme theme, Loja? loja) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.cardBackgroundColor.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.borderColor.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Solicitações de Rota (${_corridasAbertas.length})',
                style: theme.getTextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: theme.textColor,
                ),
              ),
              IconButton(
                tooltip: 'Atualizar',
                onPressed: _carregarCorridas,
                icon: Icon(
                  Icons.refresh_rounded,
                  size: 18,
                  color: theme.secondaryTextColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (_carregandoCorridas)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: CircularProgressIndicator(),
              ),
            )
          else if (_corridasAbertas.isEmpty)
            EstadoVazioContainer(
              theme: theme,
              mensagem: (loja?.configuracaoMotorista?.online ?? false)
                  ? 'Aguardando novas solicitações de frete ou viagem...'
                  : 'Fique online para começar a receber solicitações.',
            )
          else
            ...() {
              final bairrosPref = (loja?.configuracaoMotorista
                          ?.bairrosPreferenciais ??
                      const <String>[])
                  .map((b) => b.trim().toLowerCase())
                  .where((b) => b.isNotEmpty)
                  .toList();
              bool ehPreferencial(CorridaFrete c) {
                if (bairrosPref.isEmpty) return false;
                final texto =
                    '${c.origemEndereco} ${c.origemBairro} ${c.destinoEndereco} ${c.destinoBairro}'
                        .toLowerCase();
                return bairrosPref.any(texto.contains);
              }

              final ordenadas = List<CorridaFrete>.from(_corridasAbertas)
                ..sort((a, b) {
                  final pa = ehPreferencial(a) ? 0 : 1;
                  final pb = ehPreferencial(b) ? 0 : 1;
                  return pa.compareTo(pb);
                });

              return ordenadas.map((corrida) {
                final pref = ehPreferencial(corrida);
                return InkWell(
                  onTap: () => _abrirOfertaRota(corrida, loja),
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: theme.backgroundColor.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: pref ? theme.textColor : theme.borderColor,
                        width: pref ? 1.3 : 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.local_shipping_outlined,
                          color: theme.textColor,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      '${corrida.codigoExibicao.isNotEmpty ? corrida.codigoExibicao : 'Nova Rota'} • ${corrida.distanciaKm.toStringAsFixed(1)} km',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.getTextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: theme.textColor,
                                      ),
                                    ),
                                  ),
                                  if (pref) ...[
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: theme.buttonColor,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        'Preferencial',
                                        style: theme.getTextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                          color: theme.buttonTextColor,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              Text(
                                '${corrida.origemEndereco} → ${corrida.destinoEndereco}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.getTextStyle(
                                  fontSize: 11,
                                  color: theme.secondaryTextColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          'R\$ ${corrida.valorEfetivo.toStringAsFixed(2).replaceAll('.', ',')}',
                          style: theme.getTextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: theme.textColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList();
            }(),
        ],
      ),
    );
  }
}
