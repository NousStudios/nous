---
name: producao-videos-nous
description: Use sempre que for planejar, roteirizar, ilustrar ou animar vídeos verticais (9:16) da série oficial do Nous em D:\Nous\nous-videos, garantindo a estética minimalista P&B oficial do Nous, personagens 2D com contorno preto em cenários 3D e animação orgânica sem cenas estáticas.
---

# Skill: Produção de Vídeos Oficiais do Nous (2D em 3D · Estética Oficial)

## 1. Quando ativar
Use esta skill em **toda** criação de roteiro, storyboard, personagem, cenário 3D ou renderização de vídeo em `D:\Nous\nous-videos\`.

## 2. Referências Obrigatórias (ler antes de produzir)
- **Biblioteca Visual:** `D:\Nous\nous-videos\biblioteca\README.md`
  - Personagens, expressões (`E01`–`E09`) e movimentos (`M01`–`M10`): `biblioteca/personagens/CATALOGO_PERSONAGENS.md`
  - Cenários 3D, 3 camadas de profundidade e luz: `biblioteca/cenarios_3d_profundidade/CATALOGO_CENARIOS_3D.md`
  - Props, UI, paletas medidas e conversão Nous: `biblioteca/elementos_e_cores/CATALOGO_ELEMENTOS_E_CORES.md`
  - Guia técnico de integração 2D + 3D: `biblioteca/referencia_estilo_2d_3d/GUIA_ESTILO_2D_EM_3D.md`
- **Folha de Estilo Oficial:** `D:\Nous\nous-videos\FOLHA_DE_ESTILO.md`
- **Personagens do Projeto (sem duplicatas em `biblioteca/`):**
  - **Leo (narrador de balaclava):** `D:\Nous\nous-videos\personagem\leo\leo_v2_olhar_direto.jpg` (e `leo_v1.jpg`)
  - **Trabalhador comum (prólogo):** `D:\Nous\nous-videos\personagem\trabalhador\trabalhador_v1.jpg`
  - **Figurantes (terminal e ônibus):** `D:\Nous\nous-videos\personagem\figurantes\figurantes_terminal_v1.jpg`
- **Curvas de Movimento (referência de easing):** `D:\Nous\nous-videos\referencias\Curvas de movimento.png`

## 3. Regras Inegociáveis da Estética Oficial Nous
1. **Fundo absoluto `#000000`**, elementos em **branco puro `#FFFFFF`** e **cinza editorial `#A3A3A3`**, divisórias finas `1px` em `rgba(255,255,255,0.22)`. **Proibido** vermelho gritante ou grades tecnológicas genéricas.
2. **Tipografia oficial:** **`Belleza`** (`d:\Nous\nous\assets\fonts\Belleza-Regular.ttf`) para marca, títulos, telas do app e legendas.
3. **Logo oficial:** círculo minimalista **`(N)`** (`D:\Nous\nous-videos\animacoes\nous_logo_oficial.png`).
4. **Componentes de UI:** botões, campos e etiquetas em formato **pílula (`rounded-full`) com borda fina branca `1px`**, idênticos à tela de login e ao site `nousstudios.com.br`.
5. **Regra de escrita:** sempre usar a palavra **`e`** (nunca `&`).

## 4. Regras de Animação (Proibido Slideshow Estático)
1. **Separar Cenário 3D e Personagem 2D:** nunca gerar uma única imagem congelada com o personagem preso dentro dela só para dar *zoom*. O cenário 3D (com *foreground / midground / background*) fica em uma camada, e o personagem 2D com contorno preto uniforme (`4–6 px` em 1080p) é animado por cima com **sombra de contato** e **rim light** sutil.
2. **Movimento real a 30 fps:**
   - Troca de ângulo de câmera a cada **2 a 4 segundos** (geral → médio → close de reação → detalhe de objeto → *over-the-shoulder*).
   - Personagens sempre vivos: piscar natural a cada 3–4 s, troca de expressão (`E01`–`E09`), gestos de braço/mão (`M01`–`M10`), respiração e balaclava/boca reativa ao envelope RMS real da voz.
3. **Zero imagens repetidas:** cada cena do episódio tem visual exclusivo; apenas o personagem-guia de balaclava (e o trabalhador comum no prólogo) retorna ao longo da narrativa.
4. **Legendas:** 1 a 3 palavras por bloco no terço inferior (`y ≈ 1565`), fonte `Belleza`, branco puro com contorno escuro limpo e destaque da palavra atual em **pílula branca invertida** (texto preto).

## 5. Fluxo Obrigatório por Episódio
1. **Roteiro e aprovação:** montar/atualizar `roteiros/epXX_storyboard.md` e aprovar com o desenvolvedor **antes** de renderizar.
2. **Áudio real masterizado:** limpar erros/pausas com corte cirúrgico nos vales RMS, aplicar *highpass*, redução leve de ruído, compressão e `loudnorm -16 LUFS`, e extrair timestamps palavra por palavra com Whisper.
3. **Teste curto de validação (10–15 s):** renderizar e revisar visualmente antes de disparar o episódio completo (~2m50s, sempre ≤ 3 min para Reels/Shorts/TikTok).
4. **Renderização FFmpeg sem deadlock (Windows / FFmpeg 9+):** nunca misturar `-f rawvideo -i -` (pipe stdin) com `-i audio.wav` ou usar `-shortest` com áudio mono AAC no FFmpeg 9.1 (pode travar em loop infinito). Sempre encodar em dois passos: (A) pipe apenas de vídeo para um `.mp4` temporário e (B) muxar vídeo + áudio com `-c:v copy -c:a aac -ac 2 -b:a 192k -movflags +faststart` (sem `-shortest`, garantindo mesma duração em vídeo e áudio).
5. **Auditoria quadro a quadro:** sempre gerar folha de contato (`-fps_mode vfr`, `tile=...`) do `.mp4` renderizado e inspecionar visualmente antes de entregar.
