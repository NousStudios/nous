import 'package:flutter/foundation.dart';
import 'package:nous/src/features/autogestao/models/pasta_social.dart';
import 'package:nous/src/features/autogestao/services/pastas_sociais_service.dart';
import 'package:nous/src/features/busca/models/projeto_comunitario.dart';
import 'package:nous/src/features/busca/services/projetos_comunitarios_service.dart';

/// Controller soberano do módulo de Governança, Gestão Social e Autogestão.
class GovernancaController extends ChangeNotifier {
  List<PastaSocial> _pastas = [];
  List<ProjetoComunitario> _projetos = [];
  bool _carregando = true;
  String _termoBuscaPastas = '';
  bool _disposed = false;

  GovernancaController() {
    PastasSociaisService.versaoAtualizacao.addListener(_recarregarSilencioso);
    ProjetosComunitariosService.versaoAtualizacao.addListener(
      _recarregarSilencioso,
    );
    carregar();
  }

  List<PastaSocial> get pastas => _pastas;
  List<ProjetoComunitario> get projetos => _projetos;
  bool get carregando => _carregando;
  String get termoBuscaPastas => _termoBuscaPastas;

  double get saldoTotalPastas =>
      _pastas.fold<double>(0.0, (acc, p) => acc + p.saldoPublico);

  void definirBuscaPastas(String termo) {
    _termoBuscaPastas = termo.trim().toLowerCase();
    _notificarSeguro();
  }

  List<PastaSocial> get pastasDisponiveisFiltradas {
    if (_termoBuscaPastas.isEmpty) return _pastas;
    return _pastas.where((p) {
      return p.nome.toLowerCase().contains(_termoBuscaPastas) ||
          p.nivel.rotulo.toLowerCase().contains(_termoBuscaPastas) ||
          p.descricao.toLowerCase().contains(_termoBuscaPastas);
    }).toList();
  }

  List<PastaSocial> pastasQueParticipo(String cpfUsuario) {
    final limpo = _limparCpf(cpfUsuario);
    if (limpo.isEmpty) {
      return _pastas
          .where((p) => p.id == PastasSociaisService.idPastaNous)
          .toList();
    }
    return _pastas
        .where(
          (p) =>
              p.id == PastasSociaisService.idPastaNous || p.contemMembro(limpo),
        )
        .toList();
  }

  List<ProjetoComunitario> projetosInteragidos(String cpfUsuario) {
    final limpo = _limparCpf(cpfUsuario);
    if (limpo.isEmpty) return const [];
    return _projetos.where((p) => p.usuarioInteragiu(limpo)).toList();
  }

  List<ProjetoComunitario> meusProjetos(String cpfUsuario) {
    final limpo = _limparCpf(cpfUsuario);
    if (limpo.isEmpty) return const [];
    return _projetos
        .where((p) => _limparCpf(p.criadorCpf) == limpo)
        .toList();
  }

  List<ProjetoComunitario> projetosDaPasta(String pastaId) {
    return _projetos.where((p) => p.pastaId == pastaId).toList();
  }

  List<ProjetoComunitario> projetosDaCategoriaServico(String tituloServico) {
    final alvo = tituloServico.trim().toLowerCase();
    return _projetos
        .where((p) => p.categoria.trim().toLowerCase() == alvo)
        .toList();
  }

  Future<void> carregar() async {
    _carregando = true;
    _notificarSeguro();
    try {
      final resultados = await Future.wait([
        PastasSociaisService.listarTodas(),
        ProjetosComunitariosService.listarTodos(),
      ]);
      _pastas = resultados[0] as List<PastaSocial>;
      _projetos = resultados[1] as List<ProjetoComunitario>;
    } finally {
      _carregando = false;
      _notificarSeguro();
    }
  }

  Future<void> _recarregarSilencioso() async {
    if (_disposed) return;
    final resultados = await Future.wait([
      PastasSociaisService.listarTodas(),
      ProjetosComunitariosService.listarTodos(),
    ]);
    _pastas = resultados[0] as List<PastaSocial>;
    _projetos = resultados[1] as List<ProjetoComunitario>;
    _notificarSeguro();
  }

  static String _limparCpf(String cpf) => cpf.replaceAll(RegExp(r'\D'), '');

  void _notificarSeguro() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    PastasSociaisService.versaoAtualizacao.removeListener(
      _recarregarSilencioso,
    );
    ProjetosComunitariosService.versaoAtualizacao.removeListener(
      _recarregarSilencioso,
    );
    super.dispose();
  }
}
