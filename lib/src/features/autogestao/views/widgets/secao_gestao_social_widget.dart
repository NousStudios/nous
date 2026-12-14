import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/autogestao/models/pasta_social.dart';
import 'package:nous/src/features/autogestao/views/widgets/card_hover_autogestao.dart';

/// Segundo bloco da tela Governança e Gestão: Gestão Social, contendo
/// "Pastas Disponíveis" (com busca) e "Pastas que eu participo" (com Nova Pasta +).
class SecaoGestaoSocialWidget extends StatefulWidget {
  final AppTheme theme;
  final List<PastaSocial> pastasDisponiveis;
  final List<PastaSocial> pastasParticipando;
  final ValueChanged<String> onBuscarPastas;
  final ValueChanged<PastaSocial> onAbrirPasta;
  final VoidCallback onNovaPasta;

  const SecaoGestaoSocialWidget({
    super.key,
    required this.theme,
    required this.pastasDisponiveis,
    required this.pastasParticipando,
    required this.onBuscarPastas,
    required this.onAbrirPasta,
    required this.onNovaPasta,
  });

  @override
  State<SecaoGestaoSocialWidget> createState() =>
      _SecaoGestaoSocialWidgetState();
}

class _SecaoGestaoSocialWidgetState extends State<SecaoGestaoSocialWidget> {
  final ScrollController _scrollDisponiveis = ScrollController();
  final ScrollController _scrollParticipando = ScrollController();
  final TextEditingController _buscaCtrl = TextEditingController();
  bool _exibirCampoBusca = false;

  @override
  void dispose() {
    _scrollDisponiveis.dispose();
    _scrollParticipando.dispose();
    _buscaCtrl.dispose();
    super.dispose();
  }

  String _formatarMoeda(double valor) {
    return 'R\$ ${valor.toStringAsFixed(2).replaceAll('.', ',')}';
  }

  Widget _buildCardPasta(PastaSocial pasta) {
    final theme = widget.theme;
    return CardHoverAutogestao(
      theme: theme,
      destaqueInterno: true,
      width: 132,
      borderRadius: 10,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      onTap: () => widget.onAbrirPasta(pasta),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.folder_outlined,
            size: 30,
            color: theme.textColor,
          ),
          const SizedBox(height: 8),
          Text(
            pasta.nome,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: theme.getTextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: theme.textColor,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            _formatarMoeda(pasta.saldoPublico),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: theme.getTextStyle(
              fontSize: 11,
              color: theme.secondaryTextColor,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;

    return CardHoverAutogestao(
      theme: theme,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Pastas Sociais',
            textAlign: TextAlign.center,
            style: theme.getTextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: theme.textColor,
            ),
          ),
          const SizedBox(height: 12),

          // Subcontainer 1: Pastas Disponíveis
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.backgroundColor.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: theme.borderColor.withValues(alpha: 0.6),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Pastas Disponíveis',
                        style: theme.getTextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: theme.textColor,
                        ),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Buscar pastas',
                      onPressed: () {
                        setState(() {
                          _exibirCampoBusca = !_exibirCampoBusca;
                          if (!_exibirCampoBusca) {
                            _buscaCtrl.clear();
                            widget.onBuscarPastas('');
                          }
                        });
                      },
                      icon: Icon(
                        _exibirCampoBusca ? Icons.close : Icons.search,
                        size: 19,
                        color: theme.textColor,
                      ),
                    ),
                  ],
                ),
                if (_exibirCampoBusca) ...[
                  const SizedBox(height: 6),
                  TextField(
                    controller: _buscaCtrl,
                    onChanged: widget.onBuscarPastas,
                    style: theme.getTextStyle(
                      fontSize: 13,
                      color: theme.textColor,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Filtrar por nome, bairro, cidade...',
                      hintStyle: theme.getTextStyle(
                        fontSize: 12.5,
                        color: theme.secondaryTextColor,
                      ),
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      filled: true,
                      fillColor: theme.cardBackgroundColor,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(color: theme.borderColor),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(
                          color: theme.borderColor.withValues(alpha: 0.6),
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                if (widget.pastasDisponiveis.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    child: Text(
                      'Nenhuma pasta encontrada para esse filtro.',
                      textAlign: TextAlign.center,
                      style: theme.getTextStyle(
                        fontSize: 12.5,
                        color: theme.secondaryTextColor,
                      ),
                    ),
                  )
                else
                  SizedBox(
                    height: 112,
                    child: Scrollbar(
                      controller: _scrollDisponiveis,
                      thumbVisibility: false,
                      child: ListView.separated(
                        controller: _scrollDisponiveis,
                        scrollDirection: Axis.horizontal,
                        itemCount: widget.pastasDisponiveis.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 10),
                        itemBuilder: (_, idx) =>
                            _buildCardPasta(widget.pastasDisponiveis[idx]),
                      ),
                    ),
                  ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // Subcontainer 2: Pastas que eu participo
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.backgroundColor.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: theme.borderColor.withValues(alpha: 0.6),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Pastas que eu participo',
                        style: theme.getTextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: theme.textColor,
                        ),
                      ),
                    ),
                    InkWell(
                      onTap: widget.onNovaPasta,
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Nova Pasta',
                              style: theme.getTextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: theme.textColor,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Icon(
                              Icons.add_circle_outline,
                              size: 17,
                              color: theme.textColor,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (widget.pastasParticipando.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Text(
                      'Você ainda não entrou em nenhuma pasta. Toque em uma pasta acima para participar ou crie uma nova.',
                      textAlign: TextAlign.center,
                      style: theme.getTextStyle(
                        fontSize: 12,
                        color: theme.secondaryTextColor,
                      ),
                    ),
                  )
                else
                  SizedBox(
                    height: 112,
                    child: Scrollbar(
                      controller: _scrollParticipando,
                      thumbVisibility: false,
                      child: ListView.separated(
                        controller: _scrollParticipando,
                        scrollDirection: Axis.horizontal,
                        itemCount: widget.pastasParticipando.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 10),
                        itemBuilder: (_, idx) =>
                            _buildCardPasta(widget.pastasParticipando[idx]),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
