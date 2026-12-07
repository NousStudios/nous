import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/auth/models/biometria_dispositivo.dart';
import 'package:nous/src/features/auth/services/biometrias_dispositivo_service.dart';
import 'package:nous/src/features/pdv/views/widgets/estado_vazio_container.dart';

/// Bloco da Identidade do Usuário que exibe os dispositivos biométricos
/// vinculados ao CPF e permite revogar aparelhos perdidos ou antigos.
class BlocoBiometriasUsuario extends StatefulWidget {
  final AppTheme theme;
  final String cpfUsuario;
  final bool ehProprioUsuario;
  final BoxDecoration decoracao;

  const BlocoBiometriasUsuario({
    super.key,
    required this.theme,
    required this.cpfUsuario,
    required this.ehProprioUsuario,
    required this.decoracao,
  });

  @override
  State<BlocoBiometriasUsuario> createState() => _BlocoBiometriasUsuarioState();
}

class _BlocoBiometriasUsuarioState extends State<BlocoBiometriasUsuario> {
  List<BiometriaDispositivo> _dispositivos = const [];
  bool _carregando = true;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  @override
  void didUpdateWidget(covariant BlocoBiometriasUsuario oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.cpfUsuario != widget.cpfUsuario) {
      _carregar();
    }
  }

  Future<void> _carregar() async {
    try {
      final lista = await BiometriasDispositivoService.listarPorCpf(
        widget.cpfUsuario,
      );
      if (!mounted) return;
      setState(() {
        _dispositivos = lista;
        _carregando = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _carregando = false);
    }
  }

  Future<void> _revogar(BiometriaDispositivo item) async {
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
          'Revogar Dispositivo Biométrico',
          textAlign: TextAlign.center,
          style: theme.getTextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: theme.textColor,
          ),
        ),
        content: Text(
          'Deseja revogar a confiança biométrica do aparelho "${item.modeloAparelho}"?',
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
              'Revogar',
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
    await BiometriasDispositivoService.revogarDispositivo(
      cpf: widget.cpfUsuario,
      id: item.id,
    );
    await _carregar();
  }

  IconData _iconePorTipo(String tipo) {
    switch (tipo) {
      case 'face':
        return Icons.face_rounded;
      case 'fingerprint':
      case 'strong':
        return Icons.fingerprint_rounded;
      default:
        return Icons.phonelink_lock_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.ehProprioUsuario) return const SizedBox.shrink();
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
              Icon(Icons.fingerprint_rounded, size: 17, color: theme.textColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Dispositivos e Biometrias (${_dispositivos.length})',
                  style: theme.getTextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: theme.textColor,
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
          else if (_dispositivos.isEmpty)
            EstadoVazioContainer(
              theme: theme,
              mensagem:
                  'Nenhum dispositivo biométrico vinculado ainda neste CPF.',
            )
          else
            Column(
              children: [
                for (final disp in _dispositivos)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: theme.backgroundColor.withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: theme.borderColor.withValues(alpha: 0.5),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          _iconePorTipo(disp.tipoBiometria),
                          size: 20,
                          color: disp.revogado
                              ? theme.dangerColor
                              : theme.textColor,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                disp.modeloAparelho.isNotEmpty
                                    ? disp.modeloAparelho
                                    : disp.idDispositivo,
                                style: theme.getTextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: theme.textColor,
                                ),
                              ),
                              Text(
                                disp.revogado
                                    ? 'Confiança revogada'
                                    : 'Ativo (${disp.tipoBiometria})',
                                style: theme.getTextStyle(
                                  fontSize: 10.5,
                                  color: disp.revogado
                                      ? theme.dangerColor
                                      : theme.secondaryTextColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (!disp.revogado)
                          TextButton(
                            onPressed: () => _revogar(disp),
                            child: Text(
                              'Revogar',
                              style: theme.getTextStyle(
                                fontSize: 11,
                                color: theme.dangerColor,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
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
}
