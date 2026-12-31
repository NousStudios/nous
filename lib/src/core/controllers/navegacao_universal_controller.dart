import 'dart:async';
import 'package:flutter/material.dart';
import 'package:nous/src/core/services/preferencias_soberanas_service.dart';
import 'package:nous/src/features/auth/views/perfil_social_view.dart';
import 'package:nous/src/features/autogestao/views/autogestao_social_view.dart';
import 'package:nous/src/features/autogestao/views/governanca_gestao_view.dart';
import 'package:nous/src/features/busca/views/busca_mapa_view.dart';
import 'package:nous/src/features/chat/views/mensageria_view.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/views/compras_usuario_view.dart';
import 'package:nous/src/features/pdv/views/perfis_pdv_view.dart';
import 'package:nous/src/features/timeline/views/feed_descoberta_view.dart';
import 'package:nous/src/features/timeline/views/player_universal/player_universal_view.dart';

/// Escopo herdado que informa às telas se estão montadas dentro da
/// `CascaNavegacaoUniversalView` (onde a barra já é sobreposta e estática).
class DentroDaCascaUniversalScope extends InheritedWidget {
  final bool dentroDaCasca;

  const DentroDaCascaUniversalScope({
    super.key,
    required this.dentroDaCasca,
    required super.child,
  });

  static bool de(BuildContext context) {
    return context
            .dependOnInheritedWidgetOfExactType<DentroDaCascaUniversalScope>()
            ?.dentroDaCasca ??
        false;
  }

  @override
  bool updateShouldNotify(covariant DentroDaCascaUniversalScope oldWidget) {
    return oldWidget.dentroDaCasca != dentroDaCasca;
  }
}

/// Dados imutáveis da transição atual entre dois módulos da barra universal.
class TransicaoNavegacaoUniversal {
  final int sequencia;
  final int slotOrigem;
  final int subOrigem;
  final int slotDestino;
  final int subDestino;

  /// `+1` quando a tela nova sobe de baixo para cima (giro para cima),
  /// `-1` quando a tela nova desce de cima para baixo (giro para baixo),
  /// `0` quando é troca horizontal entre slots diferentes.
  final int direcaoVertical;

  const TransicaoNavegacaoUniversal({
    required this.sequencia,
    required this.slotOrigem,
    required this.subOrigem,
    required this.slotDestino,
    required this.subDestino,
    required this.direcaoVertical,
  });
}

/// Coordenadas (slot, sub-índice) salvas para um usuário.
class CoordenadasBarraUniversal {
  final int slot;
  final int subIndice;

  const CoordenadasBarraUniversal({
    required this.slot,
    required this.subIndice,
  });
}

/// Controlador soberano da Barra de Navegação Universal do SuperApp Nous.
/// Mantém o estado dos 5 botões duplos, a memória de sub-índice, os motivos
/// de ocultação temporária e a direção de transição do palco de fundo.
class NavegacaoUniversalController extends ChangeNotifier {
  NavegacaoUniversalController._();

  static final NavegacaoUniversalController instancia =
      NavegacaoUniversalController._();

  static const double larguraPadraoBarra = 600.0;
  static const double alturaBarra = 58.0;
  static const double margemInferiorBarra = 16.0;
  static const double espacoReservadoInferior = 92.0;

  final List<int> _memoriaSubIndices = [0, 0, 0, 0, 0];
  final List<bool> _ultimaDirecaoParaCima = [true, true, true, true, true];
  final Set<String> _motivosOcultacao = <String>{};

  int _slotAtivo = 2;
  int _subIndiceAtivo = 0;
  int _sequencia = 0;
  bool _cascaMontada = false;
  TransicaoNavegacaoUniversal? _ultimaTransicao;
  Loja? _lojaDestinoMapaPendente;

  int get slotAtivo => _slotAtivo;
  int get subIndiceAtivo => _subIndiceAtivo;
  bool get cascaMontada => _cascaMontada;
  bool get barraOculta => _motivosOcultacao.isNotEmpty;
  TransicaoNavegacaoUniversal? get ultimaTransicao => _ultimaTransicao;
  List<int> get memoriaSubIndices => List<int>.unmodifiable(_memoriaSubIndices);

