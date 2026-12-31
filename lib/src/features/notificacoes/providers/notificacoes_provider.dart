import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:nous/src/core/services/preferencias_soberanas_service.dart';
import 'package:nous/src/features/notificacoes/models/convite_loja.dart';
import 'package:nous/src/features/notificacoes/services/convites_service.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/services/rede_local/cliente_rede_local.dart';
import 'package:nous/src/features/pdv/services/rede_local/servidor_rede_local.dart';

class NotificacoesProvider extends ChangeNotifier {
  static NotificacoesProvider? _instanciaAtiva;
  static NotificacoesProvider? get instanciaAtiva => _instanciaAtiva;

  String? _cpfAtual;
  List<ConviteLoja> _convites = [];

  final Set<String> _notificacoesDispensadasSessao = {};
  final Map<String, Set<String>> _notificacoesDispensadasPorLoja = {};
  StreamSubscription<Set<String>>? _inscricaoPrefs;

  NotificacoesProvider() {
    _instanciaAtiva = this;
    _inscricaoPrefs =
        PreferenciasSoberanasService.aoAtualizarRemotas.listen((chaves) {
      final cpf = _cpfAtual;
      if (cpf == null || cpf.isEmpty) return;
      final chave = _chaveDispensadasUsuario;
      if (chaves.contains(chave)) {
        carregarParaCpf(cpf);
      }
    });
  }

  @override
  void dispose() {
    _inscricaoPrefs?.cancel();
    if (_instanciaAtiva == this) {
      _instanciaAtiva = null;
    }
    super.dispose();
  }

  String? get cpfAtual => _cpfAtual;

  List<ConviteLoja> get convites => List.unmodifiable(_convites);

  int get quantidadePendentes => _convites.length;

  int get quantidadeConvitesAtivos => _convites
      .where((c) => !estaDispensadaNaSessao('convite_${c.id}'))
      .length;

  bool get temConvitesPendentes => _convites.isNotEmpty;

  bool estaDispensadaNaSessao(String id) =>
      _notificacoesDispensadasSessao.contains(id);

  bool estaDispensadaNaLoja(String lojaId, String id) {
    if (_notificacoesDispensadasSessao.contains(id)) return true;
    final setLoja = _notificacoesDispensadasPorLoja[lojaId];
    return setLoja != null && setLoja.contains(id);
  }

  Set<String> obterDispensadasPorLoja(String lojaId) {
    return _notificacoesDispensadasPorLoja[lojaId] ?? const <String>{};
  }

