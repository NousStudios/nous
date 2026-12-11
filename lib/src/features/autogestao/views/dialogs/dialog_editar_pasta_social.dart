import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/autogestao/models/pasta_social.dart';
import 'package:nous/src/features/autogestao/services/pastas_sociais_service.dart';
import 'package:nous/src/features/busca/models/projeto_comunitario.dart';
import 'package:nous/src/features/notificacoes/models/convite_loja.dart';
import 'package:nous/src/features/notificacoes/providers/notificacoes_provider.dart';
import 'package:nous/src/features/pdv/models/membro_loja.dart';
import 'package:nous/src/features/pdv/services/imagem_service.dart';

/// Diálogo para o criador editar os dados da Pasta e solicitar sua exclusão.
class DialogEditarPastaSocial extends StatefulWidget {
  final AppTheme theme;
  final PastaSocial pasta;
  final List<ProjetoComunitario> projetosVinculados;

  const DialogEditarPastaSocial({
    super.key,
    required this.theme,
    required this.pasta,
    required this.projetosVinculados,
  });

  static Future<String?> mostrar(
    BuildContext context, {
    required AppTheme theme,
    required PastaSocial pasta,
    required List<ProjetoComunitario> projetosVinculados,
  }) {
    return showDialog<String>(
      context: context,
      builder: (dialogCtx) => Dialog(
        backgroundColor: theme.cardBackgroundColor,
        insetPadding: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: theme.borderColor),
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 480,
            maxHeight: MediaQuery.sizeOf(dialogCtx).height * 0.90,
          ),
          child: SingleChildScrollView(
            child: DialogEditarPastaSocial(
              theme: theme,
              pasta: pasta,
              projetosVinculados: projetosVinculados,
            ),
          ),
        ),
      ),
    );
  }

  @override
  State<DialogEditarPastaSocial> createState() =>
      _DialogEditarPastaSocialState();
}

class _DialogEditarPastaSocialState extends State<DialogEditarPastaSocial> {
  late TextEditingController _nomeCtrl;
  late TextEditingController _descCtrl;
  late String _caminhoFoto;
  bool _processando = false;

  @override
  void initState() {
    super.initState();
    _nomeCtrl = TextEditingController(text: widget.pasta.nome);
    _descCtrl = TextEditingController(text: widget.pasta.descricao);
    _caminhoFoto = widget.pasta.caminhoFoto;
  }

  @override
  void dispose() {
    _nomeCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _alterarFoto() async {
    try {
      final xfile = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
      );
      if (xfile == null) return;
      final salva = await ImagemService.salvarImagemLocal(xfile.path);
      if (mounted && salva != null) {
        setState(() => _caminhoFoto = salva);
      }
    } catch (_) {}
  }

  Future<void> _salvar() async {
    if (_nomeCtrl.text.trim().isEmpty || _processando) return;
    setState(() => _processando = true);
    try {
      await PastasSociaisService.atualizarDadosPasta(
        pasta: widget.pasta,
        nome: _nomeCtrl.text.trim(),
        descricao: _descCtrl.text.trim(),
        caminhoFoto: _caminhoFoto,
      );
      if (mounted) Navigator.of(context).pop('editada');
    } finally {
      if (mounted) setState(() => _processando = false);
    }
  }

