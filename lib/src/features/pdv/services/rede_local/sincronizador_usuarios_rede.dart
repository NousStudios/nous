import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:nous/src/core/services/assinatura_http_helper.dart';
import 'package:nous/src/features/auth/models/usuario_nous.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/auth/services/contas_nous_service.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/referencia_loja.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/services/loja/consolidador_loja_local.dart';
import 'package:nous/src/features/pdv/services/loja/lojas_excluidas_service.dart';
import 'package:nous/src/features/pdv/services/loja/pedidos_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/lojas_service.dart';
import 'package:nous/src/features/pdv/services/rede_local/helpers/resolvedor_url_rede.dart';
import 'package:nous/src/features/pdv/services/rede_local/helpers/sincronizador_usuarios_fotos_helper.dart';
import 'package:nous/src/features/pdv/services/rede_local/helpers/sincronizador_usuarios_mesclagem_helper.dart';
import 'package:nous/src/features/pdv/services/rede_local/reconciliador_loja_rede.dart';
import 'package:nous/src/features/pdv/services/rede_local/transferencia_arquivos_rede.dart';

/// Gerencia a sincronização pan-dispositivo de identidades de usuários,
/// fotos de perfil e perfis de lojas com o balcão.
class SincronizadorUsuariosRede {
  final TransferenciaArquivosRede _transferencia;
  final ReconciliadorLojaRede _reconciliador;
  late final SincronizadorUsuariosFotosHelper _fotosHelper =
      SincronizadorUsuariosFotosHelper(_transferencia);

  bool _sincronizandoPerfisLojas = false;
  bool get sincronizandoPerfisLojas => _sincronizandoPerfisLojas;

  SincronizadorUsuariosRede({
    TransferenciaArquivosRede? transferencia,
    ReconciliadorLojaRede? reconciliador,
  })  : _transferencia = transferencia ?? TransferenciaArquivosRede(),
        _reconciliador = reconciliador ?? ReconciliadorLojaRede();

  /// Mescla duas fichas de usuário preservando dados preenchidos, validações
  /// criptográficas, chaves e personalizações sociais de ambas as pontas.
  UsuarioNous mesclarUsuarios(UsuarioNous local, UsuarioNous remoto) =>
      SincronizadorUsuariosMesclagemHelper.mesclarUsuarios(local, remoto);

  /// Obtém o caminho físico existente e válido de uma foto local para um CPF específico
  Future<String?> obterFotoLocalValidaPorCpf(
    String cpf, {
    PdvProvider? pdvProvider,
  }) =>
      _fotosHelper.obterFotoLocalValidaPorCpf(cpf, pdvProvider: pdvProvider);

  /// Cura ativamente lacunas de fotos de membros/usuários reportadas pelo servidor balcão
  Future<void> curarFotosUsuariosAusentesNoServidor({
    required String? ipServidor,
    required int? portaServidor,
    required List<String> cpfsAusentes,
    PdvProvider? pdvProvider,
  }) =>
      _fotosHelper.curarFotosUsuariosAusentesNoServidor(
        ipServidor: ipServidor,
        portaServidor: portaServidor,
        cpfsAusentes: cpfsAusentes,
        enviarUsuario: enviarUsuario,
        pdvProvider: pdvProvider,
      );

  /// Envia a Identidade do Usuário (dados cadastrais, apelido e foto) atualizada para o servidor balcão
  Future<bool> enviarUsuario({
    required String? ipServidor,
    required int? portaServidor,
    required UsuarioNous usuario,
  }) async {
    if (ipServidor == null || portaServidor == null) return false;
    try {
      final usuarioParaEnvio = await _fotosHelper.prepararUploadsFotosUsuario(
        ipServidor: ipServidor,
        portaServidor: portaServidor,
        usuario: usuario,
      );

      final client =
          HttpClient()..connectionTimeout = const Duration(seconds: 4);
      try {
        final uri = ResolvedorUrlRede.montarUriHttp(
          hostOuIp: ipServidor,
          porta: portaServidor,
          caminho: '/api/usuario',
        );
        final bodyStr = jsonEncode(usuarioParaEnvio.toJson());
        final req = await client.postUrl(uri);
        req.headers.contentType = ContentType.json;
        await AssinaturaHttpHelper.assinarRequisicao(
          req,
          cpf: usuarioParaEnvio.cpf,
          corpo: bodyStr,
        );
        req.write(bodyStr);
        final resp = await req.close();
        final sucesso = resp.statusCode == HttpStatus.ok;
        await resp.drain<void>();
        debugPrint(
          '[SincronizadorUsuariosRede] Envio de usuário ${usuario.cpf} (${usuario.nome}) para o servidor balcão: ${sucesso ? 'SUCESSO' : 'FALHA (status ${resp.statusCode})'}',
        );
        return sucesso;
      } finally {
        client.close(force: true);
      }
    } catch (e) {
      debugPrint(
        '[SincronizadorUsuariosRede] Erro ao enviar usuário ao servidor: $e',
      );
      return false;
    }
  }

