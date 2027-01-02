---
name: producao-videos-nous
description: Use sempre que for planejar, roteirizar, ilustrar ou animar vídeos verticais (9:16) da série oficial do Nous em D:\Nous\nous-videos, garantindo a estética minimalista P&B oficial do Nous, o personagem Leo frontal/firme/sério com movimentação pura da máscara, sincronia milimétrica e motor Chrome Canvas 2D + FFmpeg em 2 passos.
---

# Skill: Produção de Vídeos Oficiais do Nous (Padrão Validado EP 01 v5)

## 1. Quando ativar
Use esta skill em **toda** criação de roteiro, storyboard, recorte de sprites, tratamento de áudio, legenda, capa ou renderização de vídeo em `D:\Nous\nous-videos\`.

## 2. Leitura Obrigatória Antes de Produzir
Antes de escrever qualquer linha de código ou roteiro de vídeo, leia:
1. **Manual Técnico Definitivo da IA:** `D:\Nous\nous-videos\GUIA_IA_PRODUCAO.md` (contém o passo a passo completo, parâmetros exatos do motor, lista de poses/expressões aprovadas e todas as armadilhas já resolvidas no Episódio 1).
2. **Folha de Estilo Oficial:** `D:\Nous\nous-videos\FOLHA_DE_ESTILO.md`.
3. **Catálogo do Personagem Leo:**
   - Posições (`01–144` recortadas): `D:\Nous\nous-videos\Personagens\Leo\Sprites Posições\CATALOGO_POSICOES_LEO.md`
   - Expressões rubber hose (`144/144` recortadas): `D:\Nous\nous-videos\Personagens\Leo\Sprites Expressões Faciais rubber hose\CATALOGO_EXPRESSOES_RUBBER_HOSE.md`
4. **Referência de código do motor aprovado:** `D:\Nous\nous-videos\studio_ep01\` (`render_runner.mjs`, `leo_animator.js`, `scenes_ep01.js`, `index.html`).
5. **Organização obrigatória por episódio (`epXX/`):** sempre separe arquivos em subpastas relativas ao episódio (`gravacoes/epXX/`, `audio/epXX/`, `legendas/epXX/`, `imagens/epXX/`, `scripts/epXX/`, `exportados/EP XX - .../`) e limpe resquícios brutos/temporários (`_tmp_*`, `__pycache__/`, transcrições brutas antigas) mantendo apenas o conteúdo já lapidado e concluído.

## 3. Estética Oficial Nous Studios (Inegociável)
1. **Paleta:** fundo preto absoluto `#000000`, superfícies grafite `#0A0A0C` / `#121216`, texto principal branco puro `#FFFFFF`, texto secundário cinza editorial `#A3A3A3`, bordas finas `1px` em `rgba(255,255,255,0.22)`. **Proibido** vermelho gritante ou grades tecnológicas genéricas.
2. **Tipografia:** **`Belleza`** (`d:\Nous\nous\assets\fonts\Belleza-Regular.ttf`) carregada via `@font-face` no Chrome Skia Canvas 2D. Rótulos/pílulas pequenos no mínimo **`24–30 px`** para leitura confortável no celular.
3. **Logo oficial e capa no Frame 0:** círculo minimalista **`(N)`** (`D:\Nous\nous-videos\imagens\nous_logo_oficial.png`). **O primeiro frame (frame `0`) de todo vídeo DEVE ser a capa oficial (`epXX_capa_oficial.png`)** para exibição no YouTube Shorts, seguido da vinheta inicial animada (~`3,2s`, baseada em `nous_card_oficial.png`) e encerramento institucional limpo.
4. **Fusão limpa no preto:** artes/ilustrações escuras ou P&B sobrepostas ao fundo usam `ctx.globalCompositeOperation = 'lighten'` (ou máscara radial suave) para nunca deixar caixas retangulares visíveis.
5. **Regra de escrita:** escrever sempre a palavra **`e`** (nunca o símbolo `&`).