  Future<void> carregarDispensadasLoja(String lojaId) async {
    try {
      final lista = await PreferenciasSoberanasService.obterLista(
        'nous_notificacoes_dispensadas_loja_$lojaId',
      );
      if (lista.isNotEmpty) {
        _notificacoesDispensadasPorLoja
            .putIfAbsent(lojaId, () => <String>{})
            .addAll(lista);
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> dispensarNotificacoesLoja(
    String lojaId,
    Iterable<String> ids, {
    bool originadoDaRede = false,
  }) async {
    if (ids.isEmpty) return;
    final setLoja = _notificacoesDispensadasPorLoja.putIfAbsent(
      lojaId,
      () => <String>{},
    );
    setLoja.addAll(ids);
    notifyListeners();

    try {
      await PreferenciasSoberanasService.salvarLista(
        'nous_notificacoes_dispensadas_loja_$lojaId',
        setLoja.toList(),
      );
    } catch (_) {}

    if (!originadoDaRede) {
      final payload = {
        'tipo': 'notificacoes_loja_limpas',
        'lojaId': lojaId,
        'ids': ids.toList(),
      };
      if (ServidorRedeLocal().ativo) {
        ServidorRedeLocal().notificarTodos(payload);
      } else if (ClienteRedeLocal().conectado) {
        ClienteRedeLocal().enviarEventoWs(payload);
      } else {
        final cpfLimpo = (_cpfAtual ?? '').replaceAll(RegExp(r'\D'), '');
        final chavePend = cpfLimpo.length == 11
            ? 'nous_dispensas_pendentes_envio_$cpfLimpo'
            : 'nous_dispensas_pendentes_envio';
        final pend = await PreferenciasSoberanasService.obterLista(chavePend);
        if (!pend.contains(lojaId)) {
          await PreferenciasSoberanasService.salvarLista(
            chavePend,
            [...pend, lojaId],
            notificarRede: false,
          );
        }
      }
    }
  }

  /// Drena dispensas de notificações de loja feitas offline pelo CPF ativo ao reconectar no balcão.
  Future<void> drenarDispensasOffline() async {
    if (!ClienteRedeLocal().conectado) return;
    final cpfLimpo = (_cpfAtual ?? '').replaceAll(RegExp(r'\D'), '');
    if (cpfLimpo.length != 11) return;
    try {
      final chavePend = 'nous_dispensas_pendentes_envio_$cpfLimpo';
      final pendentes = await PreferenciasSoberanasService.obterLista(chavePend);
      if (pendentes.isEmpty) return;
      for (final lojaId in pendentes) {
        await carregarDispensadasLoja(lojaId);
        final ids = obterDispensadasPorLoja(lojaId).toList();
        if (ids.isNotEmpty) {
          ClienteRedeLocal().enviarEventoWs({
            'tipo': 'notificacoes_loja_limpas',
            'lojaId': lojaId,
            'ids': ids,
          });
        }
      }
      await PreferenciasSoberanasService.salvarLista(
        chavePend,
        const [],
        notificarRede: false,
      );
    } catch (_) {}
  }

  String get _chaveDispensadasUsuario {
    final cpfLimpo = (_cpfAtual ?? '').replaceAll(RegExp(r'\D'), '');
    return 'nous_notificacoes_dispensadas_usuario_$cpfLimpo';
  }

  Future<void> _persistirDispensadasUsuario() async {
    final cpfLimpo = (_cpfAtual ?? '').replaceAll(RegExp(r'\D'), '');
    if (cpfLimpo.isEmpty) return;
    try {
      await PreferenciasSoberanasService.salvarLista(
        _chaveDispensadasUsuario,
        _notificacoesDispensadasSessao.toList(),
      );
    } catch (_) {}
  }

  void dispensarNaSessao(String id) {
    _notificacoesDispensadasSessao.add(id);
    _persistirDispensadasUsuario();
    notifyListeners();
  }

  void dispensarTodasNaSessao(Iterable<String> ids) {
    if (ids.isEmpty) return;
    _notificacoesDispensadasSessao.addAll(ids);
    _persistirDispensadasUsuario();
    notifyListeners();
  }

  void restaurarDispensadasSessao() {
    _notificacoesDispensadasSessao.clear();
    _notificacoesDispensadasPorLoja.clear();
    notifyListeners();
  }

  int _sequenciaCarga = 0;

  Future<void> carregarParaCpf(String cpf) async {
    final seqAtual = ++_sequenciaCarga;
    final cpfLimpo = cpf.replaceAll(RegExp(r'\D'), '');
    final cpfAtualLimpo = (_cpfAtual ?? '').replaceAll(RegExp(r'\D'), '');
    final trocouCpf = _cpfAtual != null && cpfAtualLimpo != cpfLimpo;
    _cpfAtual = cpf;
    final novasDispensasUsuario = <String>{};
    if (cpfLimpo.isNotEmpty) {
      try {
        final salvas = await PreferenciasSoberanasService.obterLista(
          'nous_notificacoes_dispensadas_usuario_$cpfLimpo',
        );
        novasDispensasUsuario.addAll(salvas);
      } catch (_) {}
    }
    if (seqAtual != _sequenciaCarga) return;

    // Recarrega dispensas das lojas já abertas em memória em paralelo sem apagá-las antes do await.
    final lojasSnapshot =
        trocouCpf ? const <String>[] : _notificacoesDispensadasPorLoja.keys.toList();
    final dispensasPorLojaLidas = <String, Set<String>>{};
    if (lojasSnapshot.isNotEmpty) {
      await Future.wait(
        lojasSnapshot.map((lojaId) async {
          try {
            final salvasLoja = await PreferenciasSoberanasService.obterLista(
              'nous_notificacoes_dispensadas_loja_$lojaId',
            );
            dispensasPorLojaLidas[lojaId] = salvasLoja.toSet();
          } catch (_) {}
        }),
      );
    }
    if (seqAtual != _sequenciaCarga) return;

    final convitesCarregados = await ConvitesService.carregar(cpf);
    if (seqAtual != _sequenciaCarga) return;

    _notificacoesDispensadasSessao
      ..clear()
      ..addAll(novasDispensasUsuario);
    if (trocouCpf) {
      _notificacoesDispensadasPorLoja.clear();
    } else {
      for (final entry in dispensasPorLojaLidas.entries) {
        _notificacoesDispensadasPorLoja[entry.key] = {
          ...(_notificacoesDispensadasPorLoja[entry.key] ?? const {}),
          ...entry.value,
        };
      }
    }
    _convites = convitesCarregados;
    notifyListeners();
  }

  Future<void> recarregarSeuCpf() async {
    if (_cpfAtual != null && _cpfAtual!.isNotEmpty) {
      await carregarParaCpf(_cpfAtual!);
    }
  }

  Future<void> limpar() async {
    _sequenciaCarga++;
    _cpfAtual = null;
    _convites = [];
    _notificacoesDispensadasSessao.clear();
    _notificacoesDispensadasPorLoja.clear();
    notifyListeners();
  }

  Future<void> enviarConvite(ConviteLoja convite, {Loja? loja}) async {
    await ConvitesService.adicionar(convite.cpfConvidado, convite, loja: loja);
    if (_cpfAtual != null &&
        _cpfAtual!.replaceAll(RegExp(r'\D'), '') ==
            convite.cpfConvidado.replaceAll(RegExp(r'\D'), '')) {
      await carregarParaCpf(_cpfAtual!);
    }
  }

  Future<void> adicionarNotificacao(ConviteLoja notificacao, {Loja? loja}) async {
    await enviarConvite(notificacao, loja: loja);
  }

  Future<void> aceitar(String conviteId) async {
    final cpf = _cpfAtual;
    if (cpf == null) return;
    await ConvitesService.remover(cpf, conviteId);
    _convites = _convites.where((c) => c.id != conviteId).toList();
    notifyListeners();
  }

  Future<void> recusar(String conviteId) async {
    final cpf = _cpfAtual;
    if (cpf == null) return;
    await ConvitesService.remover(cpf, conviteId);
    _convites = _convites.where((c) => c.id != conviteId).toList();
    notifyListeners();
  }
}