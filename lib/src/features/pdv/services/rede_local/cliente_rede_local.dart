import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:nous/src/core/services/log_diagnostico_service.dart';
import 'package:nous/src/core/services/navigator_key_service.dart';
import 'package:nous/src/features/auth/models/usuario_nous.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/chat/models/mensagem_chat.dart';
import 'package:nous/src/features/pdv/models/dispositivo_loja_info.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/mesa_loja.dart';
import 'package:nous/src/features/pdv/models/movimento_estoque.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/services/rede_local/descoberta_rede_local.dart';
import 'package:nous/src/features/pdv/services/rede_local/despachante_cliente_rede.dart';
import 'package:nous/src/features/pdv/services/rede_local/handlers/cliente_pos_conexao_orquestrador.dart';
import 'package:nous/src/features/pdv/services/rede_local/handlers/cliente_ws_message_handler.dart';
import 'package:nous/src/features/pdv/services/rede_local/handlers/snapshot_loja_cliente_handler.dart';
import 'package:nous/src/features/pdv/services/rede_local/helpers/conexao_segundo_plano_android_service.dart';
import 'package:nous/src/features/pdv/services/rede_local/helpers/envio_http_cliente_helper.dart';
import 'package:nous/src/features/pdv/services/rede_local/helpers/historico_remoto_cliente_helper.dart';
import 'package:nous/src/features/pdv/services/rede_local/helpers/gerenciador_dispositivo_local.dart';
import 'package:nous/src/features/pdv/services/rede_local/helpers/gerenciador_ws_cliente_helper.dart';
import 'package:nous/src/features/pdv/services/rede_local/helpers/sincronizador_preferencias_rede.dart';
import 'package:nous/src/features/pdv/services/rede_local/reconciliador_loja_rede.dart';
import 'package:nous/src/features/pdv/services/rede_local/servidor_rede_local.dart';
import 'package:nous/src/features/pdv/services/rede_local/sincronizador_usuarios_rede.dart';
import 'package:nous/src/features/pdv/services/rede_local/transferencia_arquivos_rede.dart';
import 'package:nous/src/features/pdv/views/widgets/sincronizacao_rede_dialog.dart';

export 'package:nous/src/features/pdv/models/dispositivo_loja_info.dart';

/// Gerencia o Cliente que conecta o celular ao servidor do balcão na rede Wi-Fi.
class ClienteRedeLocal {
  static final ClienteRedeLocal _instancia = ClienteRedeLocal._interno();
  factory ClienteRedeLocal() => _instancia;
  ClienteRedeLocal._interno();

  String? _ipServidor;
  int? _portaServidor;
  PdvProvider? _pdvProvider;
  AuthProvider? _authProvider;
  Loja? _lojaSincronizada;

  final GerenciadorDispositivoLocal _dispLocal = GerenciadorDispositivoLocal();
  final GerenciadorWsClienteHelper _wsHelper = GerenciadorWsClienteHelper();
  final EnvioHttpClienteHelper _httpHelper = EnvioHttpClienteHelper();
  String get _nomeDispositivo => _dispLocal.nomeDispositivo;

  final ValueNotifier<bool> estaConectado = ValueNotifier<bool>(false);
  final ValueNotifier<String?> ultimoErro = ValueNotifier<String?>(null);
  final ValueNotifier<List<DispositivoLojaInfo>> lojasEncontradas =
      ValueNotifier<List<DispositivoLojaInfo>>([]);
  final ValueNotifier<List<TerminalConectadoInfo>> presencasAtivas =
      ValueNotifier<List<TerminalConectadoInfo>>([]);

  final Set<String> _servidoresNovosAlertados = <String>{};
  final Map<String, ({DateTime em, int tentativas, bool recusado})>
      _ultimasFalhasConexaoAuto = {};
  int _sequenciaConexao = 0;

  late final DescobertaRedeLocal _descoberta = DescobertaRedeLocal(
    lojasEncontradas: lojasEncontradas,
    onServidorDescoberto: (info) {
      if (!conectado && !_conectando && _pdvProvider != null) {
        unawaited(_tratarServidorDescoberto(info));
      }
    },
  );

