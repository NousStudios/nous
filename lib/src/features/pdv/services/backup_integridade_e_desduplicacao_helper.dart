import 'dart:convert';

import 'package:nous/src/core/services/cripto_service.dart';
import 'package:nous/src/core/services/criptografia_service.dart';
import 'package:nous/src/features/auth/services/contas_nous_service.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/services/backup_merge_helper.dart';

/// Funções de integridade criptográfica (SHA-256 + Ed25519) e desduplicação
/// de lojas utilizadas por [BackupService].
class BackupIntegridadeEDesduplicacaoHelper {
  BackupIntegridadeEDesduplicacaoHelper._();

  /// Calcula o checksum SHA-256 canônico do conteúdo do backup, ignorando os campos de lacre/assinatura.
  static String calcularIntegridadeSha256(Map<String, dynamic> dados) {
    final copia = Map<String, dynamic>.from(dados)
      ..remove('integridadeSha256')
      ..remove('assinanteCpfBackup')
      ..remove('assinanteChavePubBackup')
      ..remove('assinaturaBackupEd25519');
    return CriptoService.sha256(jsonEncode(copia));
  }

  /// Verifica se o checksum SHA-256 presente no backup confere com o conteúdo.
  /// Backups legados sem o campo `integridadeSha256` retornam `true`.
  static bool verificarIntegridadeBackup(Map<String, dynamic> dados) {
    final hashInformado = (dados['integridadeSha256'] as String? ?? '').trim();
    if (hashInformado.isEmpty) return true;
    return hashInformado == calcularIntegridadeSha256(dados);
  }

  /// Verifica tanto o SHA-256 quanto eventual assinatura Ed25519 do backup.
  static Future<bool> verificarIntegridadeCompletaBackup(
    Map<String, dynamic> dados,
  ) async {
    if (!verificarIntegridadeBackup(dados)) return false;
    final sig = (dados['assinaturaBackupEd25519'] as String? ?? '').trim();
    final pub = (dados['assinanteChavePubBackup'] as String? ?? '').trim();
    final cpfAssinante = (dados['assinanteCpfBackup'] as String? ?? '')
        .replaceAll(RegExp(r'\D'), '');
    final sha = (dados['integridadeSha256'] as String? ?? '').trim();
    if (sig.isEmpty && pub.isEmpty) return true;
    if (sig.isEmpty || pub.isEmpty || sha.isEmpty) return false;
    if (cpfAssinante.length == 11) {
      final contaLocal = await ContasNousService.buscarPorCpf(cpfAssinante);
      final pubLocal = contaLocal?.chavePublica.trim() ?? '';
      if (pubLocal.isNotEmpty && pubLocal != pub) {
        return false;
      }
    }
    return CriptografiaService.verificarAssinatura(
      mensagem: sha,
      assinaturaHex: sig,
      chavePublicaHex: pub,
    );
  }

  static bool mesmoDocumento(String? docA, String? docB) {
    if (docA == null || docB == null) return false;
    final dA = docA.replaceAll(RegExp(r'\D'), '');
    final dB = docB.replaceAll(RegExp(r'\D'), '');
    return dA.isNotEmpty && dB.isNotEmpty && dA == dB;
  }

  static bool _ehDocumentoPlaceholder(String? doc) {
    if (doc == null) return true;
    final digitos = doc.replaceAll(RegExp(r'\D'), '');
    if (digitos.isEmpty) return true;
    if (digitos == '00000000000100' || digitos == '00000000000000') {
      return true;
    }
    final primeiro = digitos[0];
    return digitos.split('').every((c) => c == primeiro);
  }

  static bool ehMesmaLojaParaDesduplicar(Loja a, Loja b) {
    if (a.id == b.id) return true;
    if (!mesmoDocumento(a.cnpj, b.cnpj) || _ehDocumentoPlaceholder(a.cnpj)) {
      return false;
    }
    final nomeA = a.nome.trim().toLowerCase();
    final nomeB = b.nome.trim().toLowerCase();
    return nomeA.isNotEmpty && nomeA == nomeB;
  }

  static List<Loja> desduplicarLojas(List<Loja> lista) {
    if (lista.length <= 1) return lista;

    final resultado = <Loja>[];
    final processadas = <int>{};

    for (int i = 0; i < lista.length; i++) {
      if (processadas.contains(i)) continue;
      Loja base = lista[i];

      for (int j = i + 1; j < lista.length; j++) {
        if (processadas.contains(j)) continue;
        final comparada = lista[j];

        if (ehMesmaLojaParaDesduplicar(base, comparada)) {
          processadas.add(j);
          final baseEhRestaurante =
              base.categorias.toLowerCase().contains('restaurante');
          final compEhRestaurante =
              comparada.categorias.toLowerCase().contains('restaurante');

          if (!baseEhRestaurante && compEhRestaurante) {
            base = BackupMergeHelper.mesclarLojas(
              existente: comparada,
              importada: base,
            );
          } else {
            base = BackupMergeHelper.mesclarLojas(
              existente: base,
              importada: comparada,
            );
          }
        }
      }
      processadas.add(i);
      resultado.add(base);
    }

    return resultado;
  }
}
