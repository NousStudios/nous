# Rede Local, Sincronização e Malha de Autocura

Princípio: **toda a aplicação conversa como um só organismo.** Qualquer informação ou foto que falte em um aparelho e exista em outro dispositivo da mesma rede deve ser atualizada nos demais, de forma orgânica, em qualquer direção, sem importar quem é servidor ou cliente.

Arquivos principais: `pdv/services/rede_local/servidor_rede_local.dart`, `pdv/services/rede_local/manipulador_midia_servidor.dart`, `pdv/services/rede_local/cliente_rede_local.dart`, `pdv/services/rede_local/transferencia_arquivos_rede.dart`, `pdv/services/rede_local/reconciliador_loja_rede.dart`, `pdv/services/rede_local/sincronizador_usuarios_rede.dart`, `auth/providers/auth_provider.dart`, `auth/services/contas_nous_service.dart`, `pdv/services/imagem_service.dart`, `pdv/services/lojas_service.dart`, `pdv/providers/pdv_provider.dart`. Interface: `SincronizacaoRedeDialog` (ver `MAPA_DO_APP.md`, 4.1).

## 1. Arquitetura

- Motor nativo do Dart (`dart:io`: `HttpServer`, `WebSocket`, `RawDatagramSocket`). Sem internet, sem nuvem.
- **Servidor balcão** (`ServidorRedeLocal`): computador do caixa, porta **8080**. Anuncia presença por **broadcast UDP a cada 3 s na porta 45454** (`nous_loja_anuncio`) para todos os endereços de broadcast das interfaces de rede físicas locais (filtrando adaptadores virtuais de WSL/Docker/VMs) e `255.255.255.255`.
- **Terminal móvel** (`ClienteRedeLocal`): escuta a porta 45454 e dispara simultaneamente **radar ativo de sub-rede HTTP** (consultando `/api/status` na faixa local em lotes paralelos rápidos e testando o último IP salvo prioritariamente), garantindo conexão instantânea mesmo se o roteador ou o sistema Android bloquear pacotes UDP broadcast.
- **Auto-conexão proibida:** o computador que hospeda o servidor não pode se conectar a si mesmo como terminal móvel (evita tempestade de ecos e loops de WebSocket).
- **Presença do host:** ao iniciar o servidor, a própria máquina aparece na lista de pareados (`Icons.desktop_windows_rounded`, `Platform.localHostname`).
- **Identificação:** cada terminal envia `nomeDispositivo`, `cpf` ativo e `nomeUsuario`.
- **Android:** `AndroidManifest.xml` com `INTERNET`, `ACCESS_NETWORK_STATE`, `ACCESS_WIFI_STATE`, `CHANGE_WIFI_MULTICAST_STATE` e `usesCleartextTraffic="true"`.

## 2. Endpoints REST e WebSocket

| Endpoint | Para quê |
|---|---|
| `GET /api/status` | Estado do servidor |
| `GET /api/loja?cpf=...` | Snapshot da loja; autoriza e auto-associa o membro |
| `POST /api/loja/atualizar` | Envio de qualquer alteração da loja feita no terminal |
| `POST /api/loja/sair` | Notificação imediata de saída voluntária de membro da loja |
| `POST /api/pedido` | Criação ou atualização de pedidos (se o pedido já existe, atualiza status, valores e notas) |
| `POST /api/movimento_estoque` | Movimento de estoque (com `lojaId` explícito para isolamento multi-loja) |
| `POST /api/mesa` | Mesas e comandas (com `lojaId` explícito para isolamento multi-loja) |
| `GET /api/imagem?caminho=...` | Baixar foto/mídia |
| `POST /api/upload_imagem` | Subir bytes de imagem para o servidor |
| `GET /api/audio?caminho=...` | Streaming de áudio com `Accept-Ranges: bytes` |
| `GET /api/usuario?cpf=...` | Ficha do usuário (foto sanitizada se o arquivo físico não existir) |
| `POST /api/usuario` | Atualizar ficha do usuário |
| `POST /api/sincronizar_perfis_usuario` | Fusão pan-dispositivo de perfis/lojas do mesmo CPF |
| `GET /api/relogio` | Sincronização de relógio da rede local (Uníssono - Algoritmo de Cristian) |
| `GET /api/versao` | Versão, build e disponibilidade de `.apk`/`.exe` |
| `GET /api/download_apk` | APK Android da versão atual |
| `GET /api/download_exe` | Instalador Windows (`.exe`) da versão atual |
| `GET /api/download_zip` | Pacote Windows (`.zip`) para atualização silenciosa in-app |
| `GET /api/video` | Streaming de vídeo com HTTP Range |
| `POST /api/upload_anexo` | Upload de anexos/mídias (`anexos/<subpasta>`) |
| `GET /api/loja/financeiro_periodo` | Consulta financeira da loja filtrada por período no SQLite |
| `POST /api/pedidos/reconciliar` | Sincronização bidirecional de pedidos e fiados (inclusive em Modo Usuário) |
| `POST /api/historico/pedidos` | Consulta remota paginada ao histórico de pedidos no SQLite |
| `POST /api/historico/entidades` | Consulta remota paginada a movimentos, pagamentos, ações e turnos |
| `POST /api/usuario/atualizar` | Atualização de dados da ficha do usuário |
| `GET /api/usuarios` / `POST /api/usuarios` | Listagem e sincronização em lote de usuários |
| `POST /api/timeline/sincronizar` | Delta sync incremental da Timeline Social |
| `POST /api/chat/mensagem` / `GET /api/chat/mensagens` | Envio e consulta paginada de mensagens de chat |
| `GET /api/chat/conversas` / `POST /api/chat/conversas/sync` | Listagem e sincronização em lote de conversas com tombstones |
| `POST /api/delivery/corrida` / `POST /api/delivery/sincronizar` | Criação/atualização e sync de corridas de frete/viagens |
| `GET /`, `GET /catalogo` ou `GET /cardapio` | Página web do Catálogo / Cardápio ("Anota Aí" do Nous) para clientes |
| `GET /api/web/catalogo` | Catálogo público da loja (categorias, itens, adicionais, status Aberta/Fechada, tabela de frete por km e `permitirAgendamentoWeb`) |
| `POST /api/web/calcular-frete` | Calcula o frete do pedido web (priorizando `Cliente.fretePadrao` e depois `Loja.faixasFreteKm`), sem expor dados privados da ficha |
| `POST /api/web/pedido` | Recebe pedido da página web (exige CPF válido), vincula/cria cliente, recalcula preços e frete no servidor, aceita agendamento se habilitado, gera `tokenWeb` e cria pedido em "Novos" |
| `GET /api/web/pedido/status` | Consulta status ao vivo de um pedido web (`pedidoId` + `token`), incluindo `motivoCancelamento` e itens para refazer |
| `POST /api/web/pedidos/historico` | Retorna o histórico de pedidos autorizados por token salvos no navegador do cliente web |
| `GET /api/web/pedido/mensagens` | Lista mensagens do chat provisório `web_<pedidoId>` (validado por `token`) |
| `POST /api/web/pedido/mensagem` | Envia mensagem do cliente web para a Mensageria da loja (`lojaId`), notificando a rede local em tempo real |
| `WS /api/ws` | Canal em tempo real |

