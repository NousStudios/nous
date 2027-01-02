import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:nous/src/core/services/assinatura_rede_service.dart';
import 'package:nous/src/core/services/criptografia_service.dart';
import 'package:nous/src/core/services/preferencias_soberanas_service.dart';
import 'package:nous/src/core/services/relogio_rede_service.dart';
import 'package:nous/src/features/auth/models/usuario_nous.dart';
import 'package:nous/src/features/auth/services/contas_excluidas_service.dart';
import 'package:nous/src/features/auth/services/contas_nous_service.dart';
import 'package:nous/src/features/chat/services/chat_service.dart';
import 'package:nous/src/features/notificacoes/providers/notificacoes_provider.dart';
import 'package:nous/src/features/notificacoes/services/convites_service.dart';
import 'package:nous/src/features/pdv/services/imagem_service.dart';
import 'package:nous/src/features/pdv/services/lojas_service.dart';
import 'package:nous/src/features/pdv/services/rede_local/handlers/servidor_ws_message_handler.dart';
import 'package:nous/src/features/pdv/services/rede_local/servidor_rede_local.dart';

/// Helper para processamento de identificação, desidentificação e contas de usuário no servidor WS.
class ServidorWsIdentificacaoUsuariosHelper {
  static final Random _rng = Random.secure();
  static final Map<String, ({String cpf, String tipoConexao, String nome})>
      _tokensSegundoPlano = {};

  static String _gerarTokenBg(String cpf, String tipoConexao, String nome) {
    final bytes = List<int>.generate(24, (_) => _rng.nextInt(256));
    final token =
        bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    if (_tokensSegundoPlano.length >= 200) {
      _tokensSegundoPlano.remove(_tokensSegundoPlano.keys.first);
    }
    _tokensSegundoPlano[token] = (
      cpf: cpf,
      tipoConexao: tipoConexao,
      nome: nome,
    );
    return token;
  }

  /// Restaura a sessão somente-escuta de um terminal em segundo plano via token efêmero.
  static void processarIdentificacaoSegundoPlano(
    WebSocket ws,
    Map<String, dynamic> dados,
    ServidorWsContext ctx,
  ) {
    final terminal = ctx.terminaisWs[ws];
    if (terminal == null) return;
    final token = (dados['token'] as String? ?? '').trim();
    final cpf = (dados['cpf'] as String? ?? '').replaceAll(RegExp(r'\D'), '');
    if (token.isEmpty || cpf.length != 11) return;

    final registro = _tokensSegundoPlano[token];
    if (registro == null || registro.cpf != cpf) return;

    terminal.cpf = registro.cpf;
    terminal.tipoConexao = registro.tipoConexao;
    terminal.nome = '${registro.nome} (2º Plano)';
    ctx.atualizarListasTerminais();
  }

  /// Tenta processar eventos de identificação, presença e usuários. Retorna `true` se tratado.
  static Future<bool> tentarProcessar(
    String? tipo,
    WebSocket ws,
    Map<String, dynamic> dados,
    ServidorWsContext ctx,
  ) async {
    if (tipo == 'identificacao_bg') {
      processarIdentificacaoSegundoPlano(ws, dados, ctx);
      return true;
    }
    if (tipo == 'logout' || tipo == 'desidentificacao') {
      processarDesidentificacao(ws, ctx);
      return true;
    }

    if (tipo == 'identificacao') {
      await processarIdentificacao(ws, dados, ctx);
      return true;
    }

    if (tipo == 'usuario_atualizado') {
      await processarUsuarioAtualizado(ws, dados, ctx);
      return true;
    }

    if (tipo == 'usuario_nous_excluido') {
      await processarUsuarioNousExcluido(ws, dados, ctx);
      return true;
    }

    if (tipo == 'usuario_seguir_atualizado') {
      await processarSeguirAtualizado(ws, dados, ctx);
      return true;
    }

    if (tipo == 'preferencias_cpf_sync') {
      final cpfPacote =
          (dados['cpf']?.toString() ?? '').replaceAll(RegExp(r'\D'), '');
      final cpfTerminal =
          (ctx.terminaisWs[ws]?.cpf ?? '').replaceAll(RegExp(r'\D'), '');
      // Fail-closed: um socket só pode sincronizar preferências do próprio CPF autenticado.
      if (cpfPacote.length != 11 || cpfTerminal != cpfPacote) return true;
      final itensFiltrados =
          (dados['itens'] as List<dynamic>? ?? const []).where((item) {
        if (item is! Map) return false;
        final chave = item['chave']?.toString() ?? '';
        return PreferenciasSoberanasService.ehChaveDoCpfEstrita(
          chave,
          cpfPacote,
        );
      }).toList();
      if (itensFiltrados.isEmpty) return true;
      await PreferenciasSoberanasService.mesclarRemotas(itensFiltrados);
      ctx.retransmitirParaOutros(
        jsonEncode({
          'tipo': 'preferencias_cpf_sync',
          'cpf': cpfPacote,
          'itens': itensFiltrados,
        }),
        exceto: ws,
      );
      return true;
    }

    return false;
  }

