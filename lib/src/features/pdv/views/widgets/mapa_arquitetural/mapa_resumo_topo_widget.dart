import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/pdv/models/mapa_arquitetural.dart';
import 'package:nous/src/features/pdv/services/mapa_arquitetural_service.dart';

/// Barra superior compacta com os números reais da versão embutida.
class MapaResumoTopoWidget extends StatelessWidget {
  final AppTheme theme;
  final MapaArquiteturalMeta meta;

  const MapaResumoTopoWidget({
    super.key,
    required this.theme,
    required this.meta,
  });

  @override
  Widget build(BuildContext context) {
    final fmt = MapaArquiteturalService.formatarNumeroMilhar;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.cardBackgroundColor.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: theme.borderColor.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Anatomia Viva do SuperApp',
                  style: theme.getTextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: theme.textColor,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: theme.textColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: theme.borderColor.withValues(alpha: 0.6),
                  ),
                ),
                child: Text(
                  'v${meta.versao}',
                  style: theme.getTextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: theme.textColor,
                  ),
                ),
              ),
            ],
          ),
          if (meta.geradoEm.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'Atualizado em ${meta.geradoEm} • Transparência radical e código aberto',
              style: theme.getTextStyle(
                fontSize: 11,
                color: theme.secondaryTextColor,
              ),
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _chipMetrica('Módulos', fmt(meta.totalModulos)),
              _chipMetrica('Arquivos', fmt(meta.totalArquivos)),
              _chipMetrica('Linhas', fmt(meta.totalLinhas)),
              _chipMetrica('Conexões', fmt(meta.totalConexoesArquivos)),
              _chipMetrica('Tabelas', fmt(meta.totalTabelasSqlite)),
              _chipMetrica(
                'Saudáveis',
                '${fmt(meta.saude.saudaveis)} de ${fmt(meta.totalArquivos)}',
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _chipMetrica(String rotulo, String valor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: theme.backgroundColor.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: theme.borderColor.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            rotulo,
            style: theme.getTextStyle(
              fontSize: 10,
              color: theme.secondaryTextColor,
            ),
          ),
          const SizedBox(height: 1),
          Text(
            valor,
            style: theme.getTextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: theme.textColor,
            ),
          ),
        ],
      ),
    );
  }
}