Mensagens WebSocket:
- `dados_iniciais`: snapshot de handshake contendo loja, pedidos, contatos e lacunas de imagens ausentes.
- `loja_atualizada`: catálogo, membros, turnos, configurações.
- `usuario_atualizado`: ficha do usuário sincronizada (com carimbo `atualizadoEm` e download mútuo de `foto` e `fotoPublica`).
- `usuario_seguir_atualizado` e `preferencias_cpf_sync`: delta leve de seguidores e sincronização LWW de preferências pessoais do CPF (temas, dados revelados, mapa, carrinho pendente).
- `timeline_snapshot_atualizado`, `timeline_feed_personalizado`, `timeline_descoberta_tags`, `timeline_notificacao_lida`: sincronização em tempo real de novidades via `/api/timeline/sincronizar`, feeds personalizados, tags e leitura de notificações sociais.
- `projeto_comunitario_salvo` e `projetos_sync_lote`: sincronização em tempo real e em lote dos Projetos Comunitários no Mapa.
- `avaliacoes_sync_enviar` e `avaliacoes_sync_lote`: sincronização bidirecional de avaliações de produtos na conexão.
- `pedido_adicionado` e `pedido_atualizado`: propagação imediata de novos pedidos e mudanças de status (Novo → Aceito → Concluído/Cancelado), quitado, valores ou cancelamento.
- `mensagem_chat`: troca de mensagens em tempo real entre atendentes e clientes com foto resolvida do remetente e autocura mútua.
- `mensagem_entregue`: confirmação imediata quando o terminal receptor grava a mensagem, atualizando o remetente para 2 checks cinzas em tempo real.
- `mensagens_lidas`: notificação de leitura quando a conversa é aberta pelo receptor, atualizando os checks para azul oficial WhatsApp (`#34B7F1`).
- `chamada_iniciar`: oferta inicial de chamada de voz ou vídeo enviada ao destinatário via rede local.
- `chamada_aceita` e `chamada_rejeitada`: resposta do receptor ao convite de ligação.
- `chamada_sinal_sdp` e `chamada_candidato_ice`: troca de ofertas/respostas SDP e candidatos ICE locais (WebRTC P2P LAN) para handshake direto de mídia sem servidores externos.
- `chamada_encerrada`: notificação de encerramento de ligação ativa.
- **Outros eventos WS ativos:** `ping`/`pong`, `bg_token`, `identificacao`/`identificacao_bg`/`logout`, `loja_excluida`, `presencas_atualizadas`, `cliente_atualizado`, `movimento_estoque`, `estoque_atualizado`, `mesa_atualizada`, `caixa_atualizado`, `novo_convite_loja`, `convite_loja_removido`, `sincronizacao_convites`, `perfis_usuario_atualizados`, `usuario_nous_excluido`, `chaves_proprias_cpf`, `conversa_atualizada`/`renomeada`/`excluida`, `grupo_criado`/`atualizado`, `mensagem_editada`/`excluida`/`reacao`/`fixada`/`favoritada`, `comanda_atualizada`, `solicitacao_aceita`, `mensagens_lidas_loja`, `notificacoes_loja_limpas`, `chamada_renegociar_oferta`/`resposta`, `mapa_navegacao_sync`/`mapa_posicao_gps`/`usuario_localizacao_ao_vivo`/`motorista_gps_ao_vivo`, `corrida_frete_atualizada`/`solicitar_corridas_abertas`, `avaliacao_produto_salva`/`reacao`/`solicitar_avaliacoes_sync`, `pasta_social_salva`/`pastas_sync_lote`/`solicitar_pastas_sync`, `atuacao_cargo_salva`/`atuacoes_cargo_sync_lote`, `prestador_servico_salvo`/`problema_servico_salvo`/`demanda_servico_salva`/`servicos_publicos_sync_lote`, `curso_autogerido_salvo`/`cursos_sync_lote`, `agenda_saude_salva`/`consulta_saude_salva`/`saude_sync_lote`.
- **Sincronização em Lote e Recarga Cirúrgica de Mensagens (`recarregarMensagensConversaAtiva`):** Durante a drenagem ou sincronização via `/api/chat/conversas/sync` ou `/api/chat/mensagens`, inserções no SQLite ocorrem em silêncio operacional (`notificar: false`), disparando um único aviso consolidado ao final. A interface reage com recarga cirúrgica sub-5ms das mensagens da conversa aberta, aplicando debounce de 300ms na lista geral de contatos para eliminar tempestades de rebuilds.

