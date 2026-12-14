import 'package:nous/src/core/services/criptografia_service.dart';
import 'package:nous/src/core/utils/validadores_documentos_br.dart';
import 'package:nous/src/features/auth/services/contas_nous_service.dart';
import 'package:nous/src/features/autogestao/educacao/models/curso_autogerido.dart';
import 'package:nous/src/features/autogestao/saude/models/consulta_saude.dart';

/// Serviço de criptografia ponta a ponta (E2EE X25519 + AES-GCM 256-bit)
/// para prontuários médicos e pareceres individuais de notas.
///
/// Mantém retrocompatibilidade transparente quando uma das partes ainda não
/// sincronizou `chaveTrocaPublica`.
class SigiloE2eeService {
  SigiloE2eeService._();

  static Future<String> _obterChaveTrocaOutro(String outroCpf) async {
    final limpo = ValidadoresDocumentosBr.normalizarCpf(outroCpf);
    if (limpo.length != 11) return '';
    final conta = await ContasNousService.buscarPorCpf(limpo);
    return conta?.chaveTrocaPublica.trim() ?? '';
  }

  static Future<String> _cifrarCampo(
    String texto,
    String meuCpf,
    String chaveOutro,
  ) async {
    if (texto.isEmpty || CriptografiaService.ehTextoCifrado(texto)) {
      return texto;
    }
    return CriptografiaService.cifrarTextoPara(
      texto: texto,
      meuCpf: meuCpf,
      chavePublicaDestinatarioHex: chaveOutro,
    );
  }

  static Future<String> _decifrarCampo(
    String texto,
    String meuCpf,
    String chaveOutro,
  ) async {
    if (!CriptografiaService.ehTextoCifrado(texto)) return texto;
    return CriptografiaService.decifrarTextoDe(
      textoCifrado: texto,
      meuCpf: meuCpf,
      chavePublicaRemetenteHex: chaveOutro,
    );
  }

  /// Cifra os campos clínicos de uma consulta entre médico e paciente.
  static Future<DadosClinicosSigilosos> cifrarDadosClinicos(
    DadosClinicosSigilosos dados, {
    required String meuCpf,
    required String outroCpf,
  }) async {
    if (dados.estaVazio) return dados;
    final meuLimpo = ValidadoresDocumentosBr.normalizarCpf(meuCpf);
    if (meuLimpo.length != 11) return dados;
    final chaveOutro = await _obterChaveTrocaOutro(outroCpf);
    if (chaveOutro.isEmpty) return dados;

    await CriptografiaService.obterOuGerarChaveTroca(meuLimpo);
    return DadosClinicosSigilosos(
      motivoQueixa: await _cifrarCampo(dados.motivoQueixa, meuLimpo, chaveOutro),
      anamnese: await _cifrarCampo(dados.anamnese, meuLimpo, chaveOutro),
      diagnostico: await _cifrarCampo(dados.diagnostico, meuLimpo, chaveOutro),
      prescricaoReceita:
          await _cifrarCampo(dados.prescricaoReceita, meuLimpo, chaveOutro),
      encaminhamento:
          await _cifrarCampo(dados.encaminhamento, meuLimpo, chaveOutro),
      observacoesClinicas:
          await _cifrarCampo(dados.observacoesClinicas, meuLimpo, chaveOutro),
    );
  }

