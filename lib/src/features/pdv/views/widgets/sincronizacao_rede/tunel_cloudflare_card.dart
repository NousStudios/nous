import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/themed_switch.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/services/lojas_service.dart';
import 'package:nous/src/features/pdv/services/rede_local/helpers/servidor_auto_start_service.dart';
import 'package:nous/src/features/pdv/services/rede_local/servidor_rede_local.dart';
import 'package:nous/src/features/pdv/services/rede_local/tunel_cloudflare_service.dart';
import 'package:nous/src/features/pdv/views/dialogs/banners_loja_dialog.dart';

/// Cartão de controle do Túnel Cloudflare em 1 clique dentro do Balcão.
class TunelCloudflareCard extends StatefulWidget {
  final AppTheme theme;
  final ServidorRedeLocal servidor;
  final Loja? lojaAtiva;

  const TunelCloudflareCard({
    super.key,
    required this.theme,
    required this.servidor,
    required this.lojaAtiva,
  });

  @override
  State<TunelCloudflareCard> createState() => _TunelCloudflareCardState();
}

class _TunelCloudflareCardState extends State<TunelCloudflareCard> {
  final _tunel = TunelCloudflareService.instancia;
  String _tokenFixo = '';
  String _dominioFixo = '';

  @override
  void initState() {
    super.initState();
    _carregarConfig();
  }