## 3. Autorização de terminais e Modos de Operação (Loja vs Usuário Nous)

- **Paridade Absoluta:** O servidor de rede local (`ServidorRedeLocal`) opera tanto hospedando uma loja comercial quanto em modo pessoal/usuário Nous. Mesmo sem nenhuma loja ativa (`_lojaAtiva == null`), o servidor inclui automaticamente o host na lista de presenças ativas, permitindo que outros usuários conectados troquem mensagens, chamadas e sincronizem contatos normalmente. No endpoint `/api/sincronizar_perfis_usuario`, o servidor inspeciona todas as lojas do host e disponibiliza para o terminal qualquer loja em que ele participe como membro ou dono, garantindo paridade mesmo em conexões iniciadas em modo pessoal.
- **Conexão Instantânea Não-Bloqueante:** O handshake do WebSocket conecta imediatamente em milissegundos após o `GET /api/loja` inicial. A reconciliação profunda de mídias e fotos ausentes roda em segundo plano (`unawaited`), evitando que downloads de arquivos pesados bloqueiem a abertura do socket ou causem timeout na conexão.


No primeiro `GET /api/loja` de um terminal novo, o servidor mostra janela modal com alerta sonoro (`_solicitarAutorizacaoTerminal`): nome do aparelho, nome do usuário, CPF e IP. **Autorizar** ou **Recusar**. Recusa ou timeout de 30 s → HTTP 403.

## 4. O que sincroniza em tempo real (bidirecional)

- **Pedidos e comutação de status:** qualquer alteração em `DadosPerfilView` (aceitar pedido, cancelar, alterar status, observação) emite imediatamente `pedido_atualizado` via WebSocket e REST (`/api/pedido`). O servidor atualiza SQLite e retransmite aos demais nós. A consolidação local e reconciliação mútua de pedidos segue máquina de estados unidirecional (`ConsolidadorLojaLocal.mesclarDoisPedidos`): estados terminais (`concluido` e `cancelado`) e em andamento (`aceito`) prevalecem sobre estados anteriores (`novo`), preservando marcação de quitado e maior valor pago. A UI compara profundamente id, status, quitado, valor pago e notas (`_sincronizarComLojaAtual`), garantindo atualização visual instantânea das abas (Novos, Aceitos, etc.) sem recarregar a tela.
- **Pedidos programados sem duplicação:** a geração de pedidos programados do dia usa IDs determinísticos (`prog_${id}_${ano}_${mes}_${dia}`) e só ocorre no nó servidor balcão (`!ClienteRedeLocal().estaConectado.value`). Pedidos já aceitos/gerados não são duplicados nem reabertos em novos terminais que se conectem à rede.
- **Mensageria com fotos e contatos unificados:** remetentes transmitem mensagens com foto de perfil anexada e autocura prévia de upload de imagem. A lista de conversas unifica o histórico existente e todos os membros e clientes cadastrados na loja, pesquisáveis por nome, cargo ou CPF.
- Pedidos, estoque, mesas e comandas (abertura, itens, transferências, fechamento).
- Toda a loja via `POST /api/loja/atualizar`: status Aberta/Fechada, membros (inclusive exclusão), papéis, cargos, permissões, produtos, categorias, grupos, clientes, fornecedores, turnos de caixa, pagamentos de funcionários, músicas, galeria, anexos e dados cadastrais. O servidor consolida **sem descartar campos**, atualiza SQLite e interface, e retransmite `loja_atualizada` aos demais.
- Papéis e cargos: qualquer alteração no balcão chega a todos os terminais na hora; `StatusLojaView` e `DadosPerfilView` re-renderizam sem reiniciar.
- Status **Aberta/Fechada** (`Loja.aberta`, `PdvProvider.alternarLojaAberta`).
- Presenças (online/offline, aparelhos, IPs) em `StatusLojaView`.

**Sincronização leve:** `loja_atualizada` atualiza memória e persistência via `adicionarOuAtualizarLoja`, **sem** chamar `entrarComCpf` (evita rebuild total). `entrarComCpf` só roda na primeira vinculação da referência (`!jaTem`).

## 5. Identidade e perfis por CPF (pan-dispositivo)

