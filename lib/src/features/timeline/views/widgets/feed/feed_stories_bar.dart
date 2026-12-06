import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/auth/models/usuario_nous.dart';
import 'package:nous/src/features/pdv/services/imagem_service.dart';
import 'package:nous/src/features/timeline/models/story_social.dart';
import 'package:nous/src/features/timeline/services/timeline_service.dart';
import 'package:nous/src/features/timeline/views/dialogs/dialog_stories.dart';
import 'package:nous/src/features/timeline/views/widgets/camera_criacao_view.dart';

class FeedStoriesBar extends StatelessWidget {
  final AppTheme theme;
  final UsuarioNous? contaAtual;
  final String meuCpf;
  final Map<String, List<StorySocial>> storiesPorAutor;
  final UsuarioNous? Function(String cpf) buscarContaPorCpf;

  const FeedStoriesBar({
    super.key,
    required this.theme,
    required this.contaAtual,
    required this.meuCpf,
    required this.storiesPorAutor,
    required this.buscarContaPorCpf,
  });

  bool _temNaoVisto(List<StorySocial> stories, String meuCpfLimpo) {
    if (meuCpfLimpo.isEmpty) return true;
    return stories.any(
      (s) => !s.visualizadoPorCpfs
          .map((c) => c.replaceAll(RegExp(r'\D'), ''))
          .contains(meuCpfLimpo),
    );
  }

  int _primeiroNaoVisto(List<StorySocial> stories, String meuCpfLimpo) {
    if (meuCpfLimpo.isEmpty) return 0;
    final idx = stories.indexWhere(
      (s) => !s.visualizadoPorCpfs
          .map((c) => c.replaceAll(RegExp(r'\D'), ''))
          .contains(meuCpfLimpo),
    );
    return idx >= 0 ? idx : 0;
  }

