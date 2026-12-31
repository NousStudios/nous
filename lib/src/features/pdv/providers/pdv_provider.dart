import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:nous/src/core/services/relogio_rede_service.dart';
import 'package:nous/src/features/delivery/models/configuracao_motorista.dart';
import 'package:nous/src/features/auth/models/usuario_nous.dart';
import 'package:nous/src/features/pdv/models/banner_loja.dart';
import 'package:nous/src/features/pdv/models/cargo_loja.dart';
import 'package:nous/src/features/pdv/models/categoria_loja.dart';
import 'package:nous/src/features/pdv/models/cliente.dart';
import 'package:nous/src/features/pdv/models/configuracoes_impressora.dart';
import 'package:nous/src/features/pdv/models/faixa_frete_km.dart';
import 'package:nous/src/features/pdv/models/fornecedor.dart';
import 'package:nous/src/features/pdv/models/gasto_diario.dart';
import 'package:nous/src/features/pdv/models/grupo_componentes_loja.dart';
import 'package:nous/src/features/pdv/models/item_loja.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/membro_loja.dart';
import 'package:nous/src/features/pdv/models/mesa_loja.dart';
import 'package:nous/src/features/pdv/models/movimento_estoque.dart';
import 'package:nous/src/features/pdv/models/pagamento_funcionario.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/models/registro_acao.dart';
import 'package:nous/src/features/pdv/providers/helpers/pdv_agendamentos_mixin.dart';
import 'package:nous/src/features/pdv/providers/helpers/pdv_consultas_historico_mixin.dart';
import 'package:nous/src/features/pdv/providers/helpers/pdv_estoque_financeiro_helper.dart';
import 'package:nous/src/features/pdv/providers/helpers/pdv_gestao_loja_helper.dart';
import 'package:nous/src/features/pdv/providers/helpers/pdv_layout_impressora_helper.dart';
import 'package:nous/src/features/pdv/providers/helpers/pdv_lojas_cofre_helper.dart';
import 'package:nous/src/features/pdv/providers/helpers/pdv_membros_cargos_helper.dart';
import 'package:nous/src/features/pdv/providers/helpers/pdv_operacoes_financeiras_mixin.dart';
import 'package:nous/src/features/pdv/providers/helpers/pdv_operacoes_pedidos_helper.dart';
import 'package:nous/src/features/pdv/providers/helpers/pdv_permissoes_helper.dart';
import 'package:nous/src/features/pdv/providers/helpers/pdv_persistencia_alerta_helper.dart';
import 'package:nous/src/features/pdv/providers/helpers/pdv_sessao_rede_helper.dart';
import 'package:nous/src/features/pdv/providers/helpers/pdv_sincronizacao_dados_helper.dart';
import 'package:nous/src/features/pdv/services/loja/consolidador_loja_local.dart';
import 'package:nous/src/features/pdv/services/loja/lojas_excluidas_service.dart';
import 'package:nous/src/features/pdv/services/loja/lojas_persistencia_helper.dart';
import 'package:nous/src/features/pdv/services/loja/movimentos_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/lojas_service.dart';