- A ficha `UsuarioNous` é consolidada em `ContasNousService` a partir de qualquer interação (cadastro de cliente/fornecedor, membro de loja, handshake Wi-Fi).
- Login/cadastro recupera dados prévios (`AuthProvider.buscarConta()`, `AssociarCpfView`). Aparelho reinstalado consulta o balcão (`GET /api/usuario?cpf=...`) e faz auto-login.
- **Fusão de perfis** (`POST /api/sincronizar_perfis_usuario`, `_mesclarUsuarios`): quando dois aparelhos do mesmo CPF se conectam, harmonizam lojas, `referencias_loja`, tombstones `lojas_excluidas_nous` (`LojasExcluidasService`, bloqueando qualquer ressurreição de loja excluída), snapshots `Loja` (`LojasService.salvarLojaIndividual` com fila serial por loja) e toda a ficha (filiação, tipo sanguíneo, local de nascimento, e-mails), sem perda. Na sincronização de perfis (`sincronizarPerfisLojasComServidor`), o cliente móvel executa `_sincronizarImagensRemotas` para baixar fisicamente a logo e mídias de cada loja recebida. A tela "Meus Perfis" e a janela "Identidade do Usuário" mantêm **100% de paridade** entre aparelhos.
- **Saída de loja e expurgo de órfãs:** ao sair voluntariamente de uma loja participada, o cliente apaga o snapshot local do SQLite, notifica o balcão via `POST /api/loja/sair` e o balcão remove o vínculo do cofre da loja e expurga referências órfãs, garantindo que a loja não retorne à lista de perfis.
- **Aprovação mandatória com seletor Cliente vs Membro:** ao receber nova solicitação remota em `GET /api/loja`, o balcão dispara som de alerta e exibe diálogo interativo com as opções: (1) **Cliente** (cadastra o usuário em `loja.clientesLoja`, sem adicioná-lo à equipe de membros, preparando a base para auto-atendimento de pedidos sem garçom) ou (2) **Novo Membro da Loja** (associa o usuário como membro `PapelMembro.funcionario` em `loja.membros`). Se recusado ou atingido timeout de 30s, a requisição é rejeitada com 403.
- **Desduplicação:** o mesmo CPF em vários aparelhos é reconhecido; referências redundantes à loja do próprio dono são purgadas.
- Alterações da ficha (apelido, foto, dados pessoais, e-mails) propagam por `ClienteRedeLocal.enviarUsuario` / `POST /api/usuario`. Na inspeção de membros (`_buscarContaPorCpf` em `DadosPerfilView`), a ficha do balcão tem prioridade e enriquece os dados.
- **Sincronização Cruzada de Contas Nous e Lojas:** Quando qualquer loja é sincronizada (via handshake ou fusão de perfis), o sistema extrai e cadastra automaticamente no cofre de Contas Nous todos os membros e clientes com CPF válido. De forma inversa, atualizações em contas Nous enriquecem e mantêm atualizados em tempo real os nomes e fotos dos membros e clientes em todas as lojas vinculadas (`PdvProvider.sincronizarDadosUsuarioEmLojas`).

## 6. Malha de autocura mútua (self-healing mesh)

1. **Mapeamento de lacunas (servidor):** em `GET /api/loja` e `dados_iniciais`, o servidor inspeciona o próprio disco e envia `imagensAusentes` (logo, produtos, categorias, clientes, fornecedores com arquivo inexistente ou vazio) e `fotosUsuariosAusentes` (CPFs sem foto física no host).
2. **Validação física no host:** `GET /api/usuario` verifica o arquivo real (`ImagemService.resolverCaminhoExistente`); se não existir, responde `foto: ''` (nunca caminhos fantasmas de outra plataforma).
3. **Cura ativa pelo cliente:** compara com seu cofre e cache (`_obterFotoLocalValidaPorCpf`). Se tem em disco o que o servidor reportou faltar, sobe os bytes por `POST /api/upload_imagem` e despacha `POST /api/usuario` ou `POST /api/loja/atualizar`. Na conexão também roda `_reconciliarTodasContasLocaisComServidor()` e `sincronizarIdentidadeUsuario()` (vale para qualquer conta do aparelho, ex.: o celular do filho que tem a foto da mãe).
4. **Consolidação e malha:** o servidor grava o arquivo, atualiza SQLite e transmite `usuario_atualizado` / `loja_atualizada` a todos.
5. **Recarga nos nós:** quem recebe `usuario_atualizado` baixa o binário (`baixarImagemRemota`), grava no SQLite e recarrega a interface (`recarregarConta()`).
6. **Cache de uploads:** `_mapaUploadsRealizados[caminhoServidor] = caminhoLocal` evita tráfego repetido.
7. **Simetria:** se o computador não tem imagens e o celular tem, o computador se cura; se o celular não tem e o computador tem, o celular se cura.
8. Todas as janelas de perfil (`FichaUsuarioDialog`, `CustomAppBar`, `ContasUsuarioView`) resolvem foto com `ImagemService.resolverCaminhoExistente`, imune a caminhos legados ou de outra plataforma.

## 7. Imagens e áudio