  /// Decifra os campos clínicos de uma consulta para o médico ou paciente.
  static Future<DadosClinicosSigilosos> decifrarDadosClinicos(
    DadosClinicosSigilosos dados, {
    required String meuCpf,
    required String outroCpf,
  }) async {
    final temCifrado = CriptografiaService.ehTextoCifrado(dados.motivoQueixa) ||
        CriptografiaService.ehTextoCifrado(dados.anamnese) ||
        CriptografiaService.ehTextoCifrado(dados.diagnostico) ||
        CriptografiaService.ehTextoCifrado(dados.prescricaoReceita) ||
        CriptografiaService.ehTextoCifrado(dados.encaminhamento) ||
        CriptografiaService.ehTextoCifrado(dados.observacoesClinicas);
    if (!temCifrado) return dados;

    final meuLimpo = ValidadoresDocumentosBr.normalizarCpf(meuCpf);
    if (meuLimpo.length != 11) return dados;
    final chaveOutro = await _obterChaveTrocaOutro(outroCpf);
    if (chaveOutro.isEmpty) return dados;

    return DadosClinicosSigilosos(
      motivoQueixa: await _decifrarCampo(dados.motivoQueixa, meuLimpo, chaveOutro),
      anamnese: await _decifrarCampo(dados.anamnese, meuLimpo, chaveOutro),
      diagnostico: await _decifrarCampo(dados.diagnostico, meuLimpo, chaveOutro),
      prescricaoReceita:
          await _decifrarCampo(dados.prescricaoReceita, meuLimpo, chaveOutro),
      encaminhamento:
          await _decifrarCampo(dados.encaminhamento, meuLimpo, chaveOutro),
      observacoesClinicas:
          await _decifrarCampo(dados.observacoesClinicas, meuLimpo, chaveOutro),
    );
  }

  /// Cifra o parecer privado de uma nota individual entre professor e aluno.
  static Future<String> cifrarParecerNota(
    String parecer, {
    required String meuCpf,
    required String outroCpf,
  }) async {
    if (parecer.isEmpty || CriptografiaService.ehTextoCifrado(parecer)) {
      return parecer;
    }
    final meuLimpo = ValidadoresDocumentosBr.normalizarCpf(meuCpf);
    if (meuLimpo.length != 11) return parecer;
    final chaveOutro = await _obterChaveTrocaOutro(outroCpf);
    if (chaveOutro.isEmpty) return parecer;

    await CriptografiaService.obterOuGerarChaveTroca(meuLimpo);
    return CriptografiaService.cifrarTextoPara(
      texto: parecer,
      meuCpf: meuLimpo,
      chavePublicaDestinatarioHex: chaveOutro,
    );
  }

  /// Decifra o parecer privado de uma nota individual.
  static Future<String> decifrarParecerNota(
    String parecer, {
    required String meuCpf,
    required String outroCpf,
  }) async {
    if (!CriptografiaService.ehTextoCifrado(parecer)) return parecer;
    final meuLimpo = ValidadoresDocumentosBr.normalizarCpf(meuCpf);
    if (meuLimpo.length != 11) return parecer;
    final chaveOutro = await _obterChaveTrocaOutro(outroCpf);
    if (chaveOutro.isEmpty) return parecer;

    return CriptografiaService.decifrarTextoDe(
      textoCifrado: parecer,
      meuCpf: meuLimpo,
      chavePublicaRemetenteHex: chaveOutro,
    );
  }

  /// Decifra uma lista de notas visíveis ao [visualizadorCpf] (professor ou aluno).
  static Future<List<NotaAvaliacaoAluno>> decifrarNotasParaVisualizador(
    List<NotaAvaliacaoAluno> notas, {
    required String professorCpf,
    required String visualizadorCpf,
  }) async {
    final visLimpo = ValidadoresDocumentosBr.normalizarCpf(visualizadorCpf);
    final profLimpo = ValidadoresDocumentosBr.normalizarCpf(professorCpf);
    if (notas.isEmpty || visLimpo.length != 11) return notas;

    final resultado = <NotaAvaliacaoAluno>[];
    for (final n in notas) {
      if (!CriptografiaService.ehTextoCifrado(n.parecerProfessor)) {
        resultado.add(n);
        continue;
      }
      final outroCpf = visLimpo == profLimpo ? n.alunoCpf : profLimpo;
      final parecerDecifrado = await decifrarParecerNota(
        n.parecerProfessor,
        meuCpf: visLimpo,
        outroCpf: outroCpf,
      );
      resultado.add(
        NotaAvaliacaoAluno(
          id: n.id,
          alunoCpf: n.alunoCpf,
          alunoNome: n.alunoNome,
          tituloAtividade: n.tituloAtividade,
          nota: n.nota,
          notaMaxima: n.notaMaxima,
          parecerProfessor: parecerDecifrado,
          dataRegistro: n.dataRegistro,
        ),
      );
    }
    return resultado;
  }
}
