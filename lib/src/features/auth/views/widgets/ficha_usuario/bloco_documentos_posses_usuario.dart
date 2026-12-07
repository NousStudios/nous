import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/themed_text_field.dart';
import 'package:nous/src/features/auth/models/usuario_nous.dart';
import 'package:nous/src/features/delivery/models/configuracao_motorista.dart';
import 'package:nous/src/features/delivery/models/veiculo_motorista.dart';
import 'package:nous/src/features/pdv/models/loja.dart';

/// Bloco da janela Identidade do Usuário dedicado a Documentos (CNH e extras)
/// e Posses (veículos vinculados ao CPF nas lojas Fretes e Viagens + posses extras).
class BlocoDocumentosPossesUsuario extends StatelessWidget {
  final AppTheme theme;
  final UsuarioNous usuario;
  final bool ehProprioUsuario;
  final String? cpfVisualizador;
  final bool ocultarDados;
  final List<Loja> lojasDoUsuario;
  final BoxDecoration decoracao;
  final ValueChanged<UsuarioNous>? onAtualizarUsuario;

  const BlocoDocumentosPossesUsuario({
    super.key,
    required this.theme,
    required this.usuario,
    required this.ehProprioUsuario,
    this.cpfVisualizador,
    required this.ocultarDados,
    required this.lojasDoUsuario,
    required this.decoracao,
    this.onAtualizarUsuario,
  });

  List<ConfiguracaoMotorista> get _configsMotorista => lojasDoUsuario
      .where((l) => l.ehFretesEViagens && l.configuracaoMotorista != null)
      .map((l) => l.configuracaoMotorista!)
      .toList();

  List<VeiculoMotorista> get _veiculosDoCpf {
    final mapa = <String, VeiculoMotorista>{};
    for (final cfg in _configsMotorista) {
      for (final v in cfg.veiculosAtivos) {
        final chave = v.placa.trim().isNotEmpty
            ? v.placa.trim().toUpperCase()
            : '${v.id}_${v.modelo}';
        mapa[chave] = v;
      }
    }
    return mapa.values.toList();
  }