- **Download soberano:** o celular baixa a mídia ausente (`GET /api/imagem` e `GET /api/audio`) para o armazenamento interno (`ImagemService.obterDiretorioBase()`) e reescreve os caminhos no SQLite local, funcionando offline depois. O endpoint `/api/audio` resolve tanto arquivos de música quanto anexos de áudio via `ImagemService.resolverCaminhoExistente`.
- **Upload de anexos (`POST /api/upload_anexo`):** o celular transmite binários de músicas, áudios e arquivos salvos localmente para as pastas equivalentes no servidor do balcão (`anexos/<subpasta>`).
- **Cache determinístico:** arquivo nomeado `remota_${caminhoLimpo.hashCode.abs()}.$ext`; se já existe íntegro, resolve instantaneamente (sem requisições nem escritas repetidas). Áudio: `${dirBase}/audios/remoto_audio_${hash}.mp3`.
- **Gravação atômica:** leitura do stream agregada ou pipe protegido (evita arquivos corrompidos de 0 bytes).
- **Blindagem contra sobrescrita (`LojasService.consolidarLojaComImagensLocais`):** toda atualização de loja passa por ela. Se a loja remota traz caminhos inexistentes localmente mas o cofre local tem fotos válidas, as locais são preservadas. Quando a atualização vem intencionalmente do usuário ou terminal móvel (`manterItensAusentes: false`), itens, categorias e registros excluídos não são ressuscitados indevidamente.
- **Autocura na inicialização (`LojasService.autocuraImagensDeLojas`, em `main.dart`):** recupera caminhos inválidos a partir dos arquivos reais e de `Nous/backups/*.json`. Também `ImagemService.unificarDiretoriosImagens()` consolida pastas legadas.
- **Fotos e Mídias no Chat (`ChatService` & `ClienteRedeLocal`):** imagens e áudios leves (até 64 KB, `ChatMediaService.limiteBytesBase64Ws`) são transmitidos em Base64 para disponibilidade instantânea. Mídias maiores que 64 KB trafegam por stream binário HTTP em background (`/api/upload_imagem` ou `/api/upload_anexo`), mantendo o WebSocket ultraleve (< 500 bytes por mensagem) e prevenindo engasgos no socket. No receptor, ao receber mensagem com caminho remoto, o cliente dispara download assíncrono sob demanda (`ClienteRedeLocal.baixarImagemRemota` ou `baixarAudioRemoto`) e atualiza o banco SQLite com a cópia física em cache, disparando notificação reativa na interface. Se o remetente for o próprio balcão, o caminho é sanitizado para formato relativo canônico (`imagens/nome_arquivo`), garantindo paridade entre nós Android e Windows.
- **Áudio:** `PlayerAudioService` resolve o caminho localmente em cache de subpastas ou baixa sob demanda via `ClienteRedeLocal.baixarAudioRemoto` antes de iniciar a reprodução. O reprodutor compara nomes de arquivos (`ehMesmoAudio`) para parear o arquivo remoto ao cache local no Android.

## 8. Proteções

- `aplicandoAtualizacaoRemota`: impede retransmissão circular de mensagens recebidas do balcão.
- **Separação Hardware Local vs. Opções Compartilhadas de Impressora (`ConsolidadorLojaLocal`):** dados físicos da impressora (`tipoConexao`, `nomeImpressora`, `enderecoRede`) permanecem locais por aparelho, enquanto opções configuracionais da loja (`camposClienteComanda`, `imprimirAutomaticoAoConcluir`, `rodape`, `tamanhoFonte`, `modeloFonte`, margens) sincronizam por LWW (`dadosAtualizadosEm`), assim como `layoutExpandido` e `tipoLayoutMaior`.
- **Eliminação de ecos reflexivos:** o endpoint `/api/sincronizar_perfis_usuario` não retransmite eventos de WebSocket desnecessários que geravam ping-pong contínuo de sincronização entre balcão e terminais, e troca `lojasExcluidas` (`LojasExcluidasService`) para impedir ressurreição de lojas excluídas.
- **Debounce de 150 ms** nas ações do usuário; eventos críticos (ex.: exclusão de membro) vão imediatamente.
- Timer de pedidos programados roda **só no balcão** (servidor).
- **Mensageria P2P Canônica e Fila Outbox:** conversas entre usuários geram chave canônica simétrica `user_${min}_user_${max}`. No receptor, o campo `identificador` grava sempre o CPF do interlocutor (`outroCpf`), com autoria `enviadaPorMim: false` em mensagens de terceiros. Mensagens offline entram em `status_envio = 'pendente'` e são drenadas automaticamente (`ChatService.drenarFilaDeSaida()`) na reconexão à rede local.
- **Ciclo de Vida e Retomada em Segundo Plano (`AppLifecycleListener`):** No Android e iOS, o sistema operacional suspende conexões Wi-Fi em background. O `ClienteRedeLocal.inicializarMonitoramentoCicloVida()` detecta a volta do aplicativo à tela (`onResume`) e executa imediatamente `verificarEAutoReconectarNaRetomada`, restabelecendo o WebSocket e drenando mensagens pendentes sem exigir que o usuário feche e reabra o aplicativo ou reconfigure o IP.
- **Conexão Contínua em Segundo Plano no Android (`ConexaoSegundoPlanoService` + `ClienteWebSocketNativo`):** Quando habilitado (padrão ativo no `ClienteTerminalWidget`), ao conectar em um balcão local (`ws://`) ou túnel Cloudflare (`wss://`), o Android mantém um `ForegroundService` (`dataSync`, `START_STICKY`) com `WifiLock` e `WakeLock`. Enquanto o app Flutter está ativo, o serviço fica em vigília passiva sem abrir socket duplicado; se o app for fechado nos recentes (`onTaskRemoved` / `onDestroy`), o serviço nativo assume a escuta leve do WebSocket e dispara notificações locais em tempo real para mensagens (`mensagem_chat`), chamadas (`chamada_iniciar`) e novos pedidos (`pedido_adicionado`). Ao desconectar manualmente, o serviço é encerrado.
- **Compressão e Otimização Automática de Imagens (`ImagemService.otimizarBytesImagem`):** Fotos de câmeras modernas (8 MB a 12 MB) são redimensionadas nativamente via `dart:ui.instantiateImageCodec` para teto máximo de 1200px e otimizadas para < 250 KB ao salvar ou transferir na rede local, impedindo estouro de memória RAM (crash OOM no celular) e mantendo a taxa de transferência em tempo real.
- Descoberta UDP: fechar o socket (`pararDescoberta()`) ao terminar, para poupar bateria e threads no Android.

