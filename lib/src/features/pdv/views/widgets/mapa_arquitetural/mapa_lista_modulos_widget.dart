import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/card_hover_nous.dart';
import 'package:nous/src/core/widgets/texto_rolante.dart';
import 'package:nous/src/features/pdv/models/mapa_arquitetural.dart';
import 'package:nous/src/features/pdv/services/mapa_arquitetural_service.dart';

/// Grade/lista dos módulos do ecossistema Nous separados em
/// Funcionalidades (features) e Núcleo Compartilhado (core).
class MapaListaModulosWidget extends StatelessWidget {
  final AppTheme theme;
  final List<MapaArquiteturalModulo> modulos;
  final String? moduloSelecionadoId;
  final ValueChanged<MapaArquiteturalModulo> onSelecionarModulo;

  const MapaListaModulosWidget({
    super.key,
    required this.theme,
    required this.modulos,
    this.moduloSelecionadoId,
    required this.onSelecionarModulo,
  });

  @override
  Widget build(BuildContext context) {
    final features = modulos.where((m) => m.ehFeature).toList(growable: false);
    final cores = modulos.where((m) => !m.ehFeature).toList(growable: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _tituloSecao('Funcionalidades (${features.length})'),
        const SizedBox(height: 8),
        ...features.map(_cardModulo),
        const SizedBox(height: 18),
        _tituloSecao('Núcleo Compartilhado (${cores.length})'),
        const SizedBox(height: 8),
        ...cores.map(_cardModulo),
      ],
    );
  }

  Widget _tituloSecao(String texto) {
    return Padding(
      padding: const EdgeInsets.only(left: 2),
      child: Text(
        texto,
        style: theme.getTextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: theme.secondaryTextColor,
        ),
      ),
    );
  }

  Widget _cardModulo(MapaArquiteturalModulo mod) {
    final selecionado = mod.id == moduloSelecionadoId;
    final fmt = MapaArquiteturalService.formatarNumeroMilhar;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: CardHoverNous(
        theme: theme,
        onTap: () => onSelecionarModulo(mod),
        borderRadius: 12,
        selecionado: selecionado,
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: theme.backgroundColor.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: theme.borderColor.withValues(alpha: 0.45),
                ),
              ),
              child: Icon(
                _iconeModulo(mod.id),
                size: 20,
                color: theme.textColor,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextoRolante(
                          texto: mod.label.isNotEmpty ? mod.label : mod.name,
                          style: theme.getTextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: theme.textColor,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${fmt(mod.files)} arq.',
                        style: theme.getTextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: theme.secondaryTextColor,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    mod.id,
                    style: theme.getTextStyle(
                      fontSize: 11,
                      color: theme.secondaryTextColor.withValues(alpha: 0.85),
                    ),
                  ),
                  if (mod.desc.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      mod.desc,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: theme
                          .getTextStyle(
                            fontSize: 12,
                            color: theme.secondaryTextColor,
                          )
                          .copyWith(height: 1.35),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      _selo('${fmt(mod.lines)} linhas'),
                      _selo('${mod.deps.length} módulos usados'),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: theme.secondaryTextColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _selo(String texto) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: theme.backgroundColor.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: theme.borderColor.withValues(alpha: 0.4)),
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

  IconData _iconeModulo(String id) {
    switch (id) {
      case 'features/pdv':
        return Icons.point_of_sale_rounded;
      case 'features/timeline':
        return Icons.dynamic_feed_rounded;
      case 'features/chat':
        return Icons.chat_bubble_outline_rounded;
      case 'features/autogestao':
        return Icons.account_balance_outlined;
      case 'features/auth':
        return Icons.verified_user_outlined;
      case 'features/busca':
        return Icons.map_outlined;
      case 'features/delivery':
        return Icons.local_shipping_outlined;
      case 'features/banco':
        return Icons.account_balance_wallet_outlined;
      case 'features/compras':
        return Icons.shopping_cart_outlined;
      case 'features/notificacoes':
        return Icons.notifications_none_rounded;
      case 'core/widgets':
        return Icons.widgets_outlined;
      case 'core/services':
        return Icons.storage_rounded;
      case 'core/theme':
        return Icons.palette_outlined;
      case 'core/utils':
        return Icons.handyman_outlined;
      case 'core/views':
        return Icons.web_asset_outlined;
      default:
        return Icons.folder_outlined;
    }
  }
}
