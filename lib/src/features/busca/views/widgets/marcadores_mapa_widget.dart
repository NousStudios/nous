import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/auth/models/usuario_nous.dart';
import 'package:nous/src/features/busca/controllers/busca_mapa_controller.dart';
import 'package:nous/src/features/busca/models/projeto_comunitario.dart';
import 'package:nous/src/features/busca/services/mapa_presenca_ao_vivo_service.dart';
import 'package:nous/src/features/delivery/models/veiculo_motorista.dart';
import 'package:nous/src/features/delivery/services/delivery_service.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/services/imagem_service.dart';

class MarcadoresMapaWidget {
  MarcadoresMapaWidget._();

  static List<Marker> construir({
    required BuscaMapaController controller,
    required AppTheme theme,
    UsuarioNous? usuarioLogado,
    TipoVeiculo? veiculoOnlineUsuario,
  }) {
    final marcadores = <Marker>[];
    final meuCpfNorm =
        (usuarioLogado?.cpf ?? '').replaceAll(RegExp(r'\D'), '');

    // 1. Outros usuários ao vivo (por dispositivo) e motoristas online em tempo real
    final motoristasGps = DeliveryService.motoristasOnlineGpsNotifier.value;
    final presencasAoVivo = MapaPresencaAoVivoService.instancia.presencasAtivas;
    final meuDispositivoId =
        MapaPresencaAoVivoService.instancia.dispositivoIdLocal;
    final usuariosPorCpf = <String, UsuarioNous>{
      for (final u in controller.usuarios)
        u.cpf.replaceAll(RegExp(r'\D'), ''): u,
    };
    final cpfsRenderizados = <String>{};

    // 1a. Presenças explícitas "Ao vivo" (suporta múltiplos dispositivos do mesmo CPF)
    for (final presenca in presencasAoVivo) {
      if (presenca.cpf == meuCpfNorm &&
          presenca.dispositivoId == meuDispositivoId) {
        continue;
      }
      cpfsRenderizados.add(presenca.cpf);
      final usuario = usuariosPorCpf[presenca.cpf] ??
          UsuarioNous(
            cpf: presenca.cpf,
            nome: presenca.nome.isNotEmpty ? presenca.nome : 'Usuário Nous',
            dataNascimento: '',
          );
      final motoristaGps = motoristasGps[presenca.cpf];
      final selecionado = controller.perfilSelecionado?.cpf
              .replaceAll(RegExp(r'\D'), '') ==
          presenca.cpf;
      final fotoResolvida =
          ImagemService.resolverCaminhoExistente(usuario.fotoExibicao);

      marcadores.add(
        Marker(
          point: presenca.coord,
          width: motoristaGps != null ? 58 : 44,
          height: motoristaGps != null ? 52 : 44,
          child: GestureDetector(
            onTap: () => controller.selecionarPerfil(
              usuario,
              nomeDispositivo: presenca.nomeDispositivo,
              coordExplicita: presenca.coord,
            ),
            child: AnimatedScale(
              scale: selecionado ? 1.18 : 1.0,
              duration: const Duration(milliseconds: 160),
              child: motoristaGps != null
                  ? _marcadorFotoSobreVeiculo(
                      theme: theme,
                      tipoVeiculo: motoristaGps.tipoVeiculo,
                      fotoResolvida: fotoResolvida,
                      selecionado: selecionado,
                    )
                  : _avatarUsuarioSimples(
                      theme: theme,
                      fotoResolvida: fotoResolvida,
                      selecionado: selecionado,
                    ),
            ),
          ),
        ),
      );
    }

    // 1b. Motoristas online via GPS que não estejam com "Ao vivo" social ligado
    for (final entry in motoristasGps.entries) {
      final cpfNorm = entry.key;
      if (cpfNorm == meuCpfNorm || cpfsRenderizados.contains(cpfNorm)) continue;
      final motoristaGps = entry.value;
      final coord =
          motoristaGps.coord ?? controller.coordenadasUsuariosTempoReal[cpfNorm];
      if (coord == null) continue;
      final usuario = usuariosPorCpf[cpfNorm] ??
          UsuarioNous(
            cpf: cpfNorm,
            nome: motoristaGps.nome.isNotEmpty
                ? motoristaGps.nome
                : 'Motorista Nous',
            dataNascimento: '',
          );
      final selecionado = controller.perfilSelecionado?.cpf
              .replaceAll(RegExp(r'\D'), '') ==
          cpfNorm;
      final fotoResolvida =
          ImagemService.resolverCaminhoExistente(usuario.fotoExibicao);

      marcadores.add(
        Marker(
          point: coord,
          width: 58,
          height: 52,
          child: GestureDetector(
            onTap: () => controller.selecionarPerfil(
              usuario,
              coordExplicita: coord,
            ),
            child: AnimatedScale(
              scale: selecionado ? 1.18 : 1.0,
              duration: const Duration(milliseconds: 160),
              child: _marcadorFotoSobreVeiculo(
                theme: theme,
                tipoVeiculo: motoristaGps.tipoVeiculo,
                fotoResolvida: fotoResolvida,
                selecionado: selecionado,
              ),
            ),
          ),
        ),
      );
    }

    // 2. Projetos Comunitários (Autogestão Social)
    for (final projeto in controller.projetos) {
      if (!projeto.temLocalNoMapa) continue;
      final selecionado = controller.projetoSelecionado?.id == projeto.id;
      final icone = projeto.status == StatusProjetoComunitario.concluido
          ? Icons.check_circle_rounded
          : (projeto.status == StatusProjetoComunitario.emAndamento
              ? Icons.engineering_rounded
              : Icons.warning_amber_rounded);
      final corPin = projeto.status == StatusProjetoComunitario.concluido
          ? theme.buttonColor
          : (projeto.status == StatusProjetoComunitario.emAndamento
              ? theme.textColor
              : theme.dangerColor);

      marcadores.add(
        Marker(
          point: LatLng(projeto.latitude, projeto.longitude),
          width: 96,
          height: 56,
          child: GestureDetector(
            onTap: () => controller.selecionarProjeto(projeto),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: theme.cardBackgroundColor,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: selecionado ? theme.textColor : corPin,
                      width: selecionado ? 2.2 : 1.6,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.35),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Icon(icone, size: 17, color: corPin),
                ),
                const SizedBox(height: 2),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                  decoration: BoxDecoration(
                    color: theme.backgroundColor.withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    projeto.titulo,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.getTextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w600,
                      color: theme.textColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    // 3. Lojas com miniatura da Logo (ou cluster numérico quando o zoom está afastado)
    double zoomAtual = 15.0;
    try {
      zoomAtual = controller.mapController.camera.zoom;
    } catch (_) {}

    final lojasComCoord = <(Loja loja, LatLng coord, bool ofuscado)>[];
    for (final loja in controller.lojas) {
      final coord = controller.coordenadasLojas[loja.id];
      if (coord == null) continue;
      var ofuscado = false;
      if (loja.ehFretesEViagens) {
        final cpfDonoNorm =
            loja.cpfDonoOriginal.replaceAll(RegExp(r'\D'), '');
        final ehDono = meuCpfNorm.isNotEmpty && cpfDonoNorm == meuCpfNorm;
        final desligadoRecente =
            DeliveryService.cpfsMotoristasOfflineRecentes.contains(cpfDonoNorm);
        final onlineGps = motoristasGps.containsKey(cpfDonoNorm);
        final onlineLocal = !desligadoRecente &&
            (loja.configuracaoMotorista?.online ?? false);
        final estaOnline = onlineGps || onlineLocal;
        if (!estaOnline && !ehDono) continue;
        if (estaOnline && !ehDono && onlineGps) continue;
        if (estaOnline && ehDono && veiculoOnlineUsuario != null) continue;
        ofuscado = !estaOnline && ehDono;
      } else {
        ofuscado = !loja.abertaEfetiva;
      }
      lojasComCoord.add((loja, coord, ofuscado));
    }

    final usarCluster = zoomAtual < 13.2 && lojasComCoord.length > 2;
    if (usarCluster) {
      final celula = zoomAtual < 10.5 ? 0.06 : 0.018;
      final grupos = <String, List<(Loja, LatLng, bool)>>{};
      for (final par in lojasComCoord) {
        final gx = (par.$2.latitude / celula).floor();
        final gy = (par.$2.longitude / celula).floor();
        grupos.putIfAbsent('$gx:$gy', () => []).add(par);
      }
      for (final grupo in grupos.values) {
        if (grupo.length == 1) {
          marcadores.add(_construirMarcadorLoja(
            controller: controller,
            theme: theme,
            loja: grupo.first.$1,
            coord: grupo.first.$2,
            offlineProprio: grupo.first.$3,
          ));
          continue;
        }
        final latMedia =
            grupo.map((e) => e.$2.latitude).reduce((a, b) => a + b) /
                grupo.length;
        final lngMedia =
            grupo.map((e) => e.$2.longitude).reduce((a, b) => a + b) /
                grupo.length;
        final centro = LatLng(latMedia, lngMedia);
        marcadores.add(
          Marker(
            point: centro,
            width: 44,
            height: 44,
            child: GestureDetector(
              onTap: () {
                try {
                  controller.mapController.move(centro, zoomAtual + 2.2);
                } catch (_) {}
              },
              child: Container(
                decoration: BoxDecoration(
                  color: theme.buttonColor,
                  shape: BoxShape.circle,
                  border: Border.all(color: theme.textColor, width: 2),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.35),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                alignment: Alignment.center,
                child: Text(
                  '${grupo.length}',
                  style: theme.getTextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: theme.buttonTextColor,
                  ),
                ),
              ),
            ),
          ),
        );
      }
    } else {
      for (final par in lojasComCoord) {
        marcadores.add(_construirMarcadorLoja(
          controller: controller,
          theme: theme,
          loja: par.$1,
          coord: par.$2,
          offlineProprio: par.$3,
        ));
      }
    }

    // 4. Ícone do próprio usuário logado no mapa (triângulo direcional em navegação ou avatar)
    final pontoMeu = controller.posicaoUsuario ?? controller.centroReferencia;
    final minhaFoto = usuarioLogado != null
        ? ImagemService.resolverCaminhoExistente(usuarioLogado.fotoExibicao)
        : null;
    marcadores.add(
      Marker(
        point: pontoMeu,
        width: veiculoOnlineUsuario != null && !controller.navegandoAoVivo
            ? 58
            : 48,
        height: veiculoOnlineUsuario != null && !controller.navegandoAoVivo
            ? 52
            : 48,
        child: GestureDetector(
          onTap: () {
            if (usuarioLogado != null) {
              controller.selecionarPerfil(usuarioLogado);
            }
          },
          child: controller.navegandoAoVivo
              ? Transform.rotate(
                  angle: controller.rumoUsuarioGraus * math.pi / 180.0,
                  child: Center(
                    child: CustomPaint(
                      size: const Size(30, 34),
                      painter: _TrianguloDirecaoPainter(
                        corPreenchimento: theme.buttonColor,
                        corBorda: theme.borderColor,
                      ),
                    ),
                  ),
                )
              : (veiculoOnlineUsuario != null
                  ? _marcadorFotoSobreVeiculo(
                      theme: theme,
                      tipoVeiculo: veiculoOnlineUsuario,
                      fotoResolvida: minhaFoto,
                      selecionado: true,
                    )
                  : Container(
                      decoration: BoxDecoration(
                        color: theme.buttonColor.withValues(alpha: 0.22),
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: theme.cardBackgroundColor,
                          shape: BoxShape.circle,
                          border:
                              Border.all(color: theme.buttonColor, width: 2.2),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.35),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: minhaFoto != null
                            ? ClipOval(
                                child: Image.file(
                                  File(minhaFoto),
                                  fit: BoxFit.cover,
                                  cacheWidth: 96,
                                  cacheHeight: 96,
                                  filterQuality: FilterQuality.low,
                                ),
                              )
                            : Icon(
                                Icons.person_pin_circle_rounded,
                                size: 20,
                                color: theme.textColor,
                              ),
                      ),
                    )),
        ),
      ),
    );

    // 5. Pinos de Origem, Paradas Intermediárias e Destino da Rota
    if (controller.origemRota != null && controller.rotaAtual != null) {
      marcadores.add(
        Marker(
          point: controller.origemRota!,
          width: 24,
          height: 24,
          child: Container(
            decoration: BoxDecoration(
              color: theme.cardBackgroundColor,
              shape: BoxShape.circle,
              border: Border.all(color: theme.buttonColor, width: 3),
            ),
          ),
        ),
      );
    }
    for (var i = 0; i < controller.paradasRota.length; i++) {
      final p = controller.paradasRota[i];
      if (p.coordenada == null) continue;
      marcadores.add(
        Marker(
          point: p.coordenada!,
          width: 26,
          height: 26,
          child: Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: theme.cardBackgroundColor,
              shape: BoxShape.circle,
              border: Border.all(color: theme.buttonColor, width: 2.5),
            ),
            child: Text(
              '${i + 1}',
              style: theme.getTextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: theme.textColor,
              ),
            ),
          ),
        ),
      );
    }
    if (controller.destinoRota != null) {
      marcadores.add(
        Marker(
          point: controller.destinoRota!,
          width: 40,
          height: 44,
          alignment: Alignment.topCenter,
          child: Icon(
            Icons.location_on_rounded,
            size: 38,
            color: theme.dangerColor,
          ),
        ),
      );
    }

    // 6. Pino vermelho de ponto clicado no mapa
    if (controller.pontoMapaSelecionado != null) {
      marcadores.add(
        Marker(
          point: controller.pontoMapaSelecionado!,
          width: 44,
          height: 48,
          alignment: Alignment.topCenter,
          child: Icon(
            Icons.location_on_rounded,
            size: 42,
            color: theme.dangerColor,
          ),
        ),
      );
    }

    return marcadores;
  }

  static Widget _avatarUsuarioSimples({
    required AppTheme theme,
    required String? fotoResolvida,
    required bool selecionado,
  }) {
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        color: selecionado ? theme.buttonColor : theme.cardBackgroundColor,
        shape: BoxShape.circle,
        border: Border.all(
          color: selecionado ? theme.textColor : theme.borderColor,
          width: selecionado ? 2 : 1.3,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: fotoResolvida != null
          ? ClipOval(
              child: Image.file(
                File(fotoResolvida),
                fit: BoxFit.cover,
              ),
            )
          : Icon(
              Icons.person_rounded,
              size: 18,
              color: selecionado ? theme.buttonTextColor : theme.textColor,
            ),
    );
  }

  /// Marcador de motorista online: ícone do veículo atrás e miniatura da foto do usuário na frente.
  static Widget _marcadorFotoSobreVeiculo({
    required AppTheme theme,
    required TipoVeiculo tipoVeiculo,
    required String? fotoResolvida,
    required bool selecionado,
  }) {
    return SizedBox(
      width: 54,
      height: 44,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 2,
            top: 4,
            child: Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: theme.cardBackgroundColor,
                shape: BoxShape.circle,
                border: Border.all(
                  color: selecionado ? theme.buttonColor : theme.borderColor,
                  width: 1.8,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.35),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Icon(
                tipoVeiculo.icone,
                size: 18,
                color: theme.textColor,
              ),
            ),
          ),
          Positioned(
            right: 2,
            bottom: 2,
            child: Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                color: theme.cardBackgroundColor,
                shape: BoxShape.circle,
                border: Border.all(
                  color: theme.buttonColor,
                  width: 2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.4),
                    blurRadius: 4,
                    offset: const Offset(0, 1),
                  ),
                ],
              ),
              child: fotoResolvida != null
                  ? ClipOval(
                      child: Image.file(
                        File(fotoResolvida),
                        fit: BoxFit.cover,
                        cacheWidth: 64,
                        cacheHeight: 64,
                        filterQuality: FilterQuality.low,
                      ),
                    )
                  : Icon(
                      Icons.person_rounded,
                      size: 14,
                      color: theme.textColor,
                    ),
            ),
          ),
        ],
      ),
    );
  }

  static Marker _construirMarcadorLoja({
    required BuscaMapaController controller,
    required AppTheme theme,
    required Loja loja,
    required LatLng coord,
    bool offlineProprio = false,
  }) {
    final selecionada = controller.lojaSelecionada?.id == loja.id;
    final logoResolvida = ImagemService.resolverCaminhoExistente(loja.logo);
    final temLogo = logoResolvida != null;

    return Marker(
      point: coord,
      width: 112,
      height: 64,
      child: GestureDetector(
        onTap: () => controller.selecionarLoja(loja),
        child: Opacity(
          opacity: offlineProprio ? 0.42 : 1.0,
          child: ColorFiltered(
            colorFilter: offlineProprio
                ? const ColorFilter.matrix(<double>[
                    0.35, 0.35, 0.35, 0, 0,
                    0.35, 0.35, 0.35, 0, 0,
                    0.35, 0.35, 0.35, 0, 0,
                    0, 0, 0, 1, 0,
                  ])
                : const ColorFilter.mode(
                    Colors.transparent,
                    BlendMode.dst,
                  ),
            child: AnimatedScale(
            scale: selecionada ? 1.12 : 1.0,
            duration: const Duration(milliseconds: 160),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: theme.cardBackgroundColor,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: selecionada
                          ? theme.buttonColor
                          : theme.textColor.withValues(alpha: 0.85),
                      width: selecionada ? 2.4 : 1.6,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.4),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: temLogo
                      ? ClipOval(
                          child: Image.file(
                            File(logoResolvida),
                            fit: BoxFit.cover,
                            cacheWidth: 96,
                            cacheHeight: 96,
                            filterQuality: FilterQuality.low,
                          ),
                        )
                      : Icon(
                          loja.ehFretesEViagens
                              ? (loja.configuracaoMotorista?.veiculoAtivo?.tipo
                                      .icone ??
                                  Icons.directions_car_rounded)
                              : Icons.storefront_rounded,
                          size: 20,
                          color: theme.textColor,
                        ),
                ),
              const SizedBox(height: 3),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 2,
                ),
                decoration: BoxDecoration(
                  color: theme.cardBackgroundColor.withValues(alpha: 0.92),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: theme.borderColor.withValues(alpha: 0.6),
                  ),
                ),
                child: Text(
                  loja.nome,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.getTextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: theme.textColor,
                  ),
                ),
              ),
            ],
          ),
        ),
        ),
        ),
      ),
    );
  }
}

class _TrianguloDirecaoPainter extends CustomPainter {
  final Color corPreenchimento;
  final Color corBorda;

  const _TrianguloDirecaoPainter({
    required this.corPreenchimento,
    required this.corBorda,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final path = ui.Path()
      ..moveTo(w / 2, 0)
      ..lineTo(w, h)
      ..lineTo(w / 2, h * 0.74)
      ..lineTo(0, h)
      ..close();

    canvas.drawShadow(path, Colors.black.withValues(alpha: 0.6), 5, true);

    final fillPaint = Paint()
      ..color = corPreenchimento
      ..style = PaintingStyle.fill;
    canvas.drawPath(path, fillPaint);

    final strokePaint = Paint()
      ..color = corBorda
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, strokePaint);
  }

  @override
  bool shouldRepaint(covariant _TrianguloDirecaoPainter oldDelegate) {
    return oldDelegate.corPreenchimento != corPreenchimento ||
        oldDelegate.corBorda != corBorda;
  }
}
