import 'package:nous/src/core/services/preferencias_soberanas_service.dart';
import 'package:nous/src/core/services/relogio_rede_service.dart';
import 'package:nous/src/features/auth/models/usuario_nous.dart';
import 'package:nous/src/features/auth/services/contas_nous_service.dart';
import 'package:nous/src/features/auth/services/cpf_validator.dart';

/// Helper responsável pela gestão de e-mails vinculados à conta Nous.
class AuthEmailsHelper {
  AuthEmailsHelper._();

  static String _chaveEmailsVerificados(String cpf) =>
      'emails_verificados_${CpfValidator.onlyDigits(cpf)}';

  static Future<void> _persistirEmailsVerificadosSoberanos(
    String cpf,
    List<String> emailsVerificados,
  ) async {
    final cpfLimpo = CpfValidator.onlyDigits(cpf);
    if (cpfLimpo.isEmpty) return;
    final norm = emailsVerificados
        .map((e) => e.trim().toLowerCase())
        .where((e) => e.isNotEmpty)
        .toSet()
        .toList();
    await PreferenciasSoberanasService.salvarLista(
      _chaveEmailsVerificados(cpfLimpo),
      norm,
    );
  }

  /// Reconcilia `emailsVerificados` da conta com o registro soberano salvo por CPF,
  /// evitando perda de verificação após atualizações ou sincronizações antigas.
  static Future<UsuarioNous> reconciliarEmailsVerificados(
    UsuarioNous conta,
  ) async {
    final cpfLimpo = CpfValidator.onlyDigits(conta.cpf);
    if (cpfLimpo.isEmpty) return conta;
    final salvos = await PreferenciasSoberanasService.obterLista(
      _chaveEmailsVerificados(cpfLimpo),
    );
    if (salvos.isEmpty) {
      if (conta.emailsVerificados.isNotEmpty) {
        await _persistirEmailsVerificadosSoberanos(
          cpfLimpo,
          conta.emailsVerificados,
        );
      }
      return conta;
    }
    final emailsConta =
        conta.emails.map((e) => e.trim().toLowerCase()).toSet();
    final atuais =
        conta.emailsVerificados.map((e) => e.trim().toLowerCase()).toSet();
    final mesclados = <String>{
      ...atuais,
      for (final s in salvos)
        if (emailsConta.contains(s.trim().toLowerCase()))
          s.trim().toLowerCase(),
    };
    if (mesclados.length == atuais.length && mesclados.containsAll(atuais)) {
      return conta;
    }
    final atualizado = conta.copyWith(emailsVerificados: mesclados.toList());
    await ContasNousService.salvar(atualizado);
    return atualizado;
  }

  static Future<({String? erro, UsuarioNous? contaAtualizada})> adicionarEmail({
    required UsuarioNous conta,
    required String email,
    bool verificadoGoogle = false,
    required void Function(UsuarioNous) propagarUsuarioAtualizado,
  }) async {
    final emailLimpo = email.trim().toLowerCase();
    if (emailLimpo.isEmpty || !emailLimpo.contains('@')) {
      return (erro: 'Informe um e-mail válido.', contaAtualizada: null);
    }

    final jaExisteNaConta = conta.emails.any(
      (e) => e.trim().toLowerCase() == emailLimpo,
    );
    if (jaExisteNaConta && !verificadoGoogle) {
      return (
        erro: 'Este e-mail já está nesta conta.',
        contaAtualizada: null,
      );
    }

    final donoAtual = await ContasNousService.buscarCpfDoEmail(emailLimpo);
    if (donoAtual != null && donoAtual != conta.cpf) {
      return (
        erro: 'Este e-mail já está associado a outro CPF.',
        contaAtualizada: null,
      );
    }

    final novosEmails = jaExisteNaConta
        ? conta.emails
        : [...conta.emails, emailLimpo];
    final novosVerificados =
        verificadoGoogle && !conta.emailEstaVerificado(emailLimpo)
            ? [...conta.emailsVerificados, emailLimpo]
            : conta.emailsVerificados;

    final atualizado = conta.copyWith(
      emails: novosEmails,
      emailsVerificados: novosVerificados,
      atualizadoEm: RelogioRedeService.agora().toIso8601String(),
    );
    await ContasNousService.salvar(atualizado);
    if (verificadoGoogle) {
      await _persistirEmailsVerificadosSoberanos(
        conta.cpf,
        atualizado.emailsVerificados,
      );
    }
    propagarUsuarioAtualizado(atualizado);
    return (erro: null, contaAtualizada: atualizado);
  }

  static Future<UsuarioNous?> marcarEmailComoVerificadoGoogle({
    required UsuarioNous conta,
    required String email,
    required void Function(UsuarioNous) propagarUsuarioAtualizado,
  }) async {
    final emailLimpo = email.trim().toLowerCase();
    if (emailLimpo.isEmpty || conta.emailEstaVerificado(emailLimpo)) {
      return null;
    }

    final novosEmails =
        conta.emails.any((e) => e.trim().toLowerCase() == emailLimpo)
            ? conta.emails
            : [...conta.emails, emailLimpo];
    final atualizado = conta.copyWith(
      emails: novosEmails,
      emailsVerificados: [...conta.emailsVerificados, emailLimpo],
      atualizadoEm: RelogioRedeService.agora().toIso8601String(),
    );
    await ContasNousService.salvar(atualizado);
    await _persistirEmailsVerificadosSoberanos(
      conta.cpf,
      atualizado.emailsVerificados,
    );
    propagarUsuarioAtualizado(atualizado);
    return atualizado;
  }

  static Future<
      ({String? erro, UsuarioNous contaAtualizada, String? novoEmailAtivo})>
      removerEmail({
    required UsuarioNous conta,
    required String email,
    required String? emailAtivoAtual,
    bool exigirMinimoUm = false,
    required void Function(UsuarioNous) propagarUsuarioAtualizado,
  }) async {
    if (exigirMinimoUm && conta.emails.length <= 1) {
      return (
        erro: 'É obrigatório manter pelo menos 1 e-mail associado ao CPF.',
        contaAtualizada: conta,
        novoEmailAtivo: emailAtivoAtual,
      );
    }
    final emailLimpo = email.trim().toLowerCase();
    final novosEmails = conta.emails
        .where((e) => e.trim().toLowerCase() != emailLimpo)
        .toList();
    if (exigirMinimoUm && novosEmails.isEmpty) {
      return (
        erro: 'É obrigatório manter pelo menos 1 e-mail associado ao CPF.',
        contaAtualizada: conta,
        novoEmailAtivo: emailAtivoAtual,
      );
    }
    final novosVerificados = conta.emailsVerificados
        .where((e) => e.trim().toLowerCase() != emailLimpo)
        .toList();
    final atualizado = conta.copyWith(
      emails: novosEmails,
      emailsVerificados: novosVerificados,
      atualizadoEm: RelogioRedeService.agora().toIso8601String(),
    );
    await ContasNousService.salvar(
      atualizado,
      permitirRemoverEmailsVerificados: true,
    );
    await _persistirEmailsVerificadosSoberanos(
      conta.cpf,
      atualizado.emailsVerificados,
    );

    final proximoAtivo = emailAtivoAtual?.trim().toLowerCase() == emailLimpo
        ? (novosEmails.isEmpty ? null : novosEmails.first)
        : emailAtivoAtual;

    propagarUsuarioAtualizado(atualizado);
    return (
      erro: null,
      contaAtualizada: atualizado,
      novoEmailAtivo: proximoAtivo,
    );
  }
}