  Future<void> _tratarServidorDescoberto(DispositivoLojaInfo info) async {
    if (ServidorRedeLocal().ativo || conectado || _conectando) return;
    final conhecido = await GerenciadorDispositivoLocal.ehServidorConhecido(
      lojaId: info.lojaId,
      ip: info.ip,
      porta: info.porta,
    );
    if (ServidorRedeLocal().ativo || conectado || _conectando) return;
    if (conhecido) {
      final chaveAddr = '${info.ip}:${info.porta}';
      final falha = _ultimasFalhasConexaoAuto[chaveAddr];
      if (falha != null) {
        if (falha.recusado) return;
        const atrasos = <int>[10, 20, 40, 60];
        final idx = (falha.tentativas - 1).clamp(0, atrasos.length - 1);
        if (DateTime.now().difference(falha.em).inSeconds < atrasos[idx]) {
          return;
        }
      }
      if (_pdvProvider != null) {
        final ok = await conectar(
          ip: info.ip,
          porta: info.porta,
          pdv: _pdvProvider!,
          auth: _authProvider,
        );
        if (!ok) {
          final erro = (ultimoErro.value ?? '').toLowerCase();
          final recusado = erro.contains('recusad') || erro.contains('403');
          final tentativas = (falha?.tentativas ?? 0) + 1;
          _ultimasFalhasConexaoAuto[chaveAddr] = (
            em: DateTime.now(),
            tentativas: tentativas,
            recusado: recusado,
          );
        } else {
          _ultimasFalhasConexaoAuto.remove(chaveAddr);
        }
      }
      return;
    }

    // Servidor aberto ainda não conectado: exibe a tela de sincronização uma vez por sessão.
    final chave = info.lojaId.isNotEmpty
        ? 'loja:${info.lojaId}'
        : 'addr:${info.ip}:${info.porta}';
    if (_servidoresNovosAlertados.contains(chave) ||
        SincronizacaoRedeDialog.dialogoAberto) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (ServidorRedeLocal().ativo ||
          conectado ||
          _conectando ||
          SincronizacaoRedeDialog.dialogoAberto ||
          _servidoresNovosAlertados.contains(chave)) {
        return;
      }
      final ctx = NavigatorKeyService.currentContext;
      if (ctx == null || !ctx.mounted) return;
      _servidoresNovosAlertados.add(chave);
      unawaited(SincronizacaoRedeDialog.mostrar(ctx, modoLogin: true));
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  int _contadorAtualizacaoRemota = 0;
  bool get aplicandoAtualizacaoRemota => _contadorAtualizacaoRemota > 0;

  /// Executa [acao] mantendo [aplicandoAtualizacaoRemota] verdadeiro de forma reentrante,
  /// evitando loop de eco HTTP (`POST /api/loja/atualizar`) quando fluxos remotos salvam lojas.
  Future<T> executarComAtualizacaoRemota<T>(Future<T> Function() acao) async {
    _contadorAtualizacaoRemota++;
    try {
      return await acao();
    } finally {
      _contadorAtualizacaoRemota--;
      if (_contadorAtualizacaoRemota < 0) _contadorAtualizacaoRemota = 0;
    }
  }
  final TransferenciaArquivosRede _transferencia = TransferenciaArquivosRede();
  late final ReconciliadorLojaRede _reconciliador =
      ReconciliadorLojaRede(transferencia: _transferencia);
  late final SincronizadorUsuariosRede _sincronizador = SincronizadorUsuariosRede(
    transferencia: _transferencia,
    reconciliador: _reconciliador,
  );
  final DespachanteClienteRede _despachante = const DespachanteClienteRede();

  bool _conectando = false;
  bool _autoConectando = false;
  bool get conectando => _conectando;

  bool get conectado => _wsHelper.estaConectadoAtivo(estaConectado);
  String? get ipServidor => _ipServidor;
  int? get portaServidor => _portaServidor;
  String? get enderecoServidor =>
      _ipServidor != null && _portaServidor != null ? '$_ipServidor:$_portaServidor' : null;
  Loja? get lojaSincronizada => _lojaSincronizada;
  String get nomeDispositivo => _nomeDispositivo;

  /// Registra escuta do ciclo de vida do Flutter para reconexão imediata quando o app volta à tela no Android/iOS.
  void inicializarMonitoramentoCicloVida() {
    _wsHelper.inicializarMonitoramentoCicloVida(verificarEAutoReconectarNaRetomada);
  }

  /// Verifica a integridade da conexão ao destravar o celular ou retomar o app.
  Future<void> verificarEAutoReconectarNaRetomada() =>
      _wsHelper.verificarEAutoReconectarNaRetomada(
        conectado: conectado,
        conectando: _conectando,
        pdv: _pdvProvider,
        auth: _authProvider,
        tentarAutoConectar: tentarAutoConectarSeDisponivel,
        desconectar: desconectar,
      );

  /// Permite definir o IP/porta do servidor balcão para despachos REST sem WS ativo.
  void configurarServidorManual(String ip, int porta) {
    _ipServidor = ip.trim();
    _portaServidor = porta;
  }

  void vincularAuthProvider(AuthProvider auth) {
    _authProvider = auth;
  }

  /// Atualiza ativamente a identificação do terminal móvel no balcão quando o usuário faz login ou troca de conta.
  Future<void> atualizarIdentidadeUsuario({
    String? cpf,
    String? nome,
    String? apelido,
    String? foto,
  }) =>
      _wsHelper.atualizarIdentidadeUsuario(
        conectado: estaConectado.value,
        nomeDispositivo: _nomeDispositivo,
        pdvProvider: _pdvProvider,
        authProvider: _authProvider,
        cpf: cpf,
        nome: nome,
        apelido: apelido,
        foto: foto,
      );

  /// Notifica o servidor do balcão que o usuário deslogou deste terminal.
  void notificarLogout() => _wsHelper.notificarLogout(
        estaConectado: estaConectado.value,
        nomeDispositivo: _nomeDispositivo,
      );

  Future<String> obterNomeDispositivo() => _dispLocal.obterNomeDispositivo();

  Future<void> salvarNomeDispositivo(String novoNome) =>
      _dispLocal.salvarNomeDispositivo(
        novoNome,
        ws: _wsHelper.socket,
        estaConectado: estaConectado.value,
        cpfLogado: _pdvProvider?.cpfAtual,
      );

  /// Inicia escuta UDP para encontrar servidores de lojas transmitindo no Wi-Fi
  /// acompanhada de radar ativo HTTP pela sub-rede local.
  Future<void> iniciarDescoberta({
    PdvProvider? pdv,
    AuthProvider? auth,
    bool forcar = false,
  }) async {
    SincronizadorPreferenciasRede.garantirRegistrado();
    if (pdv != null) _pdvProvider = pdv;
    if (auth != null) _authProvider = auth;
    await _descoberta.iniciarDescoberta(forcar: forcar);
  }

  void pararDescoberta() {
    _descoberta.pararDescoberta();
  }

  /// Inicia escuta contínua e tenta reconectar automaticamente ao servidor balcão.
  Future<void> tentarAutoConectarSeDisponivel(PdvProvider pdv, [AuthProvider? auth]) async {
    if (_autoConectando || conectado || _conectando || ServidorRedeLocal().ativo) {
      return;
    }
    _autoConectando = true;
    _pdvProvider = pdv;
    if (auth != null) _authProvider = auth;
    try {
      await _wsHelper.tentarAutoConectar(
        pdv: pdv,
        auth: auth,
        conectado: () => conectado,
        conectando: () => _conectando,
        obterLojasEncontradas: () => lojasEncontradas.value,
        iniciarDescoberta: iniciarDescoberta,
        conectar: conectar,
      );
    } finally {
      _autoConectando = false;
    }
  }

  /// Conecta ao servidor no IP e porta especificados (manual ou descoberto).
  Future<bool> conectar({
    required String ip,
    required int porta,
    required PdvProvider pdv,
    AuthProvider? auth,
    bool forcar = false,
  }) async {
    if (ServidorRedeLocal().ativo) {
      debugPrint(
        '[ClienteRedeLocal] Esta máquina já é o Servidor Balcão ativo. Conexão cliente ignorada.',
      );
      return false;
    }
    final ipAlvo = ip.trim();
    if (conectado && _ipServidor == ipAlvo && _portaServidor == porta && !forcar) {
      debugPrint('[ClienteRedeLocal] Conexão já ativa em $ipAlvo:$porta.');
      return true;
    }
    if (_conectando && !forcar) {
      debugPrint(
        '[ClienteRedeLocal] Conexão já em andamento para $ipAlvo:$porta. Ignorando chamada concorrente.',
      );
      return false;
    }

    final seqAtual = ++_sequenciaConexao;
    _conectando = true;
    _wsHelper.marcarDesconexaoManual(false);
    _wsHelper.cancelarTimerReconexao();
    await desconectar(manual: false);
    if (seqAtual != _sequenciaConexao) return false;

    _ipServidor = ipAlvo;
    _portaServidor = porta;
    _pdvProvider = pdv;
    if (auth != null) _authProvider = auth;

    try {
      ultimoErro.value = null;
      await obterNomeDispositivo();
      if (seqAtual != _sequenciaConexao) return false;

      final usuario = await _wsHelper.resolverDadosUsuarioLogado(
        pdvProvider: _pdvProvider,
        authProvider: _authProvider,
      );
      if (seqAtual != _sequenciaConexao) return false;

      // 1. Baixa e consolida o snapshot atualizado da Loja via REST
      final resultadoSnapshot = await SnapshotLojaClienteHandler.obterEConsolidarSnapshot(
        ipServidor: _ipServidor!,
        portaServidor: _portaServidor!,
        cpfLogado: usuario.cpf,
        nomeUsuario: usuario.nome,
        apelidoUsuario: usuario.apelido,
        nomeDispositivo: _nomeDispositivo,
        pdvProvider: _pdvProvider!,
        vincularLojaSeNecessario: _vincularLojaSeNecessario,
      );
      if (seqAtual != _sequenciaConexao) return false;

      if (!resultadoSnapshot.sucesso) {
        ultimoErro.value = resultadoSnapshot.erro;
        _ipServidor = null;
        _portaServidor = null;
        return false;
      }

      _lojaSincronizada = resultadoSnapshot.lojaConsolidada;
      unawaited(
        GerenciadorDispositivoLocal.registrarServidorConhecido(
          lojaId: _lojaSincronizada?.id,
          ip: _ipServidor!,
          porta: _portaServidor!,
        ),
      );
      if (resultadoSnapshot.presencas != null) {
        presencasAtivas.value = resultadoSnapshot.presencas!;
      }

      // 2. Pausa eventual escuta nativa e conecta ao WebSocket do Flutter
      await ConexaoSegundoPlanoAndroidService.pausarEscutaNativa();
      if (seqAtual != _sequenciaConexao) return false;
      await _wsHelper.conectarWebSocket(
        ipServidor: _ipServidor!,
        portaServidor: _portaServidor!,
        nomeDispositivo: _nomeDispositivo,
        usuario: usuario,
        estaConectado: estaConectado,
        onMensagem: _processarMensagemWs,
        onDesconectar: _aoDesconectar,
        omitirLojaInicial: resultadoSnapshot.lojaConsolidada != null,
      );
      if (seqAtual != _sequenciaConexao) {
        await desconectar(manual: false);
        return false;
      }

      unawaited(
        ConexaoSegundoPlanoAndroidService.iniciarPassivo(
          ipServidor: _ipServidor!,
          portaServidor: _portaServidor!,
          cpf: usuario.cpf,
          rotulo: _lojaSincronizada?.nome ?? _ipServidor!,
        ),
      );

      // 3. Orquestração sequencial e resiliente em background pós-conexão
      unawaited(
        ClientePosConexaoOrquestrador.executar(
          ipServidor: _ipServidor!,
          portaServidor: _portaServidor!,
          cpfLogado: usuario.cpf,
          lojaBrutaParaReconciliar: resultadoSnapshot.lojaBrutaParaReconciliar,
          imagensAusentesParaReconciliar: resultadoSnapshot.imagensAusentes,
          fotosUsuariosAusentesParaReconciliar: resultadoSnapshot.fotosUsuariosAusentes,
          pdvProvider: _pdvProvider,
          reconciliarLojaMutua: _reconciliarLojaMutua,
          onLojaSincronizada: (l) => _lojaSincronizada = l,
          curarFotosUsuariosAusentesNoServidor: _curarFotosUsuariosAusentesNoServidor,
          verificarAtualizacaoLocal: verificarAtualizacaoLocal,
          sincronizarIdentidadeUsuario: sincronizarIdentidadeUsuario,
          reconciliarContasComServidor: reconciliarContasComServidor,
          sincronizarPerfisLojasComServidor: sincronizarPerfisLojasComServidor,
          idLojaSincronizada: _lojaSincronizada?.id,
        ),
      );

      return true;
    } catch (e, st) {
      debugPrint('[ClienteRedeLocal] Erro ao conectar ao servidor: $e');
      unawaited(
        LogDiagnosticoService.registrarErro(
          'REDE_LOCAL',
          'Falha ao conectar em $ipAlvo:$porta: $e',
          st,
        ),
      );
      if (seqAtual == _sequenciaConexao) {
        estaConectado.value = false;
        _ipServidor = null;
        _portaServidor = null;
        ultimoErro.value ??= _formatarErroConexao(e, ipAlvo, porta);
      }
      return false;
    } finally {
      if (seqAtual == _sequenciaConexao) {
        _conectando = false;
      }
    }
  }

  static String _formatarErroConexao(Object erro, String ip, int porta) {
    if (erro is TimeoutException) {
      return 'Tempo esgotado ao conectar em $ip:$porta. '
          'Verifique se o Firewall do Windows permite a porta $porta '
          'e se ambos estão na mesma faixa de IP.';
    }
    if (erro is SocketException) {
      final detalhe = (erro.osError?.message ?? erro.message).trim();
      final lower = detalhe.toLowerCase();
      if (lower.contains('refused') || lower.contains('recusou')) {
        return 'Conexão recusada por $ip:$porta. '
            'Confirme se o servidor do balcão está ativo no computador.';
      }
      if (lower.contains('unreachable') || lower.contains('no route')) {
        return 'Endereço $ip:$porta inacessível. '
            'Verifique se o celular e o PC estão na mesma sub-rede Wi-Fi.';
      }
      return 'Erro de rede em $ip:$porta${detalhe.isNotEmpty ? ': $detalhe' : '.'}';
    }
    return 'Não foi possível conectar ao balcão ($ip:$porta): $erro';
  }

  Future<void> _processarMensagemWs(dynamic msg) async {
    final ctx = ClienteWsContext(
      pdvProvider: _pdvProvider,
      authProvider: _authProvider,
      presencasAtivas: presencasAtivas,
      obterLojaSincronizada: () => _lojaSincronizada,
      definirLojaSincronizada: (l) => _lojaSincronizada = l,
      definirAplicandoAtualizacaoRemota: (v) {
        if (v) {
          _contadorAtualizacaoRemota++;
        } else {
          _contadorAtualizacaoRemota--;
          if (_contadorAtualizacaoRemota < 0) _contadorAtualizacaoRemota = 0;
        }
      },
      sincronizarImagensRemotas: _sincronizarImagensRemotas,
      vincularLojaSeNecessario: _vincularLojaSeNecessario,
      enviarLojaCuradaParaServidor: _enviarLojaCuradaParaServidor,
      curarFotosUsuariosAusentesNoServidor: _curarFotosUsuariosAusentesNoServidor,
      sincronizarPerfisLojasComServidor: sincronizarPerfisLojasComServidor,
      processarSinalChamada: _processarSinalChamada,
      baixarImagemRemota: baixarImagemRemota,
      reconciliarPedidosNoServidor: reconciliarPedidosNoServidor,
    );
    await ClienteWsMessageHandler.processarMensagem(msg, ctx);
  }

  void _processarSinalChamada(Map<String, dynamic> dados) {
    final meuCpf =
        (_authProvider?.cpf ?? _pdvProvider?.cpfAtual ?? '').replaceAll(RegExp(r'\D'), '');
    ClienteWsMessageHandler.processarSinalChamada(
      dados: dados,
      meuCpf: meuCpf,
      lojasLocal: _pdvProvider?.lojas,
    );
  }

  void _aoDesconectar() {
    final ipAnterior = _ipServidor;
    final portaAnterior = _portaServidor;
    _wsHelper.tratarDesconexao(
      estaConectado: estaConectado,
      presencasAtivas: presencasAtivas,
      ipServidor: ipAnterior,
      portaServidor: portaAnterior,
      podeReconectar: () => !conectado && !_conectando && _pdvProvider != null,
      onReconectar: () async {
        if (ipAnterior != null && portaAnterior != null) {
          final okDireto = await conectar(
            ip: ipAnterior,
            porta: portaAnterior,
            pdv: _pdvProvider!,
            auth: _authProvider,
          );
          if (okDireto) return true;
        }
        // Failover automático LAN <-> Cloudflare caso a rede tenha mudado
        if (_pdvProvider != null && !conectado && !_conectando) {
          await tentarAutoConectarSeDisponivel(_pdvProvider!, _authProvider);
          return conectado;
        }
        return false;
      },
    );
  }

  Future<void> _vincularLojaSeNecessario(Loja loja) =>
      ClientePosConexaoOrquestrador.vincularLojaSeNecessario(
        loja: loja,
        cpfLogado: _pdvProvider?.cpfAtual ?? _authProvider?.contaAtual?.cpf ?? _authProvider?.cpf,
        pdvProvider: _pdvProvider,
      );

  /// Envia mensagem de chat em tempo real via WebSocket para o servidor (com fallback REST).
  Future<bool> enviarMensagemChat(
    MensagemChat msg, {
    Map<String, dynamic>? payloadCustomizado,
  }) =>
      _despachante.enviarMensagemChat(
        ws: _wsHelper.socket,
        estaConectado: estaConectado.value,
        ipServidor: _ipServidor,
        portaServidor: _portaServidor,
        lojasEncontradas: lojasEncontradas.value,
        msg: msg,
        payloadCustomizado: payloadCustomizado,
        uploadImagem: _enviarUploadImagemParaServidor,
        uploadAnexo: (caminho, subpasta) => _transferencia.enviarUploadAnexoParaServidor(
          ipServidor: _ipServidor,
          portaServidor: _portaServidor,
          caminhoLocal: caminho,
          subpasta: subpasta,
        ),
      );

  /// Envia um evento de controle ou confirmação via WebSocket (ex: mensagem_entregue, mensagem_lida).
  void enviarEventoWs(Map<String, dynamic> payload) => enviarMensagemRaw(payload);

  String? get _cpfRemetenteAtual {
    final c = _authProvider?.contaAtual?.cpf ?? _pdvProvider?.cpfAtual ?? '';
    final limpo = c.replaceAll(RegExp(r'\D'), '');
    return limpo.isEmpty ? null : limpo;
  }

  /// Envia um pedido (novo ou atualizado) realizado no celular para o servidor central da loja.
  /// Usa o canal REST (que persiste e retransmite via WS); se offline/falhar REST, usa WS como fallback.
  Future<bool> enviarPedido(PedidoLoja pedido) async {
    final cpfRem = _cpfRemetenteAtual;
    final enviadoRest = await _despachante.enviarPedido(
      ipServidor: _ipServidor,
      portaServidor: _portaServidor,
      pedido: pedido,
      lojaId: pedido.lojaId.isNotEmpty ? pedido.lojaId : _lojaSincronizada?.id,
      cpfRemetente: cpfRem,
    );
    if (!enviadoRest && estaConectado.value) {
      enviarMensagemRaw({
        'tipo': 'pedido_atualizado',
        'pedido': pedido.toJson(),
      });
    }
    return enviadoRest;
  }

  /// Envia uma movimentação de estoque realizada no celular para o servidor.
  Future<bool> enviarMovimentoEstoque(
    MovimentoEstoque mov, {
    String? lojaId,
  }) =>
      _despachante.enviarMovimentoEstoque(
        ipServidor: _ipServidor,
        portaServidor: _portaServidor,
        mov: mov,
        lojaId: lojaId ?? _lojaSincronizada?.id,
        cpfRemetente: _cpfRemetenteAtual,
      );

  /// Envia atualização de mesa para o servidor central.
  Future<bool> enviarMesa(
    MesaLoja mesa, {
    String? lojaId,
  }) =>
      _despachante.enviarMesa(
        ipServidor: _ipServidor,
        portaServidor: _portaServidor,
        mesa: mesa,
        lojaId: lojaId ?? _lojaSincronizada?.id,
        cpfRemetente: _cpfRemetenteAtual,
      );

  Future<String> enviarUploadImagem(String caminhoLocal) =>
      _enviarUploadImagemParaServidor(caminhoLocal);

  Future<String> enviarUploadAnexo(
    String caminhoLocal, {
    String subpasta = 'timeline_midias',
  }) async {
    if (!conectado || _ipServidor == null || _portaServidor == null) return '';
    return _transferencia.enviarUploadAnexoParaServidor(
      ipServidor: _ipServidor!,
      portaServidor: _portaServidor!,
      caminhoLocal: caminhoLocal,
      subpasta: subpasta,
    );
  }

  Future<String> _enviarUploadImagemParaServidor(String caminhoLocal) =>
      _transferencia.enviarUploadImagemParaServidor(
        ipServidor: _ipServidor,
        portaServidor: _portaServidor,
        caminhoLocal: caminhoLocal,
      );

  Future<bool> _enviarLojaCuradaParaServidor(Loja lojaCurada) =>
      _reconciliador.enviarLojaCuradaParaServidor(
        ipServidor: _ipServidor,
        portaServidor: _portaServidor,
        lojaCurada: lojaCurada,
        cpfRemetente: _authProvider?.cpf ?? _pdvProvider?.cpfAtual,
      );

  Future<Loja> _prepararLojaComUploadsParaServidor(Loja loja) =>
      _reconciliador.prepararLojaComUploadsParaServidor(
        ipServidor: _ipServidor,
        portaServidor: _portaServidor,
        loja: loja,
      );

  /// Envia a atualização completa da loja realizada neste terminal móvel para o servidor central (balcão).
  Future<bool> enviarLojaAtualizada(Loja loja, {bool imediato = false}) =>
      _httpHelper.enviarLojaAtualizada(
        loja: loja,
        ipServidor: _ipServidor,
        portaServidor: _portaServidor,
        conectado: conectado,
        aplicandoAtualizacaoRemota: aplicandoAtualizacaoRemota,
        pdvProvider: _pdvProvider,
        prepararLojaComUploads: _prepararLojaComUploadsParaServidor,
        imediato: imediato,
      );

  /// Desconecta do servidor e encerra todas as conexões e sessões pendentes.
  Future<void> desconectar({bool manual = false}) async {
    _httpHelper.cancelarDebounceEnvioLoja();
    await _wsHelper.fecharConexao(manual: manual);
    if (manual) {
      unawaited(ConexaoSegundoPlanoAndroidService.parar());
    }

    _ipServidor = null;
    _portaServidor = null;
    _lojaSincronizada = null;
    estaConectado.value = false;
    presencasAtivas.value = [];
    pararDescoberta();
  }

  Future<Loja> _reconciliarLojaMutua(
    Loja lojaRemota,
    List<String> imagensAusentesNoServidor,
  ) =>
      _reconciliador.reconciliarLojaMutua(
        ipServidor: _ipServidor,
        portaServidor: _portaServidor,
        lojaRemota: lojaRemota,
        imagensAusentesNoServidor: imagensAusentesNoServidor,
        pdvProvider: _pdvProvider,
        lojaSincronizada: _lojaSincronizada,
        cpfRemetente: _authProvider?.cpf ?? _pdvProvider?.cpfAtual,
      );

  Future<Loja> _sincronizarImagensRemotas(Loja lojaRemota) =>
      _reconciliador.sincronizarImagensRemotas(
        ipServidor: _ipServidor,
        portaServidor: _portaServidor,
        lojaRemota: lojaRemota,
        pdvProvider: _pdvProvider,
        lojaSincronizada: _lojaSincronizada,
      );

  /// Sincroniza a Identidade do Usuário (dados cadastrais e foto) a partir do balcão (autocura mútua).
  Future<void> sincronizarIdentidadeUsuario({AuthProvider? auth}) =>
      _sincronizador.sincronizarIdentidadeUsuario(
        ipServidor: _ipServidor,
        portaServidor: _portaServidor,
        auth: auth ?? _authProvider,
        pdvProvider: _pdvProvider,
      );

  /// Consulta o servidor balcão na rede Wi-Fi local para obter a ficha unificada da conta pelo CPF.
  Future<UsuarioNous?> buscarUsuarioRemoto(String cpf) =>
      _httpHelper.buscarUsuarioRemoto(
        cpf: cpf,
        ipServidor: _ipServidor,
        portaServidor: _portaServidor,
        lojasEncontradas: lojasEncontradas.value,
        iniciarDescoberta: iniciarDescoberta,
        pararDescoberta: pararDescoberta,
        sincronizador: _sincronizador,
        authProvider: _authProvider,
        pdvProvider: _pdvProvider,
      );

  /// Verifica se o balcão possui atualizações do sistema ou APK disponível para download.
  Future<void> verificarAtualizacaoLocal() =>
      _despachante.verificarAtualizacaoLocal(
        ipServidor: _ipServidor,
        portaServidor: _portaServidor,
      );

  /// Consulta e reconcilia bidirecionalmente no servidor balcão o status de pedidos locais.
  Future<List<PedidoLoja>> reconciliarPedidosNoServidor(
    String lojaId,
    List<String> ids, {
    List<PedidoLoja> pedidos = const [],
  }) =>
      _httpHelper.reconciliarPedidosNoServidor(
        ipServidor: _ipServidor,
        portaServidor: _portaServidor,
        lojaId: lojaId,
        ids: ids,
        pedidos: pedidos,
        cpfRemetente: _authProvider?.cpf ?? _pdvProvider?.cpfAtual,
      );

  Future<List<PedidoLoja>> consultarPedidosRemotos({
    required String lojaId,
    required String modo,
    int? limite,
    int offset = 0,
    DateTime? dataInicio,
    DateTime? dataFim,
    StatusPedido? status,
    String clienteId = '',
    String clienteNome = '',
    String termo = '',
  }) =>
      HistoricoRemotoClienteHelper.consultarPedidosRemotos(
        ipServidor: _ipServidor,
        portaServidor: _portaServidor,
        lojaId: lojaId,
        cpfOperador:
            _authProvider?.contaAtual?.cpf ?? _pdvProvider?.cpfAtual ?? '',
        modo: modo,
        limite: limite,
        offset: offset,
        dataInicio: dataInicio,
        dataFim: dataFim,
        status: status,
        clienteId: clienteId,
        clienteNome: clienteNome,
        termo: termo,
      );

  Future<List<Map<String, dynamic>>> consultarEntidadesRemotas({
    required String lojaId,
    required String entidade,
    int? limite,
    int offset = 0,
    DateTime? dataInicio,
    DateTime? dataFim,
    String? itemId,
    String? cpfFuncionario,
  }) =>
      HistoricoRemotoClienteHelper.consultarEntidadesRemotas(
        ipServidor: _ipServidor,
        portaServidor: _portaServidor,
        lojaId: lojaId,
        cpfOperador:
            _authProvider?.contaAtual?.cpf ?? _pdvProvider?.cpfAtual ?? '',
        entidade: entidade,
        limite: limite,
        offset: offset,
        dataInicio: dataInicio,
        dataFim: dataFim,
        itemId: itemId,
        cpfFuncionario: cpfFuncionario,
      );

  Future<bool> enviarCorridaDelivery(
    Map<String, dynamic> payload, {
    bool enfileirarSeFalhar = true,
  }) =>
      HistoricoRemotoClienteHelper.enviarCorridaDelivery(
        ipServidor: _ipServidor,
        portaServidor: _portaServidor,
        payload: payload,
        enfileirarSeFalhar: enfileirarSeFalhar,
      );

  Future<Map<String, dynamic>?> sincronizarCorridasDelivery({
    DateTime? desde,
    String? cpfRemetente,
  }) =>
      HistoricoRemotoClienteHelper.sincronizarCorridasDelivery(
        ipServidor: _ipServidor,
        portaServidor: _portaServidor,
        desde: desde,
        cpfRemetente: cpfRemetente,
      );

  /// Baixa uma imagem remota individual do balcão e salva no armazenamento local.
  Future<String> baixarImagemRemota(String caminhoRemoto, {String? cpf}) =>
      _transferencia.baixarImagemRemota(
        caminhoRemoto: caminhoRemoto,
        ipServidor: _ipServidor,
        portaServidor: _portaServidor,
        cpf: cpf,
        onFotoUsuarioBaixada: (cpfLimpo, pathFinal) => _httpHelper.onFotoUsuarioBaixada(
          cpfLimpo: cpfLimpo,
          pathFinal: pathFinal,
          authProvider: _authProvider,
          pdvProvider: _pdvProvider,
        ),
      );

  /// Baixa um arquivo de áudio/música remoto do balcão e salva no armazenamento local.
  Future<String> baixarAudioRemoto(String caminhoRemoto) =>
      _transferencia.baixarAudioRemoto(
        caminhoRemoto: caminhoRemoto,
        ipServidor: _ipServidor,
        portaServidor: _portaServidor,
      );

  /// Envia um anexo local (ex.: PDF de bibliografia) para o servidor da rede local.
  Future<String> enviarAnexoRemoto(
    String caminhoLocal, {
    String subpasta = 'bibliografia',
  }) =>
      _transferencia.enviarUploadAnexoParaServidor(
        ipServidor: _ipServidor,
        portaServidor: _portaServidor,
        caminhoLocal: caminhoLocal,
        subpasta: subpasta,
      );

  /// Baixa um anexo/documento remoto (ex.: PDF de bibliografia) da rede local.
  Future<String> baixarAnexoRemoto(
    String caminhoRemoto, {
    String subpasta = 'bibliografia',
  }) =>
      _transferencia.baixarAnexoRemoto(
        caminhoRemoto: caminhoRemoto,
        subpasta: subpasta,
        ipServidor: _ipServidor,
        portaServidor: _portaServidor,
      );

  /// Envia a Identidade do Usuário (dados cadastrais, apelido e foto) atualizada para o servidor balcão.
  Future<bool> enviarUsuario(UsuarioNous usuario) => _sincronizador.enviarUsuario(
        ipServidor: _ipServidor,
        portaServidor: _portaServidor,
        usuario: usuario,
      );

  Future<void> _curarFotosUsuariosAusentesNoServidor(List<String> cpfsAusentes) =>
      _sincronizador.curarFotosUsuariosAusentesNoServidor(
        ipServidor: _ipServidor,
        portaServidor: _portaServidor,
        cpfsAusentes: cpfsAusentes,
        pdvProvider: _pdvProvider,
      );

  /// Método público para forçar a sincronização e reconciliação mútua de contas e usuários com o balcão.
  Future<void> reconciliarContasComServidor() =>
      _sincronizador.reconciliarTodasContasLocaisComServidor(
        ipServidor: _ipServidor,
        portaServidor: _portaServidor,
        authProvider: _authProvider,
        pdvProvider: _pdvProvider,
      );

  /// Sincroniza pan-dispositivo todas as lojas e referências associadas ao CPF ativo.
  Future<void> sincronizarPerfisLojasComServidor() =>
      _sincronizador.sincronizarPerfisLojasComServidor(
        ipServidor: _ipServidor,
        portaServidor: _portaServidor,
        authProvider: _authProvider,
        pdvProvider: _pdvProvider,
        lojaSincronizada: _lojaSincronizada,
      );

  /// Notifica o servidor balcão que o membro saiu da loja para desvinculação imediata.
  Future<void> notificarSaidaLoja(String lojaId, String cpf) =>
      _despachante.notificarSaidaLoja(
        ipServidor: _ipServidor,
        portaServidor: _portaServidor,
        lojaId: lojaId,
        cpf: cpf,
      );

  /// Envia payload genérico JSON pelo WebSocket ativo para o servidor balcão.
  void enviarMensagemRaw(Map<String, dynamic> payload) =>
      _wsHelper.enviarMensagemRaw(
        estaConectado: estaConectado.value,
        payload: payload,
      );

  /// Sincroniza bidirecionalmente a Timeline Social com o servidor balcão.
  Future<bool> sincronizarTimelineComServidor() =>
      _httpHelper.sincronizarTimelineComServidor(
        ipServidor: _ipServidor,
        portaServidor: _portaServidor,
        lojasEncontradas: lojasEncontradas.value,
      );

  /// Sincroniza o relógio deste dispositivo com o balcão da rede local sob demanda.
  Future<bool> sincronizarRelogio() => _httpHelper.sincronizarRelogio(
        ipServidor: _ipServidor,
        portaServidor: _portaServidor,
        lojasEncontradas: lojasEncontradas.value,
      );
}
