import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/services/janela_windows_service.dart';
import 'package:nous/src/core/utils/texto_utils.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/models/registro_acao.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/services/loja/consolidador_loja_local.dart';
import 'package:nous/src/core/widgets/estado_vazio_container.dart';
import 'package:nous/src/features/pdv/views/widgets/venda_registrada_dialog.dart';
import 'package:nous/src/features/pdv/views/widgets/relatorios/filtros_relatorio_widget.dart';
import 'package:nous/src/features/pdv/views/widgets/relatorios/pendencias_relatorio_widget.dart';
import 'package:nous/src/features/pdv/views/widgets/relatorios/pedidos_programados_relatorio_widget.dart';
import 'package:nous/src/features/pdv/views/widgets/relatorios/auditoria_relatorio_widget.dart';
import 'package:nous/src/features/pdv/views/widgets/relatorios/resumo_fretes_relatorio_widget.dart';

class RelatoriosDialog {
  static Future<void> mostrar(
    BuildContext context, {
    required AppTheme theme,
    required String lojaId,
    required List<PedidoLoja> pedidos,
    String autorCpf = '',
    String autorNome = '',
    String autorEmail = '',
    ValueChanged<String>? onExcluirPedido,
    void Function(String pedidoId, DadosComentario dados)?
        onSalvarComentario,
    void Function(String clienteId)? aoAbrirClientes,
  }) {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return CallbackShortcuts(
          bindings: <ShortcutActivator, VoidCallback>{
            const SingleActivator(LogicalKeyboardKey.f11): () {
              JanelaWindowsService.alternarTelaCheia();
            },
          },
          child: Consumer<PdvProvider>(
            builder: (ctx, pdv, child) {
              final expandido = pdv.layoutDesktopAtivo(lojaId);
              final lojaAtual = pdv.buscarPorId(lojaId);
              final larguraTela = MediaQuery.sizeOf(ctx).width;
              final maxWidth = expandido
                  ? (larguraTela > 1150 ? 1050.0 : larguraTela * 0.92)
                  : 500.0;

              return Dialog(
                backgroundColor: theme.cardBackgroundColor,
                insetPadding: const EdgeInsets.all(16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: theme.borderColor),
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: maxWidth,
                    maxHeight: MediaQuery.sizeOf(ctx).height * 0.90,
                  ),
                  child: _RelatoriosConteudo(
                    theme: theme,
                    lojaId: lojaId,
                    expandido: expandido,
                    pedidos: lojaAtual?.pedidosLoja ?? pedidos,
                    autorCpf: autorCpf,
                    autorNome: autorNome,
                    autorEmail: autorEmail,
                    onExcluirPedido: onExcluirPedido,
                    onSalvarComentario: onSalvarComentario,
                    aoAbrirClientes: aoAbrirClientes,
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class _RelatoriosConteudo extends StatefulWidget {
  final AppTheme theme;
  final String lojaId;
  final bool expandido;
  final List<PedidoLoja> pedidos;
  final String autorCpf;
  final String autorNome;
  final String autorEmail;
  final ValueChanged<String>? onExcluirPedido;
  final void Function(String pedidoId, DadosComentario dados)?
      onSalvarComentario;
  final void Function(String clienteId)? aoAbrirClientes;

  const _RelatoriosConteudo({
    required this.theme,
    required this.lojaId,
    this.expandido = false,
    required this.pedidos,
    required this.autorCpf,
    required this.autorNome,
    required this.autorEmail,
    this.onExcluirPedido,
    this.onSalvarComentario,
    this.aoAbrirClientes,
  });

  @override
  State<_RelatoriosConteudo> createState() => _RelatoriosConteudoState();
}

class _RelatoriosConteudoState extends State<_RelatoriosConteudo> {
  final _buscaController = TextEditingController();
  final _dataController = TextEditingController();
  final _filtrosScrollController = ScrollController();

  final List<PedidoLoja> _pedidos = [];
  List<PedidoLoja> _pedidosBanco = const [];
  List<PedidoLoja> _pedidosBusca = const [];
  List<RegistroAcao> _acoesBanco = const [];
  bool _temMaisPedidosBanco = false;
  bool _carregandoMaisPedidos = false;
  bool _temMaisAcoesBanco = false;
  bool _carregandoMaisAcoes = false;
  Timer? _debounceBusca;
  static const int _tamanhoPaginaPedidos = 150;
  String? _forma;

  AppTheme get theme => widget.theme;

  @override
  void initState() {
    super.initState();
    _pedidos.addAll(widget.pedidos);
    _carregarPaginaInicialBanco();
  }

  Future<void> _carregarPaginaInicialBanco({DateTime? dataInicio}) async {
    try {
      final pdv = context.read<PdvProvider>();
      final pedidosSqlite = await pdv.obterHistoricoPedidosPaginado(
        lojaId: widget.lojaId,
        limite: _tamanhoPaginaPedidos,
        offset: 0,
        dataInicio: dataInicio,
      );
      final acoesSqlite = await pdv.obterHistoricoAcoesPaginado(
        lojaId: widget.lojaId,
        limite: _tamanhoPaginaPedidos,
        offset: 0,
        dataInicio: dataInicio,
      );
      if (!mounted) return;
      setState(() {
        _pedidosBanco = pedidosSqlite;
        _acoesBanco = acoesSqlite;
        _temMaisPedidosBanco = pedidosSqlite.length >= _tamanhoPaginaPedidos;
        _temMaisAcoesBanco = acoesSqlite.length >= _tamanhoPaginaPedidos;
      });
    } catch (_) {}
  }

  Future<void> _carregarMaisPedidosBanco() async {
    if (_carregandoMaisPedidos || !_temMaisPedidosBanco) return;
    setState(() => _carregandoMaisPedidos = true);
    try {
      final pdv = context.read<PdvProvider>();
      final proximos = await pdv.obterHistoricoPedidosPaginado(
        lojaId: widget.lojaId,
        limite: _tamanhoPaginaPedidos,
        offset: _pedidosBanco.length,
        dataInicio: _dataInicial,
      );
      if (!mounted) return;
      setState(() {
        final mapa = <String, PedidoLoja>{
          for (final p in _pedidosBanco) p.id: p,
          for (final p in proximos) p.id: p,
        };
        _pedidosBanco = mapa.values.toList()
          ..sort((a, b) => b.dataHora.compareTo(a.dataHora));
        _temMaisPedidosBanco = proximos.length >= _tamanhoPaginaPedidos;
        _carregandoMaisPedidos = false;
      });
    } catch (_) {
      if (mounted) setState(() => _carregandoMaisPedidos = false);
    }
  }

  Future<void> _carregarMaisAcoesBanco() async {
    if (_carregandoMaisAcoes || !_temMaisAcoesBanco) return;
    setState(() => _carregandoMaisAcoes = true);
    try {
      final pdv = context.read<PdvProvider>();
      final proximas = await pdv.obterHistoricoAcoesPaginado(
        lojaId: widget.lojaId,
        limite: _tamanhoPaginaPedidos,
        offset: _acoesBanco.length,
        dataInicio: _dataInicial,
      );
      if (!mounted) return;
      setState(() {
        final mapa = <String, RegistroAcao>{
          for (final a in _acoesBanco) a.id: a,
          for (final a in proximas) a.id: a,
        };
        _acoesBanco = mapa.values.toList()
          ..sort((a, b) => b.dataHora.compareTo(a.dataHora));
        _temMaisAcoesBanco = proximas.length >= _tamanhoPaginaPedidos;
        _carregandoMaisAcoes = false;
      });
    } catch (_) {
      if (mounted) setState(() => _carregandoMaisAcoes = false);
    }
  }

  @override
  void dispose() {
    _debounceBusca?.cancel();
    _buscaController.dispose();
    _dataController.dispose();
    _filtrosScrollController.dispose();
    super.dispose();
  }

  void _aoAlterarBusca(String texto) {
    setState(() {});
    _debounceBusca?.cancel();
    final termoLimpo = texto.trim().replaceAll('#', '');
    if (termoLimpo.isEmpty) {
      if (_pedidosBusca.isNotEmpty) {
        setState(() => _pedidosBusca = const []);
      }
      return;
    }
    final ehNumero = int.tryParse(termoLimpo) != null;
    if (!ehNumero && termoLimpo.length < 2) return;

    _debounceBusca = Timer(const Duration(milliseconds: 250), () async {
      if (!mounted) return;
      try {
        final resultados =
            await context.read<PdvProvider>().buscarPedidosPorTermo(
                  lojaId: widget.lojaId,
                  termo: texto,
                  dataInicio: _dataInicial,
                );
        if (!mounted || _buscaController.text != texto) return;
        setState(() {
          _pedidosBusca = resultados;
        });
      } catch (_) {}
    });
  }

  DateTime? get _dataInicial {
    final texto = _dataController.text;
    if (texto.length != 10) return null;
    final partes = texto.split('/');
    final dia = int.tryParse(partes[0]);
    final mes = int.tryParse(partes[1]);
    final ano = int.tryParse(partes[2]);
    if (dia == null || mes == null || ano == null) return null;
    final data = DateTime(ano, mes, dia);
    if (data.day != dia || data.month != mes || data.year != ano) return null;
    return data;
  }

  bool get _dataInvalida =>
      _dataController.text.length == 10 && _dataInicial == null;

  List<PedidoLoja> get _filtrados {
    final termo =
        _buscaController.text.trim().toLowerCase().replaceAll('#', '');
    final desde = _dataInicial;

    final lista = _pedidos.where((p) {
      if (p.status == StatusPedido.cancelado) return false;
      if (_forma != null) {
        final bateNaVenda = p.todosPagamentos
            .any((pag) => PedidoLoja.mesmaFormaPagamento(pag.forma, _forma!));
        final bateNoFiado = p.pagamentosFiado.any(
          (pg) => PedidoLoja.mesmaFormaPagamento(pg.formaPagamento, _forma!),
        );
        if (!bateNaVenda && !bateNoFiado) return false;
      }
      if (desde != null && p.dataHora.isBefore(desde)) return false;
      if (termo.isEmpty) return true;
      final numero = p.numero.toString().padLeft(4, '0');
      final formas = p.todosPagamentos
          .map((pag) => pag.forma.toLowerCase())
          .join(' ');
      return TextoUtils.contemIgnorandoAcentos(p.clienteNome, termo) ||
          TextoUtils.contemIgnorandoAcentos(p.produtoNome, termo) ||
          TextoUtils.contemIgnorandoAcentos(formas, termo) ||
          TextoUtils.contemIgnorandoAcentos(p.comanda, termo) ||
          numero.contains(termo);
    }).toList();

    if (desde != null) {
      lista.sort((a, b) => a.dataHora.compareTo(b.dataHora));
    } else {
      lista.sort((a, b) => b.dataHora.compareTo(a.dataHora));
    }
    return lista;
  }

  void _excluirPedido(String id) {
    final pedidoAlvo = _pedidos.where((p) => p.id == id).firstOrNull;
    setState(() {
      _pedidos.removeWhere((p) => p.id == id);
      _pedidosBanco = _pedidosBanco.where((p) => p.id != id).toList();
    });
    if (widget.onExcluirPedido != null) {
      widget.onExcluirPedido!(id);
    } else if (pedidoAlvo != null) {
      context.read<PdvProvider>().excluirPedidoHistorico(
            widget.lojaId,
            pedidoAlvo,
            autorCpf: widget.autorCpf,
            autorNome: widget.autorNome,
          );
    }
  }

  void _salvarComentarioPedido(String id, DadosComentario dados) {
    final indice = _pedidos.indexWhere((p) => p.id == id);
    if (indice != -1) {
      setState(() {
        _pedidos[indice] = _pedidos[indice].copyWith(
          comentario: dados.texto,
          comentarioAutorCpf: dados.cpfAutor,
          comentarioAutorNome: dados.nomeAutor,
          comentarioAutorEmail: dados.emailAutor,
          comentarioDataHora: dados.dataHora,
        );
      });
    }
    widget.onSalvarComentario?.call(id, dados);
  }

  void _clicarPendenciaAgrupada(PendenciaClienteAgrupada item) {
    final abrirClientes = widget.aoAbrirClientes;
    final pdv = context.read<PdvProvider>();
    final loja = pdv.buscarPorId(widget.lojaId);

    // 1. Se tem clienteId e o callback existe, abre a ficha do cliente por cima
    if (abrirClientes != null &&
        item.clienteId != null &&
        item.clienteId!.isNotEmpty) {
      abrirClientes(item.clienteId!);
      return;
    }

    // 2. Se não tem clienteId, tenta encontrar o cliente cadastrado pelo nome
    if (abrirClientes != null && loja != null) {
      final clienteNomeLimpo = item.clienteNome.trim().toLowerCase();
      final clienteEncontrado = loja.clientesLoja.where((c) =>
          c.nome.trim().toLowerCase() == clienteNomeLimpo).firstOrNull;
      if (clienteEncontrado != null) {
        abrirClientes(clienteEncontrado.id);
        return;
      }
    }

    // 3. Se for pedido avulso ou sem cliente cadastrado, abre diretamente a comanda
    VendaRegistradaDialog.mostrar(
      context,
      theme: theme,
      lojaId: widget.lojaId,
      pedido: item.ultimoPedido,
      autorCpf: widget.autorCpf,
      autorNome: widget.autorNome,
      autorEmail: widget.autorEmail,
      onSalvarComentario: widget.onSalvarComentario != null
          ? (dados) => widget.onSalvarComentario!(
                item.ultimoPedido.id,
                dados,
              )
          : null,
      onExcluir: widget.onExcluirPedido != null
          ? () => _excluirPedido(item.ultimoPedido.id)
          : null,
    );
  }

  BoxDecoration get _decoracaoDoBloco => BoxDecoration(
        color: theme.backgroundColor.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.borderColor.withValues(alpha: 0.6)),
      );

  InputDecoration _decoracaoCampo(String dica) {
    OutlineInputBorder borda(Color cor) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(30),
          borderSide: BorderSide(color: cor),
        );
    return InputDecoration(
      hintText: dica,
      hintStyle:
          theme.getTextStyle(fontSize: 12, color: theme.secondaryTextColor),
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      enabledBorder: borda(theme.borderColor),
      focusedBorder: borda(theme.textColor),
    );
  }

  Widget _blocoRelatorios({required bool ehFretes}) {
    final vendas = _filtrados;
    final hoje = DateTime.now();
    final qtdAntigosAceitos = _pedidos.where((p) {
      if (p.excluido || p.status != StatusPedido.aceito) return false;
      return p.dataHora.year != hoje.year ||
          p.dataHora.month != hoje.month ||
          p.dataHora.day != hoje.day;
    }).length;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: _decoracaoDoBloco,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              'Relatórios',
              textAlign: TextAlign.center,
              style: theme.getTextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: theme.textColor,
              ),
            ),
          ),
          TextField(
            controller: _buscaController,
            cursorColor: theme.textColor,
            style: theme.getTextStyle(fontSize: 12),
            decoration: _decoracaoCampo(
              ehFretes ? 'Pesquisar rotas e clientes' : 'Pesquisar vendas',
            ),
            onChanged: _aoAlterarBusca,
          ),
          const SizedBox(height: 10),
          FiltrosRelatorioWidget(
            theme: theme,
            formaSelecionada: _forma,
            onFormaChanged: (novaForma) => setState(() => _forma = novaForma),
            dataController: _dataController,
            scrollController: _filtrosScrollController,
            onDataChanged: () {
              setState(() {});
              _carregarPaginaInicialBanco(dataInicio: _dataInicial);
            },
            dataInicial: _dataInicial,
          ),
          if (qtdAntigosAceitos > 0)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(
                  color: theme.backgroundColor.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: theme.dangerColor.withValues(alpha: 0.55),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.schedule_outlined,
                      size: 15,
                      color: theme.dangerColor,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '$qtdAntigosAceitos ${qtdAntigosAceitos == 1 ? "pedido aceito" : "pedidos aceitos"} de dias anteriores aguardando revisão.',
                        style: theme.getTextStyle(
                          fontSize: 11,
                          color: theme.textColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (_dataInvalida)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                'Data inválida.',
                style: theme.getTextStyle(fontSize: 11),
              ),
            ),
          if (vendas.isEmpty)
            EstadoVazioContainer(
              theme: theme,
              mensagem: ehFretes
                  ? 'Nenhuma rota encontrada.'
                  : 'Nenhuma venda encontrada.',
            )
          else
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 320),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: vendas.length + (_temMaisPedidosBanco ? 1 : 0),
                separatorBuilder: (context, index) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  if (index >= vendas.length) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: OutlinedButton(
                        onPressed: _carregandoMaisPedidos
                            ? null
                            : _carregarMaisPedidosBanco,
                        child: Text(
                          _carregandoMaisPedidos
                              ? 'Carregando...'
                              : (ehFretes
                                  ? 'Carregar rotas mais antigas'
                                  : 'Carregar vendas mais antigas'),
                          style: theme.getTextStyle(
                            fontSize: 12,
                            color: theme.textColor,
                          ),
                        ),
                      ),
                    );
                  }
                  return BarraVenda(
                    theme: theme,
                    lojaId: widget.lojaId,
                    pedido: vendas[index],
                    mostrarCliente: true,
                    autorCpf: widget.autorCpf,
                    autorNome: widget.autorNome,
                    autorEmail: widget.autorEmail,
                    onSalvarComentario: widget.onSalvarComentario == null
                        ? null
                        : (dados) =>
                            _salvarComentarioPedido(vendas[index].id, dados),
                    onExcluir: () => _excluirPedido(vendas[index].id),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pdv = context.watch<PdvProvider>();
    final loja = pdv.buscarPorId(widget.lojaId);
    final inicioFiltro = _dataInicial;
    final mapaPedidos = <String, PedidoLoja>{
      for (final p in _pedidosBanco) p.id: p,
      for (final p in _pedidosBusca) p.id: p,
    };
    for (final p in (loja?.pedidosLoja ?? widget.pedidos)) {
      if (p.excluido) {
        mapaPedidos.remove(p.id);
        continue;
      }
      if (inicioFiltro != null && p.dataHora.isBefore(inicioFiltro)) continue;
      final existente = mapaPedidos[p.id];
      final mesclado = existente == null
          ? p
          : ConsolidadorLojaLocal.mesclarDoisPedidos(existente, p);
      if (mesclado.excluido) {
        mapaPedidos.remove(p.id);
      } else {
        mapaPedidos[p.id] = mesclado;
      }
    }
    _pedidos
      ..clear()
      ..addAll(
        mapaPedidos.values.toList()
          ..sort((a, b) => b.dataHora.compareTo(a.dataHora)),
      );
    final mapaAcoes = <String, RegistroAcao>{
      for (final a in _acoesBanco) a.id: a,
    };
    for (final a in (loja?.acoes ?? const <RegistroAcao>[])) {
      if (inicioFiltro != null && a.dataHora.isBefore(inicioFiltro)) continue;
      mapaAcoes[a.id] = a;
    }
    final acoes = mapaAcoes.values.toList()
      ..sort((a, b) => b.dataHora.compareTo(a.dataHora));
    final pendencias = PendenciaClienteAgrupada.agrupar(_pedidos);
    final ehFretes = loja?.ehFretesEViagens ?? false;

    final blocoRelatorios = _blocoRelatorios(ehFretes: ehFretes);
    final blocoComplementar = ehFretes
        ? ResumoFretesRelatorioWidget(
            theme: theme,
            lojaId: widget.lojaId,
            nomeLoja: loja?.nome ?? 'Fretes e Viagens',
            dataInicial: _dataInicial,
          )
        : PedidosProgramadosRelatorioWidget(
            theme: theme,
            lojaId: widget.lojaId,
            dataInicial: _dataInicial,
          );
    final blocoPendencias = PendenciasRelatorioWidget(
      theme: theme,
      lojaId: widget.lojaId,
      pendencias: pendencias,
      onClicarPendencia: _clicarPendenciaAgrupada,
    );
    final blocoAcoes = AuditoriaRelatorioWidget(
      theme: theme,
      lojaId: widget.lojaId,
      acoesOrigem: acoes,
      pedidos: _pedidos,
      autorCpf: widget.autorCpf,
      autorNome: widget.autorNome,
      autorEmail: widget.autorEmail,
      onExcluirPedido: _excluirPedido,
      onSalvarComentario: _salvarComentarioPedido,
      aoAbrirClientes: widget.aoAbrirClientes,
      temMaisNoBanco: _temMaisAcoesBanco,
      carregandoMaisNoBanco: _carregandoMaisAcoes,
      onCarregarMaisBanco: _carregarMaisAcoesBanco,
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
          child: Row(
            children: [
              IconButton(
                icon: Icon(Icons.arrow_back, color: theme.textColor),
                onPressed: () => Navigator.of(context).pop(),
              ),
              Expanded(
                child: Text(
                  'Relatórios',
                  textAlign: TextAlign.center,
                  style: theme.getTextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: theme.textColor,
                  ),
                ),
              ),
              const SizedBox(width: 48),
            ],
          ),
        ),
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: widget.expandido
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 5,
                        child: Column(
                          children: [
                            blocoRelatorios,
                            const SizedBox(height: 12),
                            blocoComplementar,
                            const SizedBox(height: 12),
                            blocoPendencias,
                          ],
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        flex: 5,
                        child: Column(
                          children: [
                            blocoAcoes,
                          ],
                        ),
                      ),
                    ],
                  )
                : Column(
                    children: [
                      blocoRelatorios,
                      const SizedBox(height: 12),
                      blocoComplementar,
                      const SizedBox(height: 12),
                      blocoPendencias,
                      const SizedBox(height: 12),
                      blocoAcoes,
                    ],
                  ),
          ),
        ),
      ],
    );
  }
}