  /// Consulta um usuário no servidor central por CPF
  Future<UsuarioNous?> buscarUsuarioRemoto({
    required String? ipServidor,
    required int? portaServidor,
    required String cpf,
    AuthProvider? authProvider,
    PdvProvider? pdvProvider,
  }) async {
    if (ipServidor == null || portaServidor == null) return null;
    final cpfLimpo = cpf.replaceAll(RegExp(r'\D'), '');
    if (cpfLimpo.isEmpty) return null;

    try {
      final client =
          HttpClient()..connectionTimeout = const Duration(seconds: 4);
      try {
        final uri = ResolvedorUrlRede.montarUriHttp(
          hostOuIp: ipServidor,
          porta: portaServidor,
          caminho: '/api/usuario',
          parametros: {'cpf': cpfLimpo},
        );
        final req = await client.getUrl(uri);
        final cpfAssinante =
            authProvider?.contaAtual?.cpf ?? authProvider?.cpf ?? pdvProvider?.cpfAtual;
        await AssinaturaHttpHelper.assinarRequisicao(req, cpf: cpfAssinante);
        final resp = await req.close();

        if (resp.statusCode == HttpStatus.ok) {
          final body = await utf8.decodeStream(resp);
          final dados = jsonDecode(body) as Map<String, dynamic>;
          if ((dados['sucesso'] == true || dados['encontrado'] == true) &&
              dados['usuario'] != null) {
            final usuarioRemoto =
                UsuarioNous.fromJson(dados['usuario'] as Map<String, dynamic>);

            final local = await ContasNousService.buscarPorCpf(cpfLimpo);
            var contaFinal = local != null
                ? mesclarUsuarios(local, usuarioRemoto)
                : usuarioRemoto;

            contaFinal = await _fotosHelper.baixarFotosRemotasSeNecessario(
              ipServidor: ipServidor,
              portaServidor: portaServidor,
              usuarioRemoto: usuarioRemoto,
              contaFinal: contaFinal,
              contaLocal: local,
              cpfParaRegistro: contaFinal.cpf,
            );

            await SincronizadorUsuariosMesclagemHelper
                .persistirENotificarContaMesclada(
              conta: contaFinal,
              authProvider: authProvider,
              pdvProvider: pdvProvider,
            );
            return contaFinal;
          }
        } else {
          await resp.drain<void>();
        }
      } finally {
        client.close(force: true);
      }
    } catch (e) {
      debugPrint(
        '[SincronizadorUsuariosRede] Erro ao buscar usuário remoto: $e',
      );
    }
    return null;
  }

