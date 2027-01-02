import 'package:nous/src/core/services/criptografia_service.dart';
import 'package:nous/src/core/utils/validadores_documentos_br.dart';
import 'package:nous/src/features/auth/services/contas_nous_service.dart';
import 'package:nous/src/features/autogestao/educacao/models/curso_autogerido.dart';
import 'package:nous/src/features/autogestao/saude/models/consulta_saude.dart';
import 'package:nous/src/features/pdv/services/rede_local/cliente_rede_local.dart';

/// Exceção explícita lançada quando a criptografia ponta a ponta (fail-closed)
/// não pode ser concluída para proteger prontuários médicos ou notas individuais.
class SigiloE2eeException implements Exception {
  final String mensagem;
  const SigiloE2eeException(this.mensagem);

  @override
  String toString() => mensagem;
}

/// Serviço de criptografia ponta a ponta (E2EE X25519 + AES-GCM 256-bit)
/// estritamente fail-closed para prontuários médicos e pareceres individuais de notas.
class SigiloE2eeService {
  SigiloE2eeService._();

  static const String textoChaveIndisponivel =
      '[Dados protegidos — chave de sigilo indisponível neste dispositivo]';

  /// Indica se um texto retornado pela camada de decifragem ainda está cifrado
  /// ou substituído pelo marcador de chave indisponível.
  static bool ehValorProtegidoNaoDecifrado(String texto) {
    return CriptografiaService.ehTextoCifrado(texto) ||
        texto == textoChaveIndisponivel ||
        texto == '[Mensagem Cifrada Protegida]';
  }

  static Future<String> _obterChaveTrocaOutro(
    String outroCpf, {
    Map<String, Future<String>>? memoLote,
  }) {
    final limpo = ValidadoresDocumentosBr.normalizarCpf(outroCpf);
    if (limpo.length != 11) return Future.value('');
    if (memoLote != null) {
      return memoLote.putIfAbsent(limpo, () => _buscarChaveTrocaOutroSemCache(limpo));
    }
    return _buscarChaveTrocaOutroSemCache(limpo);
  }

  static Future<String> _buscarChaveTrocaOutroSemCache(String limpo) async {
    var conta = await ContasNousService.buscarPorCpf(limpo);
    var chave = conta?.chaveTrocaPublica.trim() ?? '';
    if (chave.isEmpty && ClienteRedeLocal().conectado) {
      try {
        final remota = await ClienteRedeLocal().buscarUsuarioRemoto(limpo);
        if (remota != null && remota.chaveTrocaPublica.trim().isNotEmpty) {
          await ContasNousService.salvar(remota);
          chave = remota.chaveTrocaPublica.trim();
        }
      } catch (_) {}
    }
    return chave;
  }

  /// Permite que serviços em lote compartilhem o cache de chaves públicas X25519
  /// durante a decifragem de múltiplos registros (evita HTTP sequencial repetido).
  static Future<String> obterChaveTrocaPublicaMemoizada(
    String outroCpf, {
    required Map<String, Future<String>> memoLote,
  }) =>
      _obterChaveTrocaOutro(outroCpf, memoLote: memoLote);

  static Future<String> _cifrarCampoEstrito(
    String texto,
    String meuCpf,
    String chaveOutro,
    String rotulo,
  ) async {
    if (texto.isEmpty || CriptografiaService.ehTextoCifrado(texto)) {
      return texto;
    }
    final cifrado = await CriptografiaService.cifrarTextoParaEstrito(
      texto: texto,
      meuCpf: meuCpf,
      chavePublicaDestinatarioHex: chaveOutro,
    );
    if (cifrado == null || cifrado.isEmpty) {
      throw SigiloE2eeException(
        'Não foi possível cifrar "$rotulo" com sigilo ponta a ponta.',
      );
    }
    return cifrado;
  }

  static Future<String> _decifrarCampo(
    String texto,
    String meuCpf,
    String chaveOutro,
  ) async {
    if (!CriptografiaService.ehTextoCifrado(texto)) return texto;
    if (meuCpf.length != 11 || chaveOutro.isEmpty) {
      return textoChaveIndisponivel;
    }
    final dec = await CriptografiaService.decifrarTextoDe(
      textoCifrado: texto,
      meuCpf: meuCpf,
      chavePublicaRemetenteHex: chaveOutro,
    );
    if (CriptografiaService.ehTextoCifrado(dec) ||
        dec == '[Mensagem Cifrada Protegida]') {
      return textoChaveIndisponivel;
    }
    return dec;
  }

