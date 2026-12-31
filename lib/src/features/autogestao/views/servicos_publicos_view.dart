import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/custom_app_bar.dart';
import 'package:nous/src/core/widgets/floating_bottom_nav_bar.dart';
import 'package:nous/src/features/autogestao/models/servico_publico_item.dart';
import 'package:nous/src/features/autogestao/views/servico_publico_detalhe_view.dart';
import 'package:nous/src/features/autogestao/views/widgets/card_hover_autogestao.dart';

/// Tela dedicada de Serviços Públicos com grade completa das 16 áreas.
class ServicosPublicosView extends StatefulWidget {
  const ServicosPublicosView({super.key});

  @override
  State<ServicosPublicosView> createState() => _ServicosPublicosViewState();
}

class _ServicosPublicosViewState extends State<ServicosPublicosView> {
  final TextEditingController _buscaCtrl = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  String _termo = '';

  @override
  void dispose() {
    _buscaCtrl.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppTheme>(
      valueListenable: ThemeController.currentTheme,
      builder: (context, theme, _) {
        final filtrados = _termo.isEmpty
            ? ServicoPublicoItem.catalogo
            : ServicoPublicoItem.catalogo.where((s) {
                final q = _termo.toLowerCase();
                return s.titulo.toLowerCase().contains(q) ||
                    s.subtitulo.toLowerCase().contains(q);
              }).toList();

        return Stack(
          fit: StackFit.expand,
          children: [
            Scaffold(
              backgroundColor: theme.backgroundColor,
              appBar: const CustomAppBar(
                title: 'Serviços Públicos',
                showBackButton: true,
              ),
              body: SafeArea(
                child: LayoutBuilder(
              builder: (ctx, constraints) {
                final colunas = constraints.maxWidth >= 900
                    ? 4
                    : (constraints.maxWidth >= 600 ? 3 : 2);
                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 720),
                        child: TextField(
                          controller: _buscaCtrl,
                          onChanged: (v) => setState(() => _termo = v.trim()),
                          style: theme.getTextStyle(
                            fontSize: 13.5,
                            color: theme.textColor,
                          ),
                          decoration: InputDecoration(
                            hintText: 'Buscar serviço público...',
                            hintStyle: theme.getTextStyle(
                              fontSize: 13,
                              color: theme.secondaryTextColor,
                            ),
                            prefixIcon: Icon(
                              Icons.search,
                              size: 19,
                              color: theme.secondaryTextColor,
                            ),
                            suffixIcon: _termo.isNotEmpty
                                ? IconButton(
                                    onPressed: () {
                                      _buscaCtrl.clear();
                                      setState(() => _termo = '');
                                    },
                                    icon: Icon(
                                      Icons.close,
                                      size: 18,
                                      color: theme.secondaryTextColor,
                                    ),
                                  )
                                : null,
                            filled: true,
                            fillColor: theme.cardBackgroundColor,
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 11,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(color: theme.borderColor),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(
                                color: theme.borderColor.withValues(alpha: 0.6),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 960),
                          child: Scrollbar(
                            controller: _scrollController,
                            child: GridView.builder(
                              controller: _scrollController,
                              padding: const EdgeInsets.fromLTRB(
                                16,
                                8,
                                16,
                                100,
                              ),
                              gridDelegate:
                                  SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: colunas,
                                    crossAxisSpacing: 12,
                                    mainAxisSpacing: 12,
                                    childAspectRatio:
                                        colunas == 2 ? 0.90 : 1.05,
                                  ),
                              itemCount: filtrados.length,
                              itemBuilder: (_, idx) {
                                final servico = filtrados[idx];
                                return CardHoverAutogestao(
                                  theme: theme,
                                  borderRadius: 12,
                                  padding: const EdgeInsets.all(14),
                                  onTap: () {
                                    Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            ServicoPublicoDetalheView(
                                              servico: servico,
                                            ),
                                      ),
                                    );
                                  },
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        servico.icone,
                                        size: 30,
                                        color: theme.textColor,
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        servico.titulo,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        textAlign: TextAlign.center,
                                        style: theme.getTextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: theme.textColor,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        servico.subtitulo,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        textAlign: TextAlign.center,
                                        style: theme.getTextStyle(
                                          fontSize: 10.5,
                                          color: theme.secondaryTextColor,
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
            const Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: FloatingBottomNavBar(
                maxWidth: FloatingBottomNavBar.larguraPadrao,
                slotSelecionado: 4,
                subIndiceSelecionado: 1,
              ),
            ),
          ],
        );
      },
    );
  }
}
