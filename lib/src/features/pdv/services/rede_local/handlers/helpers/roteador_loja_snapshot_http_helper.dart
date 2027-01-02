import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:nous/src/core/services/assinatura_http_helper.dart';
import 'package:nous/src/features/auth/services/contas_nous_service.dart';
import 'package:nous/src/features/chat/services/chat_service.dart';
import 'package:nous/src/features/notificacoes/providers/notificacoes_provider.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/services/imagem_service.dart';
import 'package:nous/src/features/pdv/services/lojas_service.dart';
import 'package:nous/src/features/pdv/services/rede_local/handlers/autorizador_loja_balcao.dart';
import 'package:nous/src/features/pdv/services/rede_local/servidor_rede_local.dart';

/// Atende o endpoint `GET /api/loja` no servidor local, montando snapshot público
/// ou completo da loja e lista de mídias ausentes para autocura.
class RoteadorLojaSnapshotHttpHelper {
  RoteadorLojaSnapshotHttpHelper._();

  static Future<bool> atenderGetLoja(
    HttpRequest request, {
    required ServidorRedeLocal servidor,
  }) async {
    final ipRemoto =
        request.connectionInfo?.remoteAddress.address ?? '127.0.0.1';
    final cpfParam = request.uri.queryParameters['cpf'];
    final nomeParam = request.uri.queryParameters['nome'];
    final apelidoParam = request.uri.queryParameters['apelido'];
    final dispositivoParam = request.uri.queryParameters['dispositivo'];

    final ehLocal = AssinaturaHttpHelper.ehLoopbackDireto(request);
    final viaTunel = AssinaturaHttpHelper.veioViaTunel(request);
    final authHttp = await AssinaturaHttpHelper.verificarRequisicao(
      request,
      exigirAssinatura: false,
      exigirChavePublica: viaTunel,
    );
    if (!authHttp.autorizado) {
      ServidorRedeLocal.responderJson(
        request,
        {'sucesso': false, 'erro': authHttp.motivo},
        statusCode: authHttp.statusErro,
      );
      return true;
    }

    final lojaIdParam = request.uri.queryParameters['lojaId'];
    final lojaRetorno = (lojaIdParam != null && lojaIdParam.trim().isNotEmpty)
        ? AutorizadorLojaBalcao.obterLojaHospedada(
            lojaIdBruto: lojaIdParam.trim(),
            lojaAtiva: servidor.lojaAtiva,
            pdvProvider: servidor.pdvProvider,
            cpfOperadorBalcao: servidor.authProvider?.contaAtual?.cpf,
          )
        : servidor.lojaAtiva;

    final cpfParamLimpo =
        (cpfParam != null) ? ChatService.normalizarCpf(cpfParam) : '';
    final cpfAutenticado = authHttp.autenticadoComChave &&
        authHttp.cpfRemetente.length == 11 &&
        authHttp.cpfRemetente == cpfParamLimpo;
    final ehDono = lojaRetorno != null &&
        cpfParamLimpo.isNotEmpty &&
        ChatService.normalizarCpf(lojaRetorno.cpfDonoOriginal) ==
            cpfParamLimpo;
    final jaEhMembro = lojaRetorno != null &&
        cpfParamLimpo.isNotEmpty &&
        lojaRetorno.membros.any(
          (m) => ChatService.normalizarCpf(m.cpf) == cpfParamLimpo,
        );

    final usuarioLogado = servidor.authProvider?.contaAtual;
    final cpfBalcao = usuarioLogado != null
        ? ChatService.normalizarCpf(usuarioLogado.cpf)
        : (servidor.pdvProvider?.cpfAtual != null
            ? ChatService.normalizarCpf(servidor.pdvProvider!.cpfAtual!)
            : '');
    final ehMesmaConta = cpfBalcao.isNotEmpty && cpfBalcao == cpfParamLimpo;

    final chaveTerminal = (cpfParamLimpo.isNotEmpty)
        ? '${ipRemoto}_$cpfParamLimpo'
        : '${ipRemoto}_${dispositivoParam?.trim() ?? ''}';

    final ehUsuarioNous = cpfParamLimpo.length == 11;
    // Fail-closed: snapshot privado exige loopback local OU assinatura Ed25519 válida
    // do próprio CPF membro/dono da loja SOLICITADA (previne vazamento cross-tenant via ?lojaId=).
    final podeVerPrivado = ehLocal ||
        (cpfAutenticado &&
            (ehDono || jaEhMembro || (lojaRetorno == null && ehMesmaConta)));
    final decisao = podeVerPrivado
        ? ResultadoAutorizacaoConexao.autorizadoMembro
        : ResultadoAutorizacaoConexao.autorizadoCliente;
    servidor.decisoesTerminais[chaveTerminal] = decisao;
    servidor.terminaisAutorizados.add(chaveTerminal);
    debugPrint(
      '[ServidorRedeLocal] Terminal auto-autorizado (Autenticado: $cpfAutenticado, MesmaConta: $ehMesmaConta, Dono: $ehDono, Membro: $jaEhMembro, UsuarioNous: $ehUsuarioNous, Local: $ehLocal): $chaveTerminal',
    );

    final ehCliente = decisao == ResultadoAutorizacaoConexao.autorizadoCliente;

    if (cpfParam != null &&
        cpfParam.trim().isNotEmpty &&
        servidor.pdvProvider != null) {
      final terminalTemp = TerminalConectadoInfo(
        id: 'temp_${DateTime.now().millisecondsSinceEpoch}',
        nome: (dispositivoParam != null && dispositivoParam.trim().isNotEmpty)
            ? dispositivoParam.trim()
            : 'Terminal Móvel',
        ip: ipRemoto,
        conectadoEm: DateTime.now(),
        cpf: cpfParam.trim(),
        nomeUsuario: nomeParam?.trim(),
        apelido: apelidoParam?.trim(),
        tipoConexao: ehCliente ? 'cliente' : 'membro',
      );
      servidor.consolidarContaTerminal(terminalTemp);
    }

    if (lojaRetorno == null ||
        LojasService.ehLojaHostFalsa(
          lojaRetorno.id,
          lojaRetorno.tags,
          lojaRetorno.nome,
        )) {
      final lojaNous =
          servidor.pdvProvider?.buscarPorId(PdvProvider.idLojaColetivaNous);
      final nomeHost =
          servidor.authProvider?.contaAtual?.nomeExibicao.isNotEmpty == true
              ? servidor.authProvider!.contaAtual!.nomeExibicao
              : (servidor.authProvider?.contaAtual?.nome.isNotEmpty == true
                  ? servidor.authProvider!.contaAtual!.nome
                  : 'Usuário Nous');
      ServidorRedeLocal.responderJson(
        request,
        {
          'sucesso': true,
          'loja': null,
          'tipoHost': 'usuario',
          'hostNome': nomeHost,
          if (lojaNous != null)
            'lojaNousColetiva':
                ehCliente ? lojaNous.toVisaoPublica().toJson() : lojaNous.toJson(),
          'mensagem':
              'Servidor ativo em Modo Usuário Nous (sem loja vinculada)',
          'presencas': ehCliente
              ? <Map<String, dynamic>>[]
              : servidor.obterTodasPresencas().map((p) => p.toJson()).toList(),
          'imagensAusentes': <String>[],
          'fotosUsuariosAusentes': <String>[],
        },
      );
      return true;
    }

    final imagensAusentes = <String>[];
    if (lojaRetorno.logo.trim().isEmpty ||
        !ImagemService.existe(lojaRetorno.logo)) {
      imagensAusentes.add('logo');
    }
    for (final cat in lojaRetorno.categoriasLoja) {
      if (cat.foto.trim().isEmpty || !ImagemService.existe(cat.foto)) {
        imagensAusentes.add('categoria_${cat.id}');
      }
    }
    for (final item in lojaRetorno.itensLoja) {
      if (item.imagens.isEmpty ||
          !item.imagens.any((img) => ImagemService.existe(img))) {
        imagensAusentes.add('item_${item.id}');
      }
    }
    for (final cli in lojaRetorno.clientesLoja) {
      if (cli.foto.trim().isEmpty || !ImagemService.existe(cli.foto)) {
        imagensAusentes.add('cliente_${cli.id}');
      }
    }
    for (final forn in lojaRetorno.fornecedoresLoja) {
      if (forn.foto.trim().isEmpty || !ImagemService.existe(forn.foto)) {
        imagensAusentes.add('fornecedor_${forn.id}');
      }
    }

    final fotosUsuariosAusentes = <String>[];
    for (final m in lojaRetorno.membros) {
      final cpfLimpo = m.cpf.replaceAll(RegExp(r'\D'), '');
      if (cpfLimpo.isNotEmpty) {
        final contaMembro = await ContasNousService.buscarPorCpf(cpfLimpo);
        final temFotoFisica = contaMembro != null &&
            contaMembro.foto.trim().isNotEmpty &&
            ImagemService.resolverCaminhoExistente(contaMembro.foto) != null;
        if (!temFotoFisica) {
          fotosUsuariosAusentes.add(cpfLimpo);
        }
      }
    }

    if (ehCliente && lojaRetorno.cpfDonoOriginal.trim().isNotEmpty) {
      final contaDono =
          await ContasNousService.buscarPorCpf(lojaRetorno.cpfDonoOriginal);
      if (contaDono != null && !contaDono.possuiValidacao) {
        ServidorRedeLocal.responderJson(
          request,
          {
            'sucesso': false,
            'erro':
                'Esta loja pertence a um perfil em Modo Isolado aguardando verificação.',
          },
          statusCode: HttpStatus.forbidden,
        );
        return true;
      }
    }

    var lojaEfetivaEnvio = lojaRetorno;
    if (!ehCliente) {
      final mapaPedidosEnvio = <String, PedidoLoja>{
        for (final p in lojaRetorno.pedidosLoja) p.id: p,
      };
      final recentesAtualizados =
          await LojasService.carregarPedidosAtualizadosRecentemente(
        lojaRetorno.id,
        desde: DateTime.now().subtract(const Duration(days: 60)),
      );
      for (final p in recentesAtualizados) {
        mapaPedidosEnvio.putIfAbsent(p.id, () => p);
      }
      final idsEmAbertoParam = request.uri.queryParameters['idsEmAberto'];
      if (idsEmAbertoParam != null && idsEmAbertoParam.trim().isNotEmpty) {
        final idsSolicitados = idsEmAbertoParam
            .split(',')
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty && !mapaPedidosEnvio.containsKey(e))
            .toList();
        if (idsSolicitados.isNotEmpty) {
          final encontrados = await LojasService.buscarPedidosPorIds(
            lojaRetorno.id,
            idsSolicitados,
          );
          mapaPedidosEnvio.addAll(encontrados);
        }
      }
      final pedidosEnvio = mapaPedidosEnvio.values.toList()
        ..sort((a, b) => b.dataHora.compareTo(a.dataHora));
      lojaEfetivaEnvio = lojaRetorno.copyWith(pedidosLoja: pedidosEnvio);
    }

    final lojaParaEnvio =
        ehCliente ? lojaRetorno.toVisaoPublica() : lojaEfetivaEnvio;

    ServidorRedeLocal.responderJson(request, {
      'sucesso': true,
      'loja': lojaParaEnvio.toJson(),
      'papelConexao': ehCliente ? 'cliente' : 'membro',
      'imagensAusentes': ehCliente ? <String>[] : imagensAusentes,
      'fotosUsuariosAusentes': ehCliente ? <String>[] : fotosUsuariosAusentes,
      'notificacoesDispensadasLoja': ehCliente
          ? <String>[]
          : (NotificacoesProvider.instanciaAtiva
                  ?.obterDispensadasPorLoja(lojaRetorno.id)
                  .toList() ??
              <String>[]),
    });
    return true;
  }
}