  /// Cifra (fail-closed) os campos clínicos de uma consulta entre médico e paciente.
  /// Nunca devolve texto claro quando falta CPF válido ou chave pública da outra parte.
  static Future<DadosClinicosSigilosos> cifrarDadosClinicos(
    DadosClinicosSigilosos dados, {
    required String meuCpf,
    required String outroCpf,
  }) async {
    if (dados.estaVazio) return dados;
    final meuLimpo = ValidadoresDocumentosBr.normalizarCpf(meuCpf);
    if (meuLimpo.length != 11) {
      throw const SigiloE2eeException(
        'CPF inválido para proteger o prontuário com sigilo ponta a ponta.',
      );
    }
    final chaveOutro = await _obterChaveTrocaOutro(outroCpf);
    if (chaveOutro.isEmpty) {
      throw const SigiloE2eeException(
        'A chave de sigilo do outro participante ainda não foi sincronizada neste dispositivo. Conecte-se à rede local ou peça para o usuário abrir o app.',
      );
    }

    await CriptografiaService.obterOuGerarChaveTroca(meuLimpo);
    return DadosClinicosSigilosos(
      motivoQueixa: await _cifrarCampoEstrito(
        dados.motivoQueixa,
        meuLimpo,
        chaveOutro,
        'motivo da consulta',
      ),
      anamnese: await _cifrarCampoEstrito(
        dados.anamnese,
        meuLimpo,
        chaveOutro,
        'anamnese',
      ),
      diagnostico: await _cifrarCampoEstrito(
        dados.diagnostico,
        meuLimpo,
        chaveOutro,
        'diagnóstico',
      ),
      prescricaoReceita: await _cifrarCampoEstrito(
        dados.prescricaoReceita,
        meuLimpo,
        chaveOutro,
        'prescrição',
      ),
      encaminhamento: await _cifrarCampoEstrito(
        dados.encaminhamento,
        meuLimpo,
        chaveOutro,
        'encaminhamento',
      ),
      observacoesClinicas: await _cifrarCampoEstrito(
        dados.observacoesClinicas,
        meuLimpo,
        chaveOutro,
        'observações clínicas',
      ),
    );
  }

  /// Decifra os campos clínicos de uma consulta para o médico ou paciente.
  /// Nunca devolve ciphertext bruto (`e2ee:v1:...`) para a interface.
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
    final chaveOutro =
        meuLimpo.length == 11 ? await _obterChaveTrocaOutro(outroCpf) : '';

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

  /// Cifra (fail-closed) o parecer privado de uma nota individual entre professor e aluno.
  static Future<String> cifrarParecerNota(
    String parecer, {
    required String meuCpf,
    required String outroCpf,
  }) async {
    if (parecer.isEmpty || CriptografiaService.ehTextoCifrado(parecer)) {
      return parecer;
    }
    final meuLimpo = ValidadoresDocumentosBr.normalizarCpf(meuCpf);
    if (meuLimpo.length != 11) {
      throw const SigiloE2eeException(
        'CPF inválido para proteger o parecer com sigilo ponta a ponta.',
      );
    }
    final chaveOutro = await _obterChaveTrocaOutro(outroCpf);
    if (chaveOutro.isEmpty) {
      throw const SigiloE2eeException(
        'A chave de sigilo do aluno ainda não foi sincronizada neste dispositivo. Conecte-se à rede local ou peça para o aluno abrir o app.',
      );
    }

    await CriptografiaService.obterOuGerarChaveTroca(meuLimpo);
    return _cifrarCampoEstrito(
      parecer,
      meuLimpo,
      chaveOutro,
      'parecer da nota',
    );
  }

  /// Decifra o parecer privado de uma nota individual sem expor ciphertext bruto.
  static Future<String> decifrarParecerNota(
    String parecer, {
    required String meuCpf,
    required String outroCpf,
  }) async {
    if (!CriptografiaService.ehTextoCifrado(parecer)) return parecer;
    final meuLimpo = ValidadoresDocumentosBr.normalizarCpf(meuCpf);
    final chaveOutro =
        meuLimpo.length == 11 ? await _obterChaveTrocaOutro(outroCpf) : '';
    return _decifrarCampo(parecer, meuLimpo, chaveOutro);
  }

  /// Decifra uma lista de notas visíveis ao [visualizadorCpf] (professor ou aluno).
  static Future<List<NotaAvaliacaoAluno>> decifrarNotasParaVisualizador(
    List<NotaAvaliacaoAluno> notas, {
    required String professorCpf,
    required String visualizadorCpf,
  }) async {
    final visLimpo = ValidadoresDocumentosBr.normalizarCpf(visualizadorCpf);
    final profLimpo = ValidadoresDocumentosBr.normalizarCpf(professorCpf);
    if (notas.isEmpty) return notas;
    if (visLimpo.length != 11) return const [];

    final resultado = <NotaAvaliacaoAluno>[];
    final memoChaves = <String, Future<String>>{};
    for (final n in notas) {
      if (!CriptografiaService.ehTextoCifrado(n.parecerProfessor)) {
        resultado.add(n);
        continue;
      }
      final outroCpf = visLimpo == profLimpo ? n.alunoCpf : profLimpo;
      await _obterChaveTrocaOutro(outroCpf, memoLote: memoChaves);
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
