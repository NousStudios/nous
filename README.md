<a id="english"></a>

<p align="left">
  <a href="#english"><img src="https://raw.githubusercontent.com/lipis/flag-icons/main/flags/4x3/us.svg" alt="English" width="24" /></a>
  &nbsp;
  <a href="#portugues"><img src="https://raw.githubusercontent.com/lipis/flag-icons/main/flags/4x3/br.svg" alt="Português do Brasil" width="24" /></a>
</p>

# Nous

**The State in the hands of the people, as software.**

<img src="https://raw.githubusercontent.com/lipis/flag-icons/main/flags/4x3/br.svg" alt="Brasil" width="20" /> An open-source Brazilian SuperApp for commercial and social self-management —
built on anarchist platformism 🏴‍☠️

🔗 **Links:** [linktr.ee/nous72](https://linktr.ee/nous72)

---

## What is Nous?

*Nous* (νοῦς) is Ancient Greek for intellect, reason — the mind's own eye,
the faculty that orders sense-data into understanding, as opposed to raw
sensation. This project takes that name seriously: it is an attempt to build
the computational manifestation of that concept — a platform that unifies
the institutions standing between the citizen and the resources of society,
the way *nous* itself is said to interpret and order the data of experience.

In plain terms: **Nous is a free, open-source SuperApp** — a single platform
meant to eventually carry point-of-sale, chat, a social timeline, delivery,
banking, and cooperative self-management tools, all interconnected as one
social network for economic and political self-organization.

This is not a neutral piece of software. It is built on **Brazilian
Platformism** — a Brazilian adaptation of the 1926 *Organizational Platform
of the General Union of Anarchists* (Makhno, Arshinov, and others) — with one
governing intent: **depersonalization and decentralization** of political
and economic power. No ruling class, no platform-owner elite, no algorithm
tuned to keep you scrolling. Software as the infrastructure of direct
democracy, not as a product competing for your attention.

## Why It's Different

Most of the apps you use daily are designed to extract as much of your time
and money as possible, with the platform's internal workings hidden from
you. Nous inverts that logic on purpose:

- **Radical transparency, by design.** The PDV (point-of-sale) module
  doesn't just process sales — it exposes the micromanagement of the
  business to everyone connected to it: workers, customers, the community.
  No hidden margins, no opaque hierarchy. Financial visibility as a tool for
  class consciousness, not an afterthought.
- **No engagement traps.** Nothing in Nous is built to lock users into
  endless consumption loops or push irrelevant content. Every feature exists
  to serve a real, stated demand — nothing more.
- **Direct democracy over the platform itself.** Internal rules and
  planning aren't set by a company board; they're meant to be set by the
  people using the platform, through the same tools it gives them to run
  their own businesses and organizations.

## Media

The theoretical and political foundation of Nous — including the book
*Nous* (work in progress) — is written in Brazilian Portuguese and
available on the [Linktree](https://linktr.ee/nous72) above.

The first piece of media released for this project was **"Ei, TRABALHADOR!
Este vídeo te INTERESSA!"** ("Hey, WORKER! This video INTERESTS you!"), a
40-minute video laying out the project in detail. The 22-episode series
**"Ei, você! Este vídeo te INTERESSA!"** ("Hey, you! This video INTERESTS
you!") was produced *afterwards*, as a set of shorter, symbolic episodes
meant to build an audience and direct viewers back to that original,
longer video.

## Nous Studios & The Brazilian Platformism Ecosystem

**Brazilian Platformism** is not abstract theory: it is a living, practical strategy designed to spark, connect, and empower **worker-managed, bossless enterprises**.

This ecosystem is driven by three interconnected initiatives:

1. **The Technology: The Nous Platform (SuperApp)**  
   The sovereign open-source tool placing control directly into workers' hands: free point-of-sale, radical financial transparency, and horizontal self-management tools for any local collective or business.

2. **The Living Practice: Laricas**  
   A real-world commercial enterprise that **already runs on the Nous platform**. Laricas is a self-managed delivery eatery — currently specializing in açaí and cupuaçu and expanding into a full restaurant — built from the ground up on worker self-management, conscious consumption, and openly declared anarcho-communist. Demonstrating the real circulation of value within the working class, Laricas sponsors local street rap battles like the "Batalha dos Vagalumes", directly empowering Hip-Hop culture and community youth so they grow up knowing that it is possible to build alternatives to the existing political organization.

3. **Technological & Cultural Creation: Nous Studios**  
   The first anarcho-communist tech and game studio in Brazil, dedicated to the highest technical and artistic quality for the people. Its initial conceptual projects, following the stabilization of Nous on a mother server (currently in drafting phase) are:
   - 📱 **Friends vs Pigs:** A project planned for smartphones.
   - 🖥️ **Arkhein:** A project planned for computers (PC).

## Contributing & Supporting the Project

This is a beginner-led project, and help is genuinely welcome — code review, architectural feedback, or direct development. Unity of theory, unity of tactics: read the book before you argue about the politics, but the code speaks for itself.

We are actively looking for developers interested in contributing! Join our Discord server via [linktr.ee/nous72](https://linktr.ee/nous72): introduce yourself in the `#apresentação` channel, telling us who you are, your background, and why you are here, and our team will assign you roles and permissions within the community.

### Securing Our Means of Production

To expand this ecosystem with complete political independence, **Nous Studios must own its physical instruments of labor**.

Under our founding standard of **Radical Transparency**, here are our ongoing operational costs and our first production workstation goal:

- **Operational Costs:** AI agents & development tools (**R$ 1,100 / year**) + Dedicated internet connection (**R$ 280 / month**).
- **Future Legal Protection (INPI Brazil):** ~R$ 440 total for trademark registration + R$ 185 for official software registration.
- **1st Production Workstation Goal:** **R$ 17,000 (~$3,000 USD)** (Heavy-duty workstation with high-end multi-core CPU, **64 GB DDR5 RAM**, 16 GB VRAM GPU, 2 TB NVMe SSD, 3x 27" IPS monitors on a triple gas-spring arm, and our existing studio desk).

What matters most is **securing each component**. You can contribute financially or by directly donating any individual part:

> **PIX Key (Brazil):**  
> `nousstudios72@gmail.com`  
> *(Recipient: Leonardo Tadeu Dalosa)*

*(International contribution channels for foreign currencies will be available soon).*

To arrange the direct donation of any physical hardware part, reach out to `nousstudios72@gmail.com`. Every contribution strengthens technology in the hands of the working class.

---

## Current Status

Nous is in **active development**, built by a self-taught Brazilian developer — contributions, code review, and honest criticism from experienced developers are genuinely welcome; this project is too large, by design, for one person alone.

The currently operating core includes:
- **Citizen Identity & Granular Privacy (`features/auth`)**: Real identity tied to the citizen's CPF (Brazilian tax ID), universal privacy masking (`123.•••.•••-••`) with an interactive eye toggle across login (`CpfInputWidget`), identity cards, worker lists, and local network panels (protecting against accidental screenshots), multiple authenticated accounts on the same machine with full login/logout sovereignty, comprehensive citizen profile data, sovereign credential management, and granular privacy controls allowing the citizen to privatize sensitive data (with permanent local reveal for the owner, censor masking with `••••••••` for third parties, and deliberative permission request notifications).
- **Public Social Profile & Interactive Search & Map (`features/auth`, `features/busca` & `core/widgets`)**: Separation between official civil identity (`FichaUsuarioDialog`) and public social profile (`PerfilSocialView`, `EditarPerfilDialog`), biometric auto-login on mobile (`BiometriaAuthService`), sovereign `@username` handle, fluid vertical double-mode bottom navigation bar (`FloatingBottomNavBar`), and the **Busca e Mapa** screen (`BuscaMapaView`) powered by OpenStreetMap + Photon fuzzy geocoding + OSRM turn-by-turn routing (with 3D tilted navigation, compass North/Adaptive toggle, directional triangle, voice search, recent search history, clickable store addresses with CEP, privacy-first live user sharing, and community self-management projects created directly on the map).
- **Social Network, Timeline & Stories (`features/timeline`)**:
  - Multi-format posts: Photos with swipeable carousels, framing/zoom, co-authors, and double-tap Like; Videos with native `media_kit` player (`PlayerVideoNousWidget`), HTTP Range streaming, frame-picker cover (`DialogEscolherFrameVideo`), 2x upper-quadrant scrub gestures, and compact Reels-style fullscreen viewer (`VisualizadorReelsCompactoWidget`); Audio/Music with `ReprodutorAudioWidget` and optional Lyrics/Chords/Tabs (`DialogPlayerMusicaCifra`); Native multi-page PDF reader (`LeitorPdfNousWidget`) with Full Screen mode; Books (`Livros`), tweet-style Writings (`CardEscritoWidget`) with `@mentions`, and Reposts/Quotes (`DialogRepublicarOpcoes`).
  - Gallery (3-column) vs. Full Feed toggle on all media/list timelines, horizontal swipe between profile tabs, pinning via `...`, and drag-and-drop reordering (`LongPressDraggable`) synced across the network.
  - Instagram-style desktop split-view post details (`DialogDetalhesPublicacao`) with threaded & pinned comments (`Mapa da Conversa`), comment reactions, and transparent **Post Insights** (`InsightsPublicacaoView`) with unique per-CPF views, clickable viewer/reactor lists, and a viewing-time engagement bar chart.
  - 24-hour Stories (`DialogVisualizarStory`) with customizable active story ring color (`AvatarComStoryWidget`, default green) clickable across the entire app, live viewers strip, permanent Highlights, and video story playback.
  - Discovery & Following feeds (`FeedDescobertaView`) with **"Para você" / "Seguindo"** toggle, infinite scroll pagination, unified search across text/`#tags`/`@users`, saved collections with privacy controls, and full-audit **Interactions** feed (including deleted posts and comments).
  - High-throughput **SQLite WAL** (`journal_mode = WAL`) + **Delta Sync with tombstones** (`atualizadaEm` / `excluida`) and seamless HTTPS tunnel support (`trycloudflare.com`) via `ResolvedorUrlRede`.
- **WhatsApp-Style Messaging & Internal Chat (`features/chat`)**:
  - High-performance, real-time messaging running directly on local SQLite and WebSockets with 0ms optimistic dispatch and an offline outbox queue with automatic retries.
  - Strict scope isolation between Store Mode (customer service & store operations) and Personal Social Mode, with bilateral left/right message alignment (store vs. customer/citizen) even when an operator tests or chats with their own store, and a centered custom conversation subject banner (`tituloConversa`) that never overwrites the real store or contact name in the header.
  - Natural chronological message flow with centered day separator badges ("Hoje", "Ontem", "Anteontem", `dd/MM/yyyy`), auto-scroll to latest updates, floating scroll-to-bottom button (`Icons.keyboard_arrow_down_rounded`) when scrolling up, header keyword search magnifier (`Icons.search_rounded`), conversation pinning, muting, and archiving, plus `TextoRolante` marquee text and delivery/read checkmarks directly on conversation list tiles.
  - Contextual message actions: fast double-tap to copy any message, star/favorite messages, text copying, forwarding with thumbnail preview to any contact/conversation, message editing (exclusive to the author, with full version history available via `(editada)` badge), and author-only message deletion strictly limited to 60 seconds after sending.
  - 4-stage visual delivery & read receipts: pending clock, 1 gray check (sent), 2 gray checks (physically delivered and confirmed exclusively by the true recipient's device), and 2 WhatsApp official blue checks (`#34B7F1`, read).
  - **Self-Service Ordering in Store Chats ("Fazer Pedido")**: Inside the themed white-icon attachment menu (`DialogMenuAnexosChat`), chatting with any store exposes a full interactive self-service catalog (`DialogFazerPedidoChat` & `ModalPersonalizarItemAutoatendimento`) importing categories, items, variants, accompaniment groups (`GrupoComponentesLoja` with `+`/`-` counters), item notes, payment method selection, and customer record self-editing (`DialogEditarFichaClienteLoja`, automatically deduplicated by CPF/name). Dispatching the order posts an interactive comanda card in the chat (with live stage badges and operator stage-progression button) and delivers the order straight into the store's **"Novos"** tab with sound alert.
  - Multimedia & document attachments: photos with automatic peer-to-peer self-healing sync and fullscreen view, generic files/PDFs, Nous contact sharing, and interactive PDV sales ticket cards with one-click view in `ComandaPedidoDialog`.
  - Direct camera photo capture from the message input bar.
  - Dynamic contact details (`DialogDetalhesContato`) with fullscreen zoomable avatar, highlighted biography quote, compact action pills, **"Identidade do Usuário"** button (respecting citizen transparency settings), Starred Messages, "Media, Links & Docs", JSON conversation backup export, and deliberative mutual-consent chat deletion.
  - Persistent active conversation highlight on desktop sidebar.
- **Participatory PDV (`features/pdv`)**: A complete, transparent Point of Sale system with specialized business profiles (Standard Store, Restaurant with open tables & tabs, Freight & Rides):
  - Multi-item catalog with persisted photos, image cropping and adjustment tool (`AjustarImagemDialog`), safety confirmation modals against accidental image deletion, categories, item variants (e.g. materials, sizes with dedicated prices), complementary component groups, barcode (EAN) support, cost prices, live real-time stock counters (`Est: X un` or `Esgotado`), priority display for categories upon sales opening, and **fluid touch/hold drag-and-drop reordering for products, categories, and component groups** on the store management screen.
  - Fast sales workflow with clean initial focus state (showing only categories on blank search and individual items upon active search), TapRegion gesture protection ensuring flawless selection of categories and customer suggestions, seamless item variant selector dialogs across all product selection paths (catalog, barcode scan, category view), dynamic percentage discount and surcharge calculation (`10%`, `5%`) updating live tickets and totals in real time, instant full text selection on payment tender amounts for effortless overwriting, sales draft auto-preservation across accidental dialog dismissals with clear-draft toolbar action, instant USB barcode scanner support, optional automatic thermal receipt printing upon sales completion, desktop keyboard shortcuts (<kbd>F1</kbd> to open Nova Venda, <kbd>Esc</kbd> to dismiss dialogs), and anti-data-loss protection confirming whether to save or discard completed sales.
  - **Full-Screen Cashier Counter Mode (Modo Balcão)**: High-throughput supermarket-style point of sale layout dividing the screen into an Operator Area (persistent barcode scanner focus, real-time last-scanned item preview, categorized visual product catalog with stock badges, customer linking, contextual category pricing applying only when category tabs are actively selected versus standalone item sales, dedicated Delivery/Freight fee input field positioned above surcharges) and an Enlarged Customer Receipt Area (oversized total amount, quick quantity controls, cash change calculation, item variant support, **custom item-level notes/observations persisted and printed on kitchen/thermal tickets**, and instant thermal receipt printing).
  - **Bidirectional Product & Inventory Integration**: Direct stock quantity adjustment and minimum stock thresholds right inside the Product Creation/Edit dialog, alongside real-time sale price and barcode editing inside the Stock Movement dialog, with automatic cost price synchronization upon receiving supplier purchases.
  - **Role & Permission Management Container (Discord-Style, `CargosEPermissoesContainer`)**: Positioned above store members in the "Dados" tab, collapsible by default, presenting Discord-style role tabs for native roles (Owner, Partner, Admin, Employee) and custom team-created roles (`+ Novo Cargo`), with switches transparently detailing all permissions. Owners and Partners have full governance to customize all permissions of lower roles (Admin, Employee, and custom roles, persisted under `Loja.permissoesCargosNativos`). Employees and Admins can also manage and change member roles when granted permission by Owners/Partners, and created roles can be linked directly to participants.
  - **Universal Full-Screen Keyboard Shortcut (<kbd>F11</kbd>)**: Low-level hardware keyboard handler in `main.dart` toggling borderless native Windows full-screen seamlessly anywhere across the application (compact mobile layout, desktop layout, login, or open dialogs). Switching between compact mobile and desktop layouts remains strictly accessible via store settings ("Ajustes" tab).
  - Store Status & Daily Operational Overview (`StatusLojaView`): Real-time daily performance dashboard positioned above store status controls, presenting Today's Revenue (R$), Total Sales Today, Average Ticket (R$), and Cash Drawer Status (Open/Closed badge with exact live physical cash balance), fully transparent to all store workers.
  - Configurable estimated order completion timeout (under store "Dados" tab) with automated dialog check-ins asking if accepted orders have been completed.
  - Cash drawer & shift control (`TurnoCaixa`): opening float, cash-in reinforcements (suprimentos) and withdrawals (sangrias) with mandatory justification and audit trail, change-deducted net cash calculations, instant signed thermal receipt vouchers with reprint capability, blind drawer closing with tender breakdown (cash, credit, debit, PIX), discrepancy reconciliation, printed thermal closing receipts, and interactive shift history in `CaixaDialog` with dynamic hover navigation to `DetalhesTurnoCaixaDialog` — showcasing opening/closing operators with real profile avatars by tax ID, shift duration, comprehensive financial overview (cash, electronic, credit receivables, float, and variance), detailed withdrawals list identifying responsible operators with photos and justifications, associated sales ticket history, thermal receipt reprinting, and safe permanent shift record deletion with action audit logs.
  - Open Table & Tab Management for Restaurants: Table registry with live status (free/occupied), continuous ordering per responsible worker, item-level audit trails, 58mm/80mm thermal pre-bill checks, bill splitting across multiple payers, service fees (10%), discounts, and table transfers/merging.
  - Order and ticket workflow (New, Accepted, Completed, Cancelled with stock reversal & audit trail) with split/multiple payments support, direct in-dialog thermal ticket reprint button on accepted orders (`PedidoAceitoDialog`), strict reverse-chronological sorting (most recent on top for completed and cancelled tickets), instant keyword & ticket number search box in Completed and Cancelled tabs, and expanded ergonomic desktop order list.
  - Multi-unit inventory tracking (`un`, `g`, `ml`) with automatic deduction proposals, bidirectional purchase cost calculation ($C_{\text{unit}} = \frac{C_{\text{total}}}{Q}$), critical low-stock alerts (< 10 units) integrated into app-bar notifications with direct interactive stock replenishment navigation, and detailed Product Kardex Sheets (`FichaKardex`) tracking chronological lot entries, deductions, unit costs, and balances.
  - Customer & Supplier registry with adaptive CPF/CNPJ formatting, unified sovereign local auto-fill (`DadosLocaisService`), universal multi-field quick search (`correspondeABusca`) allowing instant filtering by customer/supplier name, street/address, house number, formatted/unformatted tax IDs and phone numbers, e-mail, social handles, or notes, safety confirmation modal with real-time balance previews for credit debt discharge ("Quitar valor" / "Quitar tudo"), and comprehensive A4 PDF customer account statements.
  - **Cooperative Financial Management & Daily Operations (`financeiro_view.dart`)**:
    - Real-time audit trail, algorithmic egalitarian surplus division suggestions among workers, Simple Income Statement (DRE) by period with gross/net profit margins, daily cash closing, and A4 PDF export.
    - **Daily Operational Overview ("Resumo Operacional"):** Positioned as the **first container of the page** (immediately below the period filter menu in both single-column and dual-column layouts), dynamically accompanying the active context date/period (Today, specific day selected via `<`/`>` buttons, or general period) with live revenue, sales count, average ticket, cash drawer balance, and drawer status badge.
    - **Sales of the Period Container ("Vendas do Período")**: Positioned directly beneath Period Purchases, delivering live text search across sales (customer, product, ticket #), tender breakdown filters (Pix, Cash, Debit, Credit, Store Credit/À Prazo), and detailed `BarraVenda` list with ergonomic height constraints.
    - **Ergonomic Day-by-Day Date Filtering**: Quick single-click backward/forward day navigation buttons (<kbd>&lt;</kbd> and <kbd>&gt;</kbd>) alongside theme-integrated calendar pickers (`showDatePicker`) and smart cursor selection preservation across both `FinanceiroView` and `RelatoriosDialog`.
  - Dedicated Store Settings tab ("Ajustes do Perfil") consolidating:
    - Keyboard Shortcuts ("Comandos"): Configurable function keys (<kbd>F1</kbd> to <kbd>F8</kbd>) mapped to key PDV actions (Nova Venda, Clientes, Caixa, Relatórios, Impressora, Financeiro, Status da Loja) and universal <kbd>Esc</kbd> dismissal.
    - Estimated order completion timeout with automated status confirmation dialogs.
    - Customizable System Sounds & Beeps (`SomService` / `Loja.sonsAlertas`) for New Orders, Timeouts, and Barcode/Item scans.
    - **Store Financial Settings ("Financeiro do Perfil")**: Dedicated container offering a secure, permission-controlled button to **Reset Store Transaction Records** (wiping sales, drawer shifts, employee payments, and past stock purchase costs from the financial history while consolidating and preserving physical inventory counts exactly intact). Accessible natively to Owners and Partners, or team members with explicit `PermissaoLojaConst.resetarTransacoes` permission.
    - **Scheduled Orders & Customer Contracts ("Pedidos Programados") & New Orders Queue**: Full scheduling and contract workflow across customer records, reports, and real-time operations. Features full operational parity with store ticketing: products can be scheduled as standalone items or tied to a category (accumulating category base prices and offering associated component/topping groups with `+`/`-` counters), alongside item variants and custom notes. Flexible recurrence configuration offers two distinct modes: **Contract / Days of the Week** with interactive weekday selectors (Mon..Sun) and quick-presets or a **Visual Monthly Calendar** directly inside the dialog for multi-date selection. When launching the application, today's scheduled orders spawn automatically in the "Novos" order queue. If there are new pending orders upon launching, the application immediately sounds an alert (`SomService.eventoNovoPedido`) and opens a dedicated receipt dialog (`ComandaNovoPedidoDialog`) displaying the complete ticket along with **Print**, **Reject**, and **Accept** buttons, cycling through each pending new order one-by-one until all new orders have been attended.
  - Thermal receipt printing (supporting both 58mm and 80mm rolls) with roll width selector, universal bilateral margin calibration (independent left/right mm fine-tuning preventing edge cuts across hardware brands like Knup, B&G, Elgin), unified typography architecture (`FontesApp`) with 11 industry-standard free fonts (Arial/Helvetica for sharp thermal paper clarity without ink bleeding, Courier monospace for column alignment, Open Sans, Roboto, Roboto Mono, Inter, Lato, Poppins, Montserrat, Times New Roman, and Belleza), dropdown selection identical to appearance settings, live in-dialog receipt preview, direct sample printing, and PDF exports.
- **Deliberative Notifications & Governance (`features/notificacoes`)**: Direct collective governance for store members with stock-alert aggregation, direct tap-to-replenish stock workflow syncing live balances, persisting transparent action audit logs, and horizontal swipe-to-dismiss gesture per session (reappearing on next launch if unresolved). Anti-despotic rules: owners cannot unilaterally remove other owners without explicit consent; partners cannot alter another partner's role without prior acceptance.
- **Local-First, High-Performance Architecture**: Entirely offline and self-contained with a high-performance local SQLite relational engine (`sqflite_common_ffi` with ACID atomic transactions), automatic migration from legacy store vaults, single-file universal JSON backup/restore (`file_selector`) with non-destructive intelligent merging, active profile deduplication by CNPJ/tax ID, category preservation, and silent automatic daily local backups to `%APPDATA%\Nous\backups`.
- **Desktop Distribution & Single-Instance Protection**: Standalone Inno Setup Windows installer (`dist/Nous_Instalador_v1.1.x_Versao_Teste.exe`) with automatic Windows Defender Firewall rules (releasing TCP port 8080 and UDP port 45454 across all network profiles) and Android mobile package (`dist/Nous_Android_v1.1.x_Versao_Teste.apk`) with branded multi-resolution app icon, native Android task state preservation (`singleTask` + `alwaysRetainTaskState`), native Win32 Named Mutex single-instance protection preventing duplicate process conflicts, and immediate background update check (`AtualizacaoService`).
- **Local-First Wi-Fi Synchronization & Self-Healing Mesh (`servidor_rede_local.dart` & `cliente_rede_local.dart`)**: Real-time zero-internet local network synchronization connecting PC Cashier Counter and Mobile Phones (Android) on the same Wi-Fi, featuring multi-interface UDP broadcast discovery (`255.255.255.255` + subnet broadcast to bridge wired Ethernet and Wi-Fi routers), fast 4-second TCP connection timeout, bidirectional WebSocket data streaming, strict per-store vault routing (`PedidoLoja.lojaId`) preventing cross-store data collisions, **Universal Bidirectional Self-Healing Mesh** (servers actively report missing or corrupted media/data on their storage, and connected clients automatically heal the server via streaming uploads and consolidate catalogs, tables, actions, orders, images, and user identity profile photos symmetrically regardless of who is host or client, auto-updating connected terminals in real time), instant real-time role & custom permission broadcasting, active profile deduplication preventing duplicated store entries across multi-device owner logins, deterministic persistent image and audio/music caching (`remota_<hash>` and `remoto_audio_<hash>`) eliminating repetitive download storms and mobile freezing, on-demand streaming audio playback for phones, real-time store Open/Closed status synchronization, lightweight in-memory sync without destructive widget rebuilding, sovereign physical download of media directly to phone storage, automatic User Identity & avatar synchronization by CPF, and local-first in-network software updates directly from the counter PC.

Upcoming modules — autonomous delivery network, community banking, and direct-democracy self-management — are planned and organized in the architectural roadmap.

**This is currently functional for desktop (Windows) and Android, undergoing continuous refinement before public distribution.**

## Architecture

Nous is a Flutter/Dart application. A few structural decisions are worth
documenting clearly, since the goal is for a growing team — and eventually a
whole federation of contributors, not unlike the federalism this project's
politics call for — to work on this codebase without stepping on each
other's feet.

### Feature-first, not layer-first

The codebase is organized by **business feature**, not by technical layer.
Each folder under `lib/src/features/` (`auth`, `busca`, `chat`, `notificacoes`, `pdv`, and planned
modules: `autogestao`, `banco`, `delivery`, `timeline`) is a self-contained
module, with its own `controllers/`, `models/`, `providers/`, `services/`, and `views/`
inside it. Shared building blocks (theme, generic widgets, core services, utilities)
live in `lib/src/core/` instead of being duplicated per feature.

### Strict Modularity & Anti-Monolith Architecture

To ensure long-term maintainability, zero cognitive debt, and fluid collaboration, **no single Dart source file should ever become a monolith (hard ceiling: 500 to 800 lines max)**. Every complex feature is decomposed into specialized, decoupled components:
- **`views/`**: Exclusively responsible for layout scaffolding, responsive wrappers, app bars, and high-level composition.
- **`controllers/` or `helpers/`**: Business logic, state changes (`ChangeNotifier`), and reactive flows cleanly isolated from widget trees.
- **`widgets/`**: Atomic, reusable UI components, dedicated panels, and cards.
- **`dialogs/`**: Standalone modal dialogs and sheets.
- **`services/`**: Specialized engines (e.g. SQLite persistence, network dispatchers, hardware spooling, audio processing).

### High Performance, Local-First vs. Blockchain Separation

To deliver the smooth, instantaneous response times demanded by mass-scale social interactions and rapid retail cashier workflows, **Nous strictly operates on a lightweight Local-First SQLite + Real-Time WebSocket architecture**. Routine operations (messages, sales, profile updates, and audits) execute in sub-milliseconds without heavy cryptographic chain validations.

Cryptographic ledger immutability and blockchain mechanisms are intentionally **reserved strictly for the upcoming Direct-Democracy Self-Management module (`features/autogestao`)**, where popular ballots, cooperative voting, and sovereign constitutional deliberations genuinely require cryptographic consensus without degrading daily app responsiveness.

### State management: Provider

App state is managed with the `Provider` package. Each major feature area
that needs shared state exposes a `ChangeNotifier`-based provider
(`AuthProvider`, `PdvProvider`, `NotificacoesProvider`, and more to come), registered once in
`main.dart` via `MultiProvider` and made available to the whole widget tree.

### Theming & User Customization

The UI is fully theme-driven through an `AppTheme` class (background, card
background, text colors, button colors, borders, danger/deletion action color `dangerColor`, font, and font scale) and a
`ThemeController` that broadcasts theme changes app-wide. Users can create,
customize, and save their own named themes with a Canva-style color picker. Appearance settings and saved themes are automatically persisted per citizen user (keyed by `cpf`), restoring individual visual preferences seamlessly on login. In addition, all destructive and deletion operations throughout the app strictly adhere to a unified pattern: buttons styled with `theme.dangerColor` and mandatory confirmation modals before deletion. No screen hard-codes colors or fonts — everything reads dynamically from the active `AppTheme`.

### An open question: scale to millions of users

Everything above describes how the **Flutter client** is organized — it does
not, by itself, address what it takes to support millions of concurrent
users on a real-time, interconnected, social-network-style platform. That is
a **backend and infrastructure problem** (databases, real-time messaging,
horizontal scaling, likely a services-oriented backend rather than a single
monolith), and it has **not been designed yet**. This is flagged here
deliberately, as an open architectural decision the project will need to
face head-on once the client-side foundation — starting with PDV and Chat — is
solid, not something the current folder structure already solves.

## Project Structure

```
lib/
├── main.dart
└── src/
    ├── core/                 # Shared across all features
    │   ├── services/         # SQLite engine (BancoDadosService), sounds, updates...
    │   ├── theme/            # AppTheme, ThemeController & theme customizer widgets
    │   ├── utils/            # Shared formatting & helper utilities
    │   ├── views/            # Core shell & shared navigation views
    │   └── widgets/          # Generic shared widgets (app bar, FloatingBottomNavBar, TextoRolante...)
    │
    └── features/
        ├── auth/             # Citizen identity, CPF anchoring, social profile & granular privacy
        ├── busca/            # Regional discovery & interactive map (BuscaMapaView)
        ├── chat/             # High-performance WhatsApp-style chat, outbox & media sync
        ├── compras/          # Self-service cart engine & catalogue purchases
        ├── notificacoes/     # Deliberative governance, store-isolated alerts & consent requests
        ├── pdv/              # Complete point of sale, inventory, finance, thermal printing & Wi-Fi mesh
        └── timeline/         # Multi-format feeds, reels, audio player, books, stories & interactions
```

*(Planned feature modules in the architectural roadmap: `autogestao/` and `banco/`).*

Each feature folder follows a strict modular internal structure as it grows:
`controllers/`, `models/`, `providers/` (with `providers/helpers/`), `services/` (with domain sub-packages such as `impressao/`, `loja/`, `rede_local/handlers/`, `relatorios/`, `montador/`), and `views/` (split into `views/dialogs/` and `views/widgets/`).

## Roadmap

1. **PDV & Governance Core** — fully functional and continuously evolving. Complete point of sale, local-first Wi-Fi mesh synchronization with Radical Transparency, multi-store order isolation (`PedidoLoja.lojaId`), USB barcode scanning, shift & cash drawer control (`TurnoCaixa`), multi-unit inventory (`un`/`g`/`ml`), sovereign auto-fill, egalitarian financial module with cash-basis credit tracking (`PagamentoFiado`), 58mm/80mm thermal printing with bilateral calibration, automatic daily backup, consent-based collective governance, official Windows installer (`dist/Nous_Instalador_v1.1.73_Versao_Teste.exe`), and Android APK (`dist/Nous_Android_v1.1.73_Versao_Teste.apk`).
2. **Sovereign Messaging & Internal Chat (`features/chat`)** — fully functional. 0ms optimistic sending, offline outbox queue with automatic retries, 4-stage visual delivery/read receipts (pending clock, 1 gray check, 2 gray checks, and `#34B7F1` blue double-check), conversation pinning & archiving, strict isolation between personal and store chats with bilateral left/right message alignment, centered conversation subject banner, real-time WebSockets, media/order sharing, editing with history, author-only 60s deletion, camera integration, JSON backup, and deliberative mutual-consent chat deletion.
3. **Citizen Social Profile, Privacy & Discovery (`features/auth` & `features/busca`)** — fully functional. Sovereign `@username`, universal CPF privacy masking (`123.•••.•••-••`) with interactive eye toggle, granular data privacy with permanent owner reveal and deliberative third-party permission requests, and regional discovery & map.
4. **Social Network, Timeline & Stories (`features/timeline`)** — fully functional. Multi-format posts (photos in swipeable carousels with zoom, video streaming with native `media_kit` player, audio with chords/lyrics/tabs, native multi-page PDF reader, books, microblog writings), 24h stories with dynamic colored rings and highlights, Instagram-style desktop split-view, post insights, discovery and following feeds, SQLite WAL delta sync with tombstones.
5. **Autonomous Freight & Rides Network (`features/delivery`)** — functional! Brazilian Digital CNH validation (SENATRAN 11 digits), multi-vehicle CRLV-e registry (RENAVAM, CRV security code, licensing year, owner CPF/CNPJ), online/offline toggle (exclusive per CPF), live map dispatch with 4-digit delivery confirmation code, chat-integrated price negotiation, external route logging with expense tracking (`Combustível`, `Manutenção`, `Outros`), Today's Scheduled Services, full SQLite reports with `À Prazo` receivables, and contextualized Financial view.
6. **Community Bank & Mutual Credit (`features/banco`)** — planned, including platform-managed public accounts.
7. **Direct-Democracy Self-Management & Sovereign Ledger (`features/autogestao`)** — planned, for collective rule deliberation, popular votes, and cryptographic immutability.
8. **Decentralized / federated backend architecture** designed for real-time, social-network-scale traffic.

## Nerd Trivia & Project Stats

- **Total Production Code (excluding tests & build outputs):** **190,357 lines of Dart code** across **727 source files** inside `lib/`.
- **Automated Test Suite:** **226 automated tests** executing across **41 test files** in `test/`, validating everything from atomic financial algorithms and zero-knowledge privacy to multi-device mesh synchronization and 4-stage WhatsApp-style messaging.
- **Pure Local-First Runtime:** 0 cloud dependencies for daily operation, local SQLite engine running in WAL mode (`journal_mode = WAL`), and zero-latency (60 fps) reactive state powered by `Provider`.

---

<a id="portugues"></a>

<p align="left">
  <a href="#english"><img src="https://raw.githubusercontent.com/lipis/flag-icons/main/flags/4x3/us.svg" alt="English" width="24" /></a>
  &nbsp;
  <a href="#portugues"><img src="https://raw.githubusercontent.com/lipis/flag-icons/main/flags/4x3/br.svg" alt="Português do Brasil" width="24" /></a>
</p>

## <img src="https://raw.githubusercontent.com/lipis/flag-icons/main/flags/4x3/br.svg" alt="Brasil" width="20" /> PORTUGUÊS DO BRASIL ##





# Nous

**O Estado na mão do povo, como um software.**

<img src="https://raw.githubusercontent.com/lipis/flag-icons/main/flags/4x3/br.svg" alt="Brasil" width="20" /> Um SuperApp brasileiro de código aberto para autogestão comercial e social —
construído sobre o plataformismo anarquista 🏴‍☠️

🔗 **Links:** [linktr.ee/nous72](https://linktr.ee/nous72)

---

## O que é o Nous?

*Nous* (νοῦς) é o termo grego para intelecto, razão — o "olho da mente", a
faculdade que ordena os dados dos sentidos em compreensão, em oposição à
sensação bruta. Este projeto leva esse nome a sério: é uma tentativa de
construir a manifestação computacional desse conceito — uma plataforma que
unifica as instituições que fazem a ponte entre o cidadão e os recursos da
sociedade, do mesmo modo que o próprio *nous* é dito interpretar e ordenar os
dados da experiência.

Em termos práticos: **o Nous é um SuperApp livre e de código aberto** — uma
única plataforma pensada para, no futuro, reunir ponto de venda, chat, uma
timeline social, delivery, banco e ferramentas de autogestão cooperativa,
tudo interligado como uma única rede social voltada à auto-organização
econômica e política.

Este não é um software neutro. Ele é construído sobre o **Plataformismo
Brasileiro** — uma adaptação brasileira da *Plataforma Organizacional da
União Geral dos Anarquistas* de 1926 (Makhno, Arshinov e outros) — com uma
intenção que rege tudo: a **despersonalização e a descentralização** do
poder político e econômico. Nenhuma classe governante, nenhuma elite
proprietária da plataforma, nenhum algoritmo ajustado para te prender
rolando a tela. Software como infraestrutura da democracia direta, não como
produto disputando sua atenção.

## Por que é diferente

A maioria dos aplicativos que você usa no dia a dia é projetada para extrair
o máximo possível do seu tempo e do seu dinheiro, com o funcionamento
interno da plataforma escondido de você. O Nous inverte essa lógica de
propósito:

- **Transparência radical, por projeto.** O módulo de PDV (Ponto de Venda)
  não só processa vendas — ele expõe a microgestão do negócio para todos os
  que se relacionam com ele: funcionários, clientes, a comunidade. Sem
  margens escondidas, sem hierarquia opaca. Transparência financeira como
  ferramenta de consciência de classe, não como detalhe secundário.
- **Sem armadilhas de engajamento.** Nada no Nous é feito para prender o
  usuário num ciclo infinito de consumo ou empurrar conteúdo irrelevante.
  Cada funcionalidade existe para atender uma demanda real e declarada —
  nada além disso.
- **Democracia direta sobre a própria plataforma.** As regras internas e o
  planejamento não são definidos por uma diretoria de empresa; devem ser
  definidos pelas próprias pessoas que usam a plataforma, com as mesmas
  ferramentas que ela oferece para administrarem seus próprios negócios e
  organizações.

## Mídia e Fundamentação Política

A fundamentação teórica e política do Nous — incluindo o livro
*Nous* (obra em produção) — está escrita em português do Brasil e
disponível no [Linktree](https://linktr.ee/nous72) acima.

O primeiro material divulgado do projeto foi o vídeo **"Ei, TRABALHADOR!
Este vídeo te INTERESSA!"**, de 40 minutos, apresentando o projeto em
detalhes. A série de 22 episódios **"Ei, você! Este vídeo te INTERESSA!"**
foi produzida *depois*, como uma sequência de episódios menores e simbólicos
pensados para construir audiência e direcionar os espectadores de volta a
esse vídeo original, mais longo.

## Nous Studios e o Ecossistema do Plataformismo Brasileiro

O **Plataformismo Brasileiro** não é uma teoria distante: é um ecossistema prático e em movimento para fazer surgir, conectar e fortalecer **empresas autogeridas pelos próprios trabalhadores**, eliminando o patrão e a exploração parasitária.

Três iniciativas fundamentais formam esse organismo:

1. **A Tecnologia: Plataforma Nous (SuperApp)**  
   A ferramenta livre e de código aberto que coloca a gestão diretamente nas mãos de quem produz: ponto de venda gratuito, transparência financeira radical e mecanismos para que qualquer coletivo ou comércio opere com autogestão horizontal.

2. **A Prática no Comércio Real: Laricas**  
   Uma empresa comercial que **já se utiliza da plataforma Nous em sua operação cotidiana**. O Laricas é um restaurante delivery — atualmente focado em açaí e cupuaçu, em expansão para restaurante geral — concebido desde a raiz nos moldes da autogestão dos trabalhadores e do consumo consciente, também abertamente declarado anarcocomunista. Demonstrando a circulação real de valor dentro da classe trabalhadora, o Laricas patrocina batalhas de rima locais, como a "Batalha dos Vagalumes", fortalecendo diretamente a cultura Hip-Hop e a juventude da comunidade para que se desenvolvam sabendo que é possível criar alternativas à organização política.

3. **A Criação Tecnológica e Cultural: Nous Studios**  
   A primeira empresa anarcocomunista de tecnologia e games do Brasil, comprometida com a máxima qualidade técnica e artística para o povo. Seus projetos conceituais iniciais, após a estabilização do Nous em um servidor mãe (atualmente em fase de rascunho) são:
   - 📱 **Friends vs Pigs:** Projeto planejado para smartphones.
   - 🖥️ **Arkhein:** Projeto planejado para computadores (PC).

## Contribuindo e Apoiando o Projeto

Este é um projeto liderado por um iniciante, e ajuda é genuinamente bem-vinda — revisão de código, feedback de arquitetura ou participação direta no desenvolvimento. Unidade teórica, unidade tática: leia o livro antes de discutir a política, mas o código fala por si só.

Estamos procurando desenvolvedores interessados em ajudar na construção desse ecossistema! Para participar, acesse nosso servidor no Discord através do [linktr.ee/nous72](https://linktr.ee/nous72): ao entrar, apresente-se no canal `#apresentação` escrevendo quem você é, sua experiência e por que está ali, para que possamos nos conhecer e atribuir os seus cargos e acessos dentro da comunidade.

### A Conquista dos Meios de Produção

Para que esse ecossistema floresça com total independência política — sem recorrer a capitais burgueses —, a **Nous Studios precisa conquistar seus próprios instrumentos materiais de trabalho**.

Seguindo o princípio da **Transparência Radical**, estes são os custos operacionais contínuos e a meta para o nosso primeiro posto de desenvolvimento:

- **Custos Operacionais Contínuos:** Agentes de IA e ferramentas (**R$ 1.100,00 / ano**) + Conexão de internet dedicada (**R$ 280,00 / mês**).
- **Proteção Jurídica Futura (INPI):** ~R$ 440,00 para marca + R$ 185,00 para registro de software.
- **Meta do 1º Computador de Produção:** **R$ 17.000,00** (Workstation com processador multi-core high-end, **64 GB de RAM DDR5**, placa de vídeo com 16 GB VRAM, SSD NVMe 2TB, 3 monitores de 27" IPS em suporte articulado a gás e a mesa de trabalho já existente).

O que mais importa é **conseguirmos cada um desses itens**. Você pode contribuir financeiramente ou doando diretamente qualquer componente da lista:

> **Chave PIX (E-mail):**  
> `nousstudios72@gmail.com`  
> *(Identificação: Leonardo Tadeu Dalosa)*

*(Em breve disponibilizaremos meios para recebimento de contribuições em moedas estrangeiras).*

Para combinar a doação ou envio de algum dos itens físicos diretamente para o estúdio, entre em contato pelo mesmo e-mail: `nousstudios72@gmail.com`. Toda ajuda constrói a soberania tecnológica da classe trabalhadora!

---

## Estado Atual

O Nous está em **desenvolvimento ativo**, construído por um desenvolvedor autodidata brasileiro — contribuições, revisão de código e críticas honestas de desenvolvedores experientes são muito bem-vindas; este projeto é grande demais, de propósito, para uma pessoa só.

O núcleo atualmente funcional reúne:
- **Identidade Cidadã e Privacidade Granular (`features/auth`)**: Identidade real ancorada no CPF do cidadão, mascaramento universal de CPF (`123.•••.•••-••`) com botão de olho aberto/fechado tanto no login (`CpfInputWidget`) quanto em cards de identidade, listas de trabalhadores e rede local (ideal para proteção em capturas de tela), suporte a múltiplas contas no mesmo dispositivo com soberania total de login e logout, perfil civil completo, soberania local sem dependência de autenticação de Big Techs e privacidade granular (o próprio titular revela de forma permanente clicando no olho; terceiros veem censurado `••••••••` e pedem permissão deliberativa via notificação).
- **Perfil Social Público, Biometria e Busca e Mapa (`features/auth`, `features/busca` e `core/widgets`)**: Separação soberana entre Identidade Civil (`FichaUsuarioDialog`) e Perfil Social Público (`PerfilSocialView`, `EditarPerfilDialog`), login automático por biometria no celular (`BiometriaAuthService`), identificador soberano único `@username`, barra flutuante universal dupla (`FloatingBottomNavBar`), e a tela **Busca e Mapa** (`BuscaMapaView`) com mapa OpenStreetMap, busca universal fuzzy (Photon + Nominatim) para **Produtos, Serviços, Perfis, Lojas, Endereços, Publicações e Projetos**, histórico recente, busca por voz, endereço clicável com CEP nas lojas, rotas OSRM reais com navegação 3D, bússola (*Norte/Adaptável*), triângulo direcional e projetos comunitários criados direto no mapa.
- **Rede Social, Timeline e Stories (`features/timeline`)**:
  - Publicações multiformato: Fotos em carrossel arrastável com enquadramento/zoom, coautores e duplo toque para Like; Vídeos com player interno `media_kit` (`PlayerVideoNousWidget`), streaming HTTP Range, escolha de frame de capa (`DialogEscolherFrameVideo`), gestos 2x nos quadrantes superiores e modo Reels em tela cheia (`VisualizadorReelsCompactoWidget`); Áudios/Músicas com `ReprodutorAudioWidget` e Letra/Cifra/Tablatura opcional (`DialogPlayerMusicaCifra`); Leitor nativo de PDF multipáginas (`LeitorPdfNousWidget`) com Full Screen; **Livros**, **Escritos** estilo microblog (`CardEscritoWidget`) com `@menções`, e **Republicações/Citações** (`DialogRepublicarOpcoes`).
  - Alternância entre Galeria (3 por linha) e Feed Completo em todas as timelines de mídia/listas, troca de timeline por arrasto horizontal, fixação no topo pelo menu `...` e reordenação por arrastar e soltar (`LongPressDraggable`) sincronizada na rede.
  - Janela de detalhes da publicação estilo Instagram no desktop (`DialogDetalhesPublicacao`) com mídia à esquerda, comentários em árvore à direita (`Mapa da Conversa`), reações em comentários e **Insights da Publicação** (`InsightsPublicacaoView`) com visualizações únicas por CPF, listas nominais clicáveis e gráfico de engajamento por tempo de permanência.
  - Stories de 24h (`DialogVisualizarStory`) com anel colorido global ao redor das fotos de perfil (`AvatarComStoryWidget`, cor verde padrão editável no perfil), listagem de visualizadores na base, Destaques permanentes e suporte a vídeo.
  - Feeds de Descoberta e Seguindo (`FeedDescobertaView`) com alternador visível **"Para você" / "Seguindo"**, paginação infinita ao rolar, busca unificada por texto/`#tags`/`@pessoas`, coleções salvas com controle de privacidade e timeline de **Interações** com auditoria completa (incluindo posts e comentários excluídos).
  - Banco **SQLite em modo WAL** (`journal_mode = WAL`) + **Delta Sync com tombstones** (`atualizadaEm` / `excluida`) e suporte transparente a túneis HTTPS (`trycloudflare.com`) via `ResolvedorUrlRede`.
- **Mensageria e Chat Interno estilo WhatsApp (`features/chat`)**:
  - Arquitetura de alta performance com persistência SQLite local, envio otimista em 0ms, fila de saída offline (*outbox*) com retentativas automáticas e comunicação WebSocket em tempo real, garantindo velocidade instantânea (60 fps) e fluidez de rede social.
  - Isolamento rigoroso de escopo entre Modo Loja (atendimento comercial) e Modo Social Pessoal, com intercalação bilateral perfeita (esquerda/direita) mesmo quando o operador conversa com a própria loja, e banner centralizado para o assunto personalizado da conversa (`tituloConversa`), preservando sempre o Nome Real da Loja ou Contato no cabeçalho superior.
  - Ordem cronológica direta natural com separadores de dia centralizados ("Hoje", "Ontem", "Anteontem", `dd/MM/yyyy`), rolagem suave automática para a mensagem mais recente, botão flutuante no canto inferior direito (`Icons.keyboard_arrow_down_rounded`) para descer até a última mensagem ao subir o chat, lupa no cabeçalho (`Icons.search_rounded`) para pesquisar palavras-chave no histórico, fixação, silenciamento e arquivamento de conversas, além de `TextoRolante` e traços de confirmação de leitura/entrega na própria barra da lista de conversas.
  - Menu contextual e gestos de mensagens: toque duplo rápido para copiar qualquer mensagem, favoritar mensagens com estrela, cópia de texto, encaminhamento com prévia de miniatura para outras conversas, edição (exclusiva do autor, com selo `(editada)` e histórico de versões acessível) e exclusão para todos (exclusiva do autor e estritamente limitada aos primeiros 60 segundos após envio).
  - Confirmação visual completa em 4 estágios: relógio pendente, 1 check cinza (enviada), 2 checks cinzas (entregue fisicamente e confirmada apenas pelo dispositivo do verdadeiro destinatário) e duplo check no azul oficial WhatsApp (`#34B7F1`, lida).
  - **Autoatendimento Completo no Chat com Lojas ("Fazer Pedido")**: No menu do clipe de papel com ícones brancos temáticos (`DialogMenuAnexosChat`), conversar com uma loja oferece o botão "Fazer Pedido" (`DialogFazerPedidoChat` e `ModalPersonalizarItemAutoatendimento`), que importa o catálogo completo da loja e permite interagir com categorias, itens, variantes, grupos de componentes (`GrupoComponentesLoja` com contadores `+`/`-`), observações, forma de pagamento e edição da própria ficha de cliente para aquela loja (`DialogEditarFichaClienteLoja`, vinculada sem duplicar cadastros por CPF/nome). Ao despachar o pedido, a comanda interativa é postada no chat (com badge da etapa em tempo real e botão para o operador avançar o pedido) e cai diretamente na aba **"Novos"** da loja com alerta sonoro.
  - Anexos e mídias: fotos com transmissão direta e autocura peer-to-peer em tempo real com visualizador em tela cheia, arquivos/PDFs genéricos, compartilhamento de contatos Nous e envio interativo de comandas de pedidos com abertura direta em `ComandaPedidoDialog`.
  - Captura e envio instantâneo de fotos pela câmera direto da barra de envio.
  - Detalhes do contato (`DialogDetalhesContato`) com foto ampliável em tela cheia, frase da biografia em destaque sem container, botões compactos centralizados, botão **"Identidade do Usuário"** (respeitando as configurações de transparência da conta Nous), Mensagens Favoritadas, abas dinâmicas de Mídias, Links e Docs, exportação de backup da conversa em JSON e exclusão deliberativa com consentimento mútuo entre as partes.
  - Destaque visual permanente da conversa ativa na barra lateral desktop.
- **PDV Participativo Completo (`features/pdv`)**: Ponto de Venda integral e transparente com perfis profissionais especializados (Loja Padrão, Restaurante com mesas/comandas abertas, Fretes e Viagens):
  - Catálogo de itens com fotos persistidas, ferramenta de enquadramento e corte de imagens (`AjustarImagemDialog`), diálogos de confirmação de segurança contra exclusão acidental de fotos e anexos, categorias, **variantes de produtos com preços específicos (ex: materiais, tamanhos)**, grupos de adicionais/componentes, código de barras (EAN), preço de custo, saldo de estoque em tempo real com máscara adaptável (`Est: X un/kg/L` ou `Esgotado`), badges visuais integrados nos cards de produto do PDV (expandido e compacto), priorização de categorias na abertura da venda e **reordenação fluida por pressão de 1 segundo (sem alças de arraste, o card flutua seguindo o cursor ou dedo e reencaixa suavemente ao soltar) para produtos, categorias e grupos de componentes** na tela "Loja do Perfil".
  - Fluxo ágil de vendas com foco inicial limpo (exibe apenas categorias na busca em branco e itens soltos apenas mediante pesquisa ativa), proteção de toque via TapRegion garantindo seleção perfeita de categorias e sugestões de clientes sem fechamento prematuro, **seleção intuitiva de variantes em qualquer layout de venda (catálogo, busca, categorias e bipador óptico)**, cálculo dinâmico de desconto e acréscimo em porcentagem (`%`) ou valor fixo em reais atualizando a comanda viva e totais em tempo real, seleção numérica total instantânea no valor das formas de pagamento para edição rápida sem apagar caractere por caractere, preservação automática de rascunhos de venda contra fechamentos acidentais da janela com botão de limpeza rápida, leitor USB (bipador), atalhos de teclado no desktop (<kbd>F1</kbd> para Nova Venda, <kbd>Esc</kbd> para fechar janelas) e proteção com confirmação contra descarte acidental de venda finalizada.
  - **Modo Balcão (Frente de Caixa Profissional)**: Interface clássica em tela cheia para alto fluxo operacional (supermercados e varejo), com foco persistente em bipador de código de barras USB, visor do último produto registrado com foto real, catálogo de produtos por categorias com badges de saldo adaptáveis, cálculo contextual de categorias (venda avulsa em "Todos" pelo valor puro do item e acúmulo de preço de categoria apenas ao selecionar a aba da categoria correspondente), campo dedicado de "Frete" posicionado ergonomicamente acima de "Acrésc:" somando ao total geral e cupom térmico, vinculação ágil e interativa de clientes com painel suspenso de busca multicampo e avatares, atalho <kbd>F11</kbd> global contínuo, suporte completo a Grupos de Componentes / Adicionais configuráveis por item com recálculo automático da comanda, **seleção de variantes do produto**, **campo de observação/comentário personalizado por item no pedido com edição direta no carrinho e impressão na comanda**, controles ergonômicos de quantidade, cálculo de troco destacado e janela de conclusão com botão de retorno seguro para edição.
  - **Integração Bidirecional de Estoque e Formação de Preço de Custo (`NovoItemDialog`)**: Gestão integrada entre a ficha de produto e a movimentação de estoque. A janela "Novo Item" conta com disposição sequencial estrita (Foto > Nome > Descrição Minimizada > Tipo Produto/Serviço com hover > Preço de Venda > Categorias e Grupos > Variantes > Código de Barras > Unidades de Medida > Consumo por venda > Container Unificado "Estoque e Preço de Custo" > Delivery). A janela adapta seu formato estritamente à seleção ativa em "Ajustes do Perfil" (duas colunas amplas no Layout Desktop Expandido e coluna única sequencial no Layout Compacto voltado a celulares). As listas verticais de Categorias e Grupos na tela da loja comportam até 7 a 8 barras completas antes de habilitar a rolagem interna, otimizando a altura útil do monitor sem provocar rolagem da tela.
  - **Container "Cargos e Permissões" (Estilo Discord, `CargosEPermissoesContainer`)**: Posicionado acima de "Usuários Participantes" na aba "Dados do Perfil", colapsado por padrão para ergonomia visual, com abas horizontais para cargos nativos (Dono, Sócio, Administrador, Funcionário) e cargos customizados da loja (`+ Novo Cargo`), exibindo a transparência radical de todas as permissões do sistema. Sócios e Donos possuem controle pleno para alterar todas as permissões de cargos inferiores (Administrador, Funcionário e cargos criados, persistidos em `Loja.permissoesCargosNativos`). Administradores e funcionários também podem alterar os cargos e papéis de outros membros caso recebam essa permissão dos Donos ou Sócios. No diálogo de membros participantes, permite vincular diretamente qualquer cargo criado da loja (`vincularCargoAoMembro`).
  - Resumo Operacional do Dia e Status da Loja (`StatusLojaView`): Painel gerencial no topo da tela (acima do interruptor de status da loja) exibindo métricas em tempo real — Faturamento do Dia (R$), Vendas Realizadas Hoje, Ticket Médio e Situação do Caixa (badge Aberto/Fechado com saldo real em espécie apurado no momento), visível para todos os trabalhadores em consonância com a transparência radical do Nous.
  - Tempo de conclusão geral de pedidos estipulável nas configurações da loja (aba "Dados"), com disparo automático de janela perguntando se pedidos aceitos decorridos já foram concluídos.
  - Gestão e controle de turno de caixa (`TurnoCaixa`): abertura com fundo de troco, suprimentos (reforços) e sangrias (retiradas) com justificativa e auditoria, apuração rigorosa de dinheiro líquido (deduzindo trocos devolvidos), fechamento cego com declaração por forma de pagamento, conferência de diferenças e impressão de comprovante térmico de fechamento. Histórico de turnos fechados interativo na janela "Caixa do Balcão" com efeito dinâmico de hover e clique para a janela `DetalhesTurnoCaixaDialog`, exibindo operadores responsáveis pela abertura e fechamento com foto do perfil por CPF, duração do turno, resumo financeiro completo (fundo, vendas em dinheiro/eletrônico/prazo, suprimentos, sangrias e quebra de caixa), lista detalhada de retiradas e depósitos identificando o operador com foto, CPF e justificativa, histórico de vendas do turno, reimpressão de comprovante e exclusão segura do registro de turno com confirmação e auditoria.
  - Gestão de Mesas e Comandas Abertas para Restaurantes: Cadastro de mesas com status dinâmico (livre/ocupada), lançamento contínuo de itens por trabalhador responsável, histórico de auditoria por item, impressão térmica de conferência não-fiscal de 58mm ou 80mm, divisão dinâmica de contas ("rachar a conta" em múltiplos pagamentos), taxa opcional de 10% de atendimento, descontos e transferência/unificação de mesas.
  - Gestão de pedidos e fluxo de comandas em tempo real (Novos, Aceitos, Concluídos, Cancelados com estorno de estoque e auditoria) com suporte a pagamentos parciais múltiplos, reimpressão térmica direta em pedidos aceitos, busca rápida por número (#0001), cliente ou produto nas abas Concluídos e Cancelados e lista de pedidos desktop ampliada.
  - Controle de estoque multivariado (`un`, `g`, `ml`) com proposta automática de baixa, confirmação humana mandatória e notificações de estoque baixo/esgotado interativas com reposição direta via diálogo de entrada de mercadorias.
  - Aba dedicada "Ajustes do Perfil" (antiga Interface do Perfil):
    - Container "Modo de Visualização e Layout do PDV": Alternância direta entre o Layout Expandido (com barra lateral e colunas duplas) e o Layout Compacto Padrão. Em dispositivos móveis (celulares), o modo compacto é o padrão mandatório e fixo para ergonomia ao toque (sem permissão de alternar para desktop no smartphone); no computador (desktop), o usuário mantém autonomia total para alternar entre os modos.
    - Letreiro Digital e Texto Deslizante Universal (`TextoRolante`): Toda a aplicação adota rolagem suave de texto da direita para a esquerda (efeito Marquee) para qualquer nome que exceda a largura do seu container (itens, categorias, grupos, clientes, fornecedores, mesas e títulos), garantindo leitura completa sem truncamentos secos ou quebras verticais.
    - Tela Cheia Nativa Windows (<kbd>F11</kbd>): Interceptador global no nível de hardware nativo em `main.dart` alternando full screen do Windows instantaneamente em qualquer ponto da aplicação (layout compacto para celulares, desktop expandido, tela de login ou popups).
    - Container "Comandos": Menu de teclas de atalho (<kbd>F1</kbd> a <kbd>F12</kbd>) iniciando com todas as funções como "Desativado" por padrão para configuração manual do usuário, <kbd>F11</kbd> fixo para Tela Cheia com `TextoRolante` e <kbd>Esc</kbd> para fechar janelas. No modo compacto para celulares (`Platform.isAndroid || Platform.isIOS`), o container é ocultado automaticamente por não haver teclado físico em smartphones; caso o usuário utilize o modo compacto no Windows ou conecte um teclado físico externo, o container é reabilitado dinamicamente.
    - Container "Tempo de Conclusão dos Pedidos": Definição de prazo médio com verificação automática de status de pedidos aceitos.
    - Container "Sons e Alertas do Sistema": Personalização e teste de áudio/bip para novos pedidos, prazos e leituras de códigos de barra.
    - **Container "Financeiro do Perfil"**: Painel dedicado para operações financeiras da loja com botão seguro de **Reset dos Registros de Transações** (limpa vendas, turnos de caixa e pagamentos de equipe, mantendo produtos, estoque e clientes). Protegido pela permissão `resetarTransacoes`, disponível para Donos, Sócios e membros autorizados.
    - **Módulo de Pedidos Programados e Contratos de Clientes ("Pedidos Programados")**: Fluxo completo de agendamento e contratos recorrentes acessível pela ficha do cliente, relatórios e operação em tempo real. Paridade total com a comanda do sistema: permite selecionar o produto como item solto/avulso ou vinculado a uma Categoria (somando o preço da categoria e disponibilizando grupos de componentes e acompanhamentos/adicionais com seletores `+`/`-`), variantes e observações. Dois modos intuitivos de programação: **Contrato / Dias da Semana** com botões seletores (<kbd>Seg</kbd> a <kbd>Dom</kbd>) e atalhos rápidos ("Qua a Sex", "Dias Úteis", "Todos os Dias") ou **Calendário Visual Interativo Mensal** embutido para seleção múltipla de datas. Avisos automáticos na inicialização do aplicativo resumem os agendamentos do dia, os pedidos entram automaticamente na fila de "Novos" na data devida e a janela de Relatórios traz container dedicado acima de Pendências com inspeção de comanda em 1 clique.
  - Cadastro de clientes e fornecedores com máscara adaptável CPF/CNPJ, autopreenchimento local soberano unificado (`DadosLocaisService`) e exportação de extrato completo de compras em PDF A4 com cálculo de dívida a prazo em tempo real.
  - **Módulo Financeiro Cooperativo e Operação do Dia (`financeiro_view.dart`)**:
    - Trilha de auditoria em tempo real, cálculo algorítmico de divisão igualitária dos excedentes, DRE por período com margens de lucro e exportação em PDF.
    - **Resumo Operacional do Dia / Contexto**: Posicionado como o **primeiro container da página** (logo abaixo do menu de filtro de período, tanto no layout de coluna única quanto no expandido), acompanhando dinamicamente o dia ou período de contexto selecionado (Hoje, dia específico ajustado via botões `<`/`>` ou período geral), consolidando Faturamento, Vendas, Ticket Médio, Saldo em Dinheiro e situação do caixa (Aberto/Fechado).
    - **Container "Vendas do Período"**: Posicionado abaixo de Compras do Período, com pesquisa multicampo de vendas (#pedido, cliente, produto), filtros rápidos por forma de pagamento e cards `BarraVenda` com limite ergonômico de rolagem.
    - **Filtros de Data Ágeis do Dia a Dia**: Botões rápidos `<` e `>` para avançar ou recuar dia a dia com 1 clique sem apagar o campo, seletor de calendário nativo temático (`showDatePicker`) e correção do cursor do teclado no `_DataInputFormatter` em `FinanceiroView` e `RelatoriosDialog`.
  - Impressão térmica padrão de 58mm e 80mm com seletor de largura de bobina, calibração bilateral universal de recuo (ajuste fino em milímetros à esquerda e à direita), seleção de modelo de fonte (Belleza, sem serifa, monoespaçada, serifada), prévia adaptativa de comanda resistente a fontes máximas (sem quebras verticais de preço ou estouros de margem), envio direto para impressora física e exportação em PDF.
- **Governança Coletiva, Isolamento Contextual e Notificações Deliberativas (`features/notificacoes`)**:
  - **Isolamento Contextual por Loja**: Em "Meus Perfis", o botão de notificações exibe estritamente demandas de usuário (convites de lojas e avisos de papéis), sem misturar alertas operacionais de lojas das quais o usuário não está trabalhando no momento. Ao entrar numa loja específica (`lojaId`), as notificações e o badge na AppBar filtram e atualizam exclusivamente os avisos e alertas de estoque crítico daquela loja.
  - **Ação em Massa "Limpar Todas as Notificações"**: Botão dedicado no cabeçalho de `NotificacoesDialog` para dispensar todos os avisos e alertas visíveis com um único clique (`dispensarTodasNaSessao`).
  - Autogestão participativa para membros de lojas com resolução interativa de alertas de estoque crítico diretamente ao tocar no card da notificação, repondo saldo no cofre, gerando auditoria transparente em Ações e sincronizando a tela do PDV em tempo real. Regras anti-despóticas: donos não podem excluir outros donos sem consentimento mútuo; sócios não podem alterar o papel de outros sócios sem aceite explícito.
- **Soberano, Local-First e de Alta Performance**: 100% autônomo e offline, impulsionado por um banco relacional local SQLite de alta performance (`sqflite_common_ffi` com transações atômicas ACID), migração automática transparente, exportação/importação de backup completo em arquivo JSON único (`file_selector`) com mesclagem inteligente não-destrutiva, desduplicação ativa de perfis por CNPJ, preservação de categoria e backup diário automático silencioso mantido em `%APPDATA%\Nous\backups`.
- **Distribuição Desktop e Android**: Instalador oficial para Windows (Inno Setup 6) em arquivo `.exe` único ultra-comprimido (`Nous_Instalador_v1.1.65_Versao_Teste.exe`) com regras automáticas de liberação no Windows Defender Firewall (portas TCP 8080 e UDP 45454) e pacote móvel APK (`Nous_Android_v1.1.65_Versao_Teste.apk`) com preservação nativa do estado da tarefa em memória no Android (`singleTask` + `alwaysRetainTaskState`), proteção nativa Win32 C++ contra múltiplas janelas abertas simultaneamente (evitando concorrência no SQLite) e sistema prioritário de verificação de atualizações local-first em background (`AtualizacaoService`).
- **Sincronização em Rede Wi-Fi Local e Autocura Mútua em Malha Distribuída (`servidor_rede_local.dart` e `cliente_rede_local.dart`)**: Operação simultânea e orgânica entre computador balcão e smartphones na mesma rede Wi-Fi local sem internet, com descoberta automática via broadcast UDP multi-interface (`255.255.255.255` e broadcast de sub-rede para unir cabo Ethernet e rádio Wi-Fi), timeout ágil de conexão (4s) e isolamento absoluto de cofres e pedidos por loja (`PedidoLoja.lojaId`). Toda a aplicação conversa como um organismo unificado: qualquer informação ou foto de perfil/identidade faltante em qualquer nó é curada automaticamente pelo dispositivo que a possui. Validação física e soberana de mídias no host eliminando caminhos fantasmas, propagação instantânea via WebSocket (`usuario_atualizado`), download físico soberano de fotos (`remota_<hash>`), recarga reativa em tempo real da interface em todos os nós pareados, auto-associação de membros e distribuição local-first de instaladores e APKs sem dependência de nuvem.

Os módulos futuros — rede autônoma de entregadores, banco comunitário e autogestão deliberativa — estão planejados e estruturados no roteiro.

**Atualmente funcional para desktop (Windows) e Android, em constante refinamento antes da distribuição pública.**

## Arquitetura

O Nous é uma aplicação Flutter/Dart. Algumas decisões estruturais merecem
estar bem documentadas, já que o objetivo é que uma equipe cada vez maior —
e, no futuro, uma verdadeira federação de colaboradores, não muito diferente
do federalismo que a própria política deste projeto exige — consiga
trabalhar neste código sem atropelar o trabalho umas das outras.

### Organização por Feature, não por camada

O código é organizado por **assunto de negócio (feature)**, não por camada
técnica. Cada pasta dentro de `lib/src/features/` (`auth`, `busca`, `chat`, `notificacoes`, `pdv`,
e módulos planejados: `autogestao`, `banco`, `delivery`, `timeline`) funciona
como um módulo independente, com seus próprios `controllers/`, `models/`, `providers/`,
`services/` e `views/` dentro dela. As peças compartilhadas (tema, widgets
genéricos, serviços centrais, utilitários) ficam em `lib/src/core/`, em vez de serem
duplicadas em cada feature.

### Modularidade Estrita e Fim dos Monólitos

Para garantir manutenibilidade contínua, zero dívida técnica e colaboração fluida, **nenhum arquivo de código Dart deve se tornar um monólito (teto saudável estrito: 500 a 800 linhas no máximo)**. Telas e funcionalidades complexas são fatiadas em camadas desacopladas com responsabilidades bem definidas:
- **`views/`**: Responsável apenas pela casca da tela (Scaffold, AppBar, layouts responsivos e montagem).
- **`controllers/` ou `helpers/`**: Regras de negócio, manipulação de estado (`ChangeNotifier`) e fluxos assíncronos isolados das árvores de widgets.
- **`widgets/`**: Componentes visuais atômicos, painéis e cards reutilizáveis.
- **`dialogs/`**: Modais, popups e diálogos de contexto em arquivos independentes.
- **`services/`**: Serviços especialistas (ex.: persistência SQLite, despacho na malha Wi-Fi, geradores ESC/POS, controladores de spooler).

### Alta Performance: Separação entre Local-First Leve e Blockchain

Para garantir a resposta instantânea que uma rede social massiva e uma frente de caixa exigem (60 quadros por segundo constantes, sem engasgos nem consumo excessivo de bateria), **o Nous roda estritamente sobre uma arquitetura Local-First leve com SQLite local indexado e WebSockets diretos**. Mensagens, pedidos, atualizações de perfil e registros de auditoria acontecem em milissegundos.

A tecnologia de blockchain, encadeamento de blocos e imutabilidade criptográfica estrita fica **reservada exclusivamente para o módulo futuro de Autogestão Social (`features/autogestao`)**, onde assembleias, deliberações de regras, votações de urnas e divisão patrimonial cooperativa exigem consenso criptográfico inviolável sem comprometer a usabilidade do restante do sistema.

### Gerenciamento de estado: Provider

O estado do app é gerenciado com o pacote `Provider`. Cada área principal
que precisa de estado compartilhado expõe um provider baseado em
`ChangeNotifier` (`AuthProvider`, `PdvProvider`, `NotificacoesProvider`, e outros que virão),
registrado uma única vez no `main.dart` via `MultiProvider` e disponível
para toda a árvore de widgets.

### Sistema de tema e personalização soberana

A interface é 100% controlada por tema, através de uma classe `AppTheme`
(cor de fundo, cor de fundo dos cards, cores de texto, cor dos botões,
bordas, cor de ações de perigo e exclusão `dangerColor`, fonte e escala de fonte) e de um `ThemeController` que avisa o app
inteiro quando o tema muda. O usuário pode criar, personalizar e salvar seus próprios
temas com nome via seletor estilo Canva. As configurações visuais e temas salvos são persistidos individualmente por cidadão (chaveados pelo `cpf`), restaurando as preferências visuais de cada perfil no momento do login. Além disso, todas as ações destrutivas e exclusões da aplicação seguem um padrão estrito: botões estilizados com `theme.dangerColor` e diálogo de confirmação prévia obrigatório. Nenhuma tela fixa cores ou fontes "no braço" — tudo vem dinamicamente do `AppTheme` ativo.

### Uma pergunta em aberto: escala para milhões de usuários

Tudo que foi descrito acima é sobre como o **cliente Flutter** está
organizado — isso, sozinho, não resolve o que é necessário para suportar
milhões de usuários simultâneos numa plataforma em tempo real, interligada,
em formato de rede social. Isso é um **problema de backend e
infraestrutura** (bancos de dados, mensageria em tempo real, escalonamento
horizontal, provavelmente um backend orientado a serviços em vez de um
monólito único), e **ainda não foi projetado**. Isso está sinalizado aqui de
propósito, como uma decisão de arquitetura em aberto que o projeto vai
precisar enfrentar de frente assim que a base do lado cliente — começando
pelo PDV e Chat — estiver sólida, não algo que a estrutura de pastas atual já
resolva sozinha.

## Estrutura do Projeto

```
lib/
├── main.dart
└── src/
    ├── core/                 # Compartilhado entre todas as features
    │   ├── services/         # Motor SQLite (BancoDadosService), sons, atualizações...
    │   ├── theme/            # AppTheme, ThemeController e widgets customizadores de tema
    │   ├── utils/            # Utilitários e formatadores compartilhados
    │   ├── views/            # Views centrais e casca de navegação compartilhada
    │   └── widgets/          # Widgets genéricos (app bar, FloatingBottomNavBar, TextoRolante...)
    │
    └── features/
        ├── auth/             # Identidade cidadã, ancoragem em CPF, perfil social & privacidade
        ├── busca/            # Descoberta regional e mapa interativo (BuscaMapaView)
        ├── chat/             # Mensageria estilo WhatsApp, fila outbox & sincronia de mídias
        ├── compras/          # Motor de carrinho de autoatendimento e compras por catálogo
        ├── notificacoes/     # Governança deliberativa, alertas isolados por loja & consentimento
        ├── pdv/              # PDV completo, estoque, finanças, impressão térmica & malha Wi-Fi
        └── timeline/         # Feeds multiformato, reels, reprodutor de áudio, livros, stories & interações
```

*(Módulos planejados no roteiro arquitetural: `autogestao/` e `banco/`).*

Cada pasta de feature segue uma estrutura interna estritamente modular conforme cresce:
`controllers/`, `models/`, `providers/` (com `providers/helpers/`), `services/` (com subpastas de domínio como `impressao/`, `loja/`, `rede_local/handlers/`, `relatorios/`, `montador/`) e `views/` (dividido em `views/dialogs/` e `views/widgets/`).

## Roteiro (Roadmap)

1. **Núcleo de PDV e Governança** — totalmente funcional e em evolução contínua. Ponto de venda completo, sincronização Wi-Fi local-first com Transparência Radical, isolamento estrutural de pedidos por loja (`PedidoLoja.lojaId`), proteção anti-sobrescrita de imagens em rede local, leitor de código de barras USB (bipador), controle de turno de caixa (`TurnoCaixa`), estoque multivariado (`un`/`g`/`ml`), clientes e fornecedores com autopreenchimento local soberano, financeiro cooperativo com regime de caixa e histórico estruturado de abatimentos de fiado (`PagamentoFiado`), impressão térmica de 58mm e 80mm universal com calibração bilateral de recuo, backup diário automático silencioso, instalador oficial Windows (`dist/Nous_Instalador_v1.1.73_Versao_Teste.exe`) e pacote APK Android (`dist/Nous_Android_v1.1.73_Versao_Teste.apk`).
2. **Mensageria Soberana e Chat Interno (`features/chat`)** — totalmente funcional. Envio instantâneo otimista em 0ms, fila de saída offline (*outbox*) com retentativas automáticas, confirmação visual completa em 4 estágios (relógio pendente, 1 check cinza de envio, 2 checks cinzas de entrega e double check azul `#34B7F1` para mensagens lidas), fixação e arquivamento de conversas, isolamento estrito entre chats pessoais e de loja com intercalação bilateral de lados (esquerda/direita) e título de assunto centralizado, WebSockets em tempo real, envio de fotos, arquivos e comandas interativas de vendas, histórico de edições, exclusão em até 60 segundos, captura rápida com câmera, backup em JSON e exclusão deliberativa mútua.
3. **Perfil Social Cidadão, Privacidade, Biometria e Busca e Mapa (`features/auth` e `features/busca`)** — totalmente funcional. Identificador soberano `@username`, mascaramento universal de CPF (`123.•••.•••-••`) com botão de olho dinâmico, login automático por biometria em celulares, privacidade granular com revelação local permanente para o titular e solicitação deliberativa para terceiros, e tela interativa **Busca e Mapa** com rotas OSRM, navegação 3D e projetos comunitários.
4. **Rede Social, Timeline e Stories (`features/timeline`)** — totalmente funcional. Publicações multiformato (fotos em carrossel com zoom, vídeos com player nativo, áudio com cifras/letras, leitor PDF multipáginas, livros, escritos), stories de 24h com anéis coloridos e destaques, tela dividida estilo Instagram no desktop, insights de engajamento, feeds Descoberta e Seguindo, sincronização SQLite WAL com tombstones.
5. **Rede autônoma de Fretes e Viagens (`features/delivery`)** — funcional! Cadastro de CNH Digital brasileira (validação oficial SENATRAN de 11 dígitos), múltiplos veículos no padrão CRLV-e (RENAVAM, Código de Segurança CRV, último licenciamento e proprietário CPF/CNPJ), disponibilidade exclusiva por CPF, chamadas no mapa em 2 etapas com código de confirmação de 4 dígitos, negociação integrada ao chat, **Registrar Rota** com declaração de gastos (`Combustível`, `Manutenção`, `Outros`), **Agendamentos de Hoje**, relatórios completos no SQLite com **Pendências À Prazo** e **Financeiro** contextualizado.
6. **Banco comunitário e crédito mútuo (`features/banco`)** — planejado, incluindo contas públicas geridas pela plataforma.
7. **Autogestão deliberativa e Livro-Razão Criptográfico (`features/autogestao`)** — planejado, para votações em urnas soberanas, deliberações de regras coletivas e consenso imutável.
8. **Arquitetura de backend federada/descentralizada** projetada para tráfego em tempo real em escala social.

## Curiosidades para Nerds

- **Total de Código em Produção (sem contar testes e builds):** **190.357 linhas de código Dart** distribuídas em **727 arquivos** dentro de `lib/`.
- **Bateria de Testes Automatizados:** **226 testes executados** em **41 arquivos de teste** dentro de `test/`, cobrindo desde contabilidade de ponto de venda, conciliação de caixa e criptografia até sincronização pan-dispositivo e mensageria em malha local.
- **Motor 100% Local-First:** Zero dependência de nuvem para a operação diária, banco de dados SQLite local em modo WAL (`journal_mode = WAL`), sincronização reativa a 60 fps com `Provider` e malha de autocura peer-to-peer em rede local sem internet.

## Licença / License

Distribuído sob a licença **GNU Affero General Public License v3.0 (AGPLv3)**. Veja o arquivo [LICENSE](LICENSE) para mais detalhes.

Licensed under the **GNU Affero General Public License v3.0 (AGPLv3)**. See the [LICENSE](LICENSE) file for details.
