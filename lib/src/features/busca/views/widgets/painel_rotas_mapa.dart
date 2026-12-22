import 'dart:async';

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/busca/controllers/busca_mapa_controller.dart';
import 'package:nous/src/features/busca/services/mapa_geo_service.dart';
import 'package:nous/src/features/busca/views/widgets/campo_editavel_rota_widget.dart';
import 'package:nous/src/features/busca/views/widgets/painel_rotas_sugestoes_widget.dart';
import 'package:nous/src/features/delivery/models/corrida_frete.dart';
import 'package:nous/src/features/delivery/models/veiculo_motorista.dart';
import 'package:nous/src/features/delivery/views/dialogs/dialog_solicitar_motorista_mapa.dart';
import 'package:nous/src/features/pdv/models/loja.dart';

/// Identifica qual campo do painel de rotas está em edição/recebendo sugestões.
typedef _AlvoBuscaRota = ({String tipo, int indice});

class PainelRotasMapa extends StatefulWidget {
  final BuscaMapaController controller;
  final AppTheme theme;

  const PainelRotasMapa({
    super.key,
    required this.controller,
    required this.theme,
  });

  @override
  State<PainelRotasMapa> createState() => _PainelRotasMapaState();
}

class _PainelRotasMapaState extends State<PainelRotasMapa> {
  final TextEditingController _origemCtrl = TextEditingController();
  final TextEditingController _destinoCtrl = TextEditingController();
  final Map<String, TextEditingController> _paradasCtrls = {};

  final FocusNode _origemFocus = FocusNode();
  final FocusNode _destinoFocus = FocusNode();
  final Map<String, FocusNode> _paradasFocus = {};

  List<EnderecoGeocodificado> _sugestoes = [];
  List<Loja> _sugestoesLojas = [];
  _AlvoBuscaRota _alvoBusca = (tipo: 'destino', indice: -1);
  bool _buscando = false;
  bool _pesquisaConcluida = false;
  String _ultimoTermoBuscado = '';
  Timer? _debounceBusca;
  int _seqBusca = 0;

  static bool _ehLabelPadraoOrigem(String texto) {
    final t = texto.trim().toLowerCase();
    return t == 'seu local' || t == 'localização atual' || t == 'localizacao atual';
  }

  static String _norm(String texto) => texto
      .toLowerCase()
      .replaceAll(RegExp(r'[áàâãä]'), 'a')
      .replaceAll(RegExp(r'[éèêë]'), 'e')
      .replaceAll(RegExp(r'[íìîï]'), 'i')
      .replaceAll(RegExp(r'[óòôõö]'), 'o')
      .replaceAll(RegExp(r'[úùûü]'), 'u')
      .replaceAll(RegExp(r'[ç]'), 'c')
      .trim();

  @override
  void initState() {
    super.initState();
    _origemCtrl.text = _ehLabelPadraoOrigem(widget.controller.origemRotaLabel)
        ? ''
        : widget.controller.origemRotaLabel;
    _destinoCtrl.text = widget.controller.destinoRotaLabel;
    _sincronizarControladoresParadas();
  }