  static void processarDesidentificacao(WebSocket ws, ServidorWsContext ctx) {
    final terminal = ctx.terminaisWs[ws];
    if (terminal != null) {
      terminal.cpf = null;
      terminal.nomeUsuario = null;
      terminal.apelido = null;
      terminal.tipoConexao = 'desconhecido';
      ctx.atualizarListasTerminais();
      ctx.notificarPresencas();
      debugPrint(
        '[ServidorRedeLocal] Terminal deslogado/desidentificado: ${terminal.nome} (${terminal.ip})',
      );
    }
  }

  static Future<void> processarIdentificacao(
    WebSocket ws,
    Map<String, dynamic> dados,
    ServidorWsContext ctx,
  ) async {
    final nome = dados['nomeDispositivo'] as String?;
    final cpf = dados['cpf'] as String?;
    final nomeUsuario = dados['nomeUsuario'] as String?;
    final apelido = dados['apelido'] as String?;
    final foto = dados['foto'] as String?;
    final versaoApp = dados['versaoApp'] as String?;
    final buildRaw = dados['buildApp'];
    final buildApp = buildRaw is int
        ? buildRaw
        : int.tryParse(buildRaw?.toString() ?? '');
    final terminal = ctx.terminaisWs[ws];
    if (terminal == null) return;

    final cpfLimpoIdent = (cpf ?? '').replaceAll(RegExp(r'\D'), '');
    if (cpfLimpoIdent.length == 11) {
      final contaLocal = await ContasNousService.buscarPorCpf(cpfLimpoIdent);
      final exigeChaveLocal =
          contaLocal != null && contaLocal.chavePublica.trim().isNotEmpty;
      final okAssinatura = await AssinaturaRedeService.verificarPayload(
        dados,
        exigirAssinatura: true,
        exigirChavePublica: exigeChaveLocal,
      );
      final chaveAnunciada = (dados['chavePublica'] as String? ?? '').trim();
      final assinatura = (dados['assinaturaEd25519'] as String? ?? '').trim();
      final assinadoEm = (dados['assinadoEm'] as String? ?? '').trim();

      Future<bool> verificarChaveAnunciada() async {
        if (chaveAnunciada.isEmpty || assinatura.isEmpty || assinadoEm.isEmpty) {
          return false;
        }
        final copia = Map<String, dynamic>.from(dados)
          ..remove('assinaturaEd25519')
          ..remove('assinanteCpf')
          ..remove('assinadoEm');
        final msgCanonica =
            '${copia['tipo'] ?? ''}|$cpfLimpoIdent|$assinadoEm|${jsonEncode(copia)}';
        return CriptografiaService.verificarAssinatura(
          mensagem: msgCanonica,
          assinaturaHex: assinatura,
          chavePublicaHex: chaveAnunciada,
        );
      }

      if (!okAssinatura) {
        // Caso o usuário tenha trocado/formatado o celular (chave nova != chave antiga),
        // verifica a assinatura com a nova chave anunciada e pede autorização humana no balcão.
        bool rotacaoAutorizada = false;
        if (exigeChaveLocal &&
            chaveAnunciada.isNotEmpty &&
            chaveAnunciada != contaLocal.chavePublica.trim() &&
            await verificarChaveAnunciada()) {
          final decisao = await ServidorRedeLocal().solicitarAutorizacaoTerminal(
            ip: terminal.ip,
            nomeDispositivo:
                '${(nome != null && nome.trim().isNotEmpty) ? nome.trim() : terminal.nome} (Novo Aparelho)',
            nomeUsuario: nomeUsuario ?? contaLocal.nome,
            cpf: cpfLimpoIdent,
            jaEhMembro: true,
          );
          if (decisao != ResultadoAutorizacaoConexao.recusado) {
            await ContasNousService.salvar(
              contaLocal.copyWith(chavePublica: chaveAnunciada),
            );
            rotacaoAutorizada = true;
          }
        }

        if (!rotacaoAutorizada) {
          debugPrint(
            '[ServidorRedeLocal] Identificação rejeitada (assinatura Ed25519 inválida ou ausente) para CPF $cpfLimpoIdent.',
          );
          try {
            ws.add(jsonEncode({
              'tipo': 'identificacao_rejeitada',
              'motivo':
                  'Assinatura Ed25519 inválida ou novo aparelho aguardando autorização no balcão.',
            }));
          } catch (_) {}
          return;
        }
      }

      // Pinning TOFU: se a conta ainda não tinha chave pública conhecida no servidor,
      // valida o vínculo criptográfico direto com a chave anunciada e persiste.
      if (!exigeChaveLocal && chaveAnunciada.isNotEmpty) {
        final okChaveAnunciada = await verificarChaveAnunciada();
        if (!okChaveAnunciada) {
          debugPrint(
            '[ServidorRedeLocal] Identificação rejeitada: chavePublica anunciada não confere com assinatura ($cpfLimpoIdent).',
          );
          try {
            ws.add(jsonEncode({
              'tipo': 'identificacao_rejeitada',
              'motivo': 'Chave pública anunciada incompatível com a assinatura.',
            }));
          } catch (_) {}
          return;
        }
        if (contaLocal != null && contaLocal.chavePublica.trim().isEmpty) {
          await ContasNousService.salvar(
            contaLocal.copyWith(chavePublica: chaveAnunciada),
          );
        }
      }
    }

    if (nome != null && nome.trim().isNotEmpty) {
      terminal.nome = nome.trim();
    }
    if (cpf != null && cpf.trim().isNotEmpty) {
      terminal.cpf = cpf.trim();
    }
    if (nomeUsuario != null && nomeUsuario.trim().isNotEmpty) {
      terminal.nomeUsuario = nomeUsuario.trim();
    }
    if (apelido != null && apelido.trim().isNotEmpty) {
      terminal.apelido = apelido.trim();
    }
    if (versaoApp != null && versaoApp.trim().isNotEmpty) {
      terminal.versaoApp = versaoApp.trim();
    }
    if (buildApp != null && buildApp > 0) {
      terminal.buildApp = buildApp;
    }

    final cpfLimpoTerm = (cpf != null) ? ChatService.normalizarCpf(cpf) : '';
    final cpfBalcaoAtual = ChatService.normalizarCpf(
      ctx.authProvider?.contaAtual?.cpf ?? ctx.authProvider?.cpf ?? '',
    );
    final ehMesmaContaBalcao =
        cpfLimpoTerm.isNotEmpty && cpfLimpoTerm == cpfBalcaoAtual;
    final lojaAtiva = ctx.obterLojaAtiva();
    final lojasHospedadas = [
      ?lojaAtiva,
      ...?ctx.pdvProvider?.lojas,
    ];
    final ehDonoOuMembro = cpfLimpoTerm.isNotEmpty &&
        lojasHospedadas.any((l) =>
            ChatService.normalizarCpf(l.cpfDonoOriginal) == cpfLimpoTerm ||
            l.membros.any(
              (m) => ChatService.normalizarCpf(m.cpf) == cpfLimpoTerm,
            ));
    terminal.tipoConexao =
        (ehMesmaContaBalcao || ehDonoOuMembro) ? 'membro' : 'cliente';
    final socketsParaRemover = <WebSocket>[];
    for (final entry in ctx.terminaisWs.entries) {
      if (entry.key != ws) {
        final outroTerm = entry.value;
        final outroCpfLimpo = outroTerm.cpf != null
            ? ChatService.normalizarCpf(outroTerm.cpf!)
            : '';
        final mesmoCpf =
            cpfLimpoTerm.isNotEmpty && outroCpfLimpo == cpfLimpoTerm;
        final mesmoIp = terminal.ip.isNotEmpty && outroTerm.ip == terminal.ip;
        final ehDuplicada = mesmoCpf ||
            (cpfLimpoTerm.isEmpty && outroCpfLimpo.isEmpty && mesmoIp);
        if (ehDuplicada) {
          socketsParaRemover.add(entry.key);
        }
      }
    }
    for (final velhoWs in socketsParaRemover) {
      ctx.clientesWs.remove(velhoWs);
      ctx.terminaisWs.remove(velhoWs);
      try {
        debugPrint(
          '[ServidorRedeLocal] Encerrando conexão duplicada anterior para CPF: $cpfLimpoTerm / IP: ${terminal.ip}',
        );
        velhoWs.close();
      } catch (_) {}
    }

    ctx.atualizarListasTerminais();
    if (cpfLimpoTerm.length == 11) {
      try {
        final tokenBg = _gerarTokenBg(
          cpfLimpoTerm,
          terminal.tipoConexao ?? 'cliente',
          terminal.nome,
        );
        ws.add(jsonEncode({'tipo': 'bg_token', 'token': tokenBg}));
      } catch (_) {}
    }
    debugPrint(
      '[ServidorRedeLocal] Terminal identificado: "${terminal.nome}" (CPF: ${terminal.cpf}, Nome: ${terminal.nomeUsuario}, Apelido: ${terminal.apelido}, IP: ${terminal.ip})',
    );

    ctx.consolidarContaTerminal(terminal);

    if (cpf != null &&
        cpf.trim().isNotEmpty &&
        foto != null &&
        foto.trim().isNotEmpty) {
      final fotoResolvida = ImagemService.resolverCaminhoExistente(foto);
      if (fotoResolvida != null) {
        final c = await ContasNousService.buscarPorCpf(cpf.trim());
        if (c != null &&
            (c.foto.isEmpty ||
                !ImagemService.existe(c.foto) ||
                c.foto != fotoResolvida)) {
          final atualizado = c.copyWith(foto: fotoResolvida);
          await ContasNousService.salvar(atualizado);
          ctx.authProvider?.atualizarContaNoCache(atualizado);
        }
      }
    }

    ctx.notificarPresencas();

    if (cpfLimpoTerm.isNotEmpty) {
      try {
        final excluidas = await ContasExcluidasService.carregarTodas();
        if (excluidas.isNotEmpty) {
          ws.add(jsonEncode({
            'tipo': 'contas_excluidas_sync',
            'excluidos': excluidas.map((e) => e.toJson()).toList(),
          }));
        }
      } catch (_) {}

      if (terminal.tipoConexao == 'membro') {
        final lojaAtiva = ctx.obterLojaAtiva();
        if (lojaAtiva != null) {
          try {
            final dispensas = NotificacoesProvider.instanciaAtiva
                    ?.obterDispensadasPorLoja(lojaAtiva.id)
                    .toList() ??
                const <String>[];
            if (dispensas.isNotEmpty) {
              ws.add(jsonEncode({
                'tipo': 'notificacoes_dispensadas_sync',
                'lojaId': lojaAtiva.id,
                'ids': dispensas,
              }));
            }
          } catch (_) {}
          try {
            final fotosAusentes = <String>[];
            for (final m in lojaAtiva.membros) {
              final cpfM = m.cpf.replaceAll(RegExp(r'\D'), '');
              if (cpfM.isEmpty) continue;
              final contaM = await ContasNousService.buscarPorCpf(cpfM);
              final temFoto = contaM != null &&
                  contaM.foto.trim().isNotEmpty &&
                  ImagemService.resolverCaminhoExistente(contaM.foto) != null;
              if (!temFoto) fotosAusentes.add(cpfM);
            }
            if (fotosAusentes.isNotEmpty) {
              ws.add(jsonEncode({
                'tipo': 'fotos_usuarios_ausentes_sync',
                'cpfs': fotosAusentes,
              }));
            }
          } catch (_) {}
        }
      }

      try {
        final convitesPendentes = await ConvitesService.carregar(cpfLimpoTerm);
        if (convitesPendentes.isNotEmpty) {
          final lojasAnexas = <String, dynamic>{};
          for (final c in convitesPendentes) {
            final lojaConv = ctx.pdvProvider?.buscarPorId(c.lojaId);
            if (lojaConv != null) {
              lojasAnexas[c.lojaId] = lojaConv.toJson();
            }
          }
          ws.add(jsonEncode({
            'tipo': 'sincronizacao_convites',
            'convites': convitesPendentes.map((c) => c.toJson()).toList(),
            if (lojasAnexas.isNotEmpty) 'lojas': lojasAnexas,
          }));
          debugPrint(
            '[ServidorRedeLocal] Sincronizados ${convitesPendentes.length} convite(s) pendente(s) com terminal $cpfLimpoTerm',
          );
        }
      } catch (e) {
        debugPrint(
          '[ServidorRedeLocal] Erro ao sincronizar convites com terminal: $e',
        );
      }

      try {
        final prefsCpf = await PreferenciasSoberanasService.exportarDoCpf(
          cpfLimpoTerm,
        );
        if (prefsCpf.isNotEmpty) {
          ws.add(jsonEncode({
            'tipo': 'preferencias_cpf_sync',
            'cpf': cpfLimpoTerm,
            'itens': prefsCpf,
          }));
        }
      } catch (e) {
        debugPrint(
          '[ServidorRedeLocal] Erro ao sincronizar preferências do CPF: $e',
        );
      }

      // Portabilidade automática de chaves E2EE/Ed25519 entre aparelhos do MESMO CPF
      // Exige assinatura Ed25519 válida na identificação para impedir roubo de chaves na LAN.
      final cpfBalcao = ChatService.normalizarCpf(
        ctx.authProvider?.contaAtual?.cpf ?? ctx.authProvider?.cpf ?? '',
      );
      final temAssinaturaIdent =
          (dados['assinaturaEd25519'] as String? ?? '').trim().isNotEmpty;
      final identAssinadaValida = temAssinaturaIdent &&
          await AssinaturaRedeService.verificarPayload(
            dados,
            exigirAssinatura: true,
            exigirChavePublica: true,
          );
      if (cpfBalcao.isNotEmpty &&
          cpfBalcao == cpfLimpoTerm &&
          identAssinadaValida) {
        try {
          final pacoteChaves = await CriptografiaService.exportarChavesDoCpf(
            cpfLimpoTerm,
          );
          if (pacoteChaves != null) {
            ws.add(jsonEncode({
              'tipo': 'chaves_proprias_cpf',
              'cpf': cpfLimpoTerm,
              'pacote': pacoteChaves,
            }));
          }
        } catch (e) {
          debugPrint(
            '[ServidorRedeLocal] Erro ao sincronizar chaves do mesmo CPF: $e',
          );
        }
      }
    }

    // Drena quaisquer mensagens que estavam retidas na fila aguardando a conexão deste terminal
    ChatService.drenarFilaDeSaida();
  }

