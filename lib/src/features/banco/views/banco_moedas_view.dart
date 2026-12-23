import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/card_hover_nous.dart';
import 'package:nous/src/core/widgets/custom_app_bar.dart';
import 'package:nous/src/core/widgets/dialog_padrao_nous.dart';
import 'package:nous/src/core/widgets/themed_switch.dart';
import 'package:nous/src/core/widgets/themed_text_field.dart';
import 'package:nous/src/features/banco/models/moeda_mundo_item.dart';
import 'package:nous/src/features/banco/services/banco_moedas_service.dart';
import 'package:nous/src/features/banco/views/banco_conta_moeda_view.dart';

/// Tela para ativar, desativar, remover ou adicionar qualquer moeda do mundo
/// (e também moedas comunitárias locais) na carteira Nous.
class BancoMoedasView extends StatefulWidget {
  const BancoMoedasView({super.key});

  @override
  State<BancoMoedasView> createState() => _BancoMoedasViewState();
}

class _BancoMoedasViewState extends State<BancoMoedasView> {
  final _buscaMundoCtrl = TextEditingController();
  bool _mostrarBarraMundo = false;
  String _termoBusca = '';

  @override
  void initState() {
    super.initState();
    BancoMoedasService.garantirCarregado();
  }

  @override
  void dispose() {
    _buscaMundoCtrl.dispose();
    super.dispose();
  }

