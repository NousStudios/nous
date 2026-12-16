import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Serviço soberano de log rotativo local (sem telemetria externa).
/// Mantém até [maxLinhas] registros recentes em disco para diagnóstico em campo.
class LogDiagnosticoService {
  LogDiagnosticoService._();

  static const int maxLinhas = 500;
  static Future<void> _filaEscrita = Future<void>.value();

  static Future<File?> _obterArquivoLog({Directory? diretorioBase}) async {
    try {
      final base = diretorioBase ?? await getApplicationSupportDirectory();
      final pasta = Directory(p.join(base.path, 'logs'));
      if (!pasta.existsSync()) {
        await pasta.create(recursive: true);
      }
      return File(p.join(pasta.path, 'diagnostico_nous.log'));
    } catch (_) {
      return null;
    }
  }

  /// Registra uma linha de erro/diagnóstico com timestamp UTC e rotação automática.
  static Future<void> registrar(
    String origem,
    String mensagem, {
    Directory? diretorioBase,
  }) {
    final linha =
        '[${DateTime.now().toUtc().toIso8601String()}] [$origem] ${mensagem.replaceAll('\n', ' ').trim()}';
    debugPrint(linha);
    _filaEscrita = _filaEscrita.then((_) async {
      try {
        final arquivo = await _obterArquivoLog(diretorioBase: diretorioBase);
        if (arquivo == null) return;
        final existentes = arquivo.existsSync()
            ? await arquivo.readAsLines()
            : <String>[];
        existentes.add(linha);
        final recortadas = existentes.length > maxLinhas
            ? existentes.sublist(existentes.length - maxLinhas)
            : existentes;
        await arquivo.writeAsString('${recortadas.join('\n')}\n');
      } catch (_) {}
    });
    return _filaEscrita;
  }

  /// Lê as últimas [limite] linhas do log local para suporte/exportação.
  static Future<List<String>> lerUltimasLinhas({
    int limite = 100,
    Directory? diretorioBase,
  }) async {
    try {
      await _filaEscrita;
      final arquivo = await _obterArquivoLog(diretorioBase: diretorioBase);
      if (arquivo == null || !arquivo.existsSync()) return const [];
      final linhas = await arquivo.readAsLines();
      if (linhas.length <= limite) return linhas;
      return linhas.sublist(linhas.length - limite);
    } catch (_) {
      return const [];
    }
  }
}
