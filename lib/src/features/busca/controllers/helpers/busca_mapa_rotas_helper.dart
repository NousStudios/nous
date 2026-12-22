import 'dart:async';

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:nous/src/features/busca/controllers/busca_mapa_controller.dart';
import 'package:nous/src/features/busca/controllers/helpers/busca_mapa_coordenadas_helper.dart';
import 'package:nous/src/features/busca/controllers/helpers/busca_mapa_navegacao_helper.dart';
import 'package:nous/src/features/busca/controllers/helpers/busca_mapa_projetos_helper.dart';
import 'package:nous/src/features/busca/models/projeto_comunitario.dart';
import 'package:nous/src/features/busca/services/mapa_espelhamento_service.dart';
import 'package:nous/src/features/busca/services/mapa_geo_service.dart';
import 'package:nous/src/features/busca/services/notificacao_rotas_android_service.dart';

class BuscaMapaRotasHelper {
  const BuscaMapaRotasHelper._();

  static void _moverCameraSuave(
    BuscaMapaController c,
    LatLng destino,
    double zoom, {
    required bool Function() estaDisposto,
    double? rotacaoGraus,
  }) {
    if (estaDisposto()) return;
    BuscaMapaNavegacaoHelper.moverCamera(
      c.mapController,
      destino,
      zoom,
      onAnimarCamera: c.onAnimarCamera,
      rotacaoGraus: rotacaoGraus,
    );
  }

  static void _moverCameraNavegacao(
    BuscaMapaController c,
    LatLng alvo, {
    required bool Function() estaDisposto,
  }) {
    _moverCameraSuave(
      c,
      alvo,
      18.6,
      estaDisposto: estaDisposto,
      rotacaoGraus: c.mapaFixoAoNorte ? 0.0 : -c.rumoUsuarioGraus,
    );
  }

  static void _publicarEspelhamento(
    BuscaMapaController c, {
    required bool ativo,
  }) {
    BuscaMapaNavegacaoHelper.publicarEspelhamento(
      cpfAtivo: c.cpfAtivo,
      ativo: ativo,
      origem: c.origemRota,
      origemLabel: c.origemRotaLabel,
      destino: c.destinoRota,
      destinoLabel: c.destinoRotaLabel,
      posicaoUsuario: c.posicaoUsuario,
      heading: c.rumoUsuarioGraus,
      rota: c.rotaAtual,
    );
  }

  static void atualizarPosicaoTempoReal(
    BuscaMapaController c,
    LatLng pos, {
    double? headingGraus,
    required bool Function() estaDisposto,
    required VoidCallback notificar,
    required DateTime? ultimoRecalculoRota,
    required void Function(DateTime) onAtualizarUltimoRecalculo,
  }) {
    final anterior = c.posicaoUsuario;
    c.posicaoUsuario = pos;
    if (headingGraus != null && headingGraus >= 0) {
      c.rumoUsuarioGraus = headingGraus;
    } else if (anterior != null &&
        MapaGeoService.distanciaMetros(anterior, pos) > 3) {
      c.rumoUsuarioGraus =
          BuscaMapaCoordenadasHelper.calcularAzimuteGraus(anterior, pos);
    }

    if (c.navegandoAoVivo) {
      final rota = c.rotaAtual;
      if (rota != null) {
        final progresso = BuscaMapaNavegacaoHelper.calcularProgressoPasso(
          rota,
          pos,
          c.indicePassoAtual,
        );
        c.indicePassoAtual = progresso.indice;
        c.distanciaProximoPassoMetros = progresso.distanciaMetros;

        final desvio = BuscaMapaNavegacaoHelper.distanciaMinimaAteRota(
          pos,
          rota.pontos,
        );
        final agora = DateTime.now();
        final podeRecalcular = ultimoRecalculoRota == null ||
            agora.difference(ultimoRecalculoRota).inSeconds >= 10;
        if (desvio > 45.0 &&
            podeRecalcular &&
            !c.modoEspelhadoRemoto &&
            c.destinoRota != null) {
          onAtualizarUltimoRecalculo(agora);
          c.origemRota = pos;
          unawaited(
            tracarRotaPara(
              c,
              destino: c.destinoRota!,
              destinoLabel: c.destinoRotaLabel,
              manterNavegacaoAtiva: true,
              estaDisposto: estaDisposto,
              notificar: notificar,
            ),
          );
        }
      }
      if (c.seguirCameraNaNavegacao) {
        _moverCameraNavegacao(c, pos, estaDisposto: estaDisposto);
      }
      if (!c.modoEspelhadoRemoto) {
        _publicarEspelhamento(c, ativo: true);
      }
    }
    notificar();
  }

