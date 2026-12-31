import 'dart:async';

import 'package:nous/src/core/services/preferencias_soberanas_service.dart';

/// Cache local-first de rascunhos por conversa de chat e por criação de publicação.
/// Garante que o usuário não perca o texto digitado ao sair e voltar para o chat
/// ou para a tela de criação de post.
class ChatRascunhosService {
  ChatRascunhosService._();

  static final Map<String, String> _cacheChat = {};
  static final Map<String, Timer> _timersDebounce = {};
  static String _cpfAtivo = '';

  static void definirCpfAtivo(String? cpf) {
    final norm = (cpf ?? '').replaceAll(RegExp(r'\D'), '');
    if (_cpfAtivo != norm) {
      limparCache();
      _cpfAtivo = norm;
    }
  }

  static void limparCache() {
    for (final t in _timersDebounce.values) {
      t.cancel();
    }
    _timersDebounce.clear();
    _cacheChat.clear();
  }

  static String _chaveChat(String conversaId) {
    final escopo = _cpfAtivo.length == 11 ? _cpfAtivo : 'visitante';
    return 'rascunho_chat_${escopo}_$conversaId';
  }

  static String obterChatSync(String conversaId) {
    if (conversaId.trim().isEmpty) return '';
    return _cacheChat[conversaId] ?? '';
  }

  static Future<String> carregarChat(String conversaId) async {
    final id = conversaId.trim();
    if (id.isEmpty) return '';
    if (_cacheChat.containsKey(id)) return _cacheChat[id] ?? '';
    final salvo =
        (await PreferenciasSoberanasService.obterTexto(_chaveChat(id))) ?? '';
    _cacheChat[id] = salvo;
    return salvo;
  }

  static void salvarChatComDebounce(String conversaId, String texto) {
    final id = conversaId.trim();
    if (id.isEmpty) return;
    if (texto.trim().isEmpty) {
      _cacheChat.remove(id);
    } else {
      _cacheChat[id] = texto;
    }
    _timersDebounce[id]?.cancel();
    _timersDebounce[id] = Timer(const Duration(milliseconds: 350), () {
      final valor = _cacheChat[id] ?? '';
      unawaited(
        PreferenciasSoberanasService.salvarTexto(
          _chaveChat(id),
          valor,
          notificarRede: false,
        ),
      );
    });
  }

  static Future<void> limparChat(String conversaId) async {
    final id = conversaId.trim();
    if (id.isEmpty) return;
    _timersDebounce[id]?.cancel();
    _timersDebounce.remove(id);
    _cacheChat.remove(id);
    await PreferenciasSoberanasService.salvarTexto(
      _chaveChat(id),
      '',
      notificarRede: false,
    );
  }
}