## 9. Atualização do app pela rede

Ver `docs/build-e-distribuicao.md`, seção "Atualização por Wi-Fi".

## 10. Inventário Único de Persistência e Sincronização

Para evitar pontos cegos entre dispositivos, todo dado persistido no Nous pertence a um dos 3 escopos abaixo:

| Escopo | Onde persiste | Como sincroniza entre dispositivos | O que entra aqui |
|---|---|---|---|
| **1. Estritamente Local (Hardware / Infra)** | `SharedPreferences`, `preferencias_usuario` (fora de `ehChaveSincronizavel`), e tabelas SQLite locais (`cofre_chaves_seguras`, `cofre_chaves_troca`, `mapa_geocache`, `biometrias_dispositivo`, `validacoes_identidade`) | **Não sincroniza** (específico do aparelho) | `ultimo_cpf_login`, `nous_ultimo_ip_balcao`, `nous_ultima_porta_balcao`, `terminal_nome_dispositivo`, `biometria_*`, `nous_google_oauth_*`, `nous_relogio_rede_*`, `nous_servidor_externo_nuvem`, `nous_cloudflare_tunnel_token_<lojaId>`, `nous_cloudflare_dominio_fixo_<lojaId>`, `nous_dispensas_pendentes_envio`, `convites_excluidos_tombstones`, `convites_pendentes_envio`, `convites_pendentes_remocao`, `nous_notificacoes_dispensadas_loja_*`, cursores `chat_ultima_sync_*` / `timeline_ultima_sync_*`, e hardware de impressora (`tipoConexao`, `nomeImpressora`, `enderecoRede`). |
| **2. Usuário / Cidadão (por CPF)** | `contas_usuarios` (`UsuarioNous`) + `preferencias_usuario` (`PreferenciasSoberanasService`) | Tempo real via `usuario_atualizado` (`POST /api/usuario`), `preferencias_cpf_sync` (`SincronizadorPreferenciasRede.aoSalvarSincronizavel`), stream `aoAtualizarRemotas` para controllers (`ThemeController`, `AuthProvider`, `NotificacoesProvider`, `BuscaMapaController`, `MensageriaSolicitacoesHelper`) e `timeline_config` | Dados civis/sociais de `UsuarioNous`, tema e fontes (`nous_current_theme_<cpf>`, `nous_saved_themes_<cpf>`), `dados_revelados_<cpf>`, `nav_ultima_aba_<cpf>`, `mapa_*`, `vitrine_carrinho_pendente_*`, `nous_conversas_silenciadas`, `chat_solicitacoes_aceitas_<cpf>`, `nous_notificacoes_dispensadas_usuario_<cpf>`, `timeline_modo_exibicao_*`. |
| **3. Loja / Coletivo / Rede** | Tabelas `lojas`, `pedidos`, `movimentos_estoque`, `pagamentos_funcionarios`, `turnos_caixa`, `acoes_loja`, `gastos_diarios_loja`, `clientes_loja`, `registros_ponto_loja`, `corridas_frete`, `registros_identidade`, `contas_excluidas_nous`, `lojas_excluidas_nous`, `outbox_eventos` (`OutboxPdvService`), `avaliacoes_produtos`, `avaliacoes_votos_cpf`, `conversas_chat`, `mensagens_chat`, `outbox_eventos_chat`, `recibos_leitura_chat`, `conversas_excluidas`, `filtros_chat_personalizados`, `listas_transmissao_chat`, `historico_chamadas_chat`, `comunidades_usuario_chat`, `publicacoes_sociais`, `outbox_midias` + 12 tabelas de `timeline_schema_sqlite.dart` (`publicacoes_coautores`, `reacoes_sociais`, `comentarios_sociais`, `stories_sociais`, `feeds_personalizados`, `listas_salvos_sociais`, `itens_salvos_sociais`, `denuncias_sociais`, `timelines_visiveis_perfil`, `publicacoes_tags`, `descoberta_tags_config`, `notificacoes_sociais`), `pastas_sociais`, `projetos_comunitarios`, `atuacoes_cargos_publicos`, `prestadores_servico_publico`, `problemas_servico_publico`, `demandas_servico_publico`, `cursos_autogeridos`, `agendas_saude`, `consultas_saude` | Tempo real via WS + REST + fila offline (`OutboxPdvService.drenarPendentes()` multi-loja, `ChatOutboxERecibosService`, `OutboxMidiaService`, `ServidorWsAutogestaoServicosHelper`, `ClienteWsAutogestaoServicosHelper`), mesclados por `ConsolidadorLojaLocal` (com monotonicidade de `PagamentoFiado`, chave composta `cpf:`/`perfil:` em membros e LWW) | Lojas/Perfis Profissionais compostos, tombstones `lojas_excluidas_nous`, pedidos/fiado, caixa, estoque, mesas, programados, chat, timeline, Ágora, Pastas Sociais, Timeline de Cargos, Serviços Públicos, Educação e Saúde. **Barreira de Sigilo Fail-Closed no WS:** `consulta_saude_salva`, `saude_sync_lote`, `curso_autogerido_salvo` e `cursos_sync_lote` são sanitizados por CPF destinatário (prontuários médicos, identidade de paciente/avaliação e notas individuais nunca vazam a terceiros; alterações remotas de consultas por terceiros são rejeitadas e mesclagens preservam identidades/prontuário local). |