  static Future<void> processarUsuarioAtualizado(
    WebSocket ws,
    Map<String, dynamic> dados,
    ServidorWsContext ctx,
  ) async {
    if (dados['usuario'] == null) return;
    final terminal = ctx.terminaisWs[ws];
    final cpfTerm = (terminal?.cpf ?? '').replaceAll(RegExp(r'\D'), '');
    if (cpfTerm.length != 11) return;
    final temSig =
        (dados['assinaturaEd25519'] as String? ?? '').trim().isNotEmpty ||
            AssinaturaRedeService.temAssinaturaParcial(dados);
    if (temSig &&
        (!AssinaturaRedeService.assinanteConfereComRemetente(dados, cpfTerm) ||
            !(await AssinaturaRedeService.verificarPayload(dados)))) {
      return;
    }
    try {
      var usuario = UsuarioNous.fromJson(
        dados['usuario'] as Map<String, dynamic>,
      );
      final cpfAlvo = usuario.cpf.replaceAll(RegExp(r'\D'), '');
      if (cpfAlvo != cpfTerm) return;
      if (await ContasExcluidasService.estaExcluido(usuario.cpf)) {
        return;
      }
      final local = await ContasNousService.buscarPorCpf(usuario.cpf);
      if (local != null) {
        final fotoFinal =
            (usuario.foto.isNotEmpty && ImagemService.existe(usuario.foto))
                ? usuario.foto
                : (local.foto.isNotEmpty && ImagemService.existe(local.foto)
                    ? local.foto
                    : usuario.foto);
        usuario = local
            .mesclarCom(usuario, priorizarOutro: true)
            .copyWith(foto: fotoFinal);
      }
      await ContasNousService.salvar(usuario);
      ctx.pdvProvider?.sincronizarDadosUsuarioEmLojas(usuario);
      ctx.authProvider?.atualizarContaNoCache(usuario);

      final payload = jsonEncode({
        'tipo': 'usuario_atualizado',
        'usuario': usuario.toJson(),
      });
      ctx.retransmitirParaOutros(payload, exceto: ws);
    } catch (e) {
      debugPrint(
        '[ServidorRedeLocal] Erro ao processar usuario_atualizado via WS: $e',
      );
    }
  }

