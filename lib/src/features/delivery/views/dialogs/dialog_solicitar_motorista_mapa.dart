import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/themed_text_field.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/delivery/models/configuracao_motorista.dart';
import 'package:nous/src/features/delivery/models/corrida_frete.dart';
import 'package:nous/src/features/delivery/models/veiculo_motorista.dart';
import 'package:nous/src/features/delivery/services/calculo_tarifa_frete_helper.dart';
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
  late final TextEditingController _itemDescCtrl;
  bool _ehPassageiros = true;
  int _qtdPassageiros = 1;
  String _porteItem = 'Pequeno';
  bool _itemFragil = false;
  bool _precisaBag = false;
  bool _precisaCapaceteExtra = false;
  bool _enviando = false;
  double _mediaKmSugerida = CalculoTarifaFreteHelper.valorPorKmFallback;

  @override
  void initState() {
    super.initState();
    _ehPassageiros = widget.tipoCorrida == TipoCorridaFrete.viagemPassageiro;
    _precisaBag = !_ehPassageiros;
    _precisaCapaceteExtra =
        _ehPassageiros && widget.modalidadePreferida == TipoVeiculo.moto;
    final pdv = context.read<PdvProvider>();
    _mediaKmSugerida = CalculoTarifaFreteHelper.calcularMediaValorPorKm(
      _todosPerfisDisponiveis(pdv),
      modalidade: widget.modalidadePreferida,
    );
    final resumoInicial = CalculoTarifaFreteHelper.calcularTarifa(
      distanciaViagemKm: widget.distanciaKm,
      valorPorKm: _mediaKmSugerida,
      valorMinimo: 8.0,
    );
    _valorCtrl = TextEditingController(
      text: resumoInicial.valorTotalCliente
          .toStringAsFixed(2)
          .replaceAll('.', ','),
    );
    _obsCtrl = TextEditingController();
    _itemDescCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _valorCtrl.dispose();
    _obsCtrl.dispose();
    _itemDescCtrl.dispose();
    super.dispose();
  }

  List<Loja> _todosPerfisDisponiveis(PdvProvider pdv) {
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
          latitude: m.coord?.latitude,
          longitude: m.coord?.longitude,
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
    return todas.where((l) => l.id.isNotEmpty && vistos.add(l.id)).toList();
  }

  List<Loja> _motoristasCompativeis(PdvProvider pdv) {
    return _todosPerfisDisponiveis(pdv).where((l) {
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

  double _distanciaDeslocamentoParaMotorista(Loja motorista) {
    final origem = widget.origemCoord;
    if (origem == null) return 0.0;
    final cpfNorm = motorista.cpfDonoOriginal.replaceAll(RegExp(r'\D'), '');
    final coordGps =
        DeliveryService.motoristasOnlineGpsNotifier.value[cpfNorm]?.coord;
    final coordLoja =
        (motorista.latitude != null && motorista.longitude != null)
            ? LatLng(motorista.latitude!, motorista.longitude!)
            : null;
    final coordMotorista = coordGps ?? coordLoja;
    if (coordMotorista == null) return 0.0;
    return CalculoTarifaFreteHelper.calcularDistanciaKm(coordMotorista, origem);
  }

  ResumoTarifaFrete _calcularResumoParaMotorista(Loja motorista) {
    final cfg = motorista.configuracaoMotorista;
    if (cfg == null) {
      return const ResumoTarifaFrete(
        distanciaDeslocamentoKm: 0.0,
        distanciaViagemKm: 0.0,
        valorMotoristaLiquido: 0.0,
        taxaPlataformaValor: 0.0,
        valorTotalCliente: 0.0,
      );
    }
    var taxasCond = 0.0;
    final destLower = widget.destinoLabel.toLowerCase();
    for (final cond in cfg.taxasCondominios) {
      final nome = cond.nomeCondominio.trim().toLowerCase();
      if (nome.isNotEmpty && destLower.contains(nome)) {
        taxasCond += cond.valor;
      }
    }
    final deslocKm = _distanciaDeslocamentoParaMotorista(motorista);
    return CalculoTarifaFreteHelper.calcularTarifa(
      distanciaViagemKm: widget.distanciaKm,
      distanciaDeslocamentoKm: deslocKm,
      valorPorKm: cfg.valorPorKm > 0 ? cfg.valorPorKm : _mediaKmSugerida,
      valorMinimo: cfg.valorMinimoCorrida,
      taxasExtras: taxasCond,
    );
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
    final resumo = motoristaDirecionado != null
        ? _calcularResumoParaMotorista(motoristaDirecionado)
        : CalculoTarifaFreteHelper.decomporValorTotal(
            valorTotalCliente: valorDigitado,
            distanciaViagemKm: widget.distanciaKm,
          );
    final valorFinal =
        resumo.valorTotalCliente > 0 ? resumo.valorTotalCliente : valorDigitado;

    final corrida = CorridaFrete(
      id: 'corr_${agora.millisecondsSinceEpoch}',
      codigoExibicao: '#${agora.millisecondsSinceEpoch % 10000}',
      tipo: _ehPassageiros
          ? TipoCorridaFrete.viagemPassageiro
          : TipoCorridaFrete.freteAvulso,
      status: StatusCorridaFrete.aguardando,
      modalidadeSolicitada: widget.modalidadePreferida,
      precisaBag: _precisaBag,
      precisaCapaceteExtra: _precisaCapaceteExtra,
      ehTransportePassageiros: _ehPassageiros,
      quantidadePassageiros: _ehPassageiros ? _qtdPassageiros : 0,
      descricaoItemTransportado:
          _ehPassageiros ? '' : _itemDescCtrl.text.trim(),
      porteItem: _ehPassageiros ? '' : _porteItem,
      itemFragil: _ehPassageiros ? false : _itemFragil,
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
      distanciaDeslocamentoKm: resumo.distanciaDeslocamentoKm,
      duracaoMinutos: widget.duracaoMinutos,
      valorProposto: valorFinal,
      taxaPlataformaPercentual: resumo.taxaPlataformaPercentual,
      taxaPlataformaValor: resumo.taxaPlataformaValor,
      valorMotoristaLiquido: resumo.valorMotoristaLiquido,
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
              Text(
                'O que será transportado?',
                style: theme.getTextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: theme.secondaryTextColor,
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: _botaoSegmentado(
                      theme,
                      icone: Icons.person_rounded,
                      label: 'Passageiros',
                      ativo: _ehPassageiros,
                      onTap: () => setState(() {
                        _ehPassageiros = true;
                        _precisaBag = false;
                        _precisaCapaceteExtra =
                            widget.modalidadePreferida == TipoVeiculo.moto;
                      }),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _botaoSegmentado(
                      theme,
                      icone: Icons.inventory_2_outlined,
                      label: 'Itens / Frete',
                      ativo: !_ehPassageiros,
                      onTap: () => setState(() {
                        _ehPassageiros = false;
                        _precisaBag = true;
                        _precisaCapaceteExtra = false;
                      }),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (_ehPassageiros) ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: theme.backgroundColor.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: theme.borderColor.withValues(alpha: 0.6),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.groups_rounded,
                        size: 18,
                        color: theme.textColor,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Passageiros',
                          style: theme.getTextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: theme.textColor,
                          ),
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        onPressed: _qtdPassageiros > 1
                            ? () => setState(() => _qtdPassageiros--)
                            : null,
                        icon: Icon(
                          Icons.remove_circle_outline_rounded,
                          size: 20,
                          color: _qtdPassageiros > 1
                              ? theme.textColor
                              : theme.secondaryTextColor,
                        ),
                      ),
                      Text(
                        '$_qtdPassageiros',
                        style: theme.getTextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: theme.textColor,
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        onPressed: _qtdPassageiros <
                                (widget.modalidadePreferida == TipoVeiculo.moto
                                    ? 2
                                    : 6)
                            ? () => setState(() => _qtdPassageiros++)
                            : null,
                        icon: Icon(
                          Icons.add_circle_outline_rounded,
                          size: 20,
                          color: theme.textColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ] else ...[
                ThemedTextField(
                  theme: theme,
                  controller: _itemDescCtrl,
                  label: 'O que será transportado?',
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    for (final porte in const ['Pequeno', 'Médio', 'Grande'])
                      Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(
                            right: porte == 'Grande' ? 0 : 6,
                          ),
                          child: ChoiceChip(
                            selected: _porteItem == porte,
                            onSelected: (_) =>
                                setState(() => _porteItem = porte),
                            label: Center(
                              child: Text(
                                porte,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.getTextStyle(fontSize: 11),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 10),
              ThemedTextField(
                theme: theme,
                controller: _valorCtrl,
                label: 'Valor total proposto (R\$)',
                tipoDeTeclado:
                    const TextInputType.numberWithOptions(decimal: true),
              ),
              const SizedBox(height: 6),
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: _valorCtrl,
                builder: (_, _, _) {
                  final val = double.tryParse(
                        _valorCtrl.text.trim().replaceAll(',', '.'),
                      ) ??
                      0.0;
                  final dec = CalculoTarifaFreteHelper.decomporValorTotal(
                    valorTotalCliente: val,
                    distanciaViagemKm: widget.distanciaKm,
                  );
                  return Text(
                    'Média da categoria: R\$ ${_mediaKmSugerida.toStringAsFixed(2).replaceAll('.', ',')}/km • Motorista: R\$ ${dec.valorMotoristaLiquido.toStringAsFixed(2).replaceAll('.', ',')} • Taxa Nous (1%): R\$ ${dec.taxaPlataformaValor.toStringAsFixed(2).replaceAll('.', ',')}',
                    style: theme.getTextStyle(
                      fontSize: 10.5,
                      color: theme.secondaryTextColor,
                    ),
                  );
                },
              ),
              const SizedBox(height: 10),
              ThemedTextField(
                theme: theme,
                controller: _obsCtrl,
                label: 'Observações / referência',
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  FilterChip(
                    selected: _precisaBag,
                    onSelected: (v) => setState(() => _precisaBag = v),
                    label: Text(
                      'Com Bag',
                      style: theme.getTextStyle(fontSize: 11),
                    ),
                  ),
                  if (_ehPassageiros &&
                      (widget.modalidadePreferida == TipoVeiculo.moto ||
                          widget.tipoCorrida ==
                              TipoCorridaFrete.viagemPassageiro))
                    FilterChip(
                      selected: _precisaCapaceteExtra,
                      onSelected: (v) =>
                          setState(() => _precisaCapaceteExtra = v),
                      label: Text(
                        'Capacete Extra',
                        style: theme.getTextStyle(fontSize: 11),
                      ),
                    ),
                  if (!_ehPassageiros)
                    FilterChip(
                      selected: _itemFragil,
                      onSelected: (v) => setState(() => _itemFragil = v),
                      label: Text(
                        'Item Frágil',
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
                  final resumo = _calcularResumoParaMotorista(m);
                  final est = resumo.valorTotalCliente;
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
                              if (resumo.distanciaDeslocamentoKm > 0)
                                Text(
                                  'Deslocamento: ${resumo.distanciaDeslocamentoKm.toStringAsFixed(1)} km + Viagem: ${resumo.distanciaViagemKm.toStringAsFixed(1)} km',
                                  style: theme.getTextStyle(
                                    fontSize: 10.5,
                                    color: theme.secondaryTextColor,
                                  ),
                                ),
                              Text(
                                'Profissional: R\$ ${resumo.valorMotoristaLiquido.toStringAsFixed(2).replaceAll('.', ',')} • Taxa Nous (1%): R\$ ${resumo.taxaPlataformaValor.toStringAsFixed(2).replaceAll('.', ',')}',
                                style: theme.getTextStyle(
                                  fontSize: 10.5,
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
                    child: SizedBox(
                      height: 44,
                      child: OutlinedButton(
                        onPressed:
                            _enviando ? null : () => Navigator.of(context).pop(),
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(color: theme.borderColor),
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                        ),
                        child: Text(
                          'Cancelar',
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.ellipsis,
                          style: theme.getTextStyle(
                            color: theme.secondaryTextColor,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SizedBox(
                      height: 44,
                      child: OutlinedButton(
                        onPressed:
                            _enviando ? null : () => _enviarSolicitacao(),
                        style: OutlinedButton.styleFrom(
                          backgroundColor: theme.buttonColor,
                          foregroundColor: theme.buttonTextColor,
                          side: BorderSide(color: theme.borderColor),
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                        ),
                        child: Text(
                          'Publicar',
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.ellipsis,
                          style: theme.getTextStyle(
                            color: theme.buttonTextColor,
                            fontWeight: FontWeight.bold,
                          ),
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

  Widget _botaoSegmentado(
    AppTheme theme, {
    required IconData icone,
    required String label,
    required bool ativo,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          color: ativo
              ? theme.buttonColor
              : theme.backgroundColor.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: ativo ? theme.buttonColor : theme.borderColor,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icone,
              size: 16,
              color: ativo ? theme.buttonTextColor : theme.textColor,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                style: theme.getTextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: ativo ? theme.buttonTextColor : theme.textColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