  @override
  Widget build(BuildContext context) {
    if (storiesPorAutor.isEmpty && contaAtual == null) {
      return const SizedBox.shrink();
    }

    final meuCpfLimpo = meuCpf.replaceAll(RegExp(r'\D'), '');
    final meusStories = meuCpfLimpo.isNotEmpty
        ? (storiesPorAutor[meuCpfLimpo] ?? const <StorySocial>[])
        : const <StorySocial>[];

    final naoVistos = <MapEntry<String, List<StorySocial>>>[];
    final jaVistos = <MapEntry<String, List<StorySocial>>>[];
    for (final entry in storiesPorAutor.entries) {
      if (entry.key == meuCpfLimpo) continue;
      if (_temNaoVisto(entry.value, meuCpfLimpo)) {
        naoVistos.add(entry);
      } else {
        jaVistos.add(entry);
      }
    }
    final ordenados = [...naoVistos, ...jaVistos];
    final gruposOrdenados = ordenados.map((e) => e.value).toList();

    void abrirCamera() {
      if (contaAtual == null) return;
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (ctx) => CameraCriacaoView(
            theme: theme,
            autor: contaAtual!,
            ativa: true,
            onVoltarPerfil: () => Navigator.of(ctx).pop(),
          ),
        ),
      );
    }

    return SizedBox(
      height: 76,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        children: [
          if (contaAtual != null)
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: GestureDetector(
                onTap: () {
                  if (meusStories.isEmpty) {
                    abrirCamera();
                  } else {
                    DialogVisualizarStory.mostrar(
                      context,
                      theme: theme,
                      story: meusStories.first,
                      stories: meusStories,
                      ehAutor: true,
                      usuarioLogado: contaAtual,
                    );
                  }
                },
                onLongPress: abrirCamera,
                child: SizedBox(
                  width: 58,
                  child: Column(
                    children: [
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(2),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: meusStories.isNotEmpty
                                    ? theme.buttonColor
                                    : theme.borderColor.withValues(alpha: 0.45),
                                width: meusStories.isNotEmpty ? 2.2 : 1.4,
                              ),
                            ),
                            child: _AvatarAutorStory(
                              theme: theme,
                              fotoAutor: contaAtual!.fotoExibicao,
                              rotuloAutor: contaAtual!.nomeExibicao,
                              raio: 22,
                            ),
                          ),
                          Positioned(
                            right: -2,
                            bottom: -2,
                            child: GestureDetector(
                              onTap: abrirCamera,
                              child: Container(
                                width: 20,
                                height: 20,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: theme.buttonColor,
                                  border: Border.all(
                                    color: theme.backgroundColor,
                                    width: 2,
                                  ),
                                ),
                                child: Icon(
                                  Icons.add,
                                  size: 13,
                                  color: theme.buttonTextColor,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Seu story',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.getTextStyle(
                          fontSize: 10,
                          color: theme.secondaryTextColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          for (var i = 0; i < ordenados.length; i++)
            Builder(
              builder: (_) {
                final entry = ordenados[i];
                final cpfAutor = entry.key;
                final storiesAutor = entry.value;
                final naoVisto = _temNaoVisto(storiesAutor, meuCpfLimpo);
                final idxInicial = _primeiroNaoVisto(storiesAutor, meuCpfLimpo);
                final primeiro = storiesAutor[idxInicial];
                final conta = buscarContaPorCpf(cpfAutor);
                final foto = (conta?.fotoExibicao.isNotEmpty ?? false)
                    ? conta!.fotoExibicao
                    : primeiro.autorFoto;
                final nome = (conta?.nomeExibicao.isNotEmpty ?? false)
                    ? conta!.nomeExibicao
                    : (primeiro.autorNome.isNotEmpty
                        ? primeiro.autorNome
                        : 'Story');

                return Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: GestureDetector(
                    onTap: () => DialogVisualizarStory.mostrar(
                      context,
                      theme: theme,
                      story: primeiro,
                      stories: storiesAutor,
                      indiceInicial: idxInicial,
                      ehAutor: false,
                      usuarioLogado: contaAtual,
                      gruposStories: gruposOrdenados,
                      indiceGrupoInicial: i,
                    ),
                    child: SizedBox(
                      width: 58,
                      child: Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(2),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: naoVisto
                                    ? theme.buttonColor
                                    : theme.borderColor.withValues(alpha: 0.45),
                                width: naoVisto ? 2.2 : 1.5,
                              ),
                            ),
                            child: _AvatarAutorStory(
                              theme: theme,
                              fotoAutor: foto,
                              rotuloAutor: nome,
                              raio: 22,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            nome,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.getTextStyle(
                              fontSize: 10,
                              color: naoVisto
                                  ? theme.textColor
                                  : theme.secondaryTextColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}

class _AvatarAutorStory extends StatelessWidget {
  final AppTheme theme;
  final String fotoAutor;
  final String rotuloAutor;
  final double raio;

  const _AvatarAutorStory({
    required this.theme,
    required this.fotoAutor,
    required this.rotuloAutor,
    this.raio = 13,
  });

  Widget _buildFallback() {
    final inicial = rotuloAutor.trim().isNotEmpty
        ? rotuloAutor.trim()[0].toUpperCase()
        : '?';

    return CircleAvatar(
      radius: raio,
      backgroundColor: theme.borderColor.withValues(alpha: 0.35),
      child: Text(
        inicial,
        style: theme.getTextStyle(
          fontSize: 11,
          fontWeight: FontWeight.bold,
          color: theme.textColor,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final providerDireto = ImagemService.obterImageProvider(fotoAutor);
    if (providerDireto != null) {
      return CircleAvatar(
        radius: raio,
        backgroundColor: theme.borderColor.withValues(alpha: 0.35),
        backgroundImage: providerDireto,
      );
    }

    if (fotoAutor.trim().isEmpty) {
      return _buildFallback();
    }

    return FutureBuilder<String?>(
      future: TimelineService.resolverCaminhoMidia(fotoAutor),
      builder: (context, snapshot) {
        final caminho = snapshot.data;
        if (caminho != null && caminho.isNotEmpty) {
          final prov = ImagemService.obterImageProvider(caminho);
          if (prov != null) {
            return CircleAvatar(
              radius: raio,
              backgroundColor: theme.borderColor.withValues(alpha: 0.35),
              backgroundImage: prov,
            );
          }
        }
        return _buildFallback();
      },
    );
  }
}
