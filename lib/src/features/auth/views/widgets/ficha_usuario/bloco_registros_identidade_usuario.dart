import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/auth/models/registro_identidade.dart';
import 'package:nous/src/features/auth/models/usuario_nous.dart';
import 'package:nous/src/features/auth/services/registros_identidade_service.dart';
import 'package:nous/src/features/auth/views/widgets/ficha_usuario/adicionar_registro_identidade_dialog.dart';
import 'package:nous/src/features/pdv/views/widgets/estado_vazio_container.dart';

/// Bloco modular dos Registros da Identidade do Cidadão (Saúde, Patrimônio,
/// Jurídico e Documentos) com controle de visibilidade e assinatura Ed25519.
class BlocoRegistrosIdentidadeUsuario extends StatefulWidget {
  final AppTheme theme;
  final UsuarioNous usuario;
  final bool ehProprioUsuario;
  final String? cpfVisualizador;
  final BoxDecoration decoracao;

  const BlocoRegistrosIdentidadeUsuario({
    super.key,
    required this.theme,
    required this.usuario,
    required this.ehProprioUsuario,
    this.cpfVisualizador,
    required this.decoracao,
  });

  @override
  State<BlocoRegistrosIdentidadeUsuario> createState() =>
      _BlocoRegistrosIdentidadeUsuarioState();
}

class _BlocoRegistrosIdentidadeUsuarioState
    extends State<BlocoRegistrosIdentidadeUsuario> {
  List<RegistroIdentidade> _registros = const [];
  bool _carregando = true;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  @override
  void didUpdateWidget(covariant BlocoRegistrosIdentidadeUsuario oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.usuario.cpf != widget.usuario.cpf ||
        oldWidget.cpfVisualizador != widget.cpfVisualizador) {
      _carregar();
    }
  }

  Future<void> _carregar() async {
    try {
      final cpfsAutorizados = widget.usuario.dadosAutorizadosPorCpf
          .map((e) => e.split(':').first)
          .where((e) => e.isNotEmpty)
          .toList();
      final lista = await RegistrosIdentidadeService.listarPorCpf(
        widget.usuario.cpf,
        cpfVisualizador: widget.cpfVisualizador ?? widget.usuario.cpf,
        cpfsAutorizados: cpfsAutorizados,
      );
      if (!mounted) return;
      setState(() {
        _registros = lista;
        _carregando = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _carregando = false);
    }
  }

  Future<void> _adicionar() async {
    final res = await AdicionarRegistroIdentidadeDialog.mostrar(
      context,
      theme: widget.theme,
    );
    if (res == null || !mounted) return;
    await RegistrosIdentidadeService.salvarRegistroAutodeclarado(
      cpf: widget.usuario.cpf,
      categoria: res.categoria,
      titulo: res.titulo,
      descricao: res.descricao,
      camada: res.camada,
    );
    await _carregar();
  }

  Future<void> _excluir(RegistroIdentidade item) async {
    final theme = widget.theme;
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: theme.cardBackgroundColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: theme.borderColor),
        ),
        title: Text(
          'Excluir Registro',
          textAlign: TextAlign.center,
          style: theme.getTextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: theme.textColor,
          ),
        ),
        content: Text(
          'Deseja remover "${item.titulo}" da sua ficha de identidade?',
          textAlign: TextAlign.center,
          style: theme.getTextStyle(fontSize: 13),
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              'Cancelar',
              style: theme.getTextStyle(color: theme.secondaryTextColor),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              'Excluir',
              style: theme.getTextStyle(
                color: theme.dangerColor,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
    if (confirmar != true || !mounted) return;
    await RegistrosIdentidadeService.excluirLogicamente(
      cpf: widget.usuario.cpf,
      id: item.id,
    );
    await _carregar();
  }

  String _nomeCategoria(CategoriaRegistroIdentidade c) {
    switch (c) {
      case CategoriaRegistroIdentidade.saude:
        return 'Saúde';
      case CategoriaRegistroIdentidade.patrimonio:
        return 'Patrimônio';
      case CategoriaRegistroIdentidade.juridico:
        return 'Jurídico';
      case CategoriaRegistroIdentidade.documento:
        return 'Documento';
    }
  }

  String _nomeCamada(CamadaVisibilidadeIdentidade v) {
    switch (v) {
      case CamadaVisibilidadeIdentidade.publico:
        return 'Público';
      case CamadaVisibilidadeIdentidade.emergencia:
        return 'Emergência';
      case CamadaVisibilidadeIdentidade.privadoAutorizado:
        return 'Sigiloso';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: widget.decoracao,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.folder_shared_outlined, size: 17, color: theme.textColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Registros da Identidade (${_registros.length})',
                  style: theme.getTextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: theme.textColor,
                  ),
                ),
              ),
              if (widget.ehProprioUsuario)
                TextButton.icon(
                  onPressed: _adicionar,
                  icon: Icon(Icons.add, size: 16, color: theme.textColor),
                  label: Text(
                    'Adicionar',
                    style: theme.getTextStyle(
                      fontSize: 11.5,
                      color: theme.textColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (_carregando)
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: theme.textColor,
                  ),
                ),
              ),
            )
          else if (_registros.isEmpty)
            EstadoVazioContainer(
              theme: theme,
              mensagem:
                  'Nenhum registro de saúde, patrimônio, jurídico ou documento cadastrado.',
            )
          else
            Column(
              children: [
                for (final reg in _registros)
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: theme.backgroundColor.withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: theme.borderColor.withValues(alpha: 0.5),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                reg.titulo,
                                style: theme.getTextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.bold,
                                  color: theme.textColor,
                                ),
                              ),
                            ),
                            if (widget.ehProprioUsuario && reg.autodeclarado)
                              IconButton(
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(),
                                icon: Icon(
                                  Icons.delete_outline,
                                  size: 16,
                                  color: theme.dangerColor,
                                ),
                                onPressed: () => _excluir(reg),
                              ),
                          ],
                        ),
                        if (reg.descricao.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            reg.descricao,
                            style: theme.getTextStyle(
                              fontSize: 11.5,
                              color: theme.secondaryTextColor,
                            ),
                          ),
                        ],
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            _tag(theme, _nomeCategoria(reg.categoria)),
                            _tag(theme, _nomeCamada(reg.camadaVisibilidade)),
                            _tag(
                              theme,
                              reg.autodeclarado
                                  ? 'Autodeclarado'
                                  : 'Atestado (${reg.emissorNome})',
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _tag(AppTheme theme, String texto) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: theme.cardBackgroundColor,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: theme.borderColor.withValues(alpha: 0.6)),
      ),
      child: Text(
        texto,
        style: theme.getTextStyle(
          fontSize: 10,
          color: theme.secondaryTextColor,
        ),
      ),
    );
  }
}