  int subIndiceDoSlot(int slot) {
    if (slot < 0 || slot >= _memoriaSubIndices.length) return 0;
    return _memoriaSubIndices[slot];
  }

  bool ultimaDirecaoParaCimaDoSlot(int slot) {
    if (slot < 0 || slot >= _ultimaDirecaoParaCima.length) return true;
    return _ultimaDirecaoParaCima[slot];
  }

  Loja? consumirLojaDestinoMapa() {
    final loja = _lojaDestinoMapaPendente;
    _lojaDestinoMapaPendente = null;
    return loja;
  }

  void registrarCascaMontada({
    required int slotInicial,
    required int subIndiceInicial,
    Loja? lojaDestinoMapaInicial,
  }) {
    final slotValido = slotInicial.clamp(0, 4);
    final subValido = subIndiceInicial.clamp(0, 1);
    _cascaMontada = true;
    _motivosOcultacao.clear();
    _slotAtivo = slotValido;
    _subIndiceAtivo = subValido;
    _memoriaSubIndices[slotValido] = subValido;
    _ultimaTransicao = null;
    _lojaDestinoMapaPendente = lojaDestinoMapaInicial;
  }

  void desregistrarCasca() {
    _cascaMontada = false;
    _motivosOcultacao.clear();
  }

  void definirOcultoPorMotivo(String motivo, bool oculto) {
    final mudou = oculto
        ? _motivosOcultacao.add(motivo)
        : _motivosOcultacao.remove(motivo);
    if (mudou) {
      notifyListeners();
    }
  }

  void limparMotivosOcultacao() {
    if (_motivosOcultacao.isNotEmpty) {
      _motivosOcultacao.clear();
      notifyListeners();
    }
  }

  void sincronizarMemoriaSlot(int slot, int subIndice) {
    if (slot < 0 || slot > 4) return;
    _memoriaSubIndices[slot] = subIndice.clamp(0, 1);
  }

  /// Altera a posição visual do slot 0 de volta para "Compras e Carteira"
  /// quando um novo item é adicionado ao carrinho.
  void focarCarrinhoSeNecessario() {
    if (_memoriaSubIndices[0] == 1) {
      _memoriaSubIndices[0] = 0;
      notifyListeners();
    }
  }

  /// Gira um dos 5 botões duplos e atualiza a tela de trás na mesma direção.
  void girarSlot(
    int slot,
    bool paraCima, {
    String cpf = '',
    bool salvarPreferencia = true,
  }) {
    final slotValido = slot.clamp(0, 4);
    final subAtual = _memoriaSubIndices[slotValido];
    final alvoPreferido = paraCima ? 0 : 1;
    final subDestino =
        subAtual == alvoPreferido ? (subAtual == 0 ? 1 : 0) : alvoPreferido;
    _ultimaDirecaoParaCima[slotValido] = paraCima;
    _memoriaSubIndices[slotValido] = subDestino;
    navegarPara(
      slotValido,
      subDestino,
      paraCima: paraCima,
      cpf: cpf,
      salvarPreferencia: salvarPreferencia,
    );
  }

  /// Seleciona um slot ao tocar diretamente no ícone.
  void tocarSlot(
    int slot, {
    String cpf = '',
    bool salvarPreferencia = true,
  }) {
    final slotValido = slot.clamp(0, 4);
    final subDestino = _memoriaSubIndices[slotValido];
    if (slotValido == _slotAtivo && subDestino == _subIndiceAtivo) return;
    navegarPara(
      slotValido,
      subDestino,
      paraCima: null,
      cpf: cpf,
      salvarPreferencia: salvarPreferencia,
    );
  }

