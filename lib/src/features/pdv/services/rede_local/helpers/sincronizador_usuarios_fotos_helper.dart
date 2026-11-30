import 'package:flutter/foundation.dart';
import 'package:nous/src/features/auth/models/usuario_nous.dart';
import 'package:nous/src/features/auth/services/contas_nous_service.dart';
import 'package:nous/src/features/chat/services/resolvedor_foto_chat.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/services/dados_locais_service.dart';
import 'package:nous/src/features/pdv/services/imagem_service.dart';
import 'package:nous/src/features/pdv/services/rede_local/helpers/sincronizador_usuarios_mesclagem_helper.dart';
import 'package:nous/src/features/pdv/services/rede_local/transferencia_arquivos_rede.dart';

/// Helper responsável pela resolução local, upload, download e autocura
/// de fotos de perfil e fotos públicas de [UsuarioNous] na rede local.
class SincronizadorUsuariosFotosHelper {
  final TransferenciaArquivosRede _transferencia;

  SincronizadorUsuariosFotosHelper(this._transferencia);

  /// Obtém o caminho físico existente e válido de uma foto local para um CPF específico.
  Future<String?> obterFotoLocalValidaPorCpf(
    String cpf, {
    PdvProvider? pdvProvider,
  }) async {
    final cpfLimpo = cpf.replaceAll(RegExp(r'\D'), '');
    if (cpfLimpo.isEmpty) return null;

    final conta = await ContasNousService.buscarPorCpf(cpfLimpo);
    if (conta != null && conta.foto.isNotEmpty) {
      final resolvida = ImagemService.resolverCaminhoExistente(conta.foto);
      if (resolvida != null) return resolvida;
    }

    final fotoCli = pdvProvider?.buscarFotoClientePorCpf(cpfLimpo);
    if (fotoCli != null && fotoCli.isNotEmpty) {
      final resolvida = ImagemService.resolverCaminhoExistente(fotoCli);
      if (resolvida != null) return resolvida;
    }

    try {
      final dadosAuto = await DadosLocaisService.buscarPorDocumento(cpfLimpo);
      if (dadosAuto != null && dadosAuto.foto.isNotEmpty) {
        final resolvida = ImagemService.resolverCaminhoExistente(
          dadosAuto.foto,
        );
        if (resolvida != null) return resolvida;
      }
    } catch (_) {}

    return null;
  }

  /// Cura ativamente lacunas de fotos de membros/usuários reportadas pelo servidor balcão.
  Future<void> curarFotosUsuariosAusentesNoServidor({
    required String? ipServidor,
    required int? portaServidor,
    required List<String> cpfsAusentes,
    required Future<bool> Function({
      required String? ipServidor,
      required int? portaServidor,
      required UsuarioNous usuario,
    }) enviarUsuario,
    PdvProvider? pdvProvider,
  }) async {
    if (ipServidor == null || portaServidor == null || cpfsAusentes.isEmpty) {
      return;
    }

    for (final cpfBruto in cpfsAusentes) {
      final cpfLimpo = cpfBruto.replaceAll(RegExp(r'\D'), '');
      if (cpfLimpo.isEmpty) continue;

      final fotoFisicaLocal = await obterFotoLocalValidaPorCpf(
        cpfLimpo,
        pdvProvider: pdvProvider,
      );
      if (fotoFisicaLocal != null) {
        debugPrint(
          '[SincronizadorUsuariosRede] Autocura mútua: servidor balcão reportou ausência de foto física para CPF $cpfLimpo. Enviando foto local...',
        );
        var conta = await ContasNousService.buscarPorCpf(cpfLimpo);
        if (conta == null) {
          final dadosAuto =
              await DadosLocaisService.buscarPorDocumento(cpfLimpo);
          conta = UsuarioNous(
            cpf: cpfLimpo,
            nome: dadosAuto?.nome ?? 'Usuário',
            apelido: dadosAuto?.apelido ?? '',
            dataNascimento: dadosAuto?.dataNascimento ?? '',
            foto: fotoFisicaLocal,
          );
        } else {
          conta = conta.copyWith(foto: fotoFisicaLocal);
        }
        await enviarUsuario(
          ipServidor: ipServidor,
          portaServidor: portaServidor,
          usuario: conta,
        );
      }
    }
  }