## 4. Regras Definitivas do Personagem Leo (Validadas pelo Criador)
1. **Cor original preservada:** manter o Leo **colorido** sobre o fundo `#000000`, com rim-light branco suave e sombra de contato elíptica.
2. **100% DE FRENTE em vídeos explicativos:** nunca girar o Leo para perfil ou 3/4 sem motivo de diálogo em cena. Usar apenas poses frontais verificadas (`01, 02, 03, 04, 07, 11, 12, 14, 15, 16, 17, 20, 21, 24, 25, 27, 30, 33, 36, 40, 43, 50, 70, 72, 73–120, 135, 136, 138, 144`; preferir `27`, `85–90` e `20` quando ele está à esquerda apresentando conteúdo à direita; usar `121–126` / `127–132` para ciclos de caminhada/corrida).
3. **Corpo 100% FIRME:** **ZERO** balanço lateral, **ZERO** quique de cabeça, **ZERO** squash/stretch gelatinoso ("boneco mole" foi rejeitado).
4. **Fala na balaclava SEM DESENHAR BOCA:** **NUNCA** desenhar boca, elipse ou linha por cima da máscara. Usar exclusivamente a deformação sutil em 12 faixas horizontais do próprio tecido central da balaclava (`leo_animator.js`) orientada pelo envelope RMS da voz + piscadas naturais (`13 → 14 → 15 → 14 → 13`).
5. **Tom sério obrigatório:** **PROIBIDO** usar expressões fofinhas/cartoon (`exp_46` lâmpada, `exp_45` interrogação, `exp_68` piscadela, `exp_52` sorrisinho). Usar expressões sérias/firmes/reflexivas (`48, 13, 47, 11, 57, 43, 60, 72`) e sempre auditar visualmente sprites novos (as folhas reais `49–72` diferem da tabela antiga).
6. **Sobreposição invisível cabeça-corpo (pescoço sem bug):** eliminar os `14%` inferiores do sprite de expressão dentro da balaclava preta com âncora firme na gola do moletom, **mantendo o warp da fala restrito acima do queixo** e preenchendo qualquer fresta na nuca/gola para zero glitch no pescoço ao trocar pose ou expressão (conferir em `--audit-stills`).

## 5. Legendas, Sincronia e Áudio (Padrão Aprovado)
1. **Legendas confortáveis de 2 linhas (NUNCA piscantes):** agrupar em cláusulas naturais de **6 a 10 palavras (~46–54 caracteres, `2,4s–4,3s` na tela)** divididas em 2 linhas equilibradas (`scripts/gerar_legendas_v3.py`), mantendo o bloco firme enquanto a pílula branca invertida percorre a palavra falada (buscar a palavra ativa em `lines.flat()` e manter `gap = 20–24 px`).
2. **Sincronia absoluta (ZERO adiantamento):** todo card, texto, tela do app, imagem e troca de pose dispara no timestamp exato da palavra falada no JSON word-level do Whisper (`--model base --initial_prompt "..."`) alinhado ao texto oficial via `SequenceMatcher`.
3. **Voz de estúdio auditada:** denoiser espectral do próprio silêncio inicial + de-click + cortes cirúrgicos em vales RMS (`<= -50 dB`) com crossfade `20–22ms` + EQ/compressor/limiter + `loudnorm -16 LUFS` — **sempre ouvir o master com `read_file` antes de renderizar**.
4. **Trilha sonora real (nunca sintetizar música artificial):** usar os stems reais de `D:\Nous\nous-videos\trilha sonora\` com *vocal pocket EQ*, *auto-ducking*, início limpo (pulando intros ruidosas), *drop* dramático nas frases-chave e emenda *beat-matched* por correlação de subgrave (`<180 Hz`) para o vocal de encerramento entrar naturalmente logo após a última palavra do narrador (sem atraso e respeitando o teto de **3 minutos**).

## 6. Fluxo Técnico de Renderização e Auditoria
1. **Motor vencedor:** **Node.js + Chrome Headless Skia Canvas 2D (`1080×1920 @ 30 fps`)** enviando buffers RGBA via HTTP local para o FFmpeg (~14 fps, ~6 min para 3 min de vídeo).
2. **FFmpeg 9.1 (Windows) SEMPRE em 2 passos:**
   - Passo A: pipe `rawvideo` RGBA sem áudio (`-an`, `libx264`, `-crf 17`, `yuv420p`) → `.mp4` temporário.
   - Passo B: mux vídeo + áudio (`-c:v copy -c:a aac -ac 2 -b:a 192k -movflags +faststart`, **sem `-shortest`**).
3. **Auditoria obrigatória antes de renderizar o vídeo completo:** rodar `--audit-stills` nos quadros críticos, inspecionar cada quadro visualmente com `read_file`, e após o `--full` gerar e inspecionar a folha de contato (`tile=4x4`) + ouvir o áudio final.
