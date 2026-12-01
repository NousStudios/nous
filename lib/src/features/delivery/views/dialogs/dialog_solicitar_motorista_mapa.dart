import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/themed_text_field.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/delivery/models/configuracao_motorista.dart';
import 'package:nous/src/features/delivery/models/corrida_frete.dart';
import 'package:nous/src/features/delivery/models/veiculo_motorista.dart';
import 'package:nous/src/features/delivery/services/delivery_service.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/services/rede_local/cliente_rede_local.dart';
import 'package:nous/src/features/pdv/views/widgets/estado_vazio_container.dart';

/// Modal para o usuário comum (ou loja) solicitar um carro, moto ou delivery
/// a partir de uma rota ou endereço.
class DialogSolicitarMotoristaMapa extends StatefulWidget {
  final AppTheme theme;
  final String titulo;
  final TipoCorridaFrete tipoCorrida;
  final TipoVeiculo? modalidadePreferida;
  final String origemLabel;
  final String destinoLabel;
  final LatLng? origemCoord;
  final LatLng? destinoCoord;
  final double distanciaKm;
  final int duracaoMinutos;
  final String lojaSolicitanteId;
  final String lojaSolicitanteNome;
  final String pedidoId;

  const DialogSolicitarMotoristaMapa({
    super.key,
    required this.theme,
    required this.titulo,
    required this.tipoCorrida,
    this.modalidadePreferida,
    required this.origemLabel,
    required this.destinoLabel,
    this.origemCoord,
    this.destinoCoord,
    this.distanciaKm = 0.0,
    this.duracaoMinutos = 0,
    this.lojaSolicitanteId = '',
    this.lojaSolicitanteNome = '',
    this.pedidoId = '',
  });

  static Future<CorridaFrete?> mostrar(
    BuildContext context, {
    required AppTheme theme,
    required String titulo,
    required TipoCorridaFrete tipoCorrida,
    TipoVeiculo? modalidadePreferida,
    required String origemLabel,
    required String destinoLabel,
    LatLng? origemCoord,
    LatLng? destinoCoord,
    double distanciaKm = 0.0,
    int duracaoMinutos = 0,
    String lojaSolicitanteId = '',
    String lojaSolicitanteNome = '',
    String pedidoId = '',
  }) {
    return showDialog<CorridaFrete>(
      context: context,
      builder: (_) => DialogSolicitarMotoristaMapa(
        theme: theme,
        titulo: titulo,
        tipoCorrida: tipoCorrida,
        modalidadePreferida: modalidadePreferida,
        origemLabel: origemLabel,
        destinoLabel: destinoLabel,
        origemCoord: origemCoord,
        destinoCoord: destinoCoord,
        distanciaKm: distanciaKm,
        duracaoMinutos: duracaoMinutos,
        lojaSolicitanteId: lojaSolicitanteId,
        lojaSolicitanteNome: lojaSolicitanteNome,
        pedidoId: pedidoId,
      ),
    );
  }

  @override
  State<DialogSolicitarMotoristaMapa> createState() =>
      _DialogSolicitarMotoristaMapaState();
}

