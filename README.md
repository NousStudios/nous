<a id="english"></a>

<p align="left">
  <a href="#english"><img src="https://raw.githubusercontent.com/lipis/flag-icons/main/flags/4x3/us.svg" alt="English" width="24" /></a>
  &nbsp;
  <a href="#portugues"><img src="https://raw.githubusercontent.com/lipis/flag-icons/main/flags/4x3/br.svg" alt="Português do Brasil" width="24" /></a>
</p>

# Nous

**The State in the hands of the people, as software.**

<img src="https://raw.githubusercontent.com/lipis/flag-icons/main/flags/4x3/br.svg" alt="Brasil" width="20" /> An open-source Brazilian SuperApp for commercial and social self-management — built on Brazilian Platformism 🏴‍☠️

🔗 **Links:** [nousstudios.com.br](https://www.nousstudios.com.br) · **Versão atual:** `v1.2.26 (Build 228)` · **Releases:** [GitHub Releases](https://github.com/NousStudios/nous/releases)

---

## What is Nous?

In plain terms: **Nous is a free, open-source SuperApp** built so ordinary people, workers, and local businesses can organize their work, sell products, chat, share media, and manage money **without depending on Big Tech platforms or opaque bosses**.

*Nous* (νοῦς) is Ancient Greek for intellect — the faculty that orders scattered sensations into clear understanding. Instead of forcing you to juggle ten different apps that spy on you and hide how things work, Nous brings everything into one place:

- **Run a store or cooperative together:** Point of Sale (PDV), inventory, cash drawer shifts, open restaurant tables, store credit (`À Prazo`), thermal receipt printing, and cooperative finances where **every worker sees the exact same numbers as the owner**.
- **Talk and order without intermediaries:** WhatsApp-style messaging with an interactive **"Order Here"** catalog inside store chats, delivery & read checkmarks, voice notes, photos, and receipts.
- **Discover what is around you:** An interactive OpenStreetMap with local stores, products, services, community projects, and turn-by-turn routes — no ad-driven ranking.
- **Share culture without addiction:** A social timeline with photos, Reels-style videos, music with lyrics & chords, PDFs, books, writings, and 24-hour stories — **with zero engagement-trap algorithms**.
- **Works offline and syncs over local Wi-Fi:** Your PC at the counter and phones in the same room talk directly to each other over Wi-Fi, even if the internet goes down.

---

## Why It's Different

- **Radical Transparency:** Workers and partners see real revenue, costs, expenses, and cash drawer logs. Every sensitive action leaves an audit trail (`RegistroAcao`).
- **Mutual Consent, Not Dictatorship:** Owners cannot expel other owners without mutual consent; partners cannot demote partners unilaterally.
- **Sovereign Identity:** Your identity belongs to your Brazilian Tax ID (`CPF`), not to a specific phone or cloud login. Sensitive personal fields are blurred by default and only revealed when you allow it.
- **Zero Engagement Traps:** No infinite dopamine loops, no hidden ads, no selling your attention.

---

## Nous Studios & The Brazilian Platformism Ecosystem

Built on **Brazilian Platformism** (inspired by the 1926 *Organizational Platform*), this ecosystem connects three real-world fronts:

1. **The Technology — Nous SuperApp:** Free, open-source infrastructure for self-managed businesses and communities.
2. **The Living Practice — Laricas:** A real worker-managed delivery eatery (açaí, cupuaçu, and restaurant) already running on Nous and sponsoring local street rap battles like *Batalha dos Vagalumes*.
3. **Cultural & Game Creation — Nous Studios:** Independent tech and game studio (future projects: *Friends vs Pigs* on mobile and *Arkhein* on PC).

### Media, Contributing & Supporting The Project

- Theoretical writings, the book *Nous* (work in progress), and the 40-minute manifesto video **"Ei, TRABALHADOR! Este vídeo te INTERESSA!"** (plus the 22-episode series) are linked at [linktr.ee/nous72](https://linktr.ee/nous72).
- **Want to help build Nous?** Join our Discord via Linktree and introduce yourself in `#apresentação` (tell us who you are, your background, and why you want to build with us). Code reviews, bug reports, and honest architectural feedback are genuinely welcome.

#### Securing Our Means of Production

To grow this ecosystem with **100% political and technical independence** — without bowing to corporate investors — **Nous Studios needs to own its physical instruments of labor**. Under our founding rule of **Radical Transparency**, every cent and every component is accounted for openly:

- **Ongoing Operational Costs:** AI agents & dev tools (**R$ 1,100 / year**) + Dedicated internet connection (**R$ 280 / month**).
- **Future Legal Protection (INPI Brazil):** ~**R$ 440** for trademark registration + **R$ 185** for official software registration.
- **1st Production Workstation Goal — R$ 17,000 (~$3,000 USD):**
  - High-end multi-core CPU (for compiling desktop & mobile builds fast without bottlenecks)
  - **64 GB DDR5 RAM** (to run local servers, emulators, and multi-device tests simultaneously)
  - **16 GB VRAM GPU** (for local AI tooling, media processing, and future game development)
  - **2 TB NVMe SSD** (high-speed storage for source trees, builds, and local datasets)
  - **3x 27" IPS monitors** on a **triple gas-spring arm** (paired with our existing studio desk)

What matters most is **securing each piece**. You can support financially or by directly donating any component from the list:

> **PIX Key (Brazil):** `nousstudios72@gmail.com`  
> *(Recipient: Leonardo Tadeu Dalosa)*

*(International contribution channels for foreign currencies coming soon. To arrange direct hardware donations, write to `nousstudios72@gmail.com` — every piece puts technology directly in the hands of the working class.)*

---

## What Works Today (Feature Modules)

- **Identity & Privacy (`auth`):** CPF-anchored accounts, universal privacy masking (`123.•••.•••-••`) with eye toggle, multiple accounts per device, mobile biometric unlock, `@username`, Google OAuth e-mail verification, and granular data privacy with deliberative access requests.
- **Search, Map & Community (`busca`):** OpenStreetMap + Photon geocoding + OSRM 3D turn-by-turn routing, voice search, marketplace product/service search sorted by distance, live opt-in user sharing, product reviews, and community projects pinned directly on the map.
- **Social Network & Universal Player (`timeline`):** Multi-format posts (photo carousels, `media_kit` videos/Reels, music with chords/tabs, native PDF reader with **PPS/RSVP speed-reading + paginated Traditional mode**, books, writings, quotes/reposts), 24h stories & highlights, Discovery ("Para você" / "Seguindo") feeds, Post Insights, and persistent mini-player.
- **Messaging & Self-Service (`chat`):** 0ms optimistic send, offline outbox, 4-stage delivery/read checkmarks, star/pin/react/edit/60s-delete, strict Store vs. Personal scope isolation, WebRTC calls, communities/broadcast lists, and interactive in-chat store ordering.
- **Participatory PDV (`pdv`):** 6 profile types (**Standard Store**, **Restaurant**, **Freight/Rides**, **Education/Teacher**, **Health/Clinic**, and **Public Service/Collective**); variants, component groups, featured items (`Destaques na loja`), multi-unit stock (`un`/`g`/`ml`) with full SQLite Kardex, scheduled recurring orders (`PedidosProgramados`), "Concluídos" daily tab, cash drawer shifts (`TurnoCaixa`), cooperative DRE with PDF & CSV export, 58mm/80mm thermal printing, full-screen Cashier Counter Mode (`Modo Balcão`), **public Web Catalog (`/catalogo` / `/cardapio`)** with km-based delivery fee tiers, required CPF, web scheduling & provisional order chat, and **1-click Cloudflare Tunnel** (domain & token isolated per store).
- **Autonomous Freight & Rides (`delivery`):** Digital CNH & CRLV-e validation, exclusive online toggle per CPF, live map dispatch with 4-digit confirmation code, and route expense/receivable tracking.
- **Deliberative Notifications (`notificacoes`) & Cart (`compras`):** Store-isolated alerts, interactive low-stock replenishment, mutual-consent governance requests, and unified multi-store cart & purchase history.
- **Ágora, Self-Management & Public Services (`autogestao`):** Direct democracy Ágora (justified public voting on community projects and proposals), Social Folders (`Pastas Sociais`) with transparent budgets, **Cargos Timeline** (`TipoFeedSocial.cargos`) and composite Professional Profiles, plus the **Dialectical Trinity** (*Requester ↔ Provider ↔ Management*) across 16 Public Service areas — with full **Education** (Alura + Discord-style courses, WebRTC screen sharing, private grades) and **Health** (scheduling, teleconsultation, strictly confidential medical records) modules.

---

## Technical Architecture (For Developers & AI Assistants)

- **Stack:** Flutter / Dart, `Provider` (`AuthProvider`, `PdvProvider`, `NotificacoesProvider`), local `SQLite` in WAL mode (`sqflite_common_ffi` via `BancoDadosService`), WebSockets + REST (`HttpServer` / `HttpClient`) + multi-interface UDP discovery.
- **Feature-First & Anti-Monolith Rule:** Code lives under `lib/src/features/<feature>/` (`controllers/`, `models/`, `providers/`, `services/`, `views/`) and `lib/src/core/`. Hard ceiling of **500–800 lines per `.dart` file**.
- **Three-Scope Persistence & Real-Time Sync:**
  1. **Device-Local (Hardware/Infra):** Stored in `SharedPreferences` or local-only `preferencias_usuario` keys (last login CPF, last server IP/port, device name, biometrics, OAuth secrets, sync cursors, and physical printer hardware `tipoConexao`/`nomeImpressora`/`enderecoRede`). Never overwritten by remote devices.
  2. **Citizen / CPF Scope (Real-Time):** `UsuarioNous` (`/api/usuario`, `usuario_atualizado`) and `PreferenciasSoberanasService` (`preferencias_cpf_sync` via `SincronizadorPreferenciasRede` + `aoAtualizarRemotas` stream), syncing themes/fonts (`ThemeController`), revealed private fields, map preferences, pending cart, muted threads, accepted chat requests, and notification dismissals live across all devices of the same CPF.
  3. **Store / Collective Scope (Mesh + Outbox):** `ConsolidadorLojaLocal` merges store updates with **LWW (`dadosAtualizadosEm`) + tombstones (`LojasExcluidasService` / `lojas_excluidas_nous`) + monotonic `PagamentoFiado` summation** (parallel partial debt payments never regress). Offline mutations queue in `OutboxPdvService` (multi-store), `ChatOutboxERecibosService`, and `OutboxMidiaService`, draining automatically on reconnect.
- **Local-First vs. Future Federated Ledger:** Daily operations run at 60 fps on SQLite WAL + WebSockets (with continuous Android background sync service). A future federated/cryptographic ledger layer builds on top of the active `autogestao` module and planned `banco` module.

### Project Structure

```text
lib/
├── main.dart
└── src/
    ├── core/        # BancoDadosService, PreferenciasSoberanasService, ThemeController, shared widgets
    └── features/
        ├── auth/          # CPF identity, UsuarioNous, privacy, biometrics, validation
        ├── autogestao/    # Ágora voting, Social Folders, Cargos timeline, Public Services (Education & Health)
        ├── busca/         # OpenStreetMap, Photon/OSRM routing, marketplace search, community projects
        ├── chat/          # WebSocket/SQLite messaging, outbox, WebRTC calls, self-service ordering
        ├── compras/       # Multi-store cart service & package effect helper (UI/wallet currently under pdv/)
        ├── delivery/      # Autonomous freight & rides, CNH/CRLV-e, live dispatch
        ├── notificacoes/  # Deliberative governance, store-isolated alerts, invites
        ├── pdv/           # POS, stock, cash drawer, finance, thermal printing, Wi-Fi mesh
        └── timeline/      # Feeds, stories, video/audio/PDF players, delta sync
```

*(Planned module: `banco/`.)*

## Running Locally & Build Requirements

- **Requirements:** Flutter SDK with **Dart `^3.11.4`** (see `pubspec.yaml`), Windows (primary desktop target) and/or Android.
- **Run in dev mode:** `flutter pub get` then `flutter run`.
- **Verification scripts:** `scripts/verificar.ps1` and `scripts/verificar_padrao_visual.ps1`.
- **Release installers (Windows `.exe`/`.zip` + Android `.apk`):** `powershell -ExecutionPolicy Bypass -File "scripts/gerar_instalador.ps1"` (see `docs/build-e-distribuicao.md`).

## Nerd Trivia & Project Stats

- **Production Codebase (`lib/`):** **298,856 lines of Dart** across **1028 source files**.
- **Automated Test Suite (`test/`):** **603 automated tests** passing across **96 test files**, covering SQLite WAL persistence, per-CPF data isolation, HTTP Ed25519 authentication, fail-closed E2EE health/education records, store deletion tombstones, monotonic partial credit (`À Prazo`) and cash drawer closing merging, real-time preference/theme sync, thermal printer hardware/config separation, and concurrent REST/WebSocket stress tests.
- **Zero-Cloud Runtime:** Runs 100% offline with automatic daily JSON backups, self-healing P2P media mesh, and zero Big Tech API dependencies.

---

<a id="portugues"></a>

<p align="left">
  <a href="#english"><img src="https://raw.githubusercontent.com/lipis/flag-icons/main/flags/4x3/us.svg" alt="English" width="24" /></a>
  &nbsp;
  <a href="#portugues"><img src="https://raw.githubusercontent.com/lipis/flag-icons/main/flags/4x3/br.svg" alt="Português do Brasil" width="24" /></a>
</p>

## <img src="https://raw.githubusercontent.com/lipis/flag-icons/main/flags/4x3/br.svg" alt="Brasil" width="20" /> PORTUGUÊS DO BRASIL

# Nous

**O Estado na mão do povo, como um software.**

<img src="https://raw.githubusercontent.com/lipis/flag-icons/main/flags/4x3/br.svg" alt="Brasil" width="20" /> Um SuperApp brasileiro livre e de código aberto para autogestão comercial e social — construído sobre o Plataformismo Brasileiro 🏴‍☠️

🔗 **Links:** [nousstudios.com.br](https://www.nousstudios.com.br) · **Versão atual:** `v1.2.26 (Build 228)` · **Releases:** [GitHub Releases](https://github.com/NousStudios/nous/releases)

---

## O que é o Nous?

Em linguagem simples: **o Nous é um SuperApp gratuito e de código aberto** feito para que trabalhadores, cidadãos e comércios locais consigam trabalhar, vender, conversar, se encontrar e cuidar do próprio dinheiro **sem depender de Big Techs nem de patrões opacos**.

*Nous* (νοῦς) vem do grego antigo e significa intelecto — a mente que organiza os dados soltos em compreensão. Em vez de te obrigar a usar dez aplicativos diferentes que vigiam seu tempo e escondem como tudo funciona, o Nous junta tudo num só lugar:

- **Gerencie uma loja ou cooperativa de forma justa:** Ponto de Venda (PDV), estoque, turnos de caixa, mesas de restaurante, controle de fiado (`À Prazo`), impressão térmica e financeiro onde **todo trabalhador vê os mesmos números que o dono**.
- **Converse e peça direto pelo chat:** Mensageria estilo WhatsApp com botão **"Fazer Pedido"** dentro da conversa com a loja, confirmações de entrega e leitura, áudios, fotos e envio de comandas.
- **Descubra o comércio e a comunidade ao redor:** Mapa interativo (OpenStreetMap) com lojas, produtos, serviços, rotas 3D e projetos comunitários criados direto no mapa — sem algoritmo pago para esconder ninguém.
- **Rede social sem vício:** Timeline com fotos, vídeos estilo Reels, músicas com letra e cifra, leitor de PDFs, livros, escritos e stories de 24h — **sem armadilhas de engajamento**.
- **Funciona sem internet e sincroniza pelo Wi-Fi:** O computador do balcão e os celulares conectados no mesmo Wi-Fi se atualizam em tempo real (inclusive temas, configurações, pedidos e mensagens), mesmo se a internet cair.

---

## Por que é diferente

- **Transparência Radical:** Trabalhadores e sócios enxergam faturamento, custos, despesas e movimentações do caixa. Toda ação importante deixa registro de auditoria (`RegistroAcao`).
- **Consentimento Coletivo, Sem Ditadura:** Dono não exclui outro dono sem aceite mútuo; sócio não rebaixa sócio unilateralmente.
- **Identidade Soberana pelo CPF:** Seus dados pertencem ao seu CPF, não ao aparelho. Informações pessoais sensíveis ficam borradas por padrão e só aparecem quando você autoriza.
- **Zero Armadilhas de Engajamento:** Sem rolagem infinita viciante, sem anúncios ocultos e sem venda da sua atenção.

---

## Nous Studios e o Ecossistema do Plataformismo Brasileiro

Baseado no **Plataformismo Brasileiro** (inspirado na *Plataforma Organizacional* de 1926), o ecossistema une três frentes reais:

1. **A Tecnologia — Plataforma Nous:** Ferramenta livre e gratuita para gestão horizontal e comunicação comunitária.
2. **A Prática Real — Laricas:** Restaurante delivery autogerido pelos trabalhadores (focado em açaí, cupuaçu e refeições) que **já opera no Nous** e apoia a cultura local, como a batalha de rima *Batalha dos Vagalumes*.
3. **Criação Tecnológica e Cultural — Nous Studios:** Estúdio anarcocomunista de tecnologia e jogos (projetos futuros: *Friends vs Pigs* para celular e *Arkhein* para PC).

### Mídia, Contribuições e Apoio ao Projeto

- O livro *Nous* (em produção), o vídeo de 40 minutos **"Ei, TRABALHADOR! Este vídeo te INTERESSA!"** e a série de 22 episódios estão no [linktr.ee/nous72](https://linktr.ee/nous72).
- **Quer ajudar a construir o Nous?** Entre no Discord pelo Linktree e apresente-se em `#apresentação` (conte quem você é, sua experiência e por que quer construir junto). Revisões de código, testes e críticas honestas são muito bem-vindas.

#### A Conquista dos Meios de Produção

Para que esse ecossistema cresça com **total independência política e tecnológica** — sem depender de investidores nem de capitais burgueses —, a **Nous Studios precisa conquistar seus próprios instrumentos materiais de trabalho**. Seguindo nosso princípio de **Transparência Radical**, cada centavo e cada peça são abertos à comunidade:

- **Custos Operacionais Contínuos:** Agentes de IA e ferramentas de desenvolvimento (**R$ 1.100,00 / ano**) + Conexão de internet dedicada (**R$ 280,00 / mês**).
- **Proteção Jurídica Futura (INPI):** ~**R$ 440,00** para registro da marca + **R$ 185,00** para registro oficial do software.
- **Meta do 1º Computador de Produção — R$ 17.000,00:**
  - **Processador multi-core high-end** (para compilar builds desktop e Android sem gargalos)
  - **64 GB de RAM DDR5** (para rodar servidor local, emuladores e testes multi-dispositivo ao mesmo tempo)
  - **Placa de vídeo com 16 GB VRAM** (para ferramentas locais de IA, mídia e criação dos futuros jogos do estúdio)
  - **SSD NVMe de 2 TB** (armazenamento rápido para código-fonte, compilações e backups)
  - **3 monitores de 27" IPS em suporte articulado a gás** (integrados à mesa de trabalho já existente no estúdio)

O que mais importa é **conquistarmos cada item dessa lista**. Você pode contribuir financeiramente ou doando diretamente qualquer componente:

> **Chave PIX (E-mail):** `nousstudios72@gmail.com`  
> *(Identificação: Leonardo Tadeu Dalosa)*

*(Em breve disponibilizaremos meios para contribuições em moedas estrangeiras. Para combinar a doação direta de qualquer peça física, escreva para `nousstudios72@gmail.com` — cada contribuição fortalece a soberania tecnológica da classe trabalhadora.)*

---

## O que Já Funciona Hoje (Visão Geral dos Módulos)

- **Identidade e Privacidade (`auth`):** Conta ancorada no CPF, máscara universal (`123.•••.•••-••`) com olho interativo, múltiplas contas por aparelho, biometria no celular, `@username`, verificação de e-mail via Google OAuth e privacidade granular com pedidos de acesso deliberativos.
- **Busca, Mapa e Comunidade (`busca`):** OpenStreetMap + busca fuzzy (Photon) + rotas 3D (OSRM), busca por voz, catálogo comercial ordenado por distância, compartilhamento de localização opcional ao vivo, avaliações de produtos e projetos comunitários no mapa.
- **Rede Social e Player Universal (`timeline`):** Fotos em carrossel, vídeos/Reels (`media_kit`), músicas com letra/cifra/tablatura, leitor nativo de PDF com **modo PPS (RSVP de leitura rápida) + Modo Tradicional paginado**, livros, escritos e republicações, stories de 24h com destaques, feeds "Para você" e "Seguindo", Insights de publicação e mini-player contínuo.
- **Mensageria e Autoatendimento (`chat`):** Envio instantâneo (0 ms) com fila offline, 4 estágios de confirmação (relógio, 1 check, 2 checks cinzas, 2 checks azuis `#34B7F1`), favoritar/fixar/reagir/editar/excluir em até 60s, isolamento estrito entre chat da Loja e chat Pessoal, chamadas WebRTC, comunidades/transmissão e pedidos completos dentro do chat.
- **PDV Participativo (`pdv`):** **6 tipos de perfil** (**Loja Padrão**, **Restaurante**, **Fretes/Viagens**, **Educação/Professor**, **Saúde/Clínica** e **Serviço Público/Coletivo**); variantes, grupos de componentes, destaques na loja (`Destaques`), estoque multivariado (`un`/`g`/`ml`) com Kardex completo no SQLite e baixa automática configurável por loja (`perguntarBaixaEstoqueAoVender`), pedidos programados recorrentes (`PedidosProgramados`), aba **Concluídos** do dia na Gestão, controle de turno de caixa (`TurnoCaixa`), financeiro igualitário com DRE, extrato PDF e exportação CSV, impressão térmica 58mm/80mm, Modo Balcão em tela cheia, operação ágil por teclado (`Tab`, `Enter` com avanço automático de foco, atalhos `F1–F12` e `Ctrl+Enter`), **Catálogo Web público (`/catalogo` / `/cardapio`)** com frete por km, CPF obrigatório, agendamento web e chat provisório por pedido, além de **Túnel Cloudflare em 1 clique** (domínio e token isolados por loja).
- **Fretes e Viagens Autônomos (`delivery`):** Validação de CNH Digital e CRLV-e, alternador online exclusivo por CPF, despacho ao vivo no mapa com código de confirmação de 4 dígitos e relatórios de corridas/gastos.
- **Notificações Deliberativas (`notificacoes`) e Compras (`compras`):** Avisos isolados por loja, reposição de estoque ao toque, aprovações mútuas entre sócios/donos, carrinho unificado por loja e histórico de compras.
- **Ágora, Autogestão e Serviços Públicos (`autogestao`):** Ágora de democracia direta (votação pública justificada em projetos comunitários), Pastas Sociais com orçamento transparente, **Timeline de Cargos** (`TipoFeedSocial.cargos`) e Perfis Profissionais compostos, além da **Trindade Dialética** (*Solicitante ↔ Prestador ↔ Gerência*) nas 16 áreas de Serviços Públicos — com módulos completos de **Educação** (salas estilo Alura + Discord, WebRTC com compartilhamento de tela, notas sigilosas) e **Saúde** (agendamento, teleconsulta e prontuário sob sigilo estrito).

---

## Arquitetura Técnica (Para Desenvolvedores e IAs)

- **Stack:** Flutter / Dart, `Provider` (`AuthProvider`, `PdvProvider`, `NotificacoesProvider`), banco `SQLite` local em modo WAL (`sqflite_common_ffi` via `BancoDadosService`), WebSockets + REST (`HttpServer` / `HttpClient`) + descoberta UDP multi-interface.
- **Organização Feature-First e Teto de Linhas:** Módulos isolados em `lib/src/features/<feature>/` (`controllers/`, `models/`, `providers/`, `services/`, `views/`) e compartilhados em `lib/src/core/`. Regra estrita anti-monólito: **máximo de 500 a 800 linhas por arquivo `.dart`**.
- **Persistência e Sincronização em 3 Escopos (ver inventário completo em `docs/rede-local.md`):**
  1. **Local do Aparelho (Hardware/Infra):** Fica em `SharedPreferences` ou chaves locais em `preferencias_usuario` (`ultimo_cpf_login`, IP/porta do balcão, nome do dispositivo, biometria, OAuth, cursores de sync e hardware físico da impressora `tipoConexao`/`nomeImpressora`/`enderecoRede`). Nunca é sobrescrito por outro dispositivo.
  2. **Usuário / CPF em Tempo Real:** `UsuarioNous` (`/api/usuario`, `usuario_atualizado`) e `PreferenciasSoberanasService` (`preferencias_cpf_sync` via `SincronizadorPreferenciasRede` + stream reativa `aoAtualizarRemotas`), sincronizando ao vivo tema/fontes (`ThemeController`), dados privados revelados, preferências do mapa, carrinho pendente, silenciamentos, solicitações aceitas e notificações pessoais dispensadas.
  3. **Loja / Coletivo (Malha Wi-Fi + Outbox):** `ConsolidadorLojaLocal` consolida atualizações usando **LWW (`dadosAtualizadosEm`) + tombstones de lojas (`LojasExcluidasService` / `lojas_excluidas_nous`) + monotonicidade aditiva de `PagamentoFiado`** (abatimentos parciais feitos em paralelo em aparelhos distintos são somados sem nunca perder valor pago). Mutações offline entram nas filas `OutboxPdvService` (multi-loja), `ChatOutboxERecibosService` e `OutboxMidiaService`, drenadas na reconexão.
- **Separação Local-First vs. Camada Federada Futura:** O dia a dia roda em 60 fps sobre SQLite WAL + WebSockets (com serviço de conexão contínua em segundo plano no Android). Uma camada federada/criptográfica futura se apoia sobre o módulo `autogestao` já ativo e sobre o módulo planejado `banco`.

### Estrutura do Projeto

```text
lib/
├── main.dart
└── src/
    ├── core/        # BancoDadosService, PreferenciasSoberanasService, ThemeController, widgets base
    └── features/
        ├── auth/          # Identidade por CPF, UsuarioNous, privacidade, biometria, validação
        ├── autogestao/    # Ágora, Pastas Sociais, Timeline de Cargos, Serviços Públicos (Educação e Saúde)
        ├── banco/         # Fundação da Carteira e Banco Digital Nous (sandbox, ledger em centavos)
        ├── busca/         # Mapa OpenStreetMap, rotas Photon/OSRM, busca comercial, projetos
        ├── chat/          # Mensageria WebSocket/SQLite, outbox, chamadas WebRTC, autoatendimento
        ├── compras/       # Carrinho multi-loja, cupons, checkout unificado e histórico
        ├── delivery/      # Fretes e viagens autônomos, CNH/CRLV-e, despacho ao vivo
        ├── notificacoes/  # Governança deliberativa, alertas isolados por loja, convites
        ├── pdv/           # PDV, estoque, caixa, financeiro, impressão térmica, malha Wi-Fi
        └── timeline/      # Feeds, stories, players de vídeo/áudio/PDF, delta sync
```

## Requisitos e Como Rodar Localmente

- **Requisitos:** Flutter SDK com **Dart `^3.11.4`** (ver `pubspec.yaml`), Windows (foco principal desktop) e/ou Android.
- **Rodar em desenvolvimento:** `flutter pub get` e depois `flutter run`.
- **Scripts de verificação:** `scripts/verificar.ps1` e `scripts/verificar_padrao_visual.ps1`.
- **Gerar instaladores (`.exe`/`.zip` Windows + `.apk` Android):** `powershell -ExecutionPolicy Bypass -File "scripts/gerar_instalador.ps1"` (detalhes em `docs/build-e-distribuicao.md`).

## Curiosidades para Nerds (Nerd Trivia)

- **Tamanho do Código em Produção (`lib/`):** **298.856 linhas de código Dart** (316.412 incluindo linhas em branco) distribuídas em **1028 arquivos** dentro de `lib/` (com **63 tabelas SQLite**, **43 rotas REST e WebSocket** e **106 tipos de eventos em tempo real**).
- **Suíte de Testes Automatizados (`test/`):** **603 casos (`test`/`testWidgets`)** em **96 arquivos de teste**, validando persistência SQLite WAL, isolamento estrito por CPF entre contas, autenticação HTTP Ed25519, sigilo E2EE fail-closed em Saúde e Educação, tombstones de lojas excluídas, soma monotônica de abatimentos parciais no fiado (`À Prazo`) e fechamento de caixa, sincronização em tempo real de preferências e tema, separação entre hardware local e opções compartilhadas de impressora e estresse concorrente REST/WebSocket.
- **Execução 100% Soberana:** Zero dependência de nuvem no uso diário, backups JSON automáticos locais, autocura simétrica de mídias entre aparelhos na mesma rede Wi-Fi e zero APIs de Big Techs.
