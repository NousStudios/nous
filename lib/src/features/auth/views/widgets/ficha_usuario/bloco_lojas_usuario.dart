import 'dart:io';

import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/texto_rolante.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/membro_loja.dart';
import 'package:nous/src/features/pdv/services/imagem_service.dart';
import 'package:nous/src/features/pdv/views/vitrine_loja_view.dart';

/// Bloco que exibe em scroll horizontal as logos das lojas e coletivos que o
/// usuário administra ou participa, abrindo o perfil público ao clicar.
class BlocoLojasUsuario extends StatelessWidget {
  final AppTheme theme;
  final String cpfUsuario;
  final List<Loja> lojasAdmin;
  final List<Loja> lojasParticipa;
  final BoxDecoration decoracao;

  const BlocoLojasUsuario({
    super.key,
    required this.theme,
    required this.cpfUsuario,
    required this.lojasAdmin,
    required this.lojasParticipa,
    required this.decoracao,
  });

  String _obterCargoUsuarioNaLoja(Loja loja, String cpf) {
    final cpfDigitos = cpf.replaceAll(RegExp(r'\D'), '');
    for (final m in loja.membros) {
      if (m.cpf.replaceAll(RegExp(r'\D'), '') == cpfDigitos) {
        if (m.cargoPersonalizadoId == 'desenvolvedor') {
          return 'Desenvolvedor';
        }
        if (m.cargoPersonalizadoId != null &&
            m.cargoPersonalizadoId!.trim().isNotEmpty) {
          final cargoPers = loja.cargosPersonalizados
              .where((c) => c.id == m.cargoPersonalizadoId)
              .firstOrNull;
          if (cargoPers != null && cargoPers.nome.trim().isNotEmpty) {
            return cargoPers.nome.trim();
          }
        }
        switch (m.papel) {
          case PapelMembro.dono:
            return 'Dono';
          case PapelMembro.socio:
            return 'Sócio';
          case PapelMembro.admin:
            return 'Administrador';
          case PapelMembro.funcionario:
            return 'Funcionário';
        }
      }
    }
    if (loja.cpfDonoOriginal.replaceAll(RegExp(r'\D'), '') == cpfDigitos) {
      return 'Dono';
    }
    return 'Membro';
  }

  List<Loja> get _todasLojasUnicas {
    final mapa = <String, Loja>{};
    for (final l in lojasAdmin) {
      mapa[l.id] = l;
    }
    for (final l in lojasParticipa) {
      mapa.putIfAbsent(l.id, () => l);
    }
    return mapa.values.toList();
  }

  void _abrirPerfilPublico(BuildContext context, Loja loja) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => VitrineLojaView(
          lojaId: loja.id,
          lojaFallback: loja,
        ),
      ),
    );
  }

  Widget _cardLojaHorizontal(BuildContext context, Loja loja) {
    final cargo = _obterCargoUsuarioNaLoja(loja, cpfUsuario);
    final logoResolvida = ImagemService.resolverCaminhoExistente(loja.logo);
    final inicial =
        loja.nome.trim().isNotEmpty ? loja.nome.trim()[0].toUpperCase() : '?';

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => _abrirPerfilPublico(context, loja),
      child: Container(
        width: 102,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        decoration: BoxDecoration(
          color: theme.cardBackgroundColor.withValues(alpha: 0.7),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: theme.borderColor.withValues(alpha: 0.6)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircleAvatar(
              radius: 24,
              backgroundColor: theme.borderColor.withValues(alpha: 0.25),
              backgroundImage: logoResolvida != null
                  ? FileImage(File(logoResolvida))
                  : null,
              child: logoResolvida == null
                  ? Text(
                      inicial,
                      style: theme.getTextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: theme.textColor,
                      ),
                    )
                  : null,
            ),
            const SizedBox(height: 6),
            TextoRolante(
              texto: loja.nome,
              textAlign: TextAlign.center,
              style: theme.getTextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: theme.textColor,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              cargo,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: theme.getTextStyle(
                fontSize: 10,
                color: theme.secondaryTextColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lojas = _todasLojasUnicas;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: decoracao,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 10, left: 16, right: 16),
            child: Text(
              'Lojas e Coletivos (${lojas.length})',
              textAlign: TextAlign.center,
              style: theme.getTextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: theme.textColor,
              ),
            ),
          ),
          if (lojas.isEmpty)
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text(
                'Nenhuma loja associada neste dispositivo.',
                textAlign: TextAlign.center,
                style: theme.getTextStyle(
                  fontSize: 12,
                  color: theme.secondaryTextColor,
                ),
              ),
            )
          else
            SizedBox(
              height: 114,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                itemCount: lojas.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (ctx, i) => _cardLojaHorizontal(ctx, lojas[i]),
              ),
            ),
        ],
      ),
    );
  }
}