class _DialogSolicitarMotoristaMapaState
    extends State<DialogSolicitarMotoristaMapa> {
  late final TextEditingController _valorCtrl;
  late final TextEditingController _obsCtrl;
  bool _precisaBag = false;
  bool _precisaCapaceteExtra = false;
  bool _enviando = false;

  @override
  void initState() {
    super.initState();
    _precisaBag = widget.tipoCorrida != TipoCorridaFrete.viagemPassageiro;
    _precisaCapaceteExtra =
        widget.tipoCorrida == TipoCorridaFrete.viagemPassageiro &&
            widget.modalidadePreferida == TipoVeiculo.moto;
    final sugestao = (widget.distanciaKm * 2.5).clamp(8.0, 250.0);
    _valorCtrl = TextEditingController(
      text: sugestao.toStringAsFixed(2).replaceAll('.', ','),
    );
    _obsCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _valorCtrl.dispose();
    _obsCtrl.dispose();
    super.dispose();
  }

  List<Loja> _motoristasCompativeis(PdvProvider pdv) {
    final todas = <Loja>[
      ...pdv.lojas,
      if (ClienteRedeLocal().lojaSincronizada != null)
        ClienteRedeLocal().lojaSincronizada!,
      ...DeliveryService.motoristasOnlineGpsNotifier.value.entries.map((e) {
        final m = e.value;
        return Loja(
          id: m.lojaId,
          cpfDonoOriginal: e.key,
          nome: m.nome,
          cnpj: '',
          telefone: '',
          endereco: '',
          numero: '',
          email: '',
          categorias: 'Fretes e Viagens',
          tags: '',
          configuracaoMotorista: ConfiguracaoMotorista(
            online: m.online,
            temBag: m.temBag,
            temCapaceteExtra: m.temCapaceteExtra,
            valorPorKm: m.valorPorKm,
            valorMinimoCorrida: m.valorMinimoCorrida,
            veiculoAtivoId: 'rede_${e.key}',
            veiculos: [
              VeiculoMotorista(
                id: 'rede_${e.key}',
                tipo: m.tipoVeiculo,
                modelo: m.veiculoResumo.isNotEmpty
                    ? m.veiculoResumo
                    : m.tipoVeiculo.rotulo,
              ),
            ],
          ),
        );
      }),
    ];
    final vistos = <String>{};
    return todas.where((l) {
      if (l.id.isEmpty || !vistos.add(l.id)) return false;
      if (!l.ehFretesEViagens) return false;
      final cfg = l.configuracaoMotorista;
      if (cfg == null || !cfg.online) return false;
      if (widget.modalidadePreferida != null &&
          cfg.veiculoAtivo?.tipo != widget.modalidadePreferida) {
        return false;
      }
      if (_precisaBag && !cfg.temBag) return false;
      if (_precisaCapaceteExtra && !cfg.temCapaceteExtra) return false;
      return true;
    }).toList();
  }

  double _estimarParaMotorista(Loja motorista) {
    final cfg = motorista.configuracaoMotorista;
    if (cfg == null) return 0.0;
    var calc = widget.distanciaKm * cfg.valorPorKm;
    if (calc < cfg.valorMinimoCorrida) calc = cfg.valorMinimoCorrida;

    final destLower = widget.destinoLabel.toLowerCase();
    for (final cond in cfg.taxasCondominios) {
      final nome = cond.nomeCondominio.trim().toLowerCase();
      if (nome.isNotEmpty && destLower.contains(nome)) {
        calc += cond.valor;
      }
    }
    return calc;
  }

  Future<void> _enviarSolicitacao({Loja? motoristaDirecionado}) async {
    if (_enviando) return;
    setState(() => _enviando = true);

    final auth = context.read<AuthProvider>();
    final agora = DateTime.now().toUtc();
    final valorDigitado = double.tryParse(
          _valorCtrl.text.trim().replaceAll(',', '.'),
        ) ??
        0.0;
    final valorMotorista = motoristaDirecionado != null
        ? _estimarParaMotorista(motoristaDirecionado)
        : 0.0;
    final valorFinal = valorMotorista > 0 ? valorMotorista : valorDigitado;

    final corrida = CorridaFrete(
      id: 'corr_${agora.millisecondsSinceEpoch}',
      codigoExibicao: '#${agora.millisecondsSinceEpoch % 10000}',
      tipo: widget.tipoCorrida,
      status: StatusCorridaFrete.aguardando,
      modalidadeSolicitada: widget.modalidadePreferida,
      precisaBag: _precisaBag,
      precisaCapaceteExtra: _precisaCapaceteExtra,
      solicitanteCpf: auth.cpf,
      solicitanteNome: auth.contaAtual?.nome ?? 'Usuário Nous',
      solicitanteTelefone: '',
      lojaSolicitanteId: widget.lojaSolicitanteId,
      lojaSolicitanteNome: widget.lojaSolicitanteNome,
      pedidoId: widget.pedidoId,
      motoristaLojaId: motoristaDirecionado?.id ?? '',
      motoristaCpf: motoristaDirecionado?.cpfDonoOriginal ?? '',
      motoristaNome: motoristaDirecionado?.nome ?? '',
      origemEndereco: widget.origemLabel,
      origemLat: widget.origemCoord?.latitude,
      origemLng: widget.origemCoord?.longitude,
      destinoEndereco: widget.destinoLabel,
      destinoLat: widget.destinoCoord?.latitude,
      destinoLng: widget.destinoCoord?.longitude,
      distanciaKm: widget.distanciaKm,
      duracaoMinutos: widget.duracaoMinutos,
      valorProposto: valorFinal,
      observacoes: _obsCtrl.text.trim(),
      criadaEm: agora,
      atualizadaEm: agora,
    );

    final criada = await DeliveryService.criarSolicitacao(corrida);
    if (!mounted) return;
    Navigator.of(context).pop(criada);
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final pdv = context.watch<PdvProvider>();
    final motoristas = _motoristasCompativeis(pdv);

    return Dialog(
      backgroundColor: theme.cardBackgroundColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: theme.borderColor),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 440,
          maxHeight: MediaQuery.sizeOf(context).height * 0.90,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.titulo,
                textAlign: TextAlign.center,
                style: theme.getTextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: theme.textColor,
                ),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: theme.backgroundColor.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: theme.borderColor.withValues(alpha: 0.6),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Origem: ${widget.origemLabel}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.getTextStyle(
                        fontSize: 12,
                        color: theme.textColor,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Destino: ${widget.destinoLabel}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.getTextStyle(
                        fontSize: 12,
                        color: theme.textColor,
                      ),
                    ),
                    if (widget.distanciaKm > 0) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Distância estimada: ${widget.distanciaKm.toStringAsFixed(1)} km (${widget.duracaoMinutos} min)',
                        style: theme.getTextStyle(
                          fontSize: 11,
                          color: theme.secondaryTextColor,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
              ThemedTextField(
                theme: theme,
                controller: _valorCtrl,
                label: 'Valor proposto da rota (R\$)',
                tipoDeTeclado:
                    const TextInputType.numberWithOptions(decimal: true),
              ),
              const SizedBox(height: 10),
              ThemedTextField(
                theme: theme,
                controller: _obsCtrl,
                label: 'Observações / referência (opcional)',
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                children: [
                  FilterChip(
                    selected: _precisaBag,
                    onSelected: (v) => setState(() => _precisaBag = v),
                    label: Text(
                      'Com Bag',
                      style: theme.getTextStyle(fontSize: 11),
                    ),
                  ),
                  if (widget.modalidadePreferida == TipoVeiculo.moto ||
                      widget.tipoCorrida == TipoCorridaFrete.viagemPassageiro)
                    FilterChip(
                      selected: _precisaCapaceteExtra,
                      onSelected: (v) =>
                          setState(() => _precisaCapaceteExtra = v),
                      label: Text(
                        'Capacete Extra',
                        style: theme.getTextStyle(fontSize: 11),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                'Motoristas Online (${motoristas.length})',
                style: theme.getTextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: theme.textColor,
                ),
              ),
              const SizedBox(height: 8),
              if (motoristas.isEmpty)
                EstadoVazioContainer(
                  theme: theme,
                  mensagem:
                      'Nenhum motorista online compatível agora. Você pode publicar na fila aberta.',
                )
              else
                ...motoristas.map((m) {
                  final cfg = m.configuracaoMotorista!;
                  final est = _estimarParaMotorista(m);
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: theme.backgroundColor.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: theme.borderColor),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          cfg.veiculoAtivo?.tipo.icone ??
                              Icons.two_wheeler_rounded,
                          color: theme.textColor,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                m.nome,
                                style: theme.getTextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: theme.textColor,
                                ),
                              ),
                              Text(
                                '${cfg.veiculoAtivo?.resumoExibicao ?? 'Veículo'} • R\$ ${cfg.valorPorKm.toStringAsFixed(2).replaceAll('.', ',')}/km',
                                style: theme.getTextStyle(
                                  fontSize: 11,
                                  color: theme.secondaryTextColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                        OutlinedButton(
                          onPressed: _enviando
                              ? null
                              : () => _enviarSolicitacao(
                                    motoristaDirecionado: m,
                                  ),
                          style: OutlinedButton.styleFrom(
                            backgroundColor: theme.buttonColor,
                            foregroundColor: theme.buttonTextColor,
                            side: BorderSide(color: theme.borderColor),
                          ),
                          child: Text(
                            est > 0
                                ? 'R\$ ${est.toStringAsFixed(2).replaceAll('.', ',')}'
                                : 'Chamar',
                            style: theme.getTextStyle(
                              fontSize: 12,
                              color: theme.buttonTextColor,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed:
                          _enviando ? null : () => Navigator.of(context).pop(),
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
                      onPressed: _enviando ? null : () => _enviarSolicitacao(),
                      style: OutlinedButton.styleFrom(
                        backgroundColor: theme.buttonColor,
                        foregroundColor: theme.buttonTextColor,
                        side: BorderSide(color: theme.borderColor),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      child: Text(
                        'Publicar Solicitação',
                        style: theme.getTextStyle(
                          color: theme.buttonTextColor,
                          fontWeight: FontWeight.bold,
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