  @override
  void didUpdateWidget(covariant TunelCloudflareCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.lojaAtiva?.id != widget.lojaAtiva?.id) {
      _carregarConfig();
    }
  }

  Future<void> _carregarConfig() async {
    final cfg = await _tunel.carregarConfiguracao(
      lojaId: widget.lojaAtiva?.id,
    );
    if (!mounted) return;
    setState(() {
      _tokenFixo = cfg.token;
      _dominioFixo = cfg.dominioFixo;
    });
  }

  Future<void> _alternarTunel(bool ligar) async {
    if (!ligar) {
      await ServidorAutoStartService.registrarCloudflare(ativo: false);
      await _tunel.parar();
      return;
    }
    await ServidorAutoStartService.registrarCloudflare(ativo: true);
    await _tunel.iniciar(
      portaLocal: widget.servidor.porta,
      tokenFixo: _tokenFixo.isNotEmpty ? _tokenFixo : null,
      dominioFixo: _dominioFixo.isNotEmpty ? _dominioFixo : null,
    );
  }

  Future<void> _abrirConfigTokenFixo() async {
    final tokenCtrl = TextEditingController(text: _tokenFixo);
    final dominioCtrl = TextEditingController(text: _dominioFixo);

    final salvou = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: widget.theme.cardBackgroundColor,
        title: Text(
          'Domínio Fixo Cloudflare (Opcional)',
          style: widget.theme.getTextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: widget.theme.textColor,
          ),
        ),
        content: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 420,
            maxHeight: MediaQuery.sizeOf(ctx).height * 0.85,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Se deixar em branco, o Nous cria um link gratuito e automático toda vez que ligar o túnel.\n\nPreencha abaixo apenas se você já tiver um Token de túnel fixo na sua conta Cloudflare.',
                  style: widget.theme.getTextStyle(
                    fontSize: 12,
                    color: widget.theme.secondaryTextColor,
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: dominioCtrl,
                  style: widget.theme.getTextStyle(
                    fontSize: 13,
                    color: widget.theme.textColor,
                  ),
                  decoration: InputDecoration(
                    labelText: 'Domínio Fixo (ex: https://providence.nousstudios.com.br)',
                    labelStyle: widget.theme.getTextStyle(
                      fontSize: 12,
                      color: widget.theme.secondaryTextColor,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: tokenCtrl,
                  obscureText: true,
                  style: widget.theme.getTextStyle(
                    fontSize: 13,
                    color: widget.theme.textColor,
                  ),
                  decoration: InputDecoration(
                    labelText: 'Token do Túnel Cloudflare',
                    labelStyle: widget.theme.getTextStyle(
                      fontSize: 12,
                      color: widget.theme.secondaryTextColor,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          if (_tokenFixo.isNotEmpty)
            TextButton(
              onPressed: () {
                tokenCtrl.clear();
                dominioCtrl.clear();
                Navigator.of(ctx).pop(true);
              },
              child: Text(
                'Voltar ao Modo Automático',
                style: widget.theme.getTextStyle(
                  fontSize: 12,
                  color: widget.theme.dangerColor,
                ),
              ),
            ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              'Cancelar',
              style: widget.theme.getTextStyle(
                fontSize: 12,
                color: widget.theme.secondaryTextColor,
              ),
            ),
          ),
          OutlinedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              'Salvar',
              style: widget.theme.getTextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: widget.theme.textColor,
              ),
            ),
          ),
        ],
      ),
    );

    if (salvou == true) {
      await _tunel.salvarConfiguracao(
        lojaId: widget.lojaAtiva?.id,
        token: tokenCtrl.text,
        dominioFixo: dominioCtrl.text,
      );
      await _carregarConfig();
    }
    tokenCtrl.dispose();
    dominioCtrl.dispose();
  }

  void _copiar(String texto, String aviso) {
    Clipboard.setData(ClipboardData(text: texto));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(aviso)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final suportado = TunelCloudflareService.plataformaSuportada;
    final ehLojaValida = widget.lojaAtiva != null &&
        !LojasService.ehLojaHostFalsa(
          widget.lojaAtiva!.id,
          widget.lojaAtiva!.tags,
          widget.lojaAtiva!.nome,
        );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: widget.theme.backgroundColor.withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: widget.theme.borderColor.withValues(alpha: 0.5),
            ),
          ),
          child: ValueListenableBuilder<EstadoTunelCloudflare>(
        valueListenable: _tunel.estado,
        builder: (context, estado, _) {
          final ligado = estado == EstadoTunelCloudflare.baixando ||
              estado == EstadoTunelCloudflare.conectando ||
              estado == EstadoTunelCloudflare.ativo;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.public_rounded,
                    size: 18,
                    color: estado == EstadoTunelCloudflare.ativo
                        ? Colors.greenAccent
                        : widget.theme.secondaryTextColor,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Link Público (Cloudflare)',
                          style: widget.theme.getTextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: widget.theme.textColor,
                          ),
                        ),
                        Text(
                          suportado
                              ? (_tokenFixo.isNotEmpty
                                  ? 'Modo Token Fixo configurado'
                                  : 'Acesso externo sem precisar de conta')
                              : 'Disponível no computador Windows para hospedar na internet',
                          style: widget.theme.getTextStyle(
                            fontSize: 11,
                            color: widget.theme.secondaryTextColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (suportado)
                    ThemedSwitch(
                      theme: widget.theme,
                      value: ligado,
                      onChanged: _alternarTunel,
                    ),
                ],
              ),
              if (suportado && estado == EstadoTunelCloudflare.baixando) ...[
                const SizedBox(height: 10),
                ValueListenableBuilder<double?>(
                  valueListenable: _tunel.progressoDownload,
                  builder: (context, progresso, _) {
                    final pct = progresso != null
                        ? ' (${(progresso * 100).round()}%)'
                        : '';
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Baixando componente oficial da Cloudflare pela 1ª vez$pct...',
                          style: widget.theme.getTextStyle(
                            fontSize: 11,
                            color: widget.theme.secondaryTextColor,
                          ),
                        ),
                        const SizedBox(height: 6),
                        LinearProgressIndicator(value: progresso),
                      ],
                    );
                  },
                ),
              ],
              if (suportado && estado == EstadoTunelCloudflare.conectando) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Abrindo túnel seguro na Cloudflare...',
                      style: widget.theme.getTextStyle(
                        fontSize: 11,
                        color: widget.theme.secondaryTextColor,
                      ),
                    ),
                  ],
                ),
              ],
              if (suportado && estado == EstadoTunelCloudflare.erro) ...[
                const SizedBox(height: 8),
                ValueListenableBuilder<String?>(
                  valueListenable: _tunel.erroMensagem,
                  builder: (context, erro, _) {
                    return Text(
                      erro ?? 'Erro ao abrir túnel Cloudflare.',
                      style: widget.theme.getTextStyle(
                        fontSize: 11,
                        color: widget.theme.dangerColor,
                      ),
                    );
                  },
                ),
              ],
              if (suportado && estado == EstadoTunelCloudflare.ativo) ...[
                const SizedBox(height: 10),
                ValueListenableBuilder<String?>(
                  valueListenable: _tunel.urlPublica,
                  builder: (context, url, _) {
                    if (url == null || url.isEmpty) {
                      return Text(
                        'Túnel ativo com Token Fixo. Use o domínio configurado no painel da Cloudflare.',
                        style: widget.theme.getTextStyle(
                          fontSize: 11,
                          color: widget.theme.secondaryTextColor,
                        ),
                      );
                    }
                    final linkCardapio = '$url/catalogo';
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ValueListenableBuilder<bool>(
                          valueListenable: _tunel.dnsPronto,
                          builder: (context, pronto, _) {
                            if (pronto) return const SizedBox.shrink();
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Text(
                                'Aviso: o modo gratuito (trycloudflare.com) está demorando para propagar no DNS hoje. Se não abrir no 4G/5G, aguarde 1 min ou use um Domínio Fixo.',
                                style: widget.theme.getTextStyle(
                                  fontSize: 11,
                                  color: widget.theme.dangerColor,
                                ),
                              ),
                            );
                          },
                        ),
                        SelectableText(
                          url,
                          style: widget.theme.getTextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: widget.theme.textColor,
                          ),
                        ),
                        const SizedBox(height: 8),
                        if (ehLojaValida) ...[
                          OutlinedButton.icon(
                            onPressed: () => _copiar(
                              linkCardapio,
                              'Link do Catálogo Web copiado! Cole no WhatsApp para os clientes.',
                            ),
                            icon: Icon(
                              Icons.storefront_outlined,
                              size: 15,
                              color: widget.theme.textColor,
                            ),
                            label: Text(
                              'Catálogo Web',
                              style: widget.theme.getTextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: widget.theme.textColor,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              side: BorderSide(color: widget.theme.borderColor),
                            ),
                          ),
                        ],
                      ],
                    );
                  },
                ),
              ],
              if (suportado && estado != EstadoTunelCloudflare.baixando) ...[
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: _abrirConfigTokenFixo,
                    icon: Icon(
                      Icons.vpn_key_outlined,
                      size: 14,
                      color: widget.theme.secondaryTextColor,
                    ),
                    label: Text(
                      _tokenFixo.isNotEmpty
                          ? 'Editar Token / Domínio Fixo'
                          : 'Usar Domínio Fixo (Opcional)',
                      style: widget.theme.getTextStyle(
                        fontSize: 11,
                        color: widget.theme.secondaryTextColor,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          );
        },
      ),
        ),
        if (ehLojaValida) ...[
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () => BannersLojaDialog.mostrar(
              context,
              lojaId: widget.lojaAtiva!.id,
            ),
            icon: Icon(
              Icons.campaign_outlined,
              size: 16,
              color: widget.theme.textColor,
            ),
            label: Text(
              'Banner',
              style: widget.theme.getTextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: widget.theme.textColor,
              ),
            ),
            style: OutlinedButton.styleFrom(
              side: BorderSide(color: widget.theme.borderColor),
              padding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 10,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
