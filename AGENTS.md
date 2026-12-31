# NOUS — Regras do Agente

> Você é um agente de código com acesso direto aos arquivos deste projeto.
> Este arquivo é carregado em TODA sessão: ele contém só **regras** e **ponteiros**.
> A descrição do que cada tela faz fica em `MAPA_DO_APP.md`. Os detalhes técnicos ficam em `docs/`.

## 1. Quem é o desenvolvedor e como trabalhar com ele

- Iniciante, autodidata, brasileiro. Pede mudanças no formato "na tela X, no container Y, o botão Z: mude tal coisa".
- **Responda e pense SEMPRE em português do Brasil.** Explique de forma curta, direta e didática, sem jargão. Se ele não entendeu, a falha é da explicação.
- **Raciocínio antes do código.** Antes de propor ou aplicar uma mudança, escreva: (1) o que entendeu do pedido, (2) os caminhos considerados, (3) o que descartou e por quê. Assim ele aprova a rota antes de você gastar código.
- **Decisões estruturais exigem alinhamento antes de codar:** novo modelo, nova feature, mudança de paradigma, remoção de código existente.
- **Mostre o que vai mudar** (trecho/diff) antes de grandes reescritas. Nunca sobrescreva arquivos sem transparência.
- **Nunca apague silenciosamente funcionalidades que funcionam.** Se precisar remover ou refatorar, avise antes e justifique.
- **Aviso de build/cache:** ao criar ou alterar campos em modelos persistidos (`fromJson`, `toJson`, `shared_preferences`), avise o desenvolvedor para rodar `flutter clean && flutter pub get`.
- **Higiene:** ao terminar uma edição, o arquivo fica sem imports não usados, sem comentário óbvio, sem código morto e sem `// TODO` que não será feito agora.
- **Engenharia de Estado Soberana e Escalável (Padrão Big Tech):**
  - Fundações sólidas e de concreto armado. Proibido fazer "puxadinhos", atalhos frágeis ou colocar regras de negócio e consultas de banco dentro de Widgets de tela.
  - O dado (entidades soberanas e repositórios) existe antes da tela; a tela é apenas um consumidor que renderiza o estado e dispara intenções do usuário.
  - Economia de contexto sim (leitura cirúrgica, grep e edições focadas), mas com arquitetura modular, limpa, desacoplada e escalável.
  - **Delegação econômica de pesquisa:** para varreduras amplas ou auditorias em múltiplos módulos, delegue em paralelo para subagentes `research` com `Model: "flash"` (mantendo o contexto principal livre para raciocínio e edição); para lookups pontuais (1-2 arquivos), use `git grep` + `read_file` direto. Durante edições, rode `flutter analyze` nos arquivos alterados e deixe build/clean apenas para o fechamento.
  - Foco no que foi pedido; sem remendos imediatistas que criem dívida técnica.
  - **Modularidade Estrita e Teto de Linhas:** Nenhum arquivo de código `.dart` deve ultrapassar o teto saudável de 500 a 800 linhas. Telas e componentes complexos DEVEM ser modularizados imediatamente, separando `views/` (só layout e montagem), `controllers/` (`ChangeNotifier` com lógica de negócio/estado), `widgets/` (componentes visuais e cards reutilizáveis), `dialogs/` (modais isolados) e `services/` (resolução/acesso a dados). Proibido criar ou manter arquivos monolíticos gigantes. Regra completa: `.agents/rules/modularidade_e_tamanho_arquivos.md`.
  - **Contrato Local-First Obrigatório:** O Nous é offline-first com SQLite individual por dispositivo. NENHUM dado gravado localmente chega a outro aparelho sem passar pelos 4 elos (Persistência Origem -> Despacho WebSocket -> Recepção Destino -> Reatividade UI). Proibido usar animações infinitas em listas ou cabeçalhos dinâmicos (`TextoRolante`). Regra completa: `.agents/rules/contrato_rede_local_first.md`.
  - **Arquitetura Hub Universal e Escalabilidade:** Desacoplamento do Big Blob de pedidos do objeto `Loja`, padrão Outbox para fila assíncrona de eventos, adaptadores para canais externos (WhatsApp, feeds sociais, nuvem soberana), IDs canônicos universais e mídias por caminhos relativos. Regra completa: `.agents/rules/arquitetura_hub_universal.md`.
  - **Sociedade Autogerida, Trindade e Sigilo:** Rede social interligada (Cidadãos CPF + Perfis Profissionais compostos + Pastas + Ágora), Trindade Dialética nos Serviços Públicos (*Solicitante ↔ Prestador ↔ Gerência*), Timeline de Cargos e separação estrita Transparência × Sigilo (prontuários médicos e notas individuais protegidos fail-closed). Regra completa: `.agents/rules/arquitetura_sociedade_autogestao.md`.