## 11. Túnel Público Cloudflare Integrado (Windows)

- `TunelCloudflareService` (`lib/src/features/pdv/services/rede_local/tunel_cloudflare_service.dart`) permite que o próprio computador Windows do balcão exponha seu servidor HTTP/WebSocket e o Catálogo Web (`/`, `/catalogo` e `/cardapio`) na internet sem instalação manual externa.
- Na primeira ativação, o serviço baixa `cloudflared-windows-amd64.exe` de forma atômica (`.tmp` → `cloudflared.exe`) em `%APPDATA%\Nous\bin\` (fora do repositório Git).
- Suporta **Quick Tunnel** (gratuito, sem conta, gera `https://*.trycloudflare.com` por sessão) e **Token/Domínio Fixo por Loja** (`SharedPreferences` isolado por `lojaId` em `nous_cloudflare_tunnel_token_<lojaId>` e `nous_cloudflare_dominio_fixo_<lojaId>`).
- `TunelCloudflareService.normalizarDominioFixo` remove `/catalogo` ou `/cardapio` finais se o usuário colar o caminho completo no campo **Domínio Fixo**, evitando duplicação ao gerar o link pelo botão **Catálogo Web** (`<dominio>/catalogo`).
- `TunelCloudflareService.extrairTokenCloudflare` aceita tanto o token puro `eyJ...` quanto o comando completo copiado do painel da Cloudflare (`cloudflared.exe service install eyJ...`).
- O processo `cloudflared.exe` (incluindo eventuais processos órfãos via `_encerrarOrfaos`) é encerrado automaticamente quando `ServidorRedeLocal.parar()` é chamado.
- No Android, o app atua como cliente conectado ao túnel ou servidor na rede Wi-Fi local (não hospeda o binário `cloudflared` por restrições de execução/ciclo de vida do sistema móvel).

### Passo a passo para criar um novo Domínio Fixo de Loja na Cloudflare (`nousstudios.com.br`)

1. No painel da Cloudflare, abra **Zero Trust** (menu lateral esquerdo) → **Networks** → **Connectors** (ou **Tunnels**) → **Create a tunnel** → **Cloudflared**.
2. Dê o nome da loja (ex.: `providence`, `laricas`) e salve.
3. Na tela do túnel, copie o **Token** (`eyJ...` ou o comando `cloudflared.exe service install eyJ...`).
4. Na aba **Published application routes** (ou **Public Hostname**) → **Add published application**:
   - **Subdomain:** nome da loja (ex.: `providence`)
   - **Domain:** `nousstudios.com.br`
   - **Path:** *(deixar em branco)*
   - **Service Type:** **`HTTP`** *(obrigatório: não usar HTTPS, pois o servidor local do Nous na porta 8080 fala HTTP e a Cloudflare fornece o HTTPS na borda)*
   - **Service URL:** `127.0.0.1:8080`
5. No Nous (PC Windows da loja), dentro do perfil da loja desejada, abra **Sincronização em Rede** (ou **Ajustes do Perfil**) → **Usar Domínio Fixo (Opcional)**:
   - **Domínio Fixo:** `https://<subdominio>.nousstudios.com.br` (sem `/catalogo` no final)
   - **Token:** cole o token copiado e clique em **Salvar**.
6. Ligue **Servidor Balcão** + **Link Público (Cloudflare)** e clique em **Catálogo Web** para copiar `https://<subdominio>.nousstudios.com.br/catalogo`.

## 12. Isolamento Estrito por CPF e Fail-Closed na Rede Local

Cada conta Nous acessa apenas os dados vinculados ao seu CPF (ou explicitamente públicos):

- **Preferências e Carrinho (`PreferenciasSoberanasService` / `ComprasUsuarioService`):**
  - `ehChaveDoCpfEstrita(chave, cpf)` (e `ehChaveDoCpfOuGlobal`) rejeitam chaves sem CPF de 11 dígitos em `preferencias_cpf_sync`. Chaves compostas `nota_pessoal_prof_<prof>_<curso>_<aluno>` pertencem exclusivamente ao professor.
  - O servidor exige `cpfTerminal == cpfPacote` ao receber `preferencias_cpf_sync` e só retransmite o pacote para sockets autenticados do mesmo CPF.
  - Carrinhos usam chave `vitrine_carrinho_pendente_<cpfOuVisitante>_<lojaId>`; chaves legadas sem CPF são ignoradas.