  static Future<void> processarUsuarioNousExcluido(
    WebSocket ws,
    Map<String, dynamic> dados,
    ServidorWsContext ctx,
  ) async {
    final terminal = ctx.terminaisWs[ws];
    final cpfTerm = (terminal?.cpf ?? '').replaceAll(RegExp(r'\D'), '');
    final cpf = (dados['cpf'] as String? ?? '').replaceAll(RegExp(r'\D'), '');
    if (cpf.isEmpty || cpfTerm.length != 11 || cpf != cpfTerm) return;
    final temSig =
        (dados['assinaturaEd25519'] as String? ?? '').trim().isNotEmpty ||
            AssinaturaRedeService.temAssinaturaParcial(dados);
    if (temSig &&
        (!AssinaturaRedeService.assinanteConfereComRemetente(dados, cpfTerm) ||
            !(await AssinaturaRedeService.verificarPayload(dados)))) {
      return;
    }
    try {
      final regJson = dados['registro'] as Map<String, dynamic>?;
      if (regJson != null) {
        await ContasExcluidasService.salvarRegistro(
          ContaExcluidaNous.fromMap(regJson),
        );
      } else {
        final local = await ContasNousService.buscarPorCpf(cpf);
        if (local != null) {
          await ContasExcluidasService.registrarExclusao(local);
        }
      }
      await ContasNousService.excluir(cpf);
      final coletiva = ctx.pdvProvider?.buscarPorId('loja_nous_coletiva');
      if (coletiva != null) {
        final membrosAtualizados = coletiva.membros
            .where((m) => m.cpf.replaceAll(RegExp(r'\D'), '') != cpf)
            .toList();
        if (membrosAtualizados.length != coletiva.membros.length) {
          final atualizada = coletiva.copyWith(membros: membrosAtualizados);
          await LojasService.salvarLojaIndividual(atualizada);
          await ctx.pdvProvider?.adicionarOuAtualizarLoja(atualizada);
        }
      }
      await ctx.authProvider?.carregarCacheContas();
      ctx.pdvProvider?.notificarMudanca();
      ctx.retransmitirParaOutros(jsonEncode(dados), exceto: ws);
    } catch (e) {
      debugPrint(
        '[ServidorRedeLocal] Erro ao processar usuario_nous_excluido: $e',
      );
    }
  }