  static void alternarNavegacaoAoVivo(
    BuscaMapaController c, {
    required bool Function() estaDisposto,
    required VoidCallback notificar,
  }) {
    c.navegandoAoVivo = !c.navegandoAoVivo;
    c.modoEspelhadoRemoto = false;
    c.seguirCameraNaNavegacao = true;
    c.indicePassoAtual = 0;
    c.distanciaProximoPassoMetros = null;
    c.painelBuscaExpandido = false;
    if (c.navegandoAoVivo) {
      final pts = c.rotaAtual?.pontos ?? const [];
      if (pts.length >= 2) {
        c.rumoUsuarioGraus =
            BuscaMapaCoordenadasHelper.calcularAzimuteGraus(pts[0], pts[1]);
      }
      _moverCameraNavegacao(
        c,
        c.posicaoUsuario ?? (pts.isNotEmpty ? pts.first : c.centroReferencia),
        estaDisposto: estaDisposto,
      );
      _publicarEspelhamento(c, ativo: true);
      final passos = c.rotaAtual?.passos ?? const [];
      final passo = (c.indicePassoAtual >= 0 && c.indicePassoAtual < passos.length)
          ? passos[c.indicePassoAtual]
          : null;
      unawaited(
        NotificacaoRotasAndroidService.atualizarRotaPropria(
          ativa: true,
          destinoLabel: c.destinoRotaLabel,
          instrucaoAtual: passo?.instrucao ?? '',
          duracaoFormatada: c.rotaAtual?.duracaoFormatada ?? '',
          distanciaFormatada: c.rotaAtual?.distanciaFormatada ?? '',
          horarioChegada: c.rotaAtual?.horarioChegadaFormatado ?? '',
        ),
      );
    } else {
      _publicarEspelhamento(c, ativo: false);
      unawaited(NotificacaoRotasAndroidService.atualizarRotaPropria(ativa: false));
      _moverCameraSuave(
        c,
        c.posicaoUsuario ?? c.centroReferencia,
        15.8,
        estaDisposto: estaDisposto,
        rotacaoGraus: 0.0,
      );
    }
    notificar();
  }

  static void aplicarEstadoEspelhado(
    BuscaMapaController c,
    EstadoNavegacaoEspelhada estado, {
    required bool Function() estaDisposto,
    required VoidCallback notificar,
  }) {
    if (estaDisposto()) return;
    if (estado.ativo) {
      final eraAtivo = c.navegandoAoVivo;
      c.modoEspelhadoRemoto = true;
      c.modoRota = true;
      c.navegandoAoVivo = true;
      c.painelBuscaExpandido = false;
      c.origemRota = estado.origem ?? c.origemRota;
      c.origemRotaLabel = estado.origemLabel;
      c.destinoRota = estado.destino ?? c.destinoRota;
      c.destinoRotaLabel = estado.destinoLabel;
      final rotaEspelhada = estado.toResultadoRota();
      if (rotaEspelhada != null) {
        c.rotaAtual = rotaEspelhada;
        if (!eraAtivo) c.onRotaCalculada?.call();
      }
      if (estado.atual != null) {
        c.posicaoUsuario = estado.atual;
      }
      c.rumoUsuarioGraus = estado.heading;
      _moverCameraNavegacao(
        c,
        c.posicaoUsuario ??
            (c.rotaAtual?.pontos.isNotEmpty == true
                ? c.rotaAtual!.pontos.first
                : c.centroReferencia),
        estaDisposto: estaDisposto,
      );
      notificar();
    } else if (c.modoEspelhadoRemoto) {
      fecharModoRota(c, notificar: notificar);
      _moverCameraSuave(
        c,
        c.posicaoUsuario ?? c.centroReferencia,
        15.8,
        estaDisposto: estaDisposto,
        rotacaoGraus: 0.0,
      );
    }
  }

  static void abrirModoRota(
    BuscaMapaController c, {
    required VoidCallback notificar,
  }) {
    c.modoRota = true;
    c.painelBuscaExpandido = false;
    c.origemRota ??= c.centroReferencia;
    c.origemRotaLabel =
        c.posicaoUsuario != null ? 'Seu local' : c.enderecoUsuarioResumo;
    notificar();
  }

  static void fecharModoRota(
    BuscaMapaController c, {
    required VoidCallback notificar,
  }) {
    final estavaNavegando = c.navegandoAoVivo && !c.modoEspelhadoRemoto;
    c.modoRota = false;
    c.navegandoAoVivo = false;
    c.modoEspelhadoRemoto = false;
    c.rotaAtual = null;
    c.paradasRota = [];
    c.destinoRota = null;
    c.destinoRotaLabel = '';
    if (estavaNavegando) {
      _publicarEspelhamento(c, ativo: false);
    }
    unawaited(NotificacaoRotasAndroidService.atualizarRotaPropria(ativa: false));
    notificar();
  }