  /// Realiza upload prévio das fotos local e pública do usuário para o servidor
  /// balcão, retornando uma cópia com os caminhos atualizados no servidor.
  Future<UsuarioNous> prepararUploadsFotosUsuario({
    required String ipServidor,
    required int portaServidor,
    required UsuarioNous usuario,
  }) async {
    var usuarioParaEnvio = usuario;
    String? fotoNoServidor;

    if (usuario.foto.isNotEmpty && !ImagemService.ehAsset(usuario.foto)) {
      fotoNoServidor =
          await _transferencia.enviarUploadImagemParaServidor(
        ipServidor: ipServidor,
        portaServidor: portaServidor,
        caminhoLocal: usuario.foto,
      );
      if (fotoNoServidor.isNotEmpty && fotoNoServidor != usuario.foto) {
        usuarioParaEnvio = usuarioParaEnvio.copyWith(foto: fotoNoServidor);
      }
    }

    if (usuario.fotoPublica.isNotEmpty &&
        !ImagemService.ehAsset(usuario.fotoPublica)) {
      if (usuario.fotoPublica == usuario.foto &&
          fotoNoServidor != null &&
          fotoNoServidor.isNotEmpty) {
        usuarioParaEnvio = usuarioParaEnvio.copyWith(
          fotoPublica: fotoNoServidor,
        );
      } else {
        final fotoPublicaServidor =
            await _transferencia.enviarUploadImagemParaServidor(
          ipServidor: ipServidor,
          portaServidor: portaServidor,
          caminhoLocal: usuario.fotoPublica,
        );
        if (fotoPublicaServidor.isNotEmpty &&
            fotoPublicaServidor != usuario.fotoPublica) {
          usuarioParaEnvio = usuarioParaEnvio.copyWith(
            fotoPublica: fotoPublicaServidor,
          );
        }
      }
    }
    return usuarioParaEnvio;
  }

  /// Baixa fotos remota e pública quando ausentes localmente ou quando a versão
  /// remota é mais recente, e atualiza o cache do [ResolvedorFotoChat].
  Future<UsuarioNous> baixarFotosRemotasSeNecessario({
    required String ipServidor,
    required int portaServidor,
    required UsuarioNous usuarioRemoto,
    required UsuarioNous contaFinal,
    required UsuarioNous? contaLocal,
    required String cpfParaRegistro,
  }) async {
    var resultado = contaFinal;

    if (usuarioRemoto.foto.isNotEmpty &&
        (!ImagemService.existe(resultado.foto) ||
            (contaLocal != null &&
                usuarioRemoto.foto != contaLocal.foto &&
                SincronizadorUsuariosMesclagemHelper.remotoEhMaisRecente(
                  usuarioRemoto.atualizadoEm,
                  contaLocal.atualizadoEm,
                )))) {
      final novaFotoLocal = await _transferencia.baixarImagemRemota(
        caminhoRemoto: usuarioRemoto.foto,
        ipServidor: ipServidor,
        portaServidor: portaServidor,
        cpf: usuarioRemoto.cpf,
      );
      if (novaFotoLocal.isNotEmpty && ImagemService.existe(novaFotoLocal)) {
        resultado = resultado.copyWith(foto: novaFotoLocal);
      }
    }

    if (usuarioRemoto.fotoPublica.isNotEmpty &&
        (!ImagemService.existe(resultado.fotoPublica) ||
            (contaLocal != null &&
                usuarioRemoto.fotoPublica != contaLocal.fotoPublica &&
                SincronizadorUsuariosMesclagemHelper.remotoEhMaisRecente(
                  usuarioRemoto.atualizadoEm,
                  contaLocal.atualizadoEm,
                )))) {
      final fotoPubLocal = await _transferencia.baixarImagemRemota(
        caminhoRemoto: usuarioRemoto.fotoPublica,
        ipServidor: ipServidor,
        portaServidor: portaServidor,
        cpf: usuarioRemoto.cpf,
      );
      if (fotoPubLocal.isNotEmpty && ImagemService.existe(fotoPubLocal)) {
        resultado = resultado.copyWith(fotoPublica: fotoPubLocal);
      }
    }

    if (resultado.fotoExibicao.isNotEmpty &&
        ImagemService.existe(resultado.fotoExibicao)) {
      ResolvedorFotoChat.instancia.registrarFoto(
        cpfParaRegistro,
        resultado.fotoExibicao,
      );
    } else {
      ResolvedorFotoChat.instancia.registrarFoto(cpfParaRegistro, '');
    }

    return resultado;
  }
}
