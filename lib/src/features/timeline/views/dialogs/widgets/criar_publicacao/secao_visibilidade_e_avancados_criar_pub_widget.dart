import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/themed_switch.dart';
import 'package:nous/src/features/auth/models/usuario_nous.dart';
import 'package:nous/src/features/timeline/models/publicacao_social.dart';
import 'package:nous/src/features/timeline/views/dialogs/widgets/criar_publicacao/secao_colaboradores_criar_pub_widget.dart';
import 'package:nous/src/features/timeline/views/widgets/visibilidade_publicacao_widgets.dart';

/// Seção de visibilidade (em destaque) e opções avançadas recolhíveis
/// (colaboradores e download) na etapa de legenda de nova publicação.
class SecaoVisibilidadeEAvancadosCriarPubWidget extends StatelessWidget {
  final AppTheme theme;
  final TipoFeedSocial tipo;
  final VisibilidadePublicacao visibilidade;
  final bool mostrarOpcoesAvancadas;
  final bool permitirDownload;
  final bool mostrarBuscaColab;
  final TextEditingController buscaCoautorCtrl;
  final List<UsuarioNous> todosUsuarios;
  final List<UsuarioNous> coautoresSelecionados;
  final ValueChanged<VisibilidadePublicacao> onAlterarVisibilidade;
  final VoidCallback onAlternarOpcoesAvancadas;
  final ValueChanged<bool> onAlterarPermitirDownload;
  final VoidCallback onAlternarExpandidoColab;
  final VoidCallback onBuscaColabAlterada;
  final ValueChanged<UsuarioNous> onRemoverCoautor;
  final ValueChanged<UsuarioNous> onAlternarCoautor;

  const SecaoVisibilidadeEAvancadosCriarPubWidget({
    super.key,
    required this.theme,
    required this.tipo,
    required this.visibilidade,
    required this.mostrarOpcoesAvancadas,
    required this.permitirDownload,
    required this.mostrarBuscaColab,
    required this.buscaCoautorCtrl,
    required this.todosUsuarios,
    required this.coautoresSelecionados,
    required this.onAlterarVisibilidade,
    required this.onAlternarOpcoesAvancadas,
    required this.onAlterarPermitirDownload,
    required this.onAlternarExpandidoColab,
    required this.onBuscaColabAlterada,
    required this.onRemoverCoautor,
    required this.onAlternarCoautor,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SeletorVisibilidadePublicacaoWidget(
          theme: theme,
          visibilidade: visibilidade,
          onChanged: onAlterarVisibilidade,
        ),
        const SizedBox(height: 10),
        InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onAlternarOpcoesAvancadas,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                Icon(
                  Icons.tune_rounded,
                  size: 18,
                  color: theme.secondaryTextColor,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Opções avançadas',
                    style: theme.getTextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: theme.textColor,
                    ),
                  ),
                ),
                Text(
                  mostrarOpcoesAvancadas
                      ? 'Ocultar'
                      : 'Colaboradores e download',
                  style: theme.getTextStyle(
                    fontSize: 11,
                    color: theme.secondaryTextColor,
                  ),
                ),
                const SizedBox(width: 4),
                AnimatedRotation(
                  turns: mostrarOpcoesAvancadas ? 0.5 : 0.0,
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.easeOutCubic,
                  child: Icon(
                    Icons.expand_more_rounded,
                    size: 18,
                    color: theme.secondaryTextColor,
                  ),
                ),
              ],
            ),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: mostrarOpcoesAvancadas
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Divider(
                      height: 1,
                      color: theme.borderColor.withValues(alpha: 0.3),
                    ),
                    if (visibilidade != VisibilidadePublicacao.privada)
                      SecaoColaboradoresCriarPubWidget(
                        theme: theme,
                        expandido: mostrarBuscaColab,
                        buscaCtrl: buscaCoautorCtrl,
                        todosUsuarios: todosUsuarios,
                        selecionados: coautoresSelecionados,
                        onAlternarExpandido: onAlternarExpandidoColab,
                        onBuscaAlterada: onBuscaColabAlterada,
                        onRemoverCoautor: onRemoverCoautor,
                        onAlternarCoautor: onAlternarCoautor,
                      )
                    else
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Text(
                          'Publicações "Somente eu" não podem ter colaboradores.',
                          style: theme.getTextStyle(
                            fontSize: 11.5,
                            color: theme.secondaryTextColor,
                          ),
                        ),
                      ),
                    if (tipo != TipoFeedSocial.escritos)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          Icons.download_outlined,
                          color: theme.textColor,
                          size: 20,
                        ),
                        title: Text(
                          'Permitir download',
                          style: theme.getTextStyle(
                            fontSize: 13,
                            color: theme.textColor,
                          ),
                        ),
                        subtitle: Text(
                          'Outros usuários poderão baixar este arquivo',
                          style: theme.getTextStyle(
                            fontSize: 11,
                            color: theme.secondaryTextColor,
                          ),
                        ),
                        trailing: ThemedSwitch(
                          value: permitirDownload,
                          onChanged: onAlterarPermitirDownload,
                          theme: theme,
                        ),
                      ),
                  ],
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }
}