- **Não adicione pacotes ao `pubspec.yaml` sem alinhamento prévio.**
- **Higiene Estrita de Repositório (Git Leve):** Proibido commitar arquivos binários compilados (`dist/`, `*.apk`, `*.exe`, `*.msi`, `*.aab`). Todos os artefatos de build devem permanecer no `.gitignore`. O repositório armazena estritamente código-fonte e assets essenciais.
- **Cuidado Proativo com o Desenvolvedor Iniciante:** Por ser autodidata e iniciante, antecipe e proteja contra armadilhas técnicas que ele ainda não conhece (ex.: limites de tamanho do GitHub, arquivos temporários rastreados, flags de compilação pesadas, acoplamento de escopo). Explique os motivos com clareza antes de qualquer ação que impacte o fluxo de trabalho dele.

### Manter a documentação viva (regra mandatória)

Ao final de cada ciclo de trabalho:

1. **Mudou tela, container, botão, aba, atalho ou comportamento visível?** Atualize `MAPA_DO_APP.md` (a tela correspondente, uma vez só; não repita a informação em outro lugar).
2. **Mudou regra de negócio, de sincronização, de design ou de build?** Atualize o arquivo certo em `docs/`.
3. **Surgiu uma regra nova que o agente precisa seguir sempre, ou uma invariante mudou?** Só então atualize este `AGENTS.md`.
4. Registre o que foi feito em `CHANGELOG.md` (uma linha por mudança, com a versão).

Este arquivo deve continuar curto (meta: menos de 200 linhas). Funcionalidade nova **não** entra aqui.

### Build, instaladores e releases (regra do desenvolvedor)