  Future<void> _adicionarItem(
    BuildContext context, {
    required String tituloDialog,
    required String labelCampo,
    required ValueChanged<String> onConfirmar,
  }) async {
    final ctrl = TextEditingController();
    final resultado = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: theme.cardBackgroundColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: theme.borderColor),
        ),
        title: Text(
          tituloDialog,
          style: theme.getTextStyle(
            fontSize: 15,
            fontWeight: FontWeight.bold,
            color: theme.textColor,
          ),
        ),
        content: ThemedTextField(
          theme: theme,
          controller: ctrl,
          label: labelCampo,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(
              'Cancelar',
              style: theme.getTextStyle(color: theme.secondaryTextColor),
            ),
          ),
          TextButton(
            onPressed: () {
              final texto = ctrl.text.trim();
              if (texto.isNotEmpty) Navigator.of(ctx).pop(texto);
            },
            child: Text(
              'Adicionar',
              style: theme.getTextStyle(
                color: theme.textColor,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (resultado != null && resultado.isNotEmpty) {
      onConfirmar(resultado);
    }
  }

  @override
  Widget build(BuildContext context) {
    final podeVerDocs = ehProprioUsuario ||
        usuario.dadoAutorizadoPara('documentos', cpfVisualizador ?? '');
    final podeVerPosses = ehProprioUsuario ||
        usuario.dadoAutorizadoPara('posses', cpfVisualizador ?? '');

    final veiculos = _veiculosDoCpf;
    final cnhAtiva = _configsMotorista
        .where((c) => c.cnhNumero.trim().isNotEmpty)
        .firstOrNull;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: decoracao,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Documentos e Posses',
            style: theme.getTextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: theme.textColor,
            ),
          ),
          const SizedBox(height: 10),

          // Subseção Documentos
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Documentos',
                  style: theme.getTextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: theme.secondaryTextColor,
                  ),
                ),
              ),
              if (ehProprioUsuario && onAtualizarUsuario != null)
                InkWell(
                  onTap: () => _adicionarItem(
                    context,
                    tituloDialog: 'Adicionar Documento',
                    labelCampo: 'Ex.: RG, Título de Eleitor, Passaporte',
                    onConfirmar: (item) => onAtualizarUsuario!(
                      usuario.copyWith(
                        documentosExtras: [...usuario.documentosExtras, item],
                      ),
                    ),
                  ),
                  child: Text(
                    '+ Documento',
                    style: theme.getTextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: theme.textColor,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          if (!podeVerDocs)
            Text(
              'Documentos privados.',
              style: theme.getTextStyle(
                fontSize: 11,
                color: theme.secondaryTextColor,
              ),
            )
          else ...[
            if (cnhAtiva != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  ocultarDados
                      ? 'CNH: ••••••••${cnhAtiva.cnhNumero.length >= 3 ? cnhAtiva.cnhNumero.substring(cnhAtiva.cnhNumero.length - 3) : ''} • Cat. ${cnhAtiva.cnhCategoria}'
                      : 'CNH: ${cnhAtiva.cnhNumero} • Cat. ${cnhAtiva.cnhCategoria}${cnhAtiva.cnhValidade.isNotEmpty ? ' • Val. ${cnhAtiva.cnhValidade}' : ''}',
                  style: theme.getTextStyle(
                    fontSize: 12,
                    color: theme.textColor,
                  ),
                ),
              ),
            ...usuario.documentosExtras.asMap().entries.map((entry) {
              return Row(
                children: [
                  Expanded(
                    child: Text(
                      '• ${ocultarDados ? '••••••••' : entry.value}',
                      style: theme.getTextStyle(
                        fontSize: 12,
                        color: theme.textColor,
                      ),
                    ),
                  ),
                  if (ehProprioUsuario && onAtualizarUsuario != null)
                    IconButton(
                      icon: Icon(
                        Icons.delete_outline,
                        size: 16,
                        color: theme.dangerColor,
                      ),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      onPressed: () {
                        final nova = List<String>.from(usuario.documentosExtras)
                          ..removeAt(entry.key);
                        onAtualizarUsuario!(
                          usuario.copyWith(documentosExtras: nova),
                        );
                      },
                    ),
                ],
              );
            }),
            if (cnhAtiva == null && usuario.documentosExtras.isEmpty)
              Text(
                'Nenhum documento registrado.',
                style: theme.getTextStyle(
                  fontSize: 11,
                  color: theme.secondaryTextColor,
                ),
              ),
          ],

          const SizedBox(height: 12),
          Divider(color: theme.borderColor.withValues(alpha: 0.4), height: 1),
          const SizedBox(height: 10),

          // Subseção Posses e Veículos
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Posses e Veículos (${veiculos.length + usuario.possesExtras.length})',
                  style: theme.getTextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: theme.secondaryTextColor,
                  ),
                ),
              ),
              if (ehProprioUsuario && onAtualizarUsuario != null)
                InkWell(
                  onTap: () => _adicionarItem(
                    context,
                    tituloDialog: 'Adicionar Posse',
                    labelCampo: 'Ex.: Moto Honda, Imóvel, Ferramentas',
                    onConfirmar: (item) => onAtualizarUsuario!(
                      usuario.copyWith(
                        possesExtras: [...usuario.possesExtras, item],
                      ),
                    ),
                  ),
                  child: Text(
                    '+ Posse',
                    style: theme.getTextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: theme.textColor,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          if (!podeVerPosses)
            Text(
              'Posses privadas.',
              style: theme.getTextStyle(
                fontSize: 11,
                color: theme.secondaryTextColor,
              ),
            )
          else ...[
            ...veiculos.map((v) {
              final detalhes = [
                v.tipo.rotulo,
                v.modelo,
                if (v.ano.isNotEmpty) v.ano,
                if (!ocultarDados && v.placa.isNotEmpty) v.placa,
                if (!ocultarDados && v.ultimoLicenciamento.isNotEmpty)
                  'Lic. ${v.ultimoLicenciamento}',
              ].join(' • ');
              return Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  '• $detalhes',
                  style: theme.getTextStyle(
                    fontSize: 12,
                    color: theme.textColor,
                  ),
                ),
              );
            }),
            ...usuario.possesExtras.asMap().entries.map((entry) {
              return Row(
                children: [
                  Expanded(
                    child: Text(
                      '• ${entry.value}',
                      style: theme.getTextStyle(
                        fontSize: 12,
                        color: theme.textColor,
                      ),
                    ),
                  ),
                  if (ehProprioUsuario && onAtualizarUsuario != null)
                    IconButton(
                      icon: Icon(
                        Icons.delete_outline,
                        size: 16,
                        color: theme.dangerColor,
                      ),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      onPressed: () {
                        final nova = List<String>.from(usuario.possesExtras)
                          ..removeAt(entry.key);
                        onAtualizarUsuario!(
                          usuario.copyWith(possesExtras: nova),
                        );
                      },
                    ),
                ],
              );
            }),
            if (veiculos.isEmpty && usuario.possesExtras.isEmpty)
              Text(
                'Nenhum veículo ou posse registrada.',
                style: theme.getTextStyle(
                  fontSize: 11,
                  color: theme.secondaryTextColor,
                ),
              ),
          ],
        ],
      ),
    );
  }
}
