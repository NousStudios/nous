import 'package:nous/src/core/services/cripto_service.dart';
import 'package:nous/src/core/services/gerador_id.dart';

enum TipoAcao {
  dadosLojaAtualizados,
  novaVenda,
  pedidoAceito,
  pedidoRecusado,
  pedidoConcluido,
  pedidoCancelado,
  pedidoExcluido,
  comentarioSalvo,
  clienteCriado,
  clienteAtualizado,
  clienteExcluido,
  itemCriado,
  itemAtualizado,
  itemExcluido,
  categoriaCriada,
  categoriaAtualizada,
  categoriaExcluida,
  grupoCriado,
  grupoAtualizado,
  grupoExcluido,
  lojaExcluida,
  membroAdicionado,
  membroRemovido,
  papelAlterado,
  conviteEnviado,
  pagamentoPrazoRecebido,
  itemVinculadoCategoria,
  itemDesvinculadoCategoria,
  itemVinculadoGrupo,
  itemDesvinculadoGrupo,
  movimentoEstoqueRegistrado,
  movimentoEstoqueRemovido,
  pagamentoFuncionarioRegistrado,
  pagamentoFuncionarioRemovido,
  mesaCriada,
  mesaExcluida,
  mesaAberta,
  itemAdicionadoMesa,
  itemRemovidoMesa,
  mesaFechada,
  mesaLiberada,
  mesaTransferida,
  caixaAberto,
  caixaFechado,
  sangriaRegistrada,
  suprimentoRegistrado,
  turnoCaixaExcluido,
  transacoesResetadas,
}

class RegistroAcao {
  final String id;
  final DateTime dataHora;
  final TipoAcao tipo;
  final String descricao;
  final String cpfAutor;
  final String nomeAutor;
  final String emailAutor;
  final String hashAnterior;
  final String hash;

  const RegistroAcao({
    required this.id,
    required this.dataHora,
    required this.tipo,
    required this.descricao,
    required this.cpfAutor,
    required this.nomeAutor,
    required this.emailAutor,
    this.hashAnterior = '',
    this.hash = '',
  });

  /// Gera o hash criptográfico (SHA-256) encadeado com o hash anterior
  String calcularHash([String? hashPrev]) {
    final prev = hashPrev ?? hashAnterior;
    final payload = '$id|${dataHora.toIso8601String()}|${tipo.name}|$descricao|$cpfAutor|$prev';
    return CriptoService.sha256(payload);
  }

  /// Cria uma [RegistroAcao] com ID único e hash SHA-256 já encadeado.
  factory RegistroAcao.criarEncadeada({
    String? id,
    DateTime? dataHora,
    required TipoAcao tipo,
    required String descricao,
    required String cpfAutor,
    required String nomeAutor,
    required String emailAutor,
    String hashAnterior = '',
    List<RegistroAcao>? acoesExistentes,
  }) {
    final prev = hashAnterior.isNotEmpty
        ? hashAnterior
        : (acoesExistentes != null && acoesExistentes.isNotEmpty
            ? acoesExistentes.first.hash
            : '');
    final base = RegistroAcao(
      id: (id != null && id.isNotEmpty) ? id : gerarIdUnico(),
      dataHora: dataHora ?? DateTime.now(),
      tipo: tipo,
      descricao: descricao,
      cpfAutor: cpfAutor,
      nomeAutor: nomeAutor,
      emailAutor: emailAutor,
      hashAnterior: prev,
    );
    return base.copyWith(hash: base.calcularHash(prev));
  }

  /// Retorna uma cópia com [hashAnterior] e [hash] SHA-256 calculados caso ainda não possua hash.
  RegistroAcao encadearCom(String hashPrev) {
    if (hash.isNotEmpty) return this;
    final base = copyWith(hashAnterior: hashPrev);
    return base.copyWith(hash: base.calcularHash(hashPrev));
  }