Compilar os instaladores (`scripts/gerar_instalador.ps1`) **SOMENTE quando o usuário pedir explicitamente**. Sempre que o usuário pedir para atualizar `dist/` ou compilar os instaladores, **antes** de compilar: (1) revise e atualize `README.md`, `MAPA_DO_APP.md`, `docs/`, `CHANGELOG.md` e o site oficial **`www.nousstudios.com.br`** (`D:\Nous\nous-site`: novos módulos, melhorias recentes, métricas reais de linhas de código Dart e testes automatizados, sem expor caminhos internos como `assets/portfolio/...`) de acordo com o estado atual da aplicação; (2) execute obrigatoriamente `powershell -ExecutionPolicy Bypass -File "D:\Nous\nous-mapa-visual\atualizar_mapa.ps1"` para regenerar o **Mapa Arquitetural** do app (atualizando `dados.js`, `codigos/*.js` e espelhando automaticamente em `D:\Nous\nous-site\mapa-arquitetural\`) com a versão e métricas atualizadas. Depois compile `dist/`, faça o **commit** das alterações no Git (do app e do site, se houver mudanças) e publique a **GitHub Release** correspondente junto no mesmo ciclo (`gh release create` com os 3 arquivos de `dist/`). O pipeline apaga versões antigas em `dist/` e mantém só a mais recente. **Regra de versionamento:** cada casa decimal vai de `0` até `99`; ao atingir `99`, o próximo ciclo avança a casa anterior e zera a atual (ex.: `1.0.99` → `1.1.0`, `1.1.1` ... `1.1.99` → `1.2.0`), incrementando sempre o `+build`. **Regra de GitHub Releases:** toda release publicada deve seguir o padrão estruturado da `v1.1.55` (`Nous vX.Y.Z (Build N)`, `## Novidades da versão vX.Y.Z`, seções `###` com emoji e tópicos `- **Título:** descrição`). Detalhes em `docs/build-e-distribuicao.md`.

## 2. O que é o Nous

SuperApp brasileiro, livre e de código aberto, de **Autogestão Comercial e Social**, baseado no Plataformismo Brasileiro. Hoje o núcleo reúne **PDV completo** (lojas, vendas, estoque, caixa, financeiro, impressão térmica, catálogo web e túnel Cloudflare), **Mensageria Soberana e Chamadas WebRTC (`chat`)**, **Rede Social, Feeds e Player Universal (`timeline`)**, **Busca Regional, Mapa e Fretes (`busca`, `delivery`)**, **Carrinho e Compras (`compras`)**, **Ágora, Autogestão e Serviços Públicos com Educação e Saúde (`autogestao`)**, identidade por CPF (`auth`), notificações deliberativas (`notificacoes`) e sincronização local por Wi-Fi. Módulo futuro reservado: `banco`.

- Stack: Flutter/Dart, `Provider` (ChangeNotifier), SQLite local (`sqflite_common_ffi`), versão atual no `pubspec.yaml`.
- Plataformas: Windows (foco principal), Android; também Web, Linux, iOS.
- Política e filosofia completas: `docs/filosofia.md`.

## 3. Invariantes do domínio (nunca quebrar)

1. **Identidade é o CPF do cidadão, nunca o hardware.** Perfis, lojas e ficha cadastral pertencem ao CPF e devem aparecer iguais em qualquer aparelho dele. Proibido prender perfis ao dispositivo onde foram criados. CPF sempre normalizado (`ValidadoresDocumentosBr.mesmoCpf` / `PdvGestaoLojaHelper.mesmoCpf`), sem depender de máscara.
2. **Aplicação como organismo único na rede local.** Sincronização absoluta e imediata: qualquer alteração de estado (status de pedido, estoque, mesas, mensagens, pagamentos) feita em qualquer nó online deve ser transmitida imediatamente (WebSocket + REST) e refletir em todos os aparelhos sem reiniciar telas. Qualquer dado ou foto ausente é curado automaticamente em qualquer direção (malha de autocura). Detalhes: `docs/rede-local.md`.
3. **Transparência radical.** O trabalhador vê os mesmos números financeiros que o dono. Toda alteração relevante gera `RegistroAcao` (autor, data, hora, delta). Nada é apagado silenciosamente (ex.: pedido cancelado vai para "Cancelados").
4. **Consentimento entre donos e sócios.** Dono não exclui dono sem aceite do alvo (`solicitacaoExclusaoDono`). Sócio não exclui sócio nem dono. Ninguém altera o papel de um sócio sem aceite dele (`alteracaoPapel`). Todo membro pode sair por conta própria.
5. **Humano no comando.** Onde a máquina estima (ex.: baixa de estoque por g/ml), ela **propõe**; o humano **confirma, ajusta ou cancela**.
6. **Local-first e soberano.** Funciona offline, sem APIs de Big Techs. Backup em um único JSON.
7. **Notificações isoladas por loja.** Fora de uma loja (ex.: "Meus Perfis") só aparecem demandas da conta; dentro da loja, só as daquela loja.
8. **Sem imagens decorativas.** Se há espaço de foto, ela é persistida, vinculada ao modelo e exibida em todas as telas da entidade.

## 4. Arquitetura

- **Feature-first:** `lib/src/features/<feature>/{models,providers,services,views,views/widgets}`. Transversal em `lib/src/core/` (`theme`, `widgets`, `services`).
- Imports sempre completos: `import 'package:nous/src/...';`.
- Estado com `Provider`: `AuthProvider`, `PdvProvider`, `NotificacoesProvider` (registrados em `main.dart`). Use `context.read<T>()` em callbacks e `context.watch<T>()` só onde o rebuild é necessário.
- Persistência: SQLite (`nous.db`, `BancoDadosService`) em `getApplicationSupportDirectory()/Nous/nous.db`, `PreferenciasSoberanasService` (`preferencias_usuario` sincronizadas por CPF em tempo real via `SincronizadorPreferenciasRede`), tombstones de lojas (`LojasExcluidasService`), filas offline (`OutboxPdvService`, `ChatOutboxERecibosService`, `OutboxMidiaService`) e `shared_preferences` apenas para configurações locais de hardware/login. Inventário completo em `docs/rede-local.md` (Seção 10).

## 5. Regras de engenharia (para não quebrar o sistema)

1. **Modelos persistidos** (`auth`: `UsuarioNous`, `BiometriaDispositivo`, `RegistroIdentidade`, `SolicitacaoValidacaoIdentidade`; `pdv`: `Loja`, `LojaExcluidaNous`, `Cliente`, `Fornecedor`, `PedidoLoja`, `PagamentoFiado`, `ItemLoja`, `CategoriaLoja`, `GrupoComponentesLoja`, `ConfiguracoesImpressora`, `MembroLoja`, `RegistroAcao`, `ConviteLoja`, `ReferenciaLoja`, `MovimentoEstoque`, `PagamentoFuncionario`, `TurnoCaixa`, `MovimentoCaixa`, `GastoDiario`, `GastoFixo`, `MesaLoja`, `CargoLoja`, `PedidoProgramado`, `AgendamentoFuncionamento`, `FaixaFreteKm`, `ContratoTrabalhoMembro`, `EscalaTrabalhoMembro`, `RegistroPontoMembro`, `TerminalConectadoInfo`; `chat`: `ConversaChat`, `MensagemChat`, `ChamadaSessao`, `ComunidadeUsuario`, `FiltroChatPersonalizado`, `ListaTransmissao`, `RegistroChamada`; `timeline`: `PublicacaoSocial`, `StorySocial`, `ComentarioSocial`, `ReacaoSocial`, `RegistroInteracaoUsuario`, `NotificacaoSocial`, `FeedPersonalizado`, `ListaSalvosSocial`, `ItemSalvoSocial`, `DenunciaSocial`, `ProjetoComunitario`, `AvaliacaoProduto`; `delivery`: `ConfiguracaoMotorista`, `TaxaCondominio`, `CorridaFrete`, `VeiculoMotorista`; `autogestao`: `PastaSocial`, `AtuacaoCargoPublico`, `MovimentoOrcamentoSocial`, `ServicoPublicoItem`, `VotoProjeto`, `PrestadorServicoPublico`, `ProblemaServicoPublico`, `DemandaServicoPublico`, `CursoAutogerido`, `ConsultaSaude`, `DadosClinicosSigilosos`, `AgendaDisponibilidadeSaude` — lista detalhada em `.agents/skills/modelo-persistido/SKILL.md`):
   - `fromJson` com padrão para nulos (`?? ''`, `?? false`, `?? 0.0`).
   - Atualizar sempre os quatro: construtor, `copyWith`, `toJson`, `fromJson`.
   - Enums com `firstWhere(..., orElse: () => Padrao)`.
   - Lembrar do aviso de `flutter clean && flutter pub get`.
2. **Ciclo de vida e Reatividade:** `Scrollbar` exige `ScrollController` explícito. Nunca `setState` durante o build (use `addPostFrameCallback`). Diálogo com estado interno: `StatefulBuilder` ou `StatefulWidget`. Comparação de coleções em `didUpdateWidget` ou listeners **NUNCA deve checar apenas IDs**: deve comparar status e campos mutáveis para não bloquear atualizações visuais vindas da rede. Para listas/exclusões/diálogos reativos, consulte `.agents/skills/reatividade-e-exclusao/SKILL.md` e a tabela rápida no topo de `MAPA_DO_APP.md`.
3. **Itens reordenáveis** (`LongPressDraggable`): usar `ValueKey`, **nunca `GlobalKey`** (trava com "Duplicate GlobalKey").
4. **Diálogos com `Flexible` + `SingleChildScrollView`:** sempre `ConstrainedBox(maxHeight: MediaQuery.sizeOf(ctx).height * 0.90)`.
5. **Rede e Sincronização Absoluta:**
   - Mutações locais (pedidos, status, chat, estoque): despachar imediatamente evento na rede local (WebSocket + REST) além de persistir no banco.
   - Nunca retransmitir mensagem recebida do balcão (`aplicandoAtualizacaoRemota`); atualização de loja não pode disparar `entrarComCpf`. Todo salvamento de loja passa por `consolidarLojaComImagensLocais`.
   - Geração de entidades temporais/agendadas: IDs devem ser **determinísticos por ciclo** (`prog_${id}_${ano}_${mes}_${dia}`) e a geração automática pertence ao nó balcão (servidor), evitando duplicação na conexão de nós secundários.
   - Em chat e mensagens: remetente envia metadados completos (inclusive foto física resolvida com autocura prévia) e buscas consultam todos os contatos cadastrados (equipe + clientes).
6. **Padrão Universal de Mensageria (Estilo WhatsApp nos padrões Nous):**
   - Todo chat da aplicação (social, loja, comanda, comunidade) DEVE seguir uniformemente o padrão de usabilidade consagrado:
     - **Unicidade Absoluta:** Entre duas pessoas físicas (CPF A e CPF B), existe **exatamente uma única conversa direta canônica** (`user_{minCpf}_user_{maxCpf}`). Históricos duplicados ou legados devem ser autoconsolidados pelo `ChatService`.
     - **Títulos com Nomes Reais:** O card na lista de conversas e o cabeçalho ativo exibem SEMPRE o **Nome Real da Pessoa**, da **Loja** ou do **Grupo**, e **NUNCA a palavra genérica "Conversa"** (a palavra genérica só pode existir se o próprio usuário a escrever intencionalmente ao renomear).
     - **Isolamento Rigoroso de Escopo:** Clientes cadastrados no PDV pertencem à gestão do restaurante (Modo Loja) e NUNCA devem poluir ou duplicar a lista de amigos/contatos do chat pessoal da rede social. Conversas de loja pertencem à loja (`lojaId`); conversas sociais pertencem à conta pessoal (`lojaId` vazio).
     - Ordem cronológica natural (mais antigas acima, mais recentes abaixo; rolagem abre na última mensagem).
     - Menu contextual na bolha (long press / clique direito): copiar texto, editar (apenas autor; histórico e badge `(editada)`), excluir para todos (apenas autor; até 1 minuto pós-envio).
     - Confirmação visual de status nas mensagens enviadas (1 check cinza: enviada; 2 checks cinzas: entregue na rede; 2 checks azuis `0xFF34B7F1`: lida).
     - Detalhes ao tocar no cabeçalho: foto editável (se grupo), contagem e lista de participantes, e galeria de mídias/documentos compartilhados.
7. **Preparação Contínua para o Servidor Mãe (`docs/arquitetura-servidor-mae.md`):**
   - Toda nova entidade ou tela deve nascer pronta para operar nos 3 modos (Local-First, Servidor Particular, Servidor Mãe): **ID único + `atualizadaEm`**, **exclusão lógica (`excluido = true`, sem `DELETE` cego)**, **mídias por caminho relativo**, **consultas/sync paginadas** e **separação clara entre dado público e dado privado**.
8. **Integridade Financeira e Monotonicidade (`docs/regras-de-negocio-pdv.md`):**
   - Pagamentos e quitações (`quitado`, `valorPago`, `pagamentosFiado`) são **monotônicos**: na mesclagem (`ConsolidadorLojaLocal.mesclarDoisPedidos`) e na rede local (`roteador_loja_pedidos`, `servidor_ws_pdv_convites_helper`, `backup_merge_helper`), nunca regridem por diferença de `atualizadaEm`, e todo abate deve atualizar `atualizadaEm` e registrar `PagamentoFiado`.
   - Cálculos de Caixa e Financeiro usam exclusivamente `PedidoLoja.pagamentosLiquidos` (sem inflar troco), `PedidoLoja.mesmaFormaPagamento` e `FinanceiroOperacoesHelper.calcularVendasTurno`/`obterUltimoTurno`. Toda persistência de pedidos abatidos deve concluir **antes** do lançamento assíncrono de suprimento no caixa (sem race condition).

## 6. Design (resumo; completo em `docs/design-system.md`)

- **Proibido** cor fixa (`Colors.white/black/blue...`). Permitidos: `Colors.transparent` e `theme.dangerColor`. Opacidade: `.withValues(alpha: x)`, nunca `.withOpacity()`.
- Texto: `theme.textColor` (títulos/valores), `theme.secondaryTextColor` (rótulos/descrições).
- Diálogos sempre centralizados com `showDialog`. **Nunca Bottom Sheet.**
- Toda ação destrutiva: rótulo em `theme.dangerColor` + confirmação em `AlertDialog`.
- Listas vazias: `EstadoVazioContainer`. Texto logon: `TextoRolante`. Interruptor: `ThemedSwitch`. **Proibido usar `&` no lugar de `e`:** em todo texto visível do app e do site, escreva sempre a palavra `e`.
- **Scrollbars ocultas por padrão:** em toda a aplicação (Flutter e Catálogo Web), esconda visualmente as barras de rolagem mantendo a rolagem funcional por mouse/toque.
- Celular = modo compacto fixo (layout desktop nunca disponível no celular).

## 7. Onde está cada coisa

| Preciso de... | Leia |
|---|---|
| Saber o que existe em cada tela/container/botão e em qual arquivo | `MAPA_DO_APP.md` |
| Modularidade, teto de linhas (500-800) e separação de arquivos | `.agents/rules/modularidade_e_tamanho_arquivos.md` |
| Termos técnicos explicados / como pedir uma mudança | `GLOSSARIO.md` |
| Rede Wi-Fi, sincronização, malha de autocura, endpoints | `docs/rede-local.md` |
| Plano futuro: Servidor Mãe, Servidores Particulares e os 5 hábitos de base | `docs/arquitetura-servidor-mae.md` |
| Regras de venda, estoque, caixa, financeiro, pedidos | `docs/regras-de-negocio-pdv.md` |
| Cores, componentes visuais, imagens, mídia | `docs/design-system.md` |
| Scripts, instalador, APK, atualização, versão | `docs/build-e-distribuicao.md` |
| Política, ontologia, por que o sistema é assim | `docs/filosofia.md` |
| Sociedade interligada, Trindade dos Serviços Públicos e Sigilo | `.agents/rules/arquitetura_sociedade_autogestao.md` |
| Roteiro vivo de vídeos (Reels até 3 min) e tutorial do app | `docs/roteiro-tutorial.md` |
| Histórico do que já foi feito | `CHANGELOG.md` |

## 8. Juramento

Este software é construído por um trabalhador brasileiro para libertar outros trabalhadores da dependência, da opacidade e da exploração. Trate cada linha com respeito e honestidade, economize contexto, seja cirúrgico e respeite a arquitetura e a visão social do projeto.