  /// Sincroniza a Identidade do Usuário (dados cadastrais e foto) a partir do balcão (autocura mútua)
  Future<void> sincronizarIdentidadeUsuario({
    required String? ipServidor,
    required int? portaServidor,
    AuthProvider? auth,
    PdvProvider? pdvProvider,
  }) async {
    if (ipServidor == null || portaServidor == null) return;
    final cpf = (auth?.cpf ?? auth?.contaAtual?.cpf ?? pdvProvider?.cpfAtual ?? '')
        .replaceAll(RegExp(r'\D'), '');
    if (cpf.isEmpty) return;

    try {
      final client =
          HttpClient()..connectionTimeout = const Duration(seconds: 4);
      try {
        final uri = ResolvedorUrlRede.montarUriHttp(
          hostOuIp: ipServidor,
          porta: portaServidor,
          caminho: '/api/usuario',
          parametros: {'cpf': cpf},
        );
        final req = await client.getUrl(uri);
        await AssinaturaHttpHelper.assinarRequisicao(req, cpf: cpf);
        final resp = await req.close();

        if (resp.statusCode == HttpStatus.ok) {
          final body = await utf8.decodeStream(resp);
          final dados = jsonDecode(body) as Map<String, dynamic>;
          if ((dados['sucesso'] == true || dados['encontrado'] == true) &&
              dados['usuario'] != null) {
            final usuarioRemoto =
                UsuarioNous.fromJson(dados['usuario'] as Map<String, dynamic>);
            final contaLocal = await ContasNousService.buscarPorCpf(cpf);

            var contaFinal = contaLocal != null
                ? mesclarUsuarios(contaLocal, usuarioRemoto)
                : usuarioRemoto;

            contaFinal = await _fotosHelper.baixarFotosRemotasSeNecessario(
              ipServidor: ipServidor,
              portaServidor: portaServidor,
              usuarioRemoto: usuarioRemoto,
              contaFinal: contaFinal,
              contaLocal: contaLocal,
              cpfParaRegistro: cpf,
            );

            await SincronizadorUsuariosMesclagemHelper
                .persistirENotificarContaMesclada(
              conta: contaFinal,
              authProvider: auth,
              pdvProvider: pdvProvider,
              forcarRecarregarConta: true,
            );
            debugPrint(
              '[SincronizadorUsuariosRede] Identidade sincronizada do balcão com sucesso: CPF $cpf (${contaFinal.nome})',
            );
          }
        } else {
          await resp.drain<void>();
        }
      } finally {
        client.close(force: true);
      }
    } catch (e) {
      debugPrint(
        '[SincronizadorUsuariosRede] Erro ao sincronizar identidade do usuário com o balcão: $e',
      );
    }
  }

  /// Reconcilia todas as contas cadastradas neste dispositivo com o servidor balcão
  Future<void> reconciliarTodasContasLocaisComServidor({
    required String? ipServidor,
    required int? portaServidor,
    AuthProvider? authProvider,
    PdvProvider? pdvProvider,
  }) async {
    if (ipServidor == null || portaServidor == null) return;
    try {
      final usuariosServidorPorCpf = <String, UsuarioNous>{};

      // 0. Consulta todos os usuários disponíveis no servidor balcão
      try {
        final clientUsuarios =
            HttpClient()..connectionTimeout = const Duration(seconds: 4);
        final uriUsuarios = ResolvedorUrlRede.montarUriHttp(
          hostOuIp: ipServidor,
          porta: portaServidor,
          caminho: '/api/usuarios',
        );
        final reqUsuarios = await clientUsuarios.getUrl(uriUsuarios);
        final cpfAssinante =
            authProvider?.contaAtual?.cpf ?? authProvider?.cpf ?? pdvProvider?.cpfAtual;
        await AssinaturaHttpHelper.assinarRequisicao(
          reqUsuarios,
          cpf: cpfAssinante,
        );
        final respUsuarios = await reqUsuarios.close();
        if (respUsuarios.statusCode == HttpStatus.ok) {
          final bodyUsuarios = await utf8.decodeStream(respUsuarios);
          final dadosUsuarios =
              jsonDecode(bodyUsuarios) as Map<String, dynamic>;

          await SincronizadorUsuariosMesclagemHelper
              .sincronizarExcluidosComServidor(
            uriUsuarios: uriUsuarios,
            dadosUsuarios: dadosUsuarios,
            authProvider: authProvider,
          );

          await ContasNousService.varrerECorrigirBanco();
          await authProvider?.carregarCacheContas();

          final listaUsuarios =
              (dadosUsuarios['usuarios'] as List<dynamic>?) ?? [];
          for (final uJson in listaUsuarios) {
            if (uJson is Map<String, dynamic>) {
              final u = UsuarioNous.fromJson(uJson);
              final cpfLimpo = u.cpf.replaceAll(RegExp(r'\D'), '');
              if (cpfLimpo.length == 11 &&
                  u.nome.toLowerCase() != 'blackview') {
                usuariosServidorPorCpf[cpfLimpo] = u;
                final existente = await ContasNousService.buscarPorCpf(u.cpf);
                var mesclada =
                    existente == null ? u : mesclarUsuarios(existente, u);

                mesclada = await _fotosHelper.baixarFotosRemotasSeNecessario(
                  ipServidor: ipServidor,
                  portaServidor: portaServidor,
                  usuarioRemoto: u,
                  contaFinal: mesclada,
                  contaLocal: existente,
                  cpfParaRegistro: u.cpf,
                );

                await SincronizadorUsuariosMesclagemHelper
                    .persistirENotificarContaMesclada(
                  conta: mesclada,
                  authProvider: authProvider,
                  pdvProvider: pdvProvider,
                  sincronizarEmLojas: true,
                  recarregarContaSeAtiva: true,
                );
              }
            }
          }
        }
      } catch (e) {
        debugPrint(
          '[SincronizadorUsuariosRede] Erro ao sincronizar catálogo global de usuários do balcão: $e',
        );
      }

      // 1. Envia contas locais ao balcão (novas, com mídia local ou com alterações mais recentes)
      final contasLocais = await ContasNousService.carregarTodas();
      for (final conta in contasLocais) {
        final cpfLimpo = conta.cpf.replaceAll(RegExp(r'\D'), '');
        if (cpfLimpo.isEmpty) continue;
        final srv = usuariosServidorPorCpf[cpfLimpo];
        if (SincronizadorUsuariosMesclagemHelper.contaLocalPrecisaEnvio(
          conta,
          srv,
        )) {
          await enviarUsuario(
            ipServidor: ipServidor,
            portaServidor: portaServidor,
            usuario: conta,
          );
        }
      }
    } catch (e) {
      debugPrint(
        '[SincronizadorUsuariosRede] Erro ao reconciliar contas com balcão: $e',
      );
    }
  }