  @override
  void didUpdateWidget(covariant PainelRotasMapa oldWidget) {
    super.didUpdateWidget(oldWidget);
    final orig = widget.controller.origemRotaLabel;
    final dest = widget.controller.destinoRotaLabel;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final origExibido = _ehLabelPadraoOrigem(orig) ? '' : orig;
      if (!_origemFocus.hasFocus && _origemCtrl.text != origExibido) {
        _origemCtrl.text = origExibido;
      }
      if (!_destinoFocus.hasFocus &&
          dest.isNotEmpty &&
          _destinoCtrl.text != dest) {
        _destinoCtrl.text = dest;
      }
      _sincronizarControladoresParadas();
    });
  }

  void _sincronizarControladoresParadas() {
    final idsAtivos = widget.controller.paradasRota.map((p) => p.id).toSet();
    final removidos =
        _paradasCtrls.keys.where((id) => !idsAtivos.contains(id)).toList();
    for (final id in removidos) {
      _paradasCtrls.remove(id)?.dispose();
      _paradasFocus.remove(id)?.dispose();
    }
    for (final p in widget.controller.paradasRota) {
      final ctrl = _paradasCtrls.putIfAbsent(
        p.id,
        () => TextEditingController(text: p.label),
      );
      final focus = _paradasFocus.putIfAbsent(p.id, FocusNode.new);
      if (!focus.hasFocus && p.label.isNotEmpty && ctrl.text != p.label) {
        ctrl.text = p.label;
      }
    }
  }

  @override
  void dispose() {
    _debounceBusca?.cancel();
    _origemCtrl.dispose();
    _destinoCtrl.dispose();
    _origemFocus.dispose();
    _destinoFocus.dispose();
    for (final c in _paradasCtrls.values) {
      c.dispose();
    }
    for (final f in _paradasFocus.values) {
      f.dispose();
    }
    super.dispose();
  }

  List<Loja> _buscarLojasLocais(String termo) {
    final q = _norm(termo);
    if (q.length < 2) return const [];
    final tokens =
        q.split(RegExp(r'[\s,.-]+')).where((t) => t.length >= 2).toList();
    return widget.controller.lojas
        .where((l) {
          if (l.excluido) return false;
          final base = _norm(
            '${l.nome} ${l.endereco} ${l.numero} ${l.cidade} ${l.categorias}',
          );
          if (base.contains(q)) return true;
          return tokens.isNotEmpty && tokens.every((t) => base.contains(t));
        })
        .take(4)
        .toList();
  }

  void _pesquisarEndereco(String texto, _AlvoBuscaRota alvo) {
    _alvoBusca = alvo;
    _debounceBusca?.cancel();
    final termo = texto.trim();
    if (termo.length < 2) {
      _seqBusca++;
      setState(() {
        _sugestoes = [];
        _sugestoesLojas = [];
        _buscando = false;
        _pesquisaConcluida = false;
        _ultimoTermoBuscado = '';
      });
      return;
    }

    final lojasEncontradas = _buscarLojasLocais(termo);
    if (termo.length < 3) {
      _seqBusca++;
      setState(() {
        _sugestoesLojas = lojasEncontradas;
        _sugestoes = [];
        _buscando = false;
        _pesquisaConcluida = true;
        _ultimoTermoBuscado = termo;
      });
      return;
    }

    final seqAtual = ++_seqBusca;
    setState(() {
      _sugestoesLojas = lojasEncontradas;
      _buscando = true;
      _pesquisaConcluida = false;
      _ultimoTermoBuscado = termo;
    });

    _debounceBusca = Timer(const Duration(milliseconds: 280), () async {
      final res = await MapaGeoService.buscarEnderecos(
        termo,
        limite: 6,
        referencia: widget.controller.centroReferencia,
        cidadeReferencia: MapaGeoService.extrairCidadeDeResumo(
          widget.controller.enderecoUsuarioResumo,
        ),
      );
      if (!mounted || seqAtual != _seqBusca) return;
      setState(() {
        _sugestoes = res;
        _buscando = false;
        _pesquisaConcluida = true;
      });
    });
  }

  Future<void> _selecionarLojaSugerida(Loja loja, _AlvoBuscaRota alvo) async {
    final ctrl = widget.controller;
    var coord = ctrl.coordenadasLojas[loja.id] ??
        ((loja.latitude != null && loja.longitude != null)
            ? LatLng(loja.latitude!, loja.longitude!)
            : null);
    final endCompleto = PainelRotasSugestoesWidget.formatarEnderecoLoja(loja);
    if (coord == null && endCompleto.isNotEmpty) {
      coord = await MapaGeoService.geocodificarEndereco(
        endCompleto,
        referencia: ctrl.centroReferencia,
        cidadeFallback: loja.cidade.trim().isNotEmpty ? loja.cidade : null,
      );
    }
    if (coord == null || !mounted) return;
    await _aplicarEnderecoSelecionado(
      EnderecoGeocodificado(
        titulo: loja.nome,
        subtitulo: endCompleto,
        coordenada: coord,
      ),
      alvo,
    );
  }

  Future<void> _aplicarEnderecoSelecionado(
    EnderecoGeocodificado end,
    _AlvoBuscaRota alvo,
  ) async {
    final ctrl = widget.controller;
    setState(() {
      _sugestoes = [];
      _sugestoesLojas = [];
    });
    if (alvo.tipo == 'origem') {
      _origemCtrl.text = end.titulo;
      _origemFocus.unfocus();
      await ctrl.definirOrigemRota(
        coordenada: end.coordenada,
        label: end.titulo,
      );
      return;
    }
    if (alvo.tipo == 'parada') {
      final idx = alvo.indice;
      if (idx >= 0 && idx < ctrl.paradasRota.length) {
        final id = ctrl.paradasRota[idx].id;
        _paradasCtrls[id]?.text = end.titulo;
        _paradasFocus[id]?.unfocus();
        await ctrl.atualizarParada(
          idx,
          coordenada: end.coordenada,
          label: end.titulo,
        );
      }
      return;
    }
    _destinoCtrl.text = end.titulo;
    _destinoFocus.unfocus();
    await ctrl.tracarRotaPara(
      destino: end.coordenada,
      destinoLabel: end.titulo,
    );
  }

  Future<void> _confirmarTextoNoCampo(String texto, _AlvoBuscaRota alvo) async {
    final q = texto.trim();
    if (q.length < 3) return;
    final coord = await MapaGeoService.geocodificarEndereco(
      q,
      referencia: widget.controller.centroReferencia,
      cidadeFallback: MapaGeoService.extrairCidadeDeResumo(
        widget.controller.enderecoUsuarioResumo,
      ),
    );
    if (coord != null && mounted) {
      await _aplicarEnderecoSelecionado(
        EnderecoGeocodificado(titulo: q, subtitulo: '', coordenada: coord),
        alvo,
      );
    }
  }

  void _aoTocarCampo(TextEditingController ctrl, _AlvoBuscaRota alvo) {
    _alvoBusca = alvo;
    if (ctrl.text.isNotEmpty) {
      ctrl.selection = TextSelection(
        baseOffset: 0,
        extentOffset: ctrl.text.length,
      );
    }
  }

  Future<void> _abrirSolicitacaoMotorista({
    required String titulo,
    required TipoCorridaFrete tipoCorrida,
    TipoVeiculo? modalidade,
  }) async {
    final ctrl = widget.controller;
    final rota = ctrl.rotaAtual;
    final origemLabel = rota?.origemLabel.isNotEmpty == true
        ? rota!.origemLabel
        : (_origemCtrl.text.trim().isNotEmpty
            ? _origemCtrl.text.trim()
            : (ctrl.enderecoUsuarioResumo.isNotEmpty
                ? ctrl.enderecoUsuarioResumo
                : 'Seu local atual'));
    final destinoLabel = rota?.destinoLabel.isNotEmpty == true
        ? rota!.destinoLabel
        : _destinoCtrl.text.trim();

    if (destinoLabel.isEmpty) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            backgroundColor: widget.theme.cardBackgroundColor,
            content: Text(
              'Informe ou selecione um destino antes de chamar um motorista.',
              style: widget.theme.getTextStyle(
                fontSize: 12,
                color: widget.theme.textColor,
              ),
            ),
          ),
        );
      return;
    }

    final criada = await DialogSolicitarMotoristaMapa.mostrar(
      context,
      theme: widget.theme,
      titulo: titulo,
      tipoCorrida: tipoCorrida,
      modalidadePreferida: modalidade,
      origemLabel: origemLabel,
      destinoLabel: destinoLabel,
      origemCoord: ctrl.origemRota ?? ctrl.posicaoUsuario,
      destinoCoord: ctrl.destinoRota,
      distanciaKm: rota != null ? rota.distanciaMetros / 1000.0 : 0.0,
      duracaoMinutos: rota != null ? (rota.duracaoSegundos / 60).round() : 0,
    );

    if (criada != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: widget.theme.cardBackgroundColor,
          content: Text(
            'Solicitação ${criada.codigoExibicao} enviada para os motoristas!',
            style: widget.theme.getTextStyle(color: widget.theme.textColor),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final ctrl = widget.controller;
    _sincronizarControladoresParadas();

    final lojasComCoord = ctrl.lojas
        .where((l) => ctrl.coordenadasLojas.containsKey(l.id))
        .toList();

    return Material(
      type: MaterialType.transparency,
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 10, 10, 12),
        decoration: BoxDecoration(
          color: theme.cardBackgroundColor.withValues(alpha: 0.96),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: theme.borderColor.withValues(alpha: 0.85)),
          boxShadow: [
            BoxShadow(
              color: theme.backgroundColor.withValues(alpha: 0.45),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: IconButton(
                    icon: Icon(Icons.arrow_back_rounded, color: theme.textColor),
                    tooltip: 'Fechar rotas',
                    onPressed: ctrl.fecharModoRota,
                  ),
                ),
                Expanded(
                  child: Column(
                    children: [
                      ReorderableListView(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        buildDefaultDragHandles: false,
                        proxyDecorator: (child, _, _) => Material(
                          type: MaterialType.transparency,
                          child: child,
                        ),
                        onReorderItem: (oldIndex, newIndex) async {
                          setState(() {
                            _sugestoes = [];
                            _sugestoesLojas = [];
                          });
                          await ctrl.reordenarPontosRota(oldIndex, newIndex);
                          if (mounted) {
                            _origemCtrl.text =
                                _ehLabelPadraoOrigem(ctrl.origemRotaLabel)
                                    ? ''
                                    : ctrl.origemRotaLabel;
                            _destinoCtrl.text = ctrl.destinoRotaLabel;
                            _sincronizarControladoresParadas();
                          }
                        },
                        children: [
                          KeyedSubtree(
                            key: const ValueKey('rota_input_origem'),
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: CampoEditavelRotaWidget(
                                theme: theme,
                                dragIndex: 0,
                                controller: _origemCtrl,
                                focusNode: _origemFocus,
                                hint: 'Seu local (ou digite um endereço)',
                                leading: Icon(
                                  Icons.trip_origin_rounded,
                                  size: 16,
                                  color: theme.buttonColor,
                                ),
                                trailing: InkWell(
                                  borderRadius: BorderRadius.circular(14),
                                  onTap: () async {
                                    _origemFocus.unfocus();
                                    await ctrl.usarMinhaLocalizacaoNaOrigem();
                                    if (mounted) _origemCtrl.text = '';
                                  },
                                  child: Padding(
                                    padding: const EdgeInsets.all(4),
                                    child: Icon(
                                      Icons.my_location_rounded,
                                      size: 16,
                                      color: theme.secondaryTextColor,
                                    ),
                                  ),
                                ),
                                onChanged: (t) => _pesquisarEndereco(
                                  t,
                                  (tipo: 'origem', indice: -1),
                                ),
                                onSubmitted: (t) => _confirmarTextoNoCampo(
                                  t,
                                  (tipo: 'origem', indice: -1),
                                ),
                                onTapField: () => _aoTocarCampo(
                                  _origemCtrl,
                                  (tipo: 'origem', indice: -1),
                                ),
                              ),
                            ),
                          ),
                          for (var i = 0; i < ctrl.paradasRota.length; i++)
                            KeyedSubtree(
                              key: ValueKey('rota_input_${ctrl.paradasRota[i].id}'),
                              child: Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: CampoEditavelRotaWidget(
                                  theme: theme,
                                  dragIndex: i + 1,
                                  controller:
                                      _paradasCtrls[ctrl.paradasRota[i].id]!,
                                  focusNode:
                                      _paradasFocus[ctrl.paradasRota[i].id]!,
                                  hint: 'Parada ${i + 1}',
                                  leading: Container(
                                    width: 18,
                                    height: 18,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: theme.buttonColor,
                                        width: 1.5,
                                      ),
                                    ),
                                    child: Text(
                                      '${i + 1}',
                                      style: theme.getTextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        color: theme.textColor,
                                      ),
                                    ),
                                  ),
                                  trailing: InkWell(
                                    borderRadius: BorderRadius.circular(14),
                                    onTap: () {
                                      setState(() {
                                        _sugestoes = [];
                                        _sugestoesLojas = [];
                                      });
                                      ctrl.removerParada(i);
                                    },
                                    child: Padding(
                                      padding: const EdgeInsets.all(4),
                                      child: Icon(
                                        Icons.close_rounded,
                                        size: 16,
                                        color: theme.secondaryTextColor,
                                      ),
                                    ),
                                  ),
                                  onChanged: (t) => _pesquisarEndereco(
                                    t,
                                    (tipo: 'parada', indice: i),
                                  ),
                                  onSubmitted: (t) => _confirmarTextoNoCampo(
                                    t,
                                    (tipo: 'parada', indice: i),
                                  ),
                                  onTapField: () => _aoTocarCampo(
                                    _paradasCtrls[ctrl.paradasRota[i].id]!,
                                    (tipo: 'parada', indice: i),
                                  ),
                                ),
                              ),
                            ),
                          KeyedSubtree(
                            key: const ValueKey('rota_input_destino'),
                            child: CampoEditavelRotaWidget(
                              theme: theme,
                              dragIndex: ctrl.paradasRota.length + 1,
                              controller: _destinoCtrl,
                              focusNode: _destinoFocus,
                              hint: 'Destino',
                              leading: Icon(
                                Icons.location_on_outlined,
                                size: 17,
                                color: theme.dangerColor,
                              ),
                              onChanged: (t) => _pesquisarEndereco(
                                t,
                                (tipo: 'destino', indice: -1),
                              ),
                              onSubmitted: (t) => _confirmarTextoNoCampo(
                                t,
                                (tipo: 'destino', indice: -1),
                              ),
                              onTapField: () => _aoTocarCampo(
                                _destinoCtrl,
                                (tipo: 'destino', indice: -1),
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (ctrl.paradasRota.length < 8) ...[
                        const SizedBox(height: 6),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: ctrl.adicionarParada,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 3,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.add_circle_outline_rounded,
                                    size: 15,
                                    color: theme.buttonColor,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    'Adicionar parada',
                                    style: theme.getTextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: theme.textColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: IconButton(
                    icon: Icon(Icons.swap_vert_rounded, color: theme.textColor),
                    tooltip: 'Inverter origem e destino',
                    onPressed: ctrl.inverterOrigemDestino,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                ChipModalidadeRotaWidget(
                  theme: theme,
                  label: 'Solicitar carro',
                  onTap: () => _abrirSolicitacaoMotorista(
                    titulo: 'Solicitar Carro',
                    tipoCorrida: TipoCorridaFrete.viagemPassageiro,
                    modalidade: TipoVeiculo.carro,
                  ),
                ),
                const SizedBox(width: 6),
                ChipModalidadeRotaWidget(
                  theme: theme,
                  label: 'Solicitar moto',
                  onTap: () => _abrirSolicitacaoMotorista(
                    titulo: 'Solicitar Moto',
                    tipoCorrida: TipoCorridaFrete.viagemPassageiro,
                    modalidade: TipoVeiculo.moto,
                  ),
                ),
                const SizedBox(width: 6),
                ChipModalidadeRotaWidget(
                  theme: theme,
                  label: 'Solicitar delivery',
                  onTap: () => _abrirSolicitacaoMotorista(
                    titulo: 'Solicitar Delivery / Frete',
                    tipoCorrida: TipoCorridaFrete.freteAvulso,
                  ),
                ),
              ],
            ),
            if (ctrl.calculandoRota) ...[
              const SizedBox(height: 10),
              LinearProgressIndicator(
                color: theme.buttonColor,
                backgroundColor: theme.borderColor.withValues(alpha: 0.3),
                minHeight: 3,
              ),
            ],
            PainelRotasSugestoesWidget(
              theme: theme,
              sugestoesLojas: _sugestoesLojas,
              sugestoesEnderecos: _sugestoes,
              lojasProximas: lojasComCoord,
              buscando: _buscando,
              pesquisaConcluida: _pesquisaConcluida,
              ultimoTermoBuscado: _ultimoTermoBuscado,
              temRotaAtiva: ctrl.rotaAtual != null,
              onSelecionarLoja: (l) => _selecionarLojaSugerida(l, _alvoBusca),
              onSelecionarEndereco: (e) =>
                  _aplicarEnderecoSelecionado(e, _alvoBusca),
              onSelecionarProxima: (l) => _selecionarLojaSugerida(l, _alvoBusca),
            ),
          ],
        ),
      ),
    );
  }
}