  static Future<void> tracarRotaPara(
    BuscaMapaController c, {
    required LatLng destino,
    required String destinoLabel,
    bool manterNavegacaoAtiva = false,
    required bool Function() estaDisposto,
    required VoidCallback notificar,
  }) async {
    c.modoRota = true;
    c.painelBuscaExpandido = false;
    c.limparSelecaoEntidade();
    final origem = c.origemRota ?? c.centroReferencia;
    c.origemRota = origem;
    c.destinoRota = destino;
    c.destinoRotaLabel = destinoLabel;
    c.calculandoRota = true;
    notificar();

    final coordsParadas = c.paradasRota
        .where((p) => p.coordenada != null)
        .map((p) => p.coordenada!)
        .toList();

    final rota = await MapaGeoService.calcularRota(
      origem: origem,
      destino: destino,
      origemLabel: c.origemRotaLabel,
      destinoLabel: destinoLabel,
      paradas: coordsParadas,
    );
    if (estaDisposto()) return;
    c.rotaAtual = rota;
    c.indicePassoAtual = 0;
    c.distanciaProximoPassoMetros = null;
    c.calculandoRota = false;

    if (!manterNavegacaoAtiva) {
      BuscaMapaNavegacaoHelper.ajustarCameraParaRota(c.mapController, rota);
    } else if (!c.modoEspelhadoRemoto) {
      _publicarEspelhamento(c, ativo: true);
    }
    c.onRotaCalculada?.call();
    notificar();
  }

  static Future<void> inverterOrigemDestino(
    BuscaMapaController c, {
    required bool Function() estaDisposto,
    required VoidCallback notificar,
  }) async {
    if (c.origemRota == null || c.destinoRota == null) return;
    final tmpCoord = c.origemRota!;
    final tmpLabel = c.origemRotaLabel;
    c.origemRota = c.destinoRota;
    c.origemRotaLabel = c.destinoRotaLabel;
    c.paradasRota = c.paradasRota.reversed.toList();
    await tracarRotaPara(
      c,
      destino: tmpCoord,
      destinoLabel: tmpLabel,
      estaDisposto: estaDisposto,
      notificar: notificar,
    );
  }

  static Future<void> definirOrigemRota(
    BuscaMapaController c, {
    required LatLng coordenada,
    required String label,
    bool recalcular = true,
    required bool Function() estaDisposto,
    required VoidCallback notificar,
  }) async {
    c.origemRota = coordenada;
    c.origemRotaLabel = label;
    if (recalcular && c.destinoRota != null) {
      await tracarRotaPara(
        c,
        destino: c.destinoRota!,
        destinoLabel: c.destinoRotaLabel,
        estaDisposto: estaDisposto,
        notificar: notificar,
      );
      return;
    }
    _moverCameraSuave(c, coordenada, 16.0, estaDisposto: estaDisposto);
    notificar();
  }

  static Future<void> usarMinhaLocalizacaoNaOrigem(
    BuscaMapaController c, {
    required bool Function() estaDisposto,
    required VoidCallback notificar,
  }) async {
    final coord = c.posicaoUsuario ?? c.centroReferencia;
    final label =
        c.posicaoUsuario != null ? 'Seu local' : c.enderecoUsuarioResumo;
    await definirOrigemRota(
      c,
      coordenada: coord,
      label: label,
      estaDisposto: estaDisposto,
      notificar: notificar,
    );
  }

  static void adicionarParada(
    BuscaMapaController c, {
    required VoidCallback notificar,
  }) {
    if (c.paradasRota.length >= 8) return;
    final id = 'par_${DateTime.now().microsecondsSinceEpoch}';
    c.paradasRota = [...c.paradasRota, ParadaRotaMapa(id: id)];
    notificar();
  }

  static Future<void> atualizarParada(
    BuscaMapaController c,
    int index, {
    required LatLng coordenada,
    required String label,
    required bool Function() estaDisposto,
    required VoidCallback notificar,
  }) async {
    if (index < 0 || index >= c.paradasRota.length) return;
    final novaLista = List<ParadaRotaMapa>.from(c.paradasRota);
    novaLista[index] = novaLista[index].copyWith(
      coordenada: coordenada,
      label: label,
    );
    c.paradasRota = novaLista;
    if (c.destinoRota != null) {
      await tracarRotaPara(
        c,
        destino: c.destinoRota!,
        destinoLabel: c.destinoRotaLabel,
        estaDisposto: estaDisposto,
        notificar: notificar,
      );
      return;
    }
    _moverCameraSuave(c, coordenada, 16.0, estaDisposto: estaDisposto);
    notificar();
  }