  void navegarPara(
    int slot,
    int subIndice, {
    bool? paraCima,
    String cpf = '',
    bool salvarPreferencia = true,
    Loja? lojaDestinoMapa,
  }) {
    final slotValido = slot.clamp(0, 4);
    final subValido = subIndice.clamp(0, 1);

    if (lojaDestinoMapa != null) {
      _lojaDestinoMapaPendente = lojaDestinoMapa;
    }

    if (slotValido == _slotAtivo &&
        subValido == _subIndiceAtivo &&
        paraCima == null &&
        lojaDestinoMapa == null) {
      return;
    }

    final slotOrigem = _slotAtivo;
    final subOrigem = _subIndiceAtivo;
    final direcaoVertical = paraCima == null ? 0 : (paraCima ? 1 : -1);

    _slotAtivo = slotValido;
    _subIndiceAtivo = subValido;
    _memoriaSubIndices[slotValido] = subValido;
    if (paraCima != null) {
      _ultimaDirecaoParaCima[slotValido] = paraCima;
    }
    _sequencia++;
    _ultimaTransicao = TransicaoNavegacaoUniversal(
      sequencia: _sequencia,
      slotOrigem: slotOrigem,
      subOrigem: subOrigem,
      slotDestino: slotValido,
      subDestino: subValido,
      direcaoVertical: direcaoVertical,
    );
    _motivosOcultacao.clear();

    if (salvarPreferencia && !(slotValido == 1 && subValido == 1)) {
      unawaited(salvarUltimaAba(cpf, slotValido, subValido));
    }

    notifyListeners();
  }

  void resetarParaPadrao() {
    _memoriaSubIndices
      ..[0] = 0
      ..[1] = 0
      ..[2] = 0
      ..[3] = 0
      ..[4] = 0;
    _ultimaDirecaoParaCima
      ..[0] = true
      ..[1] = true
      ..[2] = true
      ..[3] = true
      ..[4] = true;
    _slotAtivo = 2;
    _subIndiceAtivo = 0;
    _ultimaTransicao = null;
    _lojaDestinoMapaPendente = null;
    _motivosOcultacao.clear();
  }

  static String _chaveUltimaAba(String cpf) {
    final norm = cpf.replaceAll(RegExp(r'\D'), '');
    return 'nav_ultima_aba_${norm.isEmpty ? 'visitante' : norm}';
  }

  static Future<void> salvarUltimaAba(
    String cpf,
    int slot,
    int subIndice,
  ) async {
    if (cpf.trim().isEmpty) return;
    await PreferenciasSoberanasService.salvarTexto(
      _chaveUltimaAba(cpf),
      '$slot:$subIndice',
    );
  }

  static Future<CoordenadasBarraUniversal> obterCoordenadasIniciaisPorCpf(
    String cpf,
  ) async {
    if (cpf.trim().isEmpty) {
      return const CoordenadasBarraUniversal(slot: 2, subIndice: 0);
    }
    final salvo =
        await PreferenciasSoberanasService.obterTexto(_chaveUltimaAba(cpf));
    if (salvo == null || !salvo.contains(':')) {
      return const CoordenadasBarraUniversal(slot: 2, subIndice: 0);
    }
    final partes = salvo.split(':');
    final slot = int.tryParse(partes[0]) ?? 2;
    final subIndice = int.tryParse(partes[1]) ?? 0;
    if (slot < 0 || slot > 4 || subIndice < 0 || subIndice > 1) {
      return const CoordenadasBarraUniversal(slot: 2, subIndice: 0);
    }
    return CoordenadasBarraUniversal(slot: slot, subIndice: subIndice);
  }

  static Widget construirPaginaPorSlot(
    int slot,
    int subIndice, {
    Loja? lojaDestinoMapa,
  }) {
    if (slot == 0) {
      return subIndice == 0
          ? const ComprasUsuarioView()
          : const PerfisPdvView();
    } else if (slot == 1) {
      return subIndice == 0
          ? const PerfilSocialView(mostrarBotaoVoltar: false)
          : const MensageriaView(
              modoLoja: false,
              mostrarBotaoVoltar: true,
            );
    } else if (slot == 2) {
      return subIndice == 0
          ? BuscaMapaView(lojaDestinoInicial: lojaDestinoMapa)
          : const PlayerUniversalView();
    } else if (slot == 3) {
      return subIndice == 0
          ? const FeedDescobertaView(apenasAmigos: false)
          : const FeedDescobertaView(apenasAmigos: true);
    } else {
      return subIndice == 0
          ? const AutogestaoSocialView()
          : const GovernancaGestaoView();
    }
  }
}