class PdvProvider extends ChangeNotifier
    with
        PdvOperacoesFinanceirasMixin,
        PdvConsultasHistoricoMixin,
        PdvAgendamentosMixin {
  final List<Loja> _lojas = [];
  String? _cpfAtual;
  bool _modoVisitante = false;
  int _geracaoSessao = 0;
  bool _layoutDesktopGlobal = false;
  String _tipoLayoutDesktopGlobal = 'balcao_operacional';
  Timer? _timerAgendamentos;

  PdvProvider() {
    _timerAgendamentos = Timer.periodic(
      const Duration(seconds: 30),
      (_) => verificarAgendamentosAutomaticos(),
    );
  }

  @override
  void dispose() {
    _timerAgendamentos?.cancel();
    super.dispose();
  }

  String? get cpfAtual => _cpfAtual;
  bool get modoVisitante => _modoVisitante;
  @override
  List<Loja> get lojas => List.unmodifiable(_lojas);
  bool get layoutDesktopGlobal => _layoutDesktopGlobal;
  String get tipoLayoutDesktopGlobal => _tipoLayoutDesktopGlobal;

  void notificarMudanca() => notifyListeners();

  bool layoutDesktopAtivo([String? lojaId, double? larguraTela]) =>
      PdvLayoutImpressoraHelper.layoutDesktopAtivo(
        loja: lojaId != null ? buscarPorId(lojaId) : null,
        larguraTela: larguraTela,
        layoutDesktopGlobal: _layoutDesktopGlobal,
      );

  String tipoLayoutAtivo([String? lojaId]) =>
      PdvLayoutImpressoraHelper.tipoLayoutAtivo(
        loja: lojaId != null ? buscarPorId(lojaId) : null,
        tipoLayoutDesktopGlobal: _tipoLayoutDesktopGlobal,
      );

  bool get temLojaSalva => _lojas.isNotEmpty;

  static const String idLojaColetivaNous = 'loja_nous_coletiva';

  List<Loja> get lojasQueAdministro =>
      PdvGestaoLojaHelper.lojasQueAdministro(_lojas, _cpfAtual, idLojaColetivaNous);

  List<Loja> get lojasQueParticipo =>
      PdvGestaoLojaHelper.lojasQueParticipo(_lojas, _cpfAtual, idLojaColetivaNous);

  final Map<String, Map<String, double>> _saldosEstoquePorLoja = {};
  final Set<String> _saldosCarregando = {};

  /// Garante que o cache leve de saldos reais (100% SQLite) da [lojaId] esteja
  /// carregado, sem travar a UI.
  Future<void> garantirSaldosEstoqueCarregados(
    String lojaId, {
    bool forcarRecarga = false,
  }) async {
    if (lojaId.isEmpty) return;
    if (!forcarRecarga && _saldosEstoquePorLoja.containsKey(lojaId)) return;
    if (!_saldosCarregando.add(lojaId)) return;
    try {
      final mapa = await MovimentosRepositorioLoja.calcularMapaSaldosPorLoja(
        lojaId,
      );
      _saldosEstoquePorLoja[lojaId] = mapa;
      notifyListeners();
    } catch (_) {
    } finally {
      _saldosCarregando.remove(lojaId);
    }
  }

  /// Retorna o saldo real de [itemId] na [lojaId] usando o cache SQLite quando
  /// disponível, com fallback instantâneo para [movimentosRam] (filtrando excluídos).
  double obterSaldoRealItem(
    String lojaId,
    String itemId,
    List<MovimentoEstoque> movimentosRam,
  ) {
    final mapa = _saldosEstoquePorLoja[lojaId];
    if (mapa != null) {
      return mapa[itemId] ?? 0.0;
    }
    unawaited(garantirSaldosEstoqueCarregados(lojaId));
    var saldo = 0.0;
    for (final m in movimentosRam) {
      if (!m.excluido && m.itemId == itemId) {
        saldo += m.quantidadeComSinal;
      }
    }
    return saldo;
  }

  List<({ItemLoja item, double saldo, String lojaNome, String lojaId})>
      get todosItensEstoqueBaixo => PdvSincronizacaoDadosHelper.itensEstoqueBaixo(
            _lojas,
            saldosReaisPorLoja: _saldosEstoquePorLoja,
          );

  /// Retorna os itens com estoque baixo ou esgotado restritos a uma loja específica
  List<({ItemLoja item, double saldo, String lojaNome, String lojaId})>
      itensEstoqueBaixoPorLoja(String lojaId) =>
          PdvSincronizacaoDadosHelper.itensEstoqueBaixo(
            _lojas,
            lojaId: lojaId,
            saldosReaisPorLoja: _saldosEstoquePorLoja,
          );

  int get totalItensEstoqueBaixo => todosItensEstoqueBaixo.length;

  String? buscarFotoClientePorCpf(String cpf) =>
      PdvSincronizacaoDadosHelper.buscarFotoClientePorCpf(_lojas, cpf);

  Cliente? buscarClientePorCpf(String cpf) =>
      PdvSincronizacaoDadosHelper.buscarClientePorCpf(_lojas, cpf);

  void sincronizarFotoUsuarioEmClientes(String cpf, String novaFoto) =>
      PdvSessaoRedeHelper.sincronizarFotoUsuarioEmClientes(
        lojas: _lojas, cpf: cpf, novaFoto: novaFoto,
        salvarNoCofre: _salvarLojaNoCofreCorreto, onAlterado: notifyListeners,
      );

  void sincronizarDadosUsuarioEmLojas(UsuarioNous usuario) =>
      PdvSessaoRedeHelper.sincronizarDadosUsuarioEmLojas(
        lojas: _lojas, usuario: usuario,
        salvarNoCofre: _salvarLojaNoCofreCorreto, onAlterado: notifyListeners,
      );

  MembroLoja? meuMembro(String lojaId) =>
      PdvPermissoesHelper.resolverMeuMembro(buscarPorId(lojaId), _cpfAtual);

  PapelMembro? meuPapel(String lojaId) => meuMembro(lojaId)?.papel;

  CargoLoja? meuCargoPersonalizado(String lojaId) {
    final loja = buscarPorId(lojaId);
    final m = PdvPermissoesHelper.resolverMeuMembro(loja, _cpfAtual);
    return PdvPermissoesHelper.resolverMeuCargoPersonalizado(loja, m);
  }

  bool possoEditarAbaLoja(String lojaId) =>
      PdvPermissoesHelper.podeEditarAbaLoja(buscarPorId(lojaId), _cpfAtual);

  bool possoUsarImpressora(String lojaId) =>
      PdvPermissoesHelper.podeUsarImpressora(buscarPorId(lojaId), _cpfAtual);

  bool possoEditarDadosLoja(String lojaId) =>
      PdvPermissoesHelper.podeEditarDadosLoja(buscarPorId(lojaId), _cpfAtual);

  bool possoEditarLocalizacaoMapa(String lojaId) =>
      PdvPermissoesHelper.podeEditarLocalizacaoMapa(
        buscarPorId(lojaId),
        _cpfAtual,
      );

  bool possoUsarFinanceiro(String lojaId) =>
      PdvPermissoesHelper.podeUsarFinanceiro(buscarPorId(lojaId), _cpfAtual);

  bool possoRegistrarPagamento(String lojaId) =>
      PdvPermissoesHelper.podeRegistrarPagamento(buscarPorId(lojaId), _cpfAtual);

  bool possoGerenciarMembros(String lojaId) =>
      PdvPermissoesHelper.podeGerenciarMembros(buscarPorId(lojaId), _cpfAtual);

  bool possoResetarTransacoes(String lojaId) =>
      PdvPermissoesHelper.podeResetarTransacoes(buscarPorId(lojaId), _cpfAtual);

  bool possoExcluirLoja(String lojaId) =>
      PdvPermissoesHelper.podeExcluirLoja(buscarPorId(lojaId), _cpfAtual);

  Future<void> entrarComCpf(String cpf, {bool autoConectarRede = true}) async {
    final geracao = ++_geracaoSessao;
    _modoVisitante = false;
    _cpfAtual = cpf;
    _saldosEstoquePorLoja.clear();
    _saldosCarregando.clear();
    final lojasCompletas = await PdvLojasCofreHelper.carregarLojasCompletas(cpf);
    if (geracao != _geracaoSessao || _cpfAtual != cpf || _modoVisitante) return;
    _lojas
      ..clear()
      ..addAll(lojasCompletas);
    await _herdarCalibracaoImpressoraEntreLojasLocais();
    if (geracao != _geracaoSessao || _cpfAtual != cpf || _modoVisitante) return;
    notifyListeners();
    if (autoConectarRede) {
      PdvSessaoRedeHelper.tentarAutoConectarRedeLocal(this);
    }
  }

  Future<void> _herdarCalibracaoImpressoraEntreLojasLocais() =>
      PdvLayoutImpressoraHelper.herdarCalibracaoImpressoraEntreLojasLocais(
        lojas: _lojas,
        idLojaColetivaNous: idLojaColetivaNous,
        salvarNoCofre: _salvarLojaNoCofreCorreto,
      );

  /// Alterna a função de Desenvolvedor para um membro na Loja Coletiva Nous
  Future<void> alternarFuncaoDesenvolvedorNous(String cpf) async {
    final atualizada = await PdvSessaoRedeHelper.alternarFuncaoDesenvolvedorNous(
      lojas: _lojas,
      idLojaColetivaNous: idLojaColetivaNous,
      cpf: cpf,
    );
    if (atualizada != null) notifyListeners();
  }

  Future<void> entrarComoVisitante() async {
    final geracao = ++_geracaoSessao;
    _modoVisitante = true;
    _cpfAtual = null;
    _lojas.clear();
    _saldosEstoquePorLoja.clear();
    _saldosCarregando.clear();
    notifyListeners();

    final lojasPublicas = await PdvSessaoRedeHelper.carregarLojasVisitante();
    if (geracao == _geracaoSessao &&
        _modoVisitante &&
        lojasPublicas.isNotEmpty) {
      _lojas
        ..clear()
        ..addAll(lojasPublicas);
      notifyListeners();
    }
  }

  void limparSessao() {
    _geracaoSessao++;
    _saldosEstoquePorLoja.clear();
    _saldosCarregando.clear();
    _filasMutacaoPorLoja.clear();
    _layoutDesktopGlobal = false;
    _tipoLayoutDesktopGlobal = 'balcao_operacional';
    _modoVisitante = false;
    _cpfAtual = null;
    _lojas.clear();
    notifyListeners();
  }

  final Map<String, Future<void>> _filasMutacaoPorLoja = {};

  Future<void> _salvarLojaNoCofreCorreto(Loja loja) async {
    final Loja? lojaSalva;
    try {
      lojaSalva =
          await PdvLojasCofreHelper.salvarLojaNoCofreCorreto(loja, _cpfAtual);
    } catch (e, st) {
      PdvPersistenciaAlertaHelper.notificarFalhaTotal(loja.nome, e, st);
      rethrow;
    }
    final errosParciais = LojasPersistenciaHelper.consumirErrosParciais(loja.id);
    if (errosParciais.isNotEmpty) {
      PdvPersistenciaAlertaHelper.notificarFalhaParcial(loja.nome, errosParciais);
    }
    final salva = lojaSalva;
    if (salva == null) return;
    final indice = _lojas.indexWhere((l) => l.id == salva.id);
    if (indice == -1) return;
    final atualMemoria = _lojas[indice];
    final protegidos = ConsolidadorLojaLocal.protegerPedidosNaoMesclados(
      novos: atualMemoria.pedidosLoja,
      locais: salva.pedidosLoja,
    );
    var alterou = false;
    for (var i = 0; i < protegidos.length; i++) {
      final antes = atualMemoria.pedidosLoja[i];
      final depois = protegidos[i];
      if (antes.quitado != depois.quitado ||
          (antes.valorPago - depois.valorPago).abs() > 0.001 ||
          antes.pagamentosFiado.length != depois.pagamentosFiado.length ||
          antes.status != depois.status) {
        alterou = true;
        break;
      }
    }
    var lojaAtualizada = atualMemoria;
    if (alterou) {
      lojaAtualizada = lojaAtualizada.copyWith(pedidosLoja: protegidos);
    }
    final podada = ConsolidadorLojaLocal.podarJanelaMemoria(lojaAtualizada);
    if (alterou || !identical(podada, lojaAtualizada)) {
      _lojas[indice] = podada;
      notifyListeners();
    }
  }

  Future<void> _enfileirarSalvamentoCofre(Loja atualizada) {
    final anterior =
        _filasMutacaoPorLoja[atualizada.id] ?? Future<void>.value();
    final atual = anterior
        .catchError((_) {})
        .then((_) => _salvarLojaNoCofreCorreto(atualizada));
    _filasMutacaoPorLoja[atualizada.id] = atual;
    return atual.whenComplete(() {
      if (identical(_filasMutacaoPorLoja[atualizada.id], atual)) {
        _filasMutacaoPorLoja.remove(atualizada.id);
      }
    });
  }

  Future<void> _salvarEAtualizar(
    Loja atualizada, {
    bool enfileirar = true,
  }) async {
    final indice = _lojas.indexWhere((l) => l.id == atualizada.id);
    if (indice != -1) {
      _lojas[indice] = atualizada;
      notifyListeners();
      if (enfileirar) {
        await _enfileirarSalvamentoCofre(atualizada);
      } else {
        await _salvarLojaNoCofreCorreto(atualizada);
      }
    }
  }

  void _mutarLoja(String lojaId, Loja? Function(Loja) mutador) {
    final loja = buscarPorId(lojaId);
    if (loja == null) return;
    final atualizada = mutador(loja);
    if (atualizada != null) {
      final indice = _lojas.indexWhere((l) => l.id == atualizada.id);
      if (indice != -1) {
        _lojas[indice] = atualizada;
        notifyListeners();
      }
      _enfileirarSalvamentoCofre(atualizada);
    }
  }

  Future<void> _mutarLojaAsync(
    String lojaId,
    FutureOr<Loja?> Function(Loja) mutador,
  ) {
    final anterior = _filasMutacaoPorLoja[lojaId] ?? Future<void>.value();
    final atual = anterior.catchError((_) {}).then((_) async {
      final loja = buscarPorId(lojaId);
      if (loja == null) return;
      final atualizada = await mutador(loja);
      if (atualizada != null) {
        await _salvarEAtualizar(atualizada, enfileirar: false);
      }
    });
    _filasMutacaoPorLoja[lojaId] = atual;
    return atual.whenComplete(() {
      if (identical(_filasMutacaoPorLoja[lojaId], atual)) {
        _filasMutacaoPorLoja.remove(lojaId);
      }
    });
  }

  Future<Loja> salvarLoja({
    required String nome, required String cnpj, required String telefone,
    required String endereco, required String numero, String cidade = '',
    String cep = '', required String email, String redesSociais = '',
    required String categorias, required String tags, String logo = '',
    String nomeDono = '',
    ConfiguracaoMotorista? configuracaoMotorista,
  }) async {
    final novaLoja = PdvGestaoLojaHelper.criarNovaLoja(
      cpf: _cpfAtual ?? '', nomeDono: nomeDono, nome: nome, cnpj: cnpj,
      telefone: telefone, endereco: endereco, numero: numero, cidade: cidade,
      cep: cep, email: email, redesSociais: redesSociais, categorias: categorias,
      tags: tags, logo: logo, configuracaoMotorista: configuracaoMotorista,
    );
    _lojas.add(novaLoja);
    _herdarCalibracaoImpressoraEntreLojasLocais();
    notifyListeners();
    await _enfileirarSalvamentoCofre(novaLoja);
    unawaited(_geocodificarESalvarCoordenadasLoja(novaLoja));
    return novaLoja;
  }

  /// Retorna a loja de Fretes e Viagens que está online para o usuário atual, se houver.
  Loja? get lojaFretesOnlineAtiva {
    final cpf = (_cpfAtual ?? '').replaceAll(RegExp(r'\D'), '');
    if (_modoVisitante || cpf.isEmpty) return null;
    for (final loja in _lojas) {
      if (!loja.ehFretesEViagens) continue;
      if (!(loja.configuracaoMotorista?.online ?? false)) continue;
      final ehDono =
          loja.cpfDonoOriginal.replaceAll(RegExp(r'\D'), '') == cpf;
      final ehMembro = loja.membros
          .any((m) => m.cpf.replaceAll(RegExp(r'\D'), '') == cpf);
      if (ehDono || ehMembro) {
        return loja;
      }
    }
    return null;
  }

  Future<void> atualizarConfiguracaoEducacao(
    String lojaId, {
    String? subcategoriaEducacao,
    String? disciplinaEducacao,
    List<String>? disciplinasEducacao,
    List<String>? titulacoesEducacao,
    List<String>? diplomasEducacao,
    String? registroProfissionalEducacao,
    bool? atuacaoOnlineEducacao,
  }) async {
    final indice = _lojas.indexWhere((loja) => loja.id == lojaId);
    if (indice == -1) return;
    final agora = DateTime.now();
    final atualizada = _lojas[indice].copyWith(
      subcategoriaEducacao: subcategoriaEducacao,
      disciplinaEducacao: disciplinaEducacao,
      disciplinasEducacao: disciplinasEducacao,
      titulacoesEducacao: titulacoesEducacao,
      diplomasEducacao: diplomasEducacao,
      registroProfissionalEducacao: registroProfissionalEducacao,
      atuacaoOnlineEducacao: atuacaoOnlineEducacao,
      dadosAtualizadosEm: agora,
      atualizadaEm: agora,
    );
    _lojas[indice] = atualizada;
    notifyListeners();
    _enfileirarSalvamentoCofre(atualizada);
  }

  /// Atualiza a configuração do motorista de uma loja Fretes e Viagens.
  /// Garante que apenas uma loja de Fretes e Viagens fique online por vez.
  Future<void> atualizarConfiguracaoMotorista(
    String lojaId,
    ConfiguracaoMotorista config,
  ) async {
    final agora = DateTime.now();
    final configComData = config.copyWith(atualizadaEm: agora);

    if (configComData.online) {
      for (var i = 0; i < _lojas.length; i++) {
        final outra = _lojas[i];
        if (outra.id != lojaId &&
            outra.ehFretesEViagens &&
            (outra.configuracaoMotorista?.online ?? false)) {
          final desligada = outra.copyWith(
            configuracaoMotorista: outra.configuracaoMotorista!.copyWith(
              online: false,
              atualizadaEm: agora,
            ),
            aberta: false,
            dadosAtualizadosEm: agora,
            atualizadaEm: agora,
          );
          _lojas[i] = desligada;
          unawaited(_enfileirarSalvamentoCofre(desligada));
        }
      }
    }

    await _mutarLojaAsync(lojaId, (loja) {
      return loja.copyWith(
        configuracaoMotorista: configComData,
        aberta: configComData.online,
        dadosAtualizadosEm: agora,
        atualizadaEm: agora,
      );
    });
  }

  /// Vincula uma corrida de frete (e opcionalmente o nome do entregador) a um PedidoLoja.
  Future<void> vincularCorridaAoPedido(
    String lojaId,
    String pedidoId, {
    required String corridaFreteId,
    String entregadorNome = '',
  }) async {
    await _mutarLojaAsync(lojaId, (loja) {
      final idx = loja.pedidosLoja.indexWhere((p) => p.id == pedidoId);
      if (idx == -1) return null;
      final pedidosAtualizados = List.of(loja.pedidosLoja);
      final atual = pedidosAtualizados[idx];
      pedidosAtualizados[idx] = atual.copyWith(
        corridaFreteId: corridaFreteId,
        entregadorNome:
            entregadorNome.isNotEmpty ? entregadorNome : atual.entregadorNome,
        modalidadeEntrega: 'entrega',
        atualizadaEm: DateTime.now(),
      );
      return loja.copyWith(
        pedidosLoja: pedidosAtualizados,
        atualizadaEm: DateTime.now(),
      );
    });
  }

  Future<void> adicionarOuAtualizarLoja(Loja loja) async {
    if (loja.excluido || await LojasExcluidasService.estaExcluida(loja.id)) {
      return;
    }
    final lojaConsolidada = PdvGestaoLojaHelper.consolidarEAtualizarLojaNaLista(_lojas, loja);
    if (lojaConsolidada == null) return;
    notifyListeners();
    await _enfileirarSalvamentoCofre(lojaConsolidada);
  }

  /// Registra pedido, ações e gasto opcional de uma rota de fretes/viagens
  /// de forma incremental no SQLite, sem reescrever todas as coleções da loja.
  Future<void> registrarPedidoRotaIncremental({
    required String lojaId,
    required PedidoLoja pedido,
    required List<RegistroAcao> acoesCriadas,
    GastoDiario? gasto,
    DateTime? atualizadaEm,
  }) async {
    final idx = _lojas.indexWhere((l) => l.id == lojaId);
    if (idx != -1) {
      final atual = _lojas[idx];
      final pedidosNovos = List<PedidoLoja>.from(atual.pedidosLoja)
        ..removeWhere((p) => p.id == pedido.id)
        ..add(pedido);
      final acoesNovas = <RegistroAcao>[...acoesCriadas, ...atual.acoes];
      final gastosNovos = gasto != null
          ? <GastoDiario>[...atual.gastosDiarios, gasto]
          : atual.gastosDiarios;
      _lojas[idx] = atual.copyWith(
        pedidosLoja: pedidosNovos,
        acoes: acoesNovas,
        gastosDiarios: gastosNovos,
        atualizadaEm: atualizadaEm ?? DateTime.now(),
      );
      notifyListeners();
    }
    await LojasService.salvarPedidoRotaIncremental(
      lojaId: lojaId,
      pedido: pedido,
      acoes: acoesCriadas,
      gasto: gasto,
    );
  }

  static String normalizarIdLoja(String id) =>
      PdvGestaoLojaHelper.normalizarIdLoja(id, idLojaColetivaNous);

  @override
  Loja? buscarPorId(String id) =>
      PdvGestaoLojaHelper.buscarPorId(_lojas, id, idLojaColetivaNous);

  Future<void> excluirLoja(String id, {bool originadaDaRede = false}) async {
    final loja = buscarPorId(id);
    _lojas.removeWhere((l) => l.id == id);
    notifyListeners();
    await PdvLojasCofreHelper.excluirLoja(
      loja: loja, id: id, cpfAtual: _cpfAtual, originadaDaRede: originadaDaRede,
    );
  }

  Future<void> excluirDadosDoCpf(String cpf) async {
    await LojasService.excluirTodas(cpf);
    if (_cpfAtual == cpf) {
      _cpfAtual = null;
      _lojas.clear();
      notifyListeners();
    }
  }

  void atualizarDadosLoja(
    String id, {
    required String nome, required String cnpj, required String telefone,
    required String endereco, required String numero, String cidade = '',
    String cep = '', required String email, required String redesSociais,
    required String categorias, required String tags, String? logo,
    double? latitude, double? longitude,
  }) {
    final indice = _lojas.indexWhere((loja) => loja.id == id);
    if (indice == -1) return;
    final atualizada = PdvGestaoLojaHelper.atualizarDadosLoja(
      _lojas[indice],
      nome: nome, cnpj: cnpj, telefone: telefone, endereco: endereco,
      numero: numero, cidade: cidade, cep: cep, email: email,
      redesSociais: redesSociais, categorias: categorias, tags: tags, logo: logo,
      latitude: latitude, longitude: longitude,
    );
    _lojas[indice] = atualizada;
    notifyListeners();
    _enfileirarSalvamentoCofre(atualizada);
    if (latitude == null || longitude == null) {
      unawaited(_geocodificarESalvarCoordenadasLoja(atualizada));
    }
  }

  Future<void> atualizarCoordenadasLoja(
    String id,
    double latitude,
    double longitude,
  ) async {
    final indice = _lojas.indexWhere((loja) => loja.id == id);
    if (indice == -1) return;
    final atualizada = _lojas[indice].copyWith(
      latitude: latitude,
      longitude: longitude,
      dadosAtualizadosEm: RelogioRedeService.agora().toUtc(),
    );
    _lojas[indice] = atualizada;
    notifyListeners();
    await _enfileirarSalvamentoCofre(atualizada);
  }

  Future<void> _geocodificarESalvarCoordenadasLoja(Loja loja) async {
    final coord = await PdvGestaoLojaHelper.geocodificarEnderecoLoja(loja);
    if (coord == null) return;
    final idx = _lojas.indexWhere((l) => l.id == loja.id);
    if (idx == -1) return;
    final atual = _lojas[idx];
    if (atual.latitude == coord.latitude && atual.longitude == coord.longitude) {
      return;
    }
    final comCoords = atual.copyWith(
      latitude: coord.latitude,
      longitude: coord.longitude,
      dadosAtualizadosEm: DateTime.now(),
    );
    _lojas[idx] = comCoords;
    notifyListeners();
    await _enfileirarSalvamentoCofre(comCoords);
  }

  void atualizarAnexosLoja(
    String id, {
    List<String>? galeria, List<String>? arquivos, List<String>? musicas,
    List<String>? videos, List<String>? arquivosAudio,
    Map<String, String>? descricoesAnexos,
  }) =>
      _mutarLoja(
        id,
        (l) => PdvLayoutImpressoraHelper.atualizarAnexosLoja(
          l,
          galeria: galeria, arquivos: arquivos, musicas: musicas,
          videos: videos, arquivosAudio: arquivosAudio,
          descricoesAnexos: descricoesAnexos,
        ),
      );

  void atualizarTempoConclusao(String id, int minutos) =>
      _mutarLoja(id, (l) => PdvLayoutImpressoraHelper.atualizarTempoConclusao(l, minutos));

  void atualizarPerguntarBaixaEstoqueAoVender(String id, bool perguntar) =>
      _mutarLoja(
        id,
        (l) => PdvLayoutImpressoraHelper.atualizarPerguntarBaixaEstoqueAoVender(
          l,
          perguntar,
        ),
      );

  void atualizarDescricaoAnexo(String id, String caminho, String descricao) =>
      _mutarLoja(id, (l) => PdvLayoutImpressoraHelper.atualizarDescricaoAnexo(l, caminho, descricao));

  void atualizarSomAlerta(String id, String evento, String som) =>
      _mutarLoja(id, (l) => PdvLayoutImpressoraHelper.atualizarSomAlerta(l, evento, som));

  void atualizarAtalhoTeclado(String id, String tecla, String acao) =>
      _mutarLoja(id, (l) => PdvLayoutImpressoraHelper.atualizarAtalhoTeclado(l, tecla, acao));

  void alternarLayoutExpandido([String? id]) {
    final res = PdvLayoutImpressoraHelper.alternarLayoutExpandido(
      lojas: _lojas, id: id, layoutDesktopGlobal: _layoutDesktopGlobal,
    );
    _layoutDesktopGlobal = res.novoGlobal;
    _aplicarAtualizacaoLayout(res.lojaAtualizada);
  }

  void definirLayoutExpandido(bool ativo, [String? id]) {
    _layoutDesktopGlobal = ativo;
    _aplicarAtualizacaoLayout(PdvLayoutImpressoraHelper.definirLayoutExpandido(
      lojas: _lojas, id: id, ativo: ativo,
    ));
  }

  void definirTipoLayoutMaior(String tipo, [String? id]) {
    _tipoLayoutDesktopGlobal = tipo;
    _aplicarAtualizacaoLayout(PdvLayoutImpressoraHelper.definirTipoLayoutMaior(
      lojas: _lojas, id: id, tipo: tipo,
    ));
  }

  void _aplicarAtualizacaoLayout(Loja? atualizada) {
    if (atualizada != null) {
      final idx = _lojas.indexWhere((l) => l.id == atualizada.id);
      if (idx != -1) _lojas[idx] = atualizada;
      _enfileirarSalvamentoCofre(atualizada);
    }
    notifyListeners();
  }

  Future<void> atualizarListasLoja(
    String id, {
    List<CategoriaLoja>? categorias, List<ItemLoja>? itens,
    List<GrupoComponentesLoja>? gruposComponentes, List<Cliente>? clientes,
    List<Fornecedor>? fornecedores, List<PedidoLoja>? pedidos,
    List<MesaLoja>? mesas, List<MovimentoEstoque>? movimentosEstoque,
    List<PagamentoFuncionario>? pagamentosFuncionarios,
  }) async {
    final indice = _lojas.indexWhere((loja) => loja.id == id);
    if (indice == -1) return;
    final atualizada = PdvGestaoLojaHelper.atualizarColecoesLoja(
      _lojas[indice],
      categorias: categorias, itens: itens, gruposComponentes: gruposComponentes,
      clientes: clientes, fornecedores: fornecedores, pedidos: pedidos,
      mesas: mesas, movimentosEstoque: movimentosEstoque,
      pagamentosFuncionarios: pagamentosFuncionarios,
    );
    _lojas[indice] = atualizada;
    notifyListeners();
    await _enfileirarSalvamentoCofre(atualizada);
    if (movimentosEstoque != null) {
      unawaited(garantirSaldosEstoqueCarregados(id, forcarRecarga: true));
    }
  }

  /// Exclui um pedido/serviço tanto da memória quanto do SQLite (inclusive registros
  /// antigos ou vinculados a corridas de Fretes e Viagens), registrando auditoria.
  Future<void> excluirPedidoHistorico(
    String lojaId,
    PedidoLoja pedido, {
    String autorCpf = '',
    String autorNome = '',
  }) async {
    final idx = _lojas.indexWhere((l) => l.id == lojaId);
    final atualizada = await PdvOperacoesPedidosHelper.excluirPedidoHistorico(
      loja: idx != -1 ? _lojas[idx] : null,
      lojaId: lojaId,
      pedido: pedido,
      autorCpf: autorCpf.isNotEmpty ? autorCpf : (_cpfAtual ?? ''),
      autorNome: autorNome,
    );
    if (atualizada != null && idx != -1) {
      _lojas[idx] = atualizada;
      notifyListeners();
      await _enfileirarSalvamentoCofre(atualizada);
    }
  }

  Future<void> resetarTransacoesLoja(
    String lojaId, {
    String autorCpf = '', String autorNome = '', String autorEmail = '',
  }) async {
    final loja = buscarPorId(lojaId);
    if (loja == null) return;
    await PdvEstoqueFinanceiroHelper.executarResetTransacoes(
      loja: loja, autorCpf: autorCpf, autorNome: autorNome,
      autorEmail: autorEmail, salvarEAtualizar: _salvarEAtualizar,
    );
  }

  Future<bool> quitarPedidoLoja(
    String lojaId, String pedidoId, {
    String formaRecebimento = 'Dinheiro', String autorCpf = '',
    String autorNome = '', String autorEmail = '',
    String comentario = '',
    PedidoLoja? pedidoFallback,
  }) =>
      PdvOperacoesPedidosHelper.executarQuitarPedido(
        loja: buscarPorId(lojaId), pedidoId: pedidoId,
        formaRecebimento: formaRecebimento, autorCpf: autorCpf,
        autorNome: autorNome, autorEmail: autorEmail,
        comentario: comentario,
        pedidoFallback: pedidoFallback,
        salvarEAtualizar: _salvarEAtualizar,
        registrarMovimentoCaixa: registrarMovimentoCaixa,
        registrarAcao: registrarAcao,
      );

  void atualizarMesasLoja(String id, List<MesaLoja> mesas) =>
      _mutarLoja(id, (l) => l.copyWith(mesas: mesas));

  Future<void> alternarLojaAberta(String id, bool aberta) =>
      _mutarLojaAsync(
        id,
        (l) {
          final agora = RelogioRedeService.agora();
          final novoAgendamento = l.agendamento.ativo
              ? l.agendamento.copyWith(
                  sobrescritaManualAte: l.agendamento.proximaTransicaoApos(agora),
                )
              : l.agendamento;
          return l.copyWith(
            aberta: aberta,
            agendamento: novoAgendamento,
            dadosAtualizadosEm: agora,
          );
        },
      );

  Future<void> atualizarFaixasFreteKm(String id, List<FaixaFreteKm> faixas) =>
      _mutarLojaAsync(
        id,
        (l) => l.copyWith(
          faixasFreteKm: faixas,
          dadosAtualizadosEm: RelogioRedeService.agora(),
        ),
      );

  Future<void> atualizarBannersLoja(String id, List<BannerLoja> banners) =>
      _mutarLojaAsync(
        id,
        (l) => l.copyWith(
          bannersLoja: banners,
          dadosAtualizadosEm: RelogioRedeService.agora(),
        ),
      );

  Future<void> atualizarPedidoMinimoEntrega(String id, double valor) =>
      _mutarLojaAsync(
        id,
        (l) => l.copyWith(
          pedidoMinimoEntrega: valor < 0 ? 0.0 : valor,
          dadosAtualizadosEm: RelogioRedeService.agora(),
        ),
      );

  Future<void> atualizarPermitirAgendamentoWeb(String id, bool permitir) =>
      _mutarLojaAsync(
        id,
        (l) => l.copyWith(
          permitirAgendamentoWeb: permitir,
          dadosAtualizadosEm: RelogioRedeService.agora(),
        ),
      );

  void atualizarAcoes(String id, List<RegistroAcao> acoes) =>
      _mutarLoja(id, (l) => l.copyWith(acoes: acoes));

  void registrarAcao(String lojaId, RegistroAcao acao) => _mutarLoja(
        lojaId,
        (l) {
          final prevHash = l.acoes.isNotEmpty ? l.acoes.first.hash : '';
          final acaoEncadeada = acao.encadearCom(prevHash);
          return l.copyWith(acoes: [acaoEncadeada, ...l.acoes]);
        },
      );

  @override
  void mutarLojaInterno(String lojaId, Loja? Function(Loja) mutador) =>
      _mutarLoja(lojaId, mutador);

  @override
  Future<void> salvarEAtualizarInterno(
    Loja atualizada, {
    bool enfileirar = true,
  }) =>
      _salvarEAtualizar(atualizada, enfileirar: enfileirar);

  @override
  Future<void> mutarLojaAsyncInterno(
    String lojaId,
    FutureOr<Loja?> Function(Loja) mutador,
  ) =>
      _mutarLojaAsync(lojaId, mutador);

  void atualizarConfiguracoesImpressora(String id, ConfiguracoesImpressora configuracoes) =>
      PdvSessaoRedeHelper.atualizarConfiguracoesImpressora(
        lojas: _lojas, id: id, configuracoes: configuracoes,
        idLojaColetivaNous: idLojaColetivaNous,
        salvarNoCofre: _salvarLojaNoCofreCorreto,
        onConcluido: notifyListeners,
      );

  void garantirDono(String lojaId, {required String cpf, required String nome}) =>
      _mutarLoja(lojaId, (l) => PdvMembrosCargosHelper.garantirDono(l, cpf: cpf, nome: nome));

  void adicionarMembro(String lojaId, MembroLoja membro) =>
      _mutarLoja(lojaId, (l) => PdvMembrosCargosHelper.adicionarMembro(l, membro));

  Future<void> removerMembro(String lojaId, String cpfMembro) async {
    await _mutarLojaAsync(lojaId, (l) => PdvMembrosCargosHelper.removerMembro(l, cpfMembro));
    await LojasService.removerReferencia(cpfMembro, lojaId);
  }

  Future<void> atualizarPapelMembro(String lojaId, String cpf, PapelMembro papel) =>
      _mutarLojaAsync(lojaId, (l) => PdvMembrosCargosHelper.atualizarPapelMembro(l, cpf, papel));

  Future<void> adicionarCargoLoja(String lojaId, CargoLoja cargo) =>
      _mutarLojaAsync(lojaId, (l) => PdvMembrosCargosHelper.adicionarCargoLoja(l, cargo));

  Future<void> atualizarCargoLoja(String lojaId, CargoLoja cargo) =>
      _mutarLojaAsync(lojaId, (l) => PdvMembrosCargosHelper.atualizarCargoLoja(l, cargo));

  Future<void> removerCargoLoja(String lojaId, String cargoId) =>
      _mutarLojaAsync(lojaId, (l) => PdvMembrosCargosHelper.removerCargoLoja(l, cargoId));

  Future<void> vincularCargoAoMembro(String lojaId, String cpf, String? cargoId) =>
      _mutarLojaAsync(lojaId, (l) => PdvMembrosCargosHelper.vincularCargoAoMembro(l, cpf, cargoId));

  Future<void> atualizarPermissoesCargoNativo(
    String lojaId,
    String papel,
    Map<String, bool> permissoes,
  ) =>
      _mutarLojaAsync(lojaId, (l) => PdvMembrosCargosHelper.atualizarPermissoesCargoNativo(l, papel, permissoes));

  Future<void> sairDaLoja(String lojaId) async {
    final cpf = _cpfAtual;
    if (cpf == null) return;
    final indice = _lojas.indexWhere((loja) => loja.id == lojaId);
    if (indice == -1) return;
    final loja = _lojas[indice];
    _lojas.removeAt(indice);
    notifyListeners();
    await PdvLojasCofreHelper.processarSaidaLoja(loja: loja, cpfUsuario: cpf);
  }
}