  static Future<void> processarSeguirAtualizado(
    WebSocket ws,
    Map<String, dynamic> dados,
    ServidorWsContext ctx,
  ) async {
    final terminal = ctx.terminaisWs[ws];
    final cpfTerm = (terminal?.cpf ?? '').replaceAll(RegExp(r'\D'), '');
    final autorCpf = (dados['autorCpf'] ?? '').toString().replaceAll(RegExp(r'\D'), '');
    final alvoCpf = (dados['alvoCpf'] ?? '').toString().replaceAll(RegExp(r'\D'), '');
    final seguindo = dados['seguindo'] == true;
    if (autorCpf.isEmpty || alvoCpf.isEmpty || cpfTerm != autorCpf) return;
    final temSig =
        (dados['assinaturaEd25519'] as String? ?? '').trim().isNotEmpty ||
            AssinaturaRedeService.temAssinaturaParcial(dados);
    if (temSig &&
        (!AssinaturaRedeService.assinanteConfereComRemetente(dados, cpfTerm) ||
            !(await AssinaturaRedeService.verificarPayload(dados)))) {
      return;
    }

    final alvo = await ContasNousService.buscarPorCpf(alvoCpf);
    if (alvo != null) {
      final seguidores = List<String>.from(alvo.seguidores);
      if (seguindo) {
        if (!seguidores.any((s) => s.replaceAll(RegExp(r'\D'), '') == autorCpf)) {
          seguidores.add(autorCpf);
        }
      } else {
        seguidores.removeWhere((s) => s.replaceAll(RegExp(r'\D'), '') == autorCpf);
      }
      final atualizado = alvo.copyWith(
        seguidores: seguidores,
        atualizadoEm: RelogioRedeService.agora().toIso8601String(),
      );
      await ContasNousService.salvar(atualizado);
      ctx.authProvider?.atualizarContaNoCache(atualizado);
      await ctx.authProvider?.carregarCacheContas();
    }
    ctx.retransmitirParaOutros(jsonEncode(dados), exceto: ws);
  }
}