  Future<void> _excluir() async {
    final theme = widget.theme;
    final confirmou = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: theme.cardBackgroundColor,
        title: Text(
          'Excluir Pasta',
          style: theme.getTextStyle(
            fontWeight: FontWeight.bold,
            color: theme.dangerColor,
          ),
        ),
        content: Text(
          'Se houver projetos criados por outros usuários nesta pasta, eles receberão uma notificação para concordar com a exclusão (com aceite automático após 30 dias sem resposta).',
          style: theme.getTextStyle(
            fontSize: 13,
            color: theme.secondaryTextColor,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              'Cancelar',
              style: theme.getTextStyle(color: theme.secondaryTextColor),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              'Confirmar Exclusão',
              style: theme.getTextStyle(
                color: theme.dangerColor,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
    if (confirmou != true || !mounted) return;

    setState(() => _processando = true);
    try {
      final usuario = context.read<AuthProvider>().contaAtual;
      final notifProvider = context.read<NotificacoesProvider>();
      final res = await PastasSociaisService.solicitarOuExecutarExclusaoPasta(
        pasta: widget.pasta,
        solicitanteCpf: usuario?.cpf ?? '',
        projetosVinculados: widget.projetosVinculados,
        onNotificarTerceiros: (cpfsTerceiros) async {
          for (final cpfAlvo in cpfsTerceiros) {
            await notifProvider.adicionarNotificacao(
              ConviteLoja(
                id: 'exc_pasta_${widget.pasta.id}_$cpfAlvo',
                cpfConvidante: usuario?.cpf ?? '',
                nomeConvidante: usuario?.nome ?? 'Criador da Pasta',
                cpfConvidado: cpfAlvo,
                lojaId: widget.pasta.id,
                nomeLoja: widget.pasta.nome,
                papel: PapelMembro.funcionario,
                dataHora: DateTime.now(),
                tipo: TipoNotificacao.solicitacaoExclusaoPasta,
              ),
            );
          }
        },
      );
      if (!mounted) return;
      if (res == ResultadoSolicitacaoExclusaoPasta.excluidaImediatamente) {
        Navigator.of(context).pop('excluida');
      } else if (res ==
          ResultadoSolicitacaoExclusaoPasta.aguardandoConsensoTerceiros) {
        Navigator.of(context).pop('pendente');
      }
    } finally {
      if (mounted) setState(() => _processando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    return Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.edit_outlined, color: theme.textColor),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Editar Pasta',
                  style: theme.getTextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: theme.textColor,
                  ),
                ),
              ),
              IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: Icon(Icons.close, color: theme.secondaryTextColor),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Nome da Pasta *',
            style: theme.getTextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: theme.textColor,
            ),
          ),
          const SizedBox(height: 5),
          TextField(
            controller: _nomeCtrl,
            style: theme.getTextStyle(fontSize: 14, color: theme.textColor),
            decoration: InputDecoration(
              filled: true,
              fillColor: theme.backgroundColor.withValues(alpha: 0.45),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: theme.borderColor),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Descrição',
            style: theme.getTextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: theme.textColor,
            ),
          ),
          const SizedBox(height: 5),
          TextField(
            controller: _descCtrl,
            maxLines: 3,
            style: theme.getTextStyle(fontSize: 13.5, color: theme.textColor),
            decoration: InputDecoration(
              filled: true,
              fillColor: theme.backgroundColor.withValues(alpha: 0.45),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: theme.borderColor),
              ),
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _alterarFoto,
            style: OutlinedButton.styleFrom(
              foregroundColor: theme.textColor,
              side: BorderSide(color: theme.borderColor),
            ),
            icon: const Icon(Icons.photo_outlined, size: 16),
            label: Text(
              _caminhoFoto.isEmpty ? 'Adicionar Foto da Pasta' : 'Alterar Foto',
              style: theme.getTextStyle(fontSize: 12.5, color: theme.textColor),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              if (!widget.pasta.ehPadraoSistema &&
                  widget.pasta.id != PastasSociaisService.idPastaNous)
                TextButton.icon(
                  onPressed: _processando ? null : _excluir,
                  icon: Icon(
                    Icons.delete_outline,
                    size: 17,
                    color: theme.dangerColor,
                  ),
                  label: Text(
                    'Excluir Pasta',
                    style: theme.getTextStyle(
                      color: theme.dangerColor,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              const Spacer(),
              TextButton(
                onPressed:
                    _processando ? null : () => Navigator.of(context).pop(),
                child: Text(
                  'Cancelar',
                  style: theme.getTextStyle(color: theme.secondaryTextColor),
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                onPressed: _processando ? null : _salvar,
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.buttonColor,
                  foregroundColor: theme.buttonTextColor,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: Text(
                  'Salvar',
                  style: theme.getTextStyle(
                    fontWeight: FontWeight.bold,
                    color: theme.buttonTextColor,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