  RegistroAcao copyWith({
    String? id,
    DateTime? dataHora,
    TipoAcao? tipo,
    String? descricao,
    String? cpfAutor,
    String? nomeAutor,
    String? emailAutor,
    String? hashAnterior,
    String? hash,
  }) {
    return RegistroAcao(
      id: id ?? this.id,
      dataHora: dataHora ?? this.dataHora,
      tipo: tipo ?? this.tipo,
      descricao: descricao ?? this.descricao,
      cpfAutor: cpfAutor ?? this.cpfAutor,
      nomeAutor: nomeAutor ?? this.nomeAutor,
      emailAutor: emailAutor ?? this.emailAutor,
      hashAnterior: hashAnterior ?? this.hashAnterior,
      hash: hash ?? this.hash,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'dataHora': dataHora.toIso8601String(),
      'tipo': tipo.name,
      'descricao': descricao,
      'cpfAutor': cpfAutor,
      'nomeAutor': nomeAutor,
      'emailAutor': emailAutor,
      'hashAnterior': hashAnterior,
      'hash': hash,
    };
  }

  factory RegistroAcao.fromJson(Map<String, dynamic> json) {
    final tipoTexto = json['tipo'] as String? ?? '';
    final tipo = TipoAcao.values
        .where((t) => t.name == tipoTexto)
        .cast<TipoAcao?>()
        .firstWhere((t) => t != null, orElse: () => TipoAcao.dadosLojaAtualizados)!;
    return RegistroAcao(
      id: json['id'] as String? ?? '',
      dataHora: DateTime.tryParse(json['dataHora'] as String? ?? '') ?? DateTime.now(),
      tipo: tipo,
      descricao: json['descricao'] as String? ?? '',
      cpfAutor: json['cpfAutor'] as String? ?? '',
      nomeAutor: json['nomeAutor'] as String? ?? '',
      emailAutor: json['emailAutor'] as String? ?? '',
      hashAnterior: json['hashAnterior'] as String? ?? '',
      hash: json['hash'] as String? ?? '',
    );
  }

  /// Verifica a integridade da cadeia SHA-256 em [acoes], detectando
  /// adulterações de hash e eventuais bifurcações geradas em modo offline.
  static ResultadoIntegridadeAcoes verificarIntegridadeCadeia(
    List<RegistroAcao> acoes, {
    bool janelaParcial = false,
  }) {
    final encadeadas = acoes.where((a) => a.hash.isNotEmpty).toList()
      ..sort((a, b) => a.dataHora.compareTo(b.dataHora));
    final adulteradas = <String>[];
    final hashesPresentes = encadeadas.map((a) => a.hash).toSet();
    final vistosPorHashAnterior = <String, String>{};
    var bifurcacoes = 0;
    var elosFaltantes = 0;

    for (var i = 0; i < encadeadas.length; i++) {
      final acao = encadeadas[i];
      if (acao.hash != acao.calcularHash(acao.hashAnterior)) {
        adulteradas.add(acao.id);
      }
      if (acao.hashAnterior.isNotEmpty) {
        if (!janelaParcial &&
            i > 0 &&
            !hashesPresentes.contains(acao.hashAnterior)) {
          elosFaltantes++;
        }
        final primeiroId = vistosPorHashAnterior[acao.hashAnterior];
        if (primeiroId != null && primeiroId != acao.id) {
          bifurcacoes++;
        } else {
          vistosPorHashAnterior[acao.hashAnterior] = acao.id;
        }
      }
    }

    return ResultadoIntegridadeAcoes(
      totalVerificadas: encadeadas.length,
      acoesAdulteradas: adulteradas,
      bifurcacoesOffline: bifurcacoes,
      elosFaltantes: elosFaltantes,
    );
  }
}

/// Resultado da verificação criptográfica da cadeia de auditoria ([RegistroAcao]).
class ResultadoIntegridadeAcoes {
  final int totalVerificadas;
  final List<String> acoesAdulteradas;
  final int bifurcacoesOffline;
  final int elosFaltantes;

  const ResultadoIntegridadeAcoes({
    required this.totalVerificadas,
    required this.acoesAdulteradas,
    required this.bifurcacoesOffline,
    this.elosFaltantes = 0,
  });

  bool get integro => acoesAdulteradas.isEmpty && elosFaltantes == 0;
}