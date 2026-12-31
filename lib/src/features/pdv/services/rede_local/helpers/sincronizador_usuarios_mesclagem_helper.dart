import 'dart:convert';
import 'dart:io';

import 'package:nous/src/core/services/assinatura_http_helper.dart';
import 'package:nous/src/features/auth/models/usuario_nous.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/auth/services/contas_excluidas_service.dart';
import 'package:nous/src/features/auth/services/contas_nous_service.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/services/imagem_service.dart';

/// Helper responsável pela mesclagem, reconciliação e persistência
/// de fichas [UsuarioNous] e registros de exclusão na rede local.
class SincronizadorUsuariosMesclagemHelper {
  const SincronizadorUsuariosMesclagemHelper._();

  /// Mescla duas fichas de usuário preservando dados preenchidos, validações
  /// criptográficas, chaves e personalizações sociais de ambas as pontas.
  static UsuarioNous mesclarUsuarios(UsuarioNous local, UsuarioNous remoto) {
    final remotoMaisRecente =
        remotoEhMaisRecente(remoto.atualizadoEm, local.atualizadoEm);
    final mesclada =
        local.mesclarCom(remoto, priorizarOutro: remotoMaisRecente);

    String fotoFinal;
    String fotoPubFinal;

    if (remotoMaisRecente) {
      fotoFinal = remoto.foto.isNotEmpty
          ? remoto.foto
          : (ImagemService.existe(local.foto) ? local.foto : mesclada.foto);
      fotoPubFinal = remoto.fotoPublica.isNotEmpty
          ? remoto.fotoPublica
          : (ImagemService.existe(local.fotoPublica)
              ? local.fotoPublica
              : mesclada.fotoPublica);
    } else {
      fotoFinal = (local.foto.isNotEmpty && ImagemService.existe(local.foto))
          ? local.foto
          : (remoto.foto.isNotEmpty ? remoto.foto : mesclada.foto);
      fotoPubFinal =
          (local.fotoPublica.isNotEmpty && ImagemService.existe(local.fotoPublica))
              ? local.fotoPublica
              : (remoto.fotoPublica.isNotEmpty
                  ? remoto.fotoPublica
                  : mesclada.fotoPublica);
    }

    return mesclada.copyWith(
      foto: fotoFinal,
      fotoPublica: fotoPubFinal,
    );
  }

  /// Verifica se o timestamp ISO remoto é estritamente posterior ao local.
  static bool remotoEhMaisRecente(String remotoIso, String localIso) {
    final dtR = DateTime.tryParse(remotoIso);
    if (dtR == null) return false;
    final dtL = DateTime.tryParse(localIso);
    if (dtL == null) return true;
    return dtR.isAfter(dtL);
  }

  /// Reconcilia bidirecionalmente a lista de contas excluídas entre o servidor
  /// balcão e o armazenamento local.
  static Future<void> sincronizarExcluidosComServidor({
    required Uri uriUsuarios,
    required Map<String, dynamic> dadosUsuarios,
    AuthProvider? authProvider,
  }) async {
    final listaExcluidos =
        (dadosUsuarios['excluidos'] as List<dynamic>?) ?? [];
    final cpfsExcluidosServidor = <String>{};
    for (final ex in listaExcluidos) {
      if (ex is Map<String, dynamic>) {
        final reg = ContaExcluidaNous.fromMap(ex);
        final cNorm = reg.cpf.replaceAll(RegExp(r'\D'), '');
        if (cNorm.isNotEmpty) {
          cpfsExcluidosServidor.add(cNorm);
          await ContasExcluidasService.salvarRegistro(reg);
        }
      }
    }

    // Envia para o servidor eventuais exclusões locais que ele ainda não conhece
    final excluidosLocais = await ContasExcluidasService.carregarTodas();
    final faltantesNoServidor = excluidosLocais
        .where(
          (e) => !cpfsExcluidosServidor.contains(
            e.cpf.replaceAll(RegExp(r'\D'), ''),
          ),
        )
        .toList();
    if (faltantesNoServidor.isNotEmpty) {
      try {
        final clientPostEx =
            HttpClient()..connectionTimeout = const Duration(seconds: 4);
        try {
          final bodyStr = jsonEncode({
            'excluidos': faltantesNoServidor.map((e) => e.toJson()).toList(),
          });
          final reqPostEx = await clientPostEx.postUrl(uriUsuarios);
          reqPostEx.headers.contentType = ContentType.json;
          final cpfAssinante =
              authProvider?.contaAtual?.cpf ?? authProvider?.cpf;
          await AssinaturaHttpHelper.assinarRequisicao(
            reqPostEx,
            cpf: cpfAssinante,
            corpo: bodyStr,
          );
          reqPostEx.add(utf8.encode(bodyStr));
          final respPostEx = await reqPostEx.close();
          await respPostEx.drain<void>();
        } finally {
          clientPostEx.close(force: true);
        }
      } catch (_) {}
    }
  }

  /// Determina se uma conta local possui dados ou mídias que precisam ser
  /// enviados ao servidor balcão.
  static bool contaLocalPrecisaEnvio(UsuarioNous conta, UsuarioNous? srv) {
    if (srv == null) return true;
    final emailsLocais = conta.emails.map((e) => e.trim().toLowerCase()).toSet();
    final emailsSrv = srv.emails.map((e) => e.trim().toLowerCase()).toSet();
    final telsLocais = conta.todosTelefones.toSet();
    final telsSrv = srv.todosTelefones.toSet();
    final endsLocais =
        conta.todosEnderecos.map((e) => e.chaveNormalizada).toSet();
    final endsSrv = srv.todosEnderecos.map((e) => e.chaveNormalizada).toSet();
    return (conta.chavePublica.isNotEmpty &&
            conta.chavePublica != srv.chavePublica) ||
        (conta.chaveTrocaPublica.isNotEmpty &&
            conta.chaveTrocaPublica != srv.chaveTrocaPublica) ||
        (conta.foto.isNotEmpty && ImagemService.existe(conta.foto)) ||
        (conta.fotoPublica.isNotEmpty &&
            ImagemService.existe(conta.fotoPublica) &&
            srv.fotoPublica.isEmpty) ||
        conta.biografia != srv.biografia ||
        conta.apelidoPublico != srv.apelidoPublico ||
        conta.nomePublico != srv.nomePublico ||
        conta.links.length != srv.links.length ||
        emailsLocais.length != emailsSrv.length ||
        !emailsLocais.containsAll(emailsSrv) ||
        conta.telefone != srv.telefone ||
        telsLocais.length != telsSrv.length ||
        !telsLocais.containsAll(telsSrv) ||
        conta.cepResidencial != srv.cepResidencial ||
        conta.enderecoResidencial != srv.enderecoResidencial ||
        conta.numeroResidencial != srv.numeroResidencial ||
        endsLocais.length != endsSrv.length ||
        !endsLocais.containsAll(endsSrv) ||
        conta.seguindo.length != srv.seguindo.length ||
        conta.validacoes.length != srv.validacoes.length ||
        (conta.atualizadoEm.isNotEmpty &&
            conta.atualizadoEm != srv.atualizadoEm);
  }

  /// Persiste a conta mesclada localmente e propaga atualizações para os
  /// providers ativos.
  static Future<void> persistirENotificarContaMesclada({
    required UsuarioNous conta,
    AuthProvider? authProvider,
    PdvProvider? pdvProvider,
    bool sincronizarEmLojas = false,
    bool recarregarContaSeAtiva = false,
    bool forcarRecarregarConta = false,
  }) async {
    await ContasNousService.salvar(conta);
    authProvider?.atualizarContaNoCache(conta);
    pdvProvider?.sincronizarFotoUsuarioEmClientes(
      conta.cpf,
      conta.fotoExibicao,
    );
    if (sincronizarEmLojas) {
      pdvProvider?.sincronizarDadosUsuarioEmLojas(conta);
    }
    if (forcarRecarregarConta) {
      await authProvider?.recarregarConta();
    } else if (recarregarContaSeAtiva) {
      final cpfLimpo = conta.cpf.replaceAll(RegExp(r'\D'), '');
      final cpfAtivo = pdvProvider?.cpfAtual ??
          authProvider?.contaAtual?.cpf ??
          authProvider?.cpf;
      if (cpfAtivo != null &&
          cpfAtivo.replaceAll(RegExp(r'\D'), '') == cpfLimpo) {
        await authProvider?.recarregarConta();
      }
    }
  }

  /// Extrai e cadastra contas [UsuarioNous] a partir de membros e clientes de
  /// uma [Loja] recebida na sincronização.
  static Future<void> extrairContasNousDeLoja(Loja loja) async {
    if (loja.id == 'loja_nous_coletiva') return;
    try {
      for (final m in loja.membros) {
        final mCpf = m.cpf.replaceAll(RegExp(r'\D'), '');
        final nomeLower = m.nome.trim().toLowerCase();
        if (mCpf.length == 11) {
          final existente = await ContasNousService.buscarPorCpf(mCpf);
          if (existente == null &&
              m.nome.trim().isNotEmpty &&
              nomeLower != 'blackview' &&
              nomeLower != 'celular' &&
              nomeLower != 'usuário nous' &&
              nomeLower != 'usuario nous') {
            await ContasNousService.salvar(
              UsuarioNous(
                cpf: mCpf,
                nome: m.nome.trim(),
                apelido: m.nome.trim(),
                dataNascimento: '',
              ),
            );
          }
        }
      }
      final logoLoja = loja.logo.trim();
      for (final c in loja.clientesLoja) {
        final cCpf = c.cnpj.replaceAll(RegExp(r'\D'), '');
        if (cCpf.length == 11) {
          final cFoto = (c.foto.isNotEmpty && c.foto.trim() != logoLoja)
              ? c.foto
              : '';
          final existente = await ContasNousService.buscarPorCpf(cCpf);
          if (existente == null &&
              c.nome.trim().isNotEmpty &&
              c.nome.toLowerCase() != 'blackview' &&
              c.nome.toLowerCase() != 'celular') {
            await ContasNousService.salvar(
              UsuarioNous(
                cpf: cCpf,
                nome: c.nome.trim(),
                apelido: c.nome.trim(),
                foto: cFoto,
                dataNascimento: '',
              ),
            );
          } else if (existente != null &&
              existente.foto.isEmpty &&
              cFoto.isNotEmpty) {
            await ContasNousService.salvar(existente.copyWith(foto: cFoto));
          }
        }
      }
    } catch (_) {}
  }
}