- **Timeline (`TimelineSyncRepositorio` / `RoteadorUsuarios` / WS `timeline_*`):**
  - `POST /api/timeline/sincronizar` filtra a saída por `cpfDestinatario` e `seguindoCpfs` (`somenteSeguidores`, listas privadas/colaboradores, itens salvos, denúncias e notificações).
  - `ServidorWsMessageHandler.retransmitirParaOutros` restringe eventos privados da timeline ao destinatário autorizado e só envia `somenteSeguidores` a autor, coautor ou seguidor.
  - `ClienteWsChatSocialHelper` verifica assinatura Ed25519 e filtra gravação pelo `cpfLocal`.
  - Cursor `timeline_ultima_sync_${ip}_${porta}_$cpf` e `outbox_midias.autor_cpf` isolam sincronização e fila de mídia offline por CPF.
- **Chat, Delivery, Notificações, Saúde e Educação:**
  - `ChatConversasHidratadorService` e `temMensagensNaoLidasNoUsuario` exigem participação real do CPF (sem `OR eh_grupo = 1` nem `LIKE 'grupo_%'` irrestrito). Tabelas extras (`filtros_chat_personalizados`, `listas_transmissao_chat`, `historico_chamadas_chat`) e `outbox_eventos_chat` isolam por CPF.
  - `ChatProcessadorRedeService` não grava mensagens de terceiros em clientes retransmissores; `ChatMensagemSegurancaHelper` bloqueia assinatura Ed25519 inválida.
  - `RoteadorChat` (`/api/chat/mensagens` e `/api/chat/conversas`) exige `cpf` ou `lojaId` e filtra `excluidas` pelo escopo solicitado.
  - `RoteadorDeliveryRede` (`/api/delivery/sincronizar`) exporta apenas corridas do solicitante/motorista/loja ou abertas sem motorista designado.
  - `ClientePosConexaoOrquestrador` envia `cursos_sync_enviar` sanitizado e `saude_sync_enviar` via `SaudeService.listarConsultasBrutasDoUsuario` (preservando ciphertext E2EE intacto); `ServidorWsAutogestaoServicosHelper` valida autoria/participação em ambos.
  - `OutboxPdvService` (`outbox_eventos.cpf_origem`), `ConvitesService` e `NotificacoesProvider` isolam filas offline por CPF.
- **Autenticação HTTP Ed25519, `dados_iniciais` e Sigilo Fail-Closed (`AssinaturaHttpHelper` / `SigiloE2eeService`):**
  - `AssinaturaHttpHelper` assina e valida requisições HTTP locais com `Sha256` (`package:cryptography`), cabeçalhos `x-cpf-remetente`, `x-assinatura-ed25519`, `x-assinado-em` e `x-nonce`, e proteção anti-replay (30 min / +5 min).
  - Leituras públicas ou de terceiros em `RoteadorUsuarios` retornam `UsuarioNous.toJsonPublico()`, omitindo PII civil, documentos, telefones, e-mails, endereços, veículos e listas de bloqueio.
  - `ServidorWsUpgradeHandler` envia apenas `toVisaoPublica()` da loja e listas vazias de presenças, fotos ausentes, dispensas e contas excluídas em `dados_iniciais` antes da identificação do socket.
  - `GET /api/imagem?cpf=` expõe apenas `fotoPublica` quando não autenticado (preservando logos e produtos públicos do Catálogo Web), enquanto uploads (`/api/upload_imagem`, `/api/upload_anexo`) exigem autenticação via túnel.
  - `SigiloE2eeService` opera em modo estritamente fail-closed: busca chave pública X25519 remotamente se ausente localmente, lança `SigiloE2eeException` em `cifrarTextoParaEstrito` quando não há chave (sem gravar texto puro) e nunca retorna ciphertext bruto na interface.
- **Blindagem residual (pós-`v1.2.25`):**
  - `AssinaturaHttpHelper` assina também a query string normalizada, mantém teto rígido de `5.000` nonces em memória e não grava nonces sem verificação criptográfica.
  - Todos os clientes HTTP de mídia, fallback REST de chat e delivery assinam requisições com `AssinaturaHttpHelper` (compatível com Túnel Cloudflare).
  - `POST /api/web/cliente-por-cpf` e `POST /api/web/pedido` exigem `confirmacaoUltimosDigitos` para revelar/mutar contatos e endereços da ficha existente apenas na loja solicitada.
  - `RoteadorHistoricoRemoto`, `RoteadorLojaSnapshotHttpHelper`, `RoteadorLojaMutacaoHttpHelper.atenderSair`, `RoteadorChat`, `RoteadorDeliveryRede`, `RoteadorUsuarios` e `ManipuladorMidiaServidor` aplicam validação de vínculo/dono/subpasta de mídia e `lerBodyTextoComLimite`, enquanto `ServidorRedeLocal` restringe CORS wildcard às rotas públicas.
  - WebSocket (`ServidorWsMessageHandler` e helpers) bloqueia sockets `tipoConexao == 'desconhecido'` para eventos privados/mutadores, aplica `!= 'membro'` (fail-closed) e reenvia `contas_excluidas_sync`, `notificacoes_dispensadas_sync` e `fotos_usuarios_ausentes_sync` após `identificacao`.