  Future<void> _alternarMoeda(MoedaCarteiraConfig moeda, bool valor) async {
    if (moeda.codigo == 'BRL' && !valor) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('O Real (BRL) é a moeda base e permanece ativo.'),
        ),
      );
      return;
    }
    await BancoMoedasService.alternarAtiva(moeda.codigo, valor);
  }

  Future<void> _confirmarRemoverMoeda(
    AppTheme theme,
    MoedaCarteiraConfig moeda,
  ) async {
    if (moeda.codigo == 'BRL') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('O Real (BRL) é a moeda base e não pode ser removido.'),
        ),
      );
      return;
    }

    final confirmou = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: theme.cardBackgroundColor,
        title: Text(
          'Remover moeda?',
          style: theme.getTextStyle(
            fontWeight: FontWeight.bold,
            color: theme.textColor,
          ),
        ),
        content: Text(
          'Deseja remover ${moeda.nome} (${moeda.codigo}) da sua carteira?',
          style: theme.getTextStyle(color: theme.secondaryTextColor),
        ),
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
              'Remover',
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
    await BancoMoedasService.remover(moeda.codigo);
  }

  Future<void> _adicionarMoedaMundo(MoedaMundoItem item) async {
    final jaExiste =
        BancoMoedasService.moedasNotifier.value.any((m) => m.codigo == item.codigo);
    if (jaExiste) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${item.nome} (${item.codigo}) já está na sua carteira.'),
        ),
      );
      return;
    }
    await BancoMoedasService.adicionar(
      MoedaCarteiraConfig(
        codigo: item.codigo,
        nome: item.nome,
        simbolo: item.simbolo,
        ativa: true,
      ),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${item.nome} (${item.codigo}) adicionada à carteira.'),
      ),
    );
  }

  Future<void> _abrirDialogNovaMoedaComunitaria(AppTheme theme) async {
    final nomeCtrl = TextEditingController();
    final simboloCtrl = TextEditingController();
    final codigoCtrl = TextEditingController();
    final comunidadeCtrl = TextEditingController();
    String erro = '';

    final nova = await showDialog<MoedaCarteiraConfig>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDlg) => DialogPadraoNous(
          theme: theme,
          maxWidth: 440,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Nova moeda comunitária',
                style: theme.getTextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: theme.textColor,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Configure uma moeda social ou local para circulação em sua comunidade.',
                style: theme.getTextStyle(
                  fontSize: 12,
                  color: theme.secondaryTextColor,
                ),
              ),
              const SizedBox(height: 12),
              ThemedTextField(
                theme: theme,
                controller: nomeCtrl,
                label: 'Nome da moeda (ex.: Sol Local)',
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: ThemedTextField(
                      theme: theme,
                      controller: simboloCtrl,
                      label: 'Símbolo (ex.: ¤)',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ThemedTextField(
                      theme: theme,
                      controller: codigoCtrl,
                      label: 'Sigla (ex.: SOL)',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ThemedTextField(
                theme: theme,
                controller: comunidadeCtrl,
                label: 'Comunidade ou cooperativa emissora',
              ),
              if (erro.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  erro,
                  style: theme.getTextStyle(
                    fontSize: 12,
                    color: theme.dangerColor,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: Text(
                      'Cancelar',
                      style: theme.getTextStyle(color: theme.secondaryTextColor),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: theme.buttonColor,
                      foregroundColor: theme.buttonTextColor,
                    ),
                    onPressed: () {
                      final nome = nomeCtrl.text.trim();
                      final sigla = codigoCtrl.text.trim().toUpperCase();
                      final simbolo = simboloCtrl.text.trim().isNotEmpty
                          ? simboloCtrl.text.trim()
                          : (sigla.isNotEmpty ? sigla : '¤');
                      if (nome.isEmpty || sigla.length < 2) {
                        setStateDlg(
                          () => erro = 'Informe o nome e uma sigla válida.',
                        );
                        return;
                      }
                      Navigator.of(ctx).pop(
                        MoedaCarteiraConfig(
                          codigo: sigla,
                          nome: nome,
                          simbolo: simbolo,
                          comunidade: comunidadeCtrl.text.trim(),
                          comunitaria: true,
                          ativa: true,
                        ),
                      );
                    },
                    child: Text(
                      'Adicionar moeda',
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
        ),
      ),
    );

    nomeCtrl.dispose();
    simboloCtrl.dispose();
    codigoCtrl.dispose();
    comunidadeCtrl.dispose();

    if (nova == null || !mounted) return;
    await BancoMoedasService.adicionar(nova);
  }

  Widget _cardMoedaAtiva(AppTheme theme, MoedaCarteiraConfig moeda) {
    final podeRemover = moeda.codigo != 'BRL';
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: CardHoverNous(
        theme: theme,
        padding: const EdgeInsets.all(14),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => BancoContaMoedaView(moeda: moeda.codigo),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: moeda.comunitaria
                    ? theme.backgroundColor
                    : theme.buttonColor,
                shape: BoxShape.circle,
                border: moeda.comunitaria
                    ? Border.all(color: theme.borderColor)
                    : null,
              ),
              child: Center(
                child: Text(
                  moeda.simbolo,
                  style: theme.getTextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.bold,
                    color: moeda.comunitaria
                        ? theme.textColor
                        : theme.buttonTextColor,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${moeda.nome} (${moeda.codigo})',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.getTextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.bold,
                      color: theme.textColor,
                    ),
                  ),
                  Text(
                    moeda.comunitaria && moeda.comunidade.isNotEmpty
                        ? 'Emissora: ${moeda.comunidade}'
                        : (moeda.ativa
                            ? 'Aceitando recebimentos'
                            : 'Desativada para recebimentos'),
                    style: theme.getTextStyle(
                      fontSize: 11.5,
                      color: theme.secondaryTextColor,
                    ),
                  ),
                ],
              ),
            ),
            ZonaBloqueioHoverPai(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ThemedSwitch(
                    theme: theme,
                    value: moeda.ativa,
                    onChanged: (v) => _alternarMoeda(moeda, v),
                  ),
                  if (podeRemover)
                    IconButton(
                      tooltip: 'Remover moeda',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _confirmarRemoverMoeda(theme, moeda),
                      icon: Icon(
                        Icons.delete_outline,
                        size: 19,
                        color: theme.dangerColor,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppTheme>(
      valueListenable: ThemeController.currentTheme,
      builder: (context, theme, _) {
        return ValueListenableBuilder<List<MoedaCarteiraConfig>>(
          valueListenable: BancoMoedasService.moedasNotifier,
          builder: (context, moedas, _) {
            final tradicionais = moedas.where((m) => !m.comunitaria).toList();
            final comunitarias = moedas.where((m) => m.comunitaria).toList();
            final termo = _termoBusca.trim().toLowerCase();
            final moedasMundoFiltradas = MoedaMundoItem.todas.where((m) {
              if (termo.isEmpty) return true;
              return m.nome.toLowerCase().contains(termo) ||
                  m.codigo.toLowerCase().contains(termo) ||
                  m.regiao.toLowerCase().contains(termo);
            }).toList();

            return Scaffold(
          backgroundColor: theme.backgroundColor,
          appBar: const CustomAppBar(
            title: 'Moedas da carteira',
            showBackButton: true,
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
                children: [
                  Text(
                    'Ative, desative ou remova as moedas que sua conta pode receber e acompanhe moedas comunitárias locais.',
                    style: theme.getTextStyle(
                      fontSize: 13.5,
                      color: theme.secondaryTextColor,
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Barra expansível para selecionar qualquer moeda do mundo
                  CardHoverNous(
                    theme: theme,
                    padding: const EdgeInsets.all(14),
                    onTap: () => setState(
                      () => _mostrarBarraMundo = !_mostrarBarraMundo,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.public_rounded,
                          size: 20,
                          color: theme.textColor,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Adicionar moeda do mundo inteiro',
                            style: theme.getTextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.bold,
                              color: theme.textColor,
                            ),
                          ),
                        ),
                        Icon(
                          _mostrarBarraMundo
                              ? Icons.expand_less_rounded
                              : Icons.expand_more_rounded,
                          color: theme.secondaryTextColor,
                        ),
                      ],
                    ),
                  ),
                  if (_mostrarBarraMundo) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: theme.cardBackgroundColor,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: theme.borderColor.withValues(alpha: 0.7),
                        ),
                      ),
                      child: Column(
                        children: [
                          ThemedTextField(
                            theme: theme,
                            controller: _buscaMundoCtrl,
                            label: 'Buscar moeda por nome, sigla ou país',
                            onChanged: (v) => setState(() => _termoBusca = v),
                          ),
                          const SizedBox(height: 10),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxHeight: 260),
                            child: ListView.separated(
                              shrinkWrap: true,
                              itemCount: moedasMundoFiltradas.length,
                              separatorBuilder: (_, _) => Divider(
                                height: 1,
                                color:
                                    theme.borderColor.withValues(alpha: 0.4),
                              ),
                              itemBuilder: (ctx, i) {
                                final item = moedasMundoFiltradas[i];
                                final jaAtiva =
                                    moedas.any((m) => m.codigo == item.codigo);
                                return InkWell(
                                  onTap: jaAtiva
                                      ? null
                                      : () => _adicionarMoedaMundo(item),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 9,
                                      horizontal: 4,
                                    ),
                                    child: Row(
                                      children: [
                                        SizedBox(
                                          width: 34,
                                          child: Text(
                                            item.simbolo,
                                            textAlign: TextAlign.center,
                                            style: theme.getTextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.bold,
                                              color: theme.textColor,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                '${item.nome} (${item.codigo})',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: theme.getTextStyle(
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w600,
                                                  color: theme.textColor,
                                                ),
                                              ),
                                              Text(
                                                item.regiao,
                                                style: theme.getTextStyle(
                                                  fontSize: 11,
                                                  color:
                                                      theme.secondaryTextColor,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        Icon(
                                          jaAtiva
                                              ? Icons.check_circle_rounded
                                              : Icons.add_circle_outline_rounded,
                                          size: 19,
                                          color: jaAtiva
                                              ? theme.secondaryTextColor
                                              : theme.textColor,
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),

                  Text(
                    'Moedas da conta',
                    style: theme.getTextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: theme.textColor,
                    ),
                  ),
                  const SizedBox(height: 10),
                  ...tradicionais.map(
                    (moeda) => _cardMoedaAtiva(theme, moeda),
                  ),

                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          'Moedas comunitárias e locais',
                          style: theme.getTextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: theme.textColor,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () =>
                            _abrirDialogNovaMoedaComunitaria(theme),
                        icon: Icon(
                          Icons.add_rounded,
                          size: 18,
                          color: theme.textColor,
                        ),
                        label: Text(
                          'Criar',
                          style: theme.getTextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.bold,
                            color: theme.textColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (comunitarias.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: theme.cardBackgroundColor,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: theme.borderColor.withValues(alpha: 0.7),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Organize trocas locais com moeda própria',
                            style: theme.getTextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.bold,
                              color: theme.textColor,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Comunidades, bairros e cooperativas podem criar e aceitar moedas sociais próprias dentro do Nous para fortalecer a economia solidária local.',
                            style: theme.getTextStyle(
                              fontSize: 12,
                              color: theme.secondaryTextColor,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    ...comunitarias.map(
                      (moeda) => _cardMoedaAtiva(theme, moeda),
                    ),
                ],
              ),
            ),
          ),
        );
          },
        );
      },
    );
  }
}