  static Future<void> removerParada(
    BuscaMapaController c,
    int index, {
    required bool Function() estaDisposto,
    required VoidCallback notificar,
  }) async {
    if (index < 0 || index >= c.paradasRota.length) return;
    final tinhaCoord = c.paradasRota[index].coordenada != null;
    final novaLista = List<ParadaRotaMapa>.from(c.paradasRota)..removeAt(index);
    c.paradasRota = novaLista;
    if (tinhaCoord && c.destinoRota != null) {
      await tracarRotaPara(
        c,
        destino: c.destinoRota!,
        destinoLabel: c.destinoRotaLabel,
        estaDisposto: estaDisposto,
        notificar: notificar,
      );
      return;
    }
    notificar();
  }

  /// Reordena a lista unificada `[origem, ...paradas, destino]` ao segurar e
  /// arrastar qualquer campo de rota no painel, recalculando o trajeto.
  static Future<void> reordenarPontosRota(
    BuscaMapaController c,
    int oldIndex,
    int newIndex, {
    required bool Function() estaDisposto,
    required VoidCallback notificar,
  }) async {
    final itens = <ParadaRotaMapa>[
      ParadaRotaMapa(
        id: '_origem_',
        coordenada: c.origemRota,
        label: c.origemRotaLabel,
      ),
      ...c.paradasRota,
      ParadaRotaMapa(
        id: '_destino_',
        coordenada: c.destinoRota,
        label: c.destinoRotaLabel,
      ),
    ];
    if (oldIndex < 0 || oldIndex >= itens.length) return;
    final alvo = newIndex;
    if (alvo < 0 || alvo >= itens.length || alvo == oldIndex) return;

    final movido = itens.removeAt(oldIndex);
    itens.insert(alvo, movido);

    final novaOrigem = itens.first;
    final novoDestino = itens.last;
    final novasParadas = itens
        .sublist(1, itens.length - 1)
        .asMap()
        .entries
        .map((e) {
          final p = e.value;
          final id = (p.id == '_origem_' || p.id == '_destino_')
              ? 'par_${DateTime.now().microsecondsSinceEpoch}_${e.key}'
              : p.id;
          return ParadaRotaMapa(
            id: id,
            coordenada: p.coordenada,
            label: p.label,
          );
        })
        .toList();

    c.origemRota = novaOrigem.coordenada;
    c.origemRotaLabel = novaOrigem.label.isNotEmpty ? novaOrigem.label : 'Seu local';
    c.paradasRota = novasParadas;
    c.destinoRota = novoDestino.coordenada;
    c.destinoRotaLabel = novoDestino.label;

    if (c.origemRota != null && c.destinoRota != null) {
      await tracarRotaPara(
        c,
        destino: c.destinoRota!,
        destinoLabel: c.destinoRotaLabel,
        estaDisposto: estaDisposto,
        notificar: notificar,
      );
      return;
    }
    c.rotaAtual = null;
    notificar();
  }

  static Future<void> criarProjeto(
    BuscaMapaController c,
    ProjetoComunitario projeto,
  ) async {
    c.projetos = await BuscaMapaProjetosHelper.criarProjeto(c.projetos, projeto);
    c.selecionarProjeto(projeto);
  }

  static Future<void> alternarApoioProjeto(
    BuscaMapaController c,
    ProjetoComunitario projeto,
    String cpfUsuario, {
    required VoidCallback notificar,
  }) async {
    final res = await BuscaMapaProjetosHelper.alternarApoio(
      c.projetos,
      projeto,
      cpfUsuario,
    );
    _aplicarAtualizacaoProjeto(c, res.lista, res.atualizado, notificar);
  }

  static Future<void> assumirProjeto(
    BuscaMapaController c,
    ProjetoComunitario projeto,
    String cpfUsuario,
    String nomeUsuario, {
    required VoidCallback notificar,
  }) async {
    final res = await BuscaMapaProjetosHelper.assumirProjeto(
      c.projetos,
      projeto,
      cpfUsuario,
      nomeUsuario,
    );
    _aplicarAtualizacaoProjeto(c, res.lista, res.atualizado, notificar);
  }

  static Future<void> concluirProjeto(
    BuscaMapaController c,
    ProjetoComunitario projeto, {
    required VoidCallback notificar,
  }) async {
    final res = await BuscaMapaProjetosHelper.concluirProjeto(
      c.projetos,
      projeto,
    );
    _aplicarAtualizacaoProjeto(c, res.lista, res.atualizado, notificar);
  }

  static void _aplicarAtualizacaoProjeto(
    BuscaMapaController c,
    List<ProjetoComunitario> novaLista,
    ProjetoComunitario atualizado,
    VoidCallback notificar,
  ) {
    c.projetos = novaLista;
    if (c.projetoSelecionado?.id == atualizado.id) {
      c.projetoSelecionado = atualizado;
    }
    notificar();
  }
}
