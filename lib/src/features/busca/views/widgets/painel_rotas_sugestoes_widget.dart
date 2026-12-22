import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/busca/services/mapa_geo_service.dart';
import 'package:nous/src/features/pdv/models/loja.dart';

/// Bloco de sugestões de lojas locais do Nous, endereços externos,
/// carregamento, aviso de vazio e atalhos "Próximos" do painel de rotas.
class PainelRotasSugestoesWidget extends StatelessWidget {
  final AppTheme theme;
  final List<Loja> sugestoesLojas;
  final List<EnderecoGeocodificado> sugestoesEnderecos;
  final List<Loja> lojasProximas;
  final bool buscando;
  final bool pesquisaConcluida;
  final String ultimoTermoBuscado;
  final bool temRotaAtiva;
  final ValueChanged<Loja> onSelecionarLoja;
  final ValueChanged<EnderecoGeocodificado> onSelecionarEndereco;
  final ValueChanged<Loja> onSelecionarProxima;

  const PainelRotasSugestoesWidget({
    super.key,
    required this.theme,
    required this.sugestoesLojas,
    required this.sugestoesEnderecos,
    required this.lojasProximas,
    required this.buscando,
    required this.pesquisaConcluida,
    required this.ultimoTermoBuscado,
    required this.temRotaAtiva,
    required this.onSelecionarLoja,
    required this.onSelecionarEndereco,
    required this.onSelecionarProxima,
  });

  static String formatarEnderecoLoja(Loja loja) {
    return [
      [loja.endereco.trim(), loja.numero.trim()]
          .where((s) => s.isNotEmpty)
          .join(', '),
      loja.cidade.trim(),
    ].where((s) => s.isNotEmpty).join(', ');
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (sugestoesLojas.isNotEmpty || sugestoesEnderecos.isNotEmpty) ...[
          const SizedBox(height: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 190),
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final loja in sugestoesLojas)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      Icons.storefront_rounded,
                      size: 18,
                      color: theme.buttonColor,
                    ),
                    title: Text(
                      loja.nome,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.getTextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: theme.textColor,
                      ),
                    ),
                    subtitle: Text(
                      formatarEnderecoLoja(loja),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.getTextStyle(
                        fontSize: 10.5,
                        color: theme.secondaryTextColor,
                      ),
                    ),
                    onTap: () => onSelecionarLoja(loja),
                  ),
                for (final end in sugestoesEnderecos)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      Icons.place_outlined,
                      size: 18,
                      color: theme.textColor,
                    ),
                    title: Text(
                      end.titulo,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.getTextStyle(
                        fontSize: 12,
                        color: theme.textColor,
                      ),
                    ),
                    subtitle: end.subtitulo.isNotEmpty
                        ? Text(
                            end.subtitulo,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.getTextStyle(
                              fontSize: 10.5,
                              color: theme.secondaryTextColor,
                            ),
                          )
                        : null,
                    onTap: () => onSelecionarEndereco(end),
                  ),
              ],
            ),
          ),
        ],
        if (buscando) ...[
          const SizedBox(height: 8),
          Center(
            child: SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: theme.textColor,
              ),
            ),
          ),
        ] else if (sugestoesLojas.isEmpty &&
            sugestoesEnderecos.isEmpty &&
            pesquisaConcluida &&
            ultimoTermoBuscado.isNotEmpty) ...[
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
            child: Text(
              'Nenhum endereço encontrado para "$ultimoTermoBuscado".',
              style: theme.getTextStyle(
                fontSize: 11.5,
                color: theme.secondaryTextColor,
              ),
            ),
          ),
        ] else if (sugestoesLojas.isEmpty &&
            sugestoesEnderecos.isEmpty &&
            !temRotaAtiva &&
            lojasProximas.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            'Próximos',
            style: theme.getTextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: theme.secondaryTextColor,
            ),
          ),
          const SizedBox(height: 4),
          ...lojasProximas.take(3).map(
                (loja) => ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    Icons.storefront_rounded,
                    size: 18,
                    color: theme.textColor,
                  ),
                  title: Text(
                    loja.nome,
                    style: theme.getTextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: theme.textColor,
                    ),
                  ),
                  subtitle: Text(
                    formatarEnderecoLoja(loja),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.getTextStyle(
                      fontSize: 10.5,
                      color: theme.secondaryTextColor,
                    ),
                  ),
                  onTap: () => onSelecionarProxima(loja),
                ),
              ),
        ],
      ],
    );
  }
}