  /// Sincroniza pan-dispositivo todas as lojas e referências associadas ao CPF ativo
  Future<void> sincronizarPerfisLojasComServidor({
    required String? ipServidor,
    required int? portaServidor,
    AuthProvider? authProvider,
    PdvProvider? pdvProvider,
    Loja? lojaSincronizada,
  }) async {
    if (ipServidor == null || portaServidor == null) return;
    if (_sincronizandoPerfisLojas) return;
    final cpf = (pdvProvider?.cpfAtual ?? authProvider?.cpf ?? '')
        .replaceAll(RegExp(r'\D'), '');
    if (cpf.isEmpty) return;

    _sincronizandoPerfisLojas = true;
    try {
      final referenciasLocais = await LojasService.carregarReferencias(cpf);
      final lojasAEnviar = <Map<String, dynamic>>[];

      Future<Loja> enriquecerPedidosRecentes(Loja loja) async {
        try {
          final recentes =
              await PedidosRepositorioLoja.carregarAtualizadosRecentemente(
            loja.id,
            desde: DateTime.now().subtract(const Duration(days: 30)),
          );
          if (recentes.isEmpty) return loja;
          final mapa = {for (final p in loja.pedidosLoja) p.id: p};
          for (final p in recentes) {
            final atual = mapa[p.id];
            mapa[p.id] = atual == null
                ? p
                : ConsolidadorLojaLocal.mesclarDoisPedidos(atual, p);
          }
          return loja.copyWith(pedidosLoja: mapa.values.toList());
        } catch (_) {
          return loja;
        }
      }

      for (final ref in referenciasLocais) {
        final loja = pdvProvider?.buscarPorId(ref.lojaId) ??
            await LojasService.carregarLojaPorId(ref.lojaId);
        if (loja != null) {
          final lojaEnriquecida = await enriquecerPedidosRecentes(loja);
          final lojaPronta =
              await _reconciliador.prepararLojaComUploadsParaServidor(
            ipServidor: ipServidor,
            portaServidor: portaServidor,
            loja: lojaEnriquecida,
          );
          lojasAEnviar.add(
            LojasService.sanitizarCaminhosImagens(lojaPronta).toJson(),
          );
        }
      }

      final lojasProprias = await LojasService.carregar(cpf);
      for (final lp in lojasProprias) {
        if (!lojasAEnviar.any((m) => m['id'] == lp.id)) {
          final lpBase = pdvProvider?.buscarPorId(lp.id) ?? lp;
          final lpEnriquecida = await enriquecerPedidosRecentes(lpBase);
          final lpPronta =
              await _reconciliador.prepararLojaComUploadsParaServidor(
            ipServidor: ipServidor,
            portaServidor: portaServidor,
            loja: lpEnriquecida,
          );
          lojasAEnviar.add(
            LojasService.sanitizarCaminhosImagens(lpPronta).toJson(),
          );
        }
      }

      final client =
          HttpClient()..connectionTimeout = const Duration(seconds: 15);
      final uri = ResolvedorUrlRede.montarUriHttp(
        hostOuIp: ipServidor,
        porta: portaServidor,
        caminho: '/api/sincronizar_perfis_usuario',
      );
      final req = await client.postUrl(uri).timeout(const Duration(seconds: 15));
      req.headers.contentType = ContentType.json;

      final lojasExcluidasLocais = await LojasExcluidasService.carregarTodas();
      final payload = {
        'cpf': cpf,
        'referencias': referenciasLocais.map((r) => r.toJson()).toList(),
        'lojas': lojasAEnviar,
        'lojasExcluidas':
            lojasExcluidasLocais.map((e) => e.toJson()).toList(),
      };
      final payloadStr = jsonEncode(payload);
      await AssinaturaHttpHelper.assinarRequisicao(
        req,
        cpf: cpf,
        corpo: payloadStr,
      );
      req.write(payloadStr);
      final resp = await req.close().timeout(const Duration(seconds: 20));

      if (resp.statusCode == HttpStatus.ok) {
        final body = await utf8.decodeStream(resp);
        final dados = jsonDecode(body) as Map<String, dynamic>;

        if (dados['sucesso'] == true) {
          final lojasExcluidasRecebidas =
              dados['lojasExcluidas'] as List<dynamic>? ?? [];
          var houveAlteracao = false;

          for (final exJson in lojasExcluidasRecebidas) {
            if (exJson is! Map<String, dynamic>) continue;
            final reg = LojaExcluidaNous.fromMap(exJson);
            if (reg.lojaId.isEmpty) continue;
            await LojasExcluidasService.salvarRegistro(reg);
            await LojasService.excluirLojaFisicamenteDoBanco(reg.lojaId);
            if (pdvProvider != null) {
              await pdvProvider.excluirLoja(reg.lojaId, originadaDaRede: true);
            }
            houveAlteracao = true;
          }

          final referenciasRecebidas =
              dados['referencias'] as List<dynamic>? ?? [];
          final lojasRecebidas = dados['lojas'] as List<dynamic>? ?? [];

          for (final lJson in lojasRecebidas) {
            try {
              final loja = Loja.fromJson(lJson as Map<String, dynamic>);
              if (loja.excluido ||
                  LojasService.ehLojaHostFalsa(loja.id, loja.tags, loja.nome) ||
                  await LojasExcluidasService.estaExcluida(loja.id)) {
                continue;
              }
              final lojaComImagens =
                  await _reconciliador.sincronizarImagensRemotas(
                ipServidor: ipServidor,
                portaServidor: portaServidor,
                lojaRemota: loja,
                pdvProvider: pdvProvider,
                lojaSincronizada: lojaSincronizada,
              );
              final lojaExistente =
                  await LojasService.carregarLojaPorId(loja.id);
              final lojaConsolidada =
                  LojasService.consolidarLojaComImagensLocais(
                lojaComImagens,
                lojaExistente,
                manterItensAusentes: true,
              );
              if (pdvProvider != null) {
                await pdvProvider.adicionarOuAtualizarLoja(lojaConsolidada);
              } else {
                await LojasService.salvarLojaIndividual(lojaConsolidada);
              }
              await SincronizadorUsuariosMesclagemHelper
                  .extrairContasNousDeLoja(lojaConsolidada);
              houveAlteracao = true;
            } catch (e) {
              debugPrint(
                '[SincronizadorUsuariosRede] Erro ao processar loja recebida: $e',
              );
            }
          }

          for (final rJson in referenciasRecebidas) {
            try {
              final ref =
                  ReferenciaLoja.fromJson(rJson as Map<String, dynamic>);
              final jaExiste = referenciasLocais.any((r) => r.lojaId == ref.lojaId);
              if (!jaExiste) {
                await LojasService.adicionarReferencia(cpf, ref);
                houveAlteracao = true;
              }
            } catch (_) {}
          }

          if (houveAlteracao && pdvProvider != null) {
            pdvProvider.notificarMudanca();
          }
        }
      }
    } catch (e) {
      debugPrint(
        '[SincronizadorUsuariosRede] Erro na sincronização de perfis de lojas: $e',
      );
    } finally {
      _sincronizandoPerfisLojas = false;
    }
  }
}
