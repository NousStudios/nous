# MAPA DO APP — o que cada tela faz

Este documento descreve o Nous **por tela**: Tela → Container → Botão → o que acontece. Cada tela aparece **uma vez só**. Use-o para pedir mudanças ("na tela X, no container Y, o botão Z...").

**Como ler**
- 📄 indica o arquivo no código. Caminhos abreviados: `auth/` = `lib/src/features/auth/`, `pdv/` = `lib/src/features/pdv/`, `core/` = `lib/src/core/`, `notif/` = `lib/src/features/notificacoes/`.
- **(a confirmar)** = informação deduzida do nome do arquivo ou do texto antigo, ainda não conferida no código.
- Regras detalhadas de negócio: `docs/regras-de-negocio-pdv.md`. Rede/sincronização: `docs/rede-local.md`. Visual: `docs/design-system.md`.

## Mapa Rápido de Reatividade, Persistência e Ponteiros (para economia de buscas)
| Domínio | Fonte Reativa / Notifier | Persistência Local & Outbox | Handshake / Sync Principal |
|---|---|---|---|
| **PDV / Lojas / Estoque / Mesas** | `PdvProvider` (`context.watch`), `PdvPersistenciaAlertaHelper` | SQLite (`lojas`, `pedidos`, `turnos_caixa`, `lojas_excluidas_nous`, `outbox_eventos` via `OutboxPdvService`, `LojasPersistenciaHelper` com `SAVEPOINT`) | `ServidorRedeLocal`, `ClienteRedeLocal`, `ConsolidadorLojaLocal`, `SincronizadorEstadoLoja` |
| **Conta / Perfil / Preferências** | `AuthProvider` (`context.watch`), `ThemeController` | SQLite (`contas_usuarios`, `preferencias_usuario` via `PreferenciasSoberanasService`, `validacoes_identidade`) + `SharedPreferences` (hardware/login) | `ContasNousService`, `SincronizadorPreferenciasRede`, `GerenciadorWsClienteHelper` |
| **Timeline / Posts / Stories / Player** | `TimelineService.alteracoesTimelineNotifier` | SQLite (`publicacoes_sociais`, `stories_sociais`, `outbox_midias` via `OutboxMidiaService`) | `TimelineSyncRepositorio`, `TimelineSyncService` |
| **Chat / Salas / Participantes** | `ChatService.alteracoesChatNotifier` | SQLite (`conversas_chat`, `mensagens_chat`, `outbox_eventos_chat` via `ChatOutboxERecibosService`) | `ChatProcessadorRedeService`, `SincronizadorChatBalcao` |
| **Notificações / Sininho** | `NotificacoesProvider` + listeners Chat/Timeline | SQLite (`convites`, `preferencias_usuario` dispensadas por loja/CPF) | `NotificacoesDialog`, `ConvitesService` |

> Inventário completo do que fica local no aparelho vs. o que sincroniza por CPF/Loja em `docs/rede-local.md` (Seção 10).

---

## 0. Caminho geral do usuário

1. Abre o app → **Login** (`main.dart` abre `LoginView`).
2. Digita o CPF → **Entrar** → janela de **Sincronização em Rede Wi-Fi** (`SincronizacaoRedeDialog`), permitindo ao dispositivo se conectar ao balcão imediatamente e receber os dados soberanos da conta cadastrada em outros dispositivos da rede (inclusive o `@username`).
3. Avança para a tela de triagem de contas/e-mails (**ContasUsuarioView**), onde o usuário seleciona por qual e-mail associado à sua conta Nous irá operar (ou opta por continuar sem e-mail).
4. Chega na tela inicial da barra de navegação universal: **Busca e Mapa** (`BuscaMapaView`) para novos usuários, ou retorna à última aba/sub-índice acessada pelo CPF (`PreferenciasSoberanasService`).
5. Toca em uma loja (em **Meus Perfis**) → entra na **Tela da Loja** (`DadosPerfilView`), com as abas Dados (incluindo **Cidade** acima de **CEP**, com preenchimento automático de **Endereço** e **Cidade** ao digitar 8 dígitos de CEP), Ajustes do Perfil, Loja e Gestão.
6. Dentro da loja abre as janelas de trabalho (Nova Venda, Caixa, Clientes...).

Dois estados mudam o comportamento de várias telas:
- **Fora de uma loja** (Login, Meus Perfis): notificações mostram só avisos da conta.
- **Dentro de uma loja**: notificações e contador mostram só avisos daquela loja.

---

## 1. Login e Identidade

### 1.1 Tela de Login
📄 `auth/views/login_view.dart` · widgets: `cpf_input_widget.dart`, `login_buttons_widget.dart`, `logo_widget.dart`
- **Campo CPF**: já vem preenchido com o último CPF que entrou (guardado no aparelho como `ultimo_cpf_login`). Valida o CPF (`cpf_validator.dart`). Possui máscara de privacidade que mantém os 3 primeiros dígitos visíveis e oculta os dígitos seguintes com pontos médios no meio da linha (`123.•••.•••-••`). Ícone interativo de olho aberto/fechado no campo permite alternar entre visualizar o número completo ou manter ofuscado; o ícone some automaticamente quando o campo está vazio.
- **Botão "Entrar"**: no celular com bloqueio de tela ativo (biometria, PIN, padrão ou senha), **exige obrigatoriamente** a autenticação nativa do aparelho antes de liberar qualquer etapa de acesso (`BiometriaAuthService.autenticar`). Em seguida, abre o diálogo de **Sincronização em Rede Wi-Fi** (`SincronizacaoRedeDialog`). Ao se conectar ao balcão ou continuar, consulta a conta na rede local. Se for uma conta totalmente nova sem registro, abre `CadastrarNomeUsuarioDialog` para escolha do `@username` soberano e, em seguida, o diálogo completo de Onboarding (`DialogOnboardingIdentidadeNous`), onde o cidadão personaliza foto, nome, apelido, biografia e as **Regras de Transparência** iniciais de sua nova conta. Se for conta antiga sem `@username`, solicita o nome de usuário. Em seguida, avança para a tela de triagem de e-mails (`ContasUsuarioView`).
- **Ao digitar um CPF que já existe** (neste aparelho ou em outro da rede): recupera nome, nome de usuário, data de nascimento e foto via Wi-Fi do balcão. Se faltar nome de usuário, solicita a criação imediata.
- **Ao digitar um CPF novo** (sem ficha em lugar nenhum): abre `CadastrarNomeUsuarioDialog` pedindo o **Nome de Usuário (@)** e em seguida `DialogOnboardingIdentidadeNous` para configuração soberana de foto, nome civil, apelido e visibilidade de dados pessoais. Ao confirmar, cria a conta Nous com o par de chaves assimétricas Ed25519 e X25519, registra o selo de verificação comunitária e associa o cidadão como membro sócio da loja coletiva "Nous". 📄 `auth/views/dialogs/dialog_onboarding_identidade_nous.dart`
- **Botão "Entrar como visitante"**: abre `PerfisPdvView` em **Modo Visitante** sem CPF nem e-mail, exibindo apenas lojas comerciais públicas da rede; tocar em qualquer loja abre a **Vitrine da Loja** (`VitrineLojaView`), nunca a gestão interna. Tentar criar uma loja exibe o aviso `"Você está no modo visitante"`.
- **Login Biométrico Automático (Celulares Android/iOS):** ao entrar com um CPF no celular, o app vincula e persiste a biometria utilizada associada ao CPF (`BiometriaAuthService` + `PreferenciasSoberanasService`); nas próximas aberturas do Nous no celular, solicita a autenticação nativa automaticamente logo ao iniciar, permitindo ao usuário validar a digital/rosto ou usar direto a senha/PIN do celular na mesma janela nativa, autenticando direto na conta vinculada. 📄 `auth/services/biometria_auth_service.dart`
- **Botão invisível de atualização:** no canto superior direito (`BotaoAtualizacaoDisponivel`), fica oculto enquanto o app está atualizado e aparece automaticamente no mesmo padrão da barra superior quando `AtualizacaoService.temAtualizacao` detecta nova release, abrindo `AtualizacaoDialog`.
- Outras telas de acesso: `terms_view.dart` (termos de uso), `adicionar_email_dialog.dart` (vincular e-mail via Google OAuth 2.0 com retry automático, diagnóstico ativo de conectividade, código de erro e botão para copiar detalhes técnicos).

### 1.2 Triagem de E-mails do Usuário (pós-sincronia)
📄 `auth/views/contas_usuario_view.dart`
- Lista os e-mails associados ao CPF da conta Nous. Todos os e-mails exigem autenticação real pelo Google (`emailsVerificados`): tocar em um e-mail já autenticado entra diretamente na sessão (inclusive offline), enquanto e-mails legados não autenticados disparam o login Google (`login_hint`) e exigem correspondência exata do endereço.
- Inclui botão direto **"Conectar com Google"**, botão **"Entrar sem internet (autenticar e-mail depois)"** (exibido quando não há e-mail autenticado na conta, permitindo iniciar a sessão real pelo CPF no PDV offline e sincronizar na rede local para validação por outros usuários internos) e botão para adicionar outro e-mail via Google OAuth (`AdicionarEmailDialog`). Usuários ainda não verificados (`verificado == false`) entram em **Modo Isolado**, podendo criar e configurar sua própria loja localmente sem interagir com terceiros até a primeira verificação. Membros Fundadores registrados em `fundadores_nous.dart` recebem selo oficial do sistema.

### 1.3 Janela "Identidade do Usuário"
📄 `auth/views/widgets/ficha_usuario_dialog.dart` · subcomponentes: `bloco_dados_pessoais_usuario.dart`, `bloco_emails_usuario.dart`, `bloco_documentos_posses_usuario.dart`, `bloco_lojas_usuario.dart`, `bloco_registro_conta_usuario.dart`, `bloco_registros_identidade_usuario.dart`, `adicionar_registro_identidade_dialog.dart`, `bloco_biometrias_usuario.dart`, `linha_info_usuario.dart`
- Topo: **foto**, **apelido** e **nome próprio editável pelo titular** (alinhados e centralizados simetricamente com largura de 260px e ícone de privacidade perfeitamente integrado via `Stack`), **nome de usuário** (`@`) acompanhado pelo selo de **Conta Verificada** (`Icons.verified` azul) e **CPF** (protegido contra alteração).
- Bloco **Dados pessoais** (`BlocoDadosPessoaisUsuario`): data de nascimento, nome do pai, nome da mãe, local de nascimento, tipo sanguíneo, estado civil, sexo, CEP (com autopreenchimento via `CepService`), endereço residencial, número/bloco/apartamento, telefones e redes sociais.
- Bloco **E-mails Associados** (`BlocoEmailsUsuario`): e-mails vinculados ao CPF e destaque para a credencial ativa da sessão.
- Bloco **Documentos e Posses** (`BlocoDocumentosPossesUsuario`): exibe e sincroniza a CNH (padrão CNH do Brasil) e os veículos vinculados ao CPF (`UsuarioNous.veiculos` + lojas Fretes e Viagens), permitindo adicionar/editar veículos completos (Marca/Modelo, Placa, RENAVAM, Tipo, Combustível, Ano Fabricação/Modelo, Cor, Último Licenciamento, CRV, Proprietário, PDF, multas, pedágios, revisões com fotos/mecânico e pendências) diretamente pela Identidade do Usuário.
- Bloco **Lojas e Coletivos** (`BlocoLojasUsuario`): scroll horizontal com as logos das lojas e coletivos administrados ou participados pelo CPF visualizado (nome e cargo), abrindo o perfil público (`VitrineLojaView`) ao clicar.
- Bloco **Registro Soberano da Conta** (`BlocoRegistroContaUsuario`): exibe o status de verificação da conta, data real de criação/adesão à rede ("Conta criada em", sem fallback falso para a data atual), validador responsável e data de validação da identidade.
- Bloco **Registros da Identidade** (`BlocoRegistrosIdentidadeUsuario` + `AdicionarRegistroIdentidadeDialog`): armazena em tabela SQLite própria (`registros_identidade`) históricos modulares de **Saúde**, **Patrimônio**, **Jurídico** e **Documentos** com camadas de visibilidade (**Público**, **Emergência**, **Sigiloso**), suporte a atestado assinado com Ed25519 por emissor e exclusão lógica.
- Bloco **Dispositivos e Biometrias** (`BlocoBiometriasUsuario`): lista dispositivos confiáveis vinculados ao CPF na tabela `biometrias_dispositivo` (metadados e chave pública, sem armazenar digital/rosto bruto) com opção de revogação.
- Botão **"Editar dados pessoais"**: fica visível no rodapé do bloco de dados pessoais. Ao clicar, o bloco vira editável com **Salvar** e **Cancelar**.
- **Blindagem em Dados Ocultos**: quando os dados estão borrados pelo botão do olho, qualquer clique, hover ou foco nos botões e campos internos é totalmente desabilitado com `IgnorePointer(ignoring: true)`, impedindo interação acidental.
- **Privacidade Granular e Ícone de Olho Interativo**:
  - **Para o próprio titular**: ao clicar no ícone de olho, o dado alterna entre revelado e censurado de forma permanente (persistido localmente até novo clique do usuário).
  - **Para terceiros**: o dado aparece censurado (`••••••••`) com ícone de olho fechado. Ao clicar no olho, abre-se um diálogo confirmando o envio de solicitação deliberativa de acesso ao titular via notificações.
  - **Fallback para Apelido**: quando o titular mantém o nome próprio/civil privado, seu apelido é exibido nos cartões, mesas e participantes, mantendo a opção de pedir permissão para visualizar o nome civil.
- **Modo somente leitura**: ao abrir a ficha de outra pessoa, nada é editável. Ao abrir a própria, o nome e dados pessoais são editáveis; o CPF é sempre fixo.
- A foto e os dados são os mesmos em qualquer aparelho do mesmo CPF (sincronização pela rede).
- Acessada a partir da tela **Conta Nous** (2.2.1), pelo card em **Configurações** (2.2) ou ao tocar num membro em **Usuários Participantes** (6.1).

### 1.4 Tela "Perfil Social do Usuário"
📄 `auth/views/perfil_social_view.dart` · acessada pelo segundo ícone (pessoinha) da barra inferior flutuante (`FloatingBottomNavBar`).
- Topo com engrenagem de **Configurações** (sem botão de voltar quando acessada pela barra inferior).
- Cabeçalho vertical centralizado: foto grande de avatar centralizada, `@username` identificador único centralizado acompanhado do selo de verificação comunitária, **Nome Completo em negrito** centralizado (ambos com `TextoRolante`) e métricas reais (**Posts**, **Seguidores**, **Seguindo**) sincronizadas do modelo `UsuarioNous`.
- **Listas de Conexões Sociais Clicáveis**: tocar no número de "Seguidores" ou "Seguindo" abre o diálogo `DialogListaConexoes` com avatar, nome, `@username`, busca rápida, navegação direta para o perfil do usuário e botão dinâmico para Seguir / Deixar de Seguir.
- Bloco **Biografia** com título e descrição.
- Botões de ação em linha com `TextoRolante`: **"Editar Perfil"** (abre a edição social), **"Seguir" / "Seguindo"** (quando visualizando perfil de terceiros, alternando status social e persistindo seguidores), **"Compartilhar"** (exibe e copia o nome de usuário Nous `@username`) e **"Mensagens"** (no próprio perfil, abre a lista geral de conversas da Mensageria sem criar chat redundante consigo mesmo; em perfis de terceiros, valida a regra "Quem pode me enviar mensagens diretas").
- Carrossel horizontal de destaques circulares.
- Barra de abas com 4 ícones (Grade, Reels/Vídeo, Documento, Música) e grade de 3 colunas de publicações.
- Barra flutuante universal no rodapé com o segundo botão (pessoinha) ativo.

### 1.5 Barra de Navegação Universal Dupla
📄 `core/widgets/floating_bottom_nav_bar.dart` · visível no modo compacto para celular e fora de lojas no modo desktop expandido.
- **Transição Vertical Fluida:** A troca de telas pela barra universal utiliza `PageRouteBuilder` com animação suave de deslize vertical (`SlideTransition` em `Curves.easeOutCubic`) e esmaecimento (`FadeTransition`), simulando com leveza física a impressão de subida ou descida da tela.
- **Botões Duplos com Rolagem Vertical:** Cada um dos 5 botões da barra possui dois modos e pode ser rolado para cima ou para baixo (arraste com o dedo ou rodinha do mouse), alternando os ícones e os destinos com animação vertical suave:
  1. **Slot 0 (Compras / Lojas):**
     - Modo Carrinho (`shopping_cart`): abre a tela **Compras e Carteira** (`ComprasUsuarioView`, modularizada com `SecaoCarteiraCarcacaWidget`, `SecaoCarrinhoComprasWidget` e `SecaoHistoricoComprasWidget`), com a carcaça da **Carteira** (cards de moedas `R$`, `$`, `€`, Faturas Abertas e botão Fazer Transferência), **Carrinho** em cards horizontais por loja com ajuste rápido de quantidade (`- / +`), limpeza confirmada e botão **"Continuar a compra"** (abrindo a vitrine já na revisão/pagamento), e **Histórico de Compras** (pedidos/comandas do CPF com detalhes, chat da loja e botão **"Avaliar produto"**). A barra universal exibe badge com o total de itens no carrinho, anima a rotação suave do ícone em toda troca de modo e gira automaticamente de "Meus Perfis" para "Compras e Carteira" ao receber o pacote animado de um novo item.
     - Modo Lojinha (`storefront`): abre a tela **Meus Perfis** (`PerfisPdvView`).
  2. **Slot 1 (Social / Comunicação):**
     - Modo Pessoinha (`person`): abre o **Perfil Social do Usuário** (`PerfilSocialView`).
     - Modo Mensagens (`chat_bubble`): abre diretamente a **Mensageria** do Usuário (`MensageriaView`).
  3. **Slot 2 (Busca / Player Universal):**
     - Modo Lupa (`search`): abre a tela inicial padrão para novos usuários **Busca e Mapa** (`BuscaMapaView` com `BuscaMapaController`, `MapaGeoService` e `ProjetosComunitariosService`, aberta também ao clicar no endereço completo de uma loja em `VitrineCabecalhoPublicoWidget`; usuários recorrentes voltam para a última aba selecionada na `FloatingBottomNavBar`), exibindo mapa interativo OpenStreetMap (com filtro escuro nativo sem API key via `tileBuilder` + `RepaintBoundary`), barra de pesquisa universal no topo com histórico de pesquisas recentes, busca por voz (Android `RecognizerIntent` / Windows `System.Speech`), filtros ocultos até tocar no botão de filtro (*Ao vivo: Oculto/Ativo*, *Local: Visível/Oculto*, *Todos, Produtos, Serviços, Perfis, Lojas, Endereços, Projetos* — todos ligáveis/desligáveis individualmente e combináveis entre si, com altura adaptável ao tamanho da fonte), subtítulo dinâmico *"Rua, Bairro, Cidade"*, botões flutuantes de **Rotas** e **Centralizar**, marcadores de lojas com miniatura da logo (usando `endereco`, `numero`, `cidade` e `cep`; lojas abertas aparecem em cor normal e lojas fechadas em cor ofuscada/dessaturada; perfis de **Fretes e Viagens** só aparecem no mapa para outros usuários quando **ativos/online**, enquanto quando offline aparecem apenas para o próprio dono em tom ofuscado), usuários online somente quando compartilham localização **Ao vivo** em tempo real na rede (`MapaPresencaAoVivoService`, com suporte a múltiplos dispositivos e exibição do dispositivo logado ao tocar no marcador), pino vermelho ao clicar no mapa com menu para **Criar projeto** comunitário ou **Rota até aqui**, além de rotas OSRM reais em azul com card inferior (Carro / Moto / Delivery com seleção de **Passageiros** + quantidade ou **Itens / Frete** + descrição/porte/frágil, valor sugerido pela média de `R$/km` dos perfis, cálculo somando deslocamento do motorista até o embarque + distância da corrida, e taxa transparente de **1% do Nous** exibida ao passageiro e ao motorista), inclinação 3D suave, triângulo direcional, bússola (*Norte fixo / Adaptável*) e navegação imersiva sem a barra inferior. Na busca padrão, a seção **Produtos & Serviços** também exibe os itens considerando suas **Categorias** (nome composto e preço somado). Quando apenas **Produtos** e/ou **Serviços** estão ligados e o usuário realiza uma busca (sem perder o foco do campo de texto), a tela sobrepõe o mapa com o catálogo comercial estilo marketplace (`GradeProdutosMercadoWidget` + `CardProdutoMercadoWidget`), ordenado gradualmente por proximidade (GPS prioritário ou endereço da loja, exibindo também itens de outros estados abaixo). Tocar em um item abre `DetalhesProdutoMercadoView` (com seta para voltar à esquerda do cabeçalho, carrossel de fotos clicável para tela cheia via `VisualizadorGaleriaDialog`, selos visuais de **Ativo/Indisponível** e **Loja aberta/fechada**, loja clicável para abrir o Perfil Público `VitrineLojaView`, estrelas reais de avaliação acima de **Comentários**, seleção direta de variantes com preço dinâmico, exibição de taxa por km, diálogo `DialogComentariosProduto` sem dados fictícios com filtro interativo de 1 a 5 estrelas e diálogo centralizado `DialogAdicionarCarrinhoVariantes` com variações pré-selecionadas, quantidade e animação de empacotamento voando até o ícone de Compras). Na busca pública de produtos (`BuscaMapaFiltrosHelper`), itens que pertencem apenas a **Grupos de Componentes** ficam ocultos, mantendo itens avulsos e junções com **Categorias**, e produtos com preço apenas nas variantes exibem *"A partir de R$ ..."*.
     - Modo Player (`play_circle`): **Player Universal** (`PlayerUniversalView` com `PlayerUniversalController`, `MiniPlayerUniversalWidget` e `PlayerUniversalExpandidoView`), centralizando **PDF**, **Música** e **Vídeo** da rede com mini-player persistente, fila (`A SEGUIR`), `LETRA`, `CIFRA` com zoom de fonte e ações sociais.
  4. **Slot 3 (Feeds):**
     - Modo Descoberta (`explore`): Feed público "Para você" (`FeedDescobertaView`).
     - Modo Conexões (`people`): Feed "Seguindo" com publicações das contas seguidas (`FeedDescobertaView`).
  5. **Slot 4 (Ágora / Autogestão):**
     - Modo Ágora (`hub`): **Ágora** (`AutogestaoSocialView`), praça de Democracia Direta com saldo total transparente das pastas, filtros (*Todos*, *Em Votação*, *Com Alternativas*, *Em Execução*) e deliberação direta com voto público justificado e termo de responsabilidade.
     - Modo Autogestão (`account_tree`): **Autogestão** (`GovernancaGestaoView`, `GovernancaController`, `PastasSociaisService`), estruturada em 4 containers empilhados com hover interativo:
       - **Serviços Públicos** (`ServicosPublicosView` com 16 áreas + `ServicoPublicoDetalheView`): destaque imediato para a **Trindade Dialética** (*Solicitante ↔ Prestador ↔ Gerência*) + projetos da área e botão **Propor Projeto**.
         - **Gerência** (`GerenciaServicoPublicoView` + `GerenciaSecoesWidget`, padrão em todas as 16 áreas): expõe Economia/Pastas, Prestadores habilitados (`DialogHabilitarPrestador` com Perfil Profissional, documentos/CRM/diploma, contrato/voluntariado e avaliações) e Problemas Humanos/Técnicos (`DialogRelatarProblemaServico`, respostas e botão **Levar para a Ágora** pré-preenchendo `DialogCriarProjetoSocial`).
         - **Educação** (`autogestao/educacao/`): **Aluno** (`EducacaoAlunoView` com *Meus Cursos* + *Catálogo* e `SalaCursoView` estilo Alura + Discord com Conteúdo/download sob demanda, **Calendário** com visão Mensal + grade 24h estilo Google Calendar em `AgendaAulasCalendarioWidget`, **Fórum e Live** estilo Discord em `ForumDiscordCursoWidget` com barra retrátil de canais inclusive em tela cheia, criação/edição/exclusão de canais e cargos atribuíveis a alunos via `DialogCanaisECargosCurso`, **Bibliografia** em `SecaoBibliografiaCursoWidget` com leitura de PDFs palavra por segundo no Player Universal via `LeitorPdfRsvpView`, Chamada em Grupo WebRTC, Notas Individuais Sigilosas, Relatórios Coletivos, Avaliações Públicas, Transparência e botão **Sair do curso** via `EducacaoService.sairDoCurso`) e **Professor** (`EducacaoProfessorView`, `DialogCriarCurso` com edição/exclusão e financiamento livre/Pasta/Projeto na Ágora ativo por padrão, `PainelProfessorCursoView` + `DialogProfessorAcoesCurso` usando `DialogCalendarioNous` com seleção de Dias/Meses/Anos, seção Bibliografia, notas privadas e aula ao vivo). Perfis profissionais de `Educação / Professor` operam apenas com **Dados**, **Ajustes** e **Cursos** (`GestaoEducacaoPerfilView` e `DesktopSidebarWidget` adaptados sem termos de PDV), adaptando `Dados` para *Nome do Profissional ou Instituição de ensino*, subcategoria (*Professor* com prefixo automático `Prof. Esp./Me./Dr./Pós-Dr.` ou *Instituição de Ensino*), seletor de 22 disciplinas + personalizada com ícone dinâmico (`IconePerfilEducacaoWidget` + `RotacaoDisciplinaEducacaoBuilder` a cada 5s, com PNGs 128px de Filosofia, Física, Direito, Química e Línguas), atuação EaD/Online, Currículo Lattes/registro e anexo de **Diplomas em PDF** (`BlocoDadosEducacaoWidget`).
         - **Saúde** (`autogestao/saude/`): **Paciente** (`SaudePacienteView` + `DialogAgendarConsultaSaude`, teleconsulta por vídeo, receitas/prontuário sob sigilo estrito e avaliação) e **Médico** (`SaudeMedicoView` + `DialogPublicarAgendaSaude` + `DialogAtendimentoMedico`, agendas/plantões, fila de pacientes, prontuário/receita sigilosos e registro público na **Timeline de Cargos** sem vazar dados clínicos ou nome do paciente).
         - **Demais 14 áreas** (`ServicoGenericoOperacaoView`): operação completa de Solicitante e Prestador sobre o motor universal (`ServicosPublicosService`).
       - **Pastas Sociais** (`SecaoGestaoSocialWidget`): **Pastas Disponíveis** com lupa de busca e pasta oficial **Nous** + **Pastas que eu participo** com **Nova Pasta +** e `PastaSocialDetalheView` (SALDO, Histórico, Mídias, Ágora Digital, Compartilhar no Chat/Story/Republicações via `DialogRepublicarEntidadeOpcoes`, Denunciar, Membros, Depositar e consenso de exclusão em 30 dias).
       - **Projetos** e **Meus Projetos** (`DialogCriarProjetoSocial`, `ProjetoSocialDetalheView` com `CursoVinculadoProjetoCardWidget` exibindo alunos matriculados, estrutura e acesso direto quando vinculado a um curso, `DialogVotarProjeto`, `DialogCompartilharProjetoHelper`).
     - **Cargos Fixados e Timeline de Cargos (`CargosFixadosPerfilWidget`, `TipoFeedSocial.cargos`, `ListaAtuacoesCargoWidget`, `AtuacaoCargosService`):** cargos exercidos em Perfis Profissionais e Serviços Públicos aparecem fixados no `PerfilSocialView` e alimentam a aba **Cargos** (controlável em `BlocoPrivacidadeContaWidget` com respeito a autorizações por CPF). Em **Meus Perfis**, `CriarPerfilDialog` inclui também *Educação / Professor*, *Saúde / Clínica* e *Serviço Público / Coletivo*, e `DialogConviteMembroLoja` busca pessoas e **Perfis Profissionais** por **CPF, CNPJ, Nome ou `@username`** para vinculação composta (ex.: médico vinculado à clínica).
- **Sem Seta de Voltar Indesejada:** A navegação entre os módulos principais da barra não acumula histórico indevido e o `CustomAppBar` possui `automaticallyImplyLeading: false`, garantindo que nenhuma tela de raiz exiba seta de voltar.

### 1.6 Tela "Mensageria e Chats do Usuário / Loja"
📄 `chat/views/mensageria_view.dart` · controller: `chat/controllers/mensageria_controller.dart` · views: `chat/views/chamada_ativa_view.dart` · widgets: `barra_navegacao_mensageria_widget.dart`, `barra_filtros_chat_widget.dart`, `lista_conversas_widget.dart`, `painel_conversa_ativa_widget.dart`, `painel_ligacoes_widget.dart`, `painel_comunidades_widget.dart`, `painel_lista_transmissao_widget.dart`, `balao_mensagem_widget.dart`, `item_conversa_tile.dart`, cards (`card_mensagem_audio.dart`, `card_mensagem_imagem.dart`, `card_mensagem_arquivo.dart`, `card_mensagem_comanda.dart`) · dialogs: `dialog_atribuir_filtro_chat.dart`, `dialog_chamada_recebida.dart`, `dialog_nova_conversa.dart`, `dialog_criar_grupo.dart`, `dialog_detalhes_contato.dart`, `dialog_encaminhar_mensagem.dart`, `dialog_editar_mensagem.dart`, `dialog_historico_edicoes.dart`, `dialog_renomear_conversa.dart`, `dialog_compartilhar_comanda.dart` · services: `chamada_webrtc_service.dart`, `chat_recursos_extras_service.dart`, `resolvedor_foto_chat.dart`
- **Navegação Adaptável Desktop vs Mobile (`BarraNavegacaoMensageriaWidget` e `BarraNavegacaoInferiorMensageriaWidget`):** 
  - **No Desktop (`width >= 720`):** Exibe barra lateral vertical à esquerda (56px) com acesso direto a **Conversas** (com badge numérico de não lidas), **Ligações** (`PainelLigacoesWidget`, com histórico persistido no SQLite, discagem rápida e banner de chamada ativa), **Comunidades** (`PainelComunidadesWidget`, com canais de texto e salas de voz da mensageria pessoal isoladas da Ágora Digital e das Lojas) e **Lista de Transmissão** (`PainelListaTransmissaoWidget`, para criar listas de contatos Nous e disparar a mesma imagem e legenda para todos simultaneamente).
  - **No Celular / Modo Compacto (`width < 720`):** Oculta a barra vertical lateral para não espremer o espaço. Os ícones de navegação ficam posicionados na barra inferior da tela (`BarraNavegacaoInferiorMensageriaWidget`), exibidos **estritamente enquanto o usuário visualiza as listas e abas** (`_controller.conversaSelecionada == null`). Ao abrir qualquer conversa, a barra inferior é ocultada para dar 100% do espaço à conversa e à barra de digitação.
- **Filtros de Chats e Favoritar Conversa (`BarraFiltrosChatWidget` + `DialogAtribuirFiltroChat`):** Barra horizontal de filtros acima da lista de conversas com **Tudo**, **Não lidas**, **Grupos**, **Favoritas** e **filtros personalizados** criados pelo usuário (renomeáveis/excluíveis). Ao segurar (`LongPress`) um chat na lista, o menu permite favoritar/desfavoritar a conversa e adicioná-la ou removê-la de qualquer filtro personalizado.
- **Chamadas de Voz e Vídeo P2P via WebRTC (Evolução estilo Discord):**
  - **Botões na Barra Superior:** O cabeçalho de conversas privadas, grupos (`PainelConversaAtivaWidget`) e tópicos da Ágora Digital (`CabecalhoChatGestaoWidget`) exibe botões de ligação por áudio (`phone`) e vídeo (`videocam`).
  - **Modal de Chamada Recebida (`DialogChamadaRecebida`):** Toca alerta sonoro contínuo, exibe avatar e nome de quem está ligando, identifica se é áudio ou vídeo, e oferece botões claros de atender ou recusar.
  - **Tela de Chamada Ativa (`ChamadaAtivaView`):** Janela imersiva com suporte a múltiplos streams de vídeo/tela em grade responsiva (ou palco único com zoom `InteractiveViewer`), vídeo local em Picture-in-Picture (PIP), seletor de monitor/janela no desktop ao transmitir tela, captura de áudio do sistema quando suportada pelo SO (`ChamadaTelaHelper`), painel de **Participantes** com mute individual local (`alternarMuteParticipante`), cronômetro, indicador de reconexão Wi-Fi, minimizar para barra flutuante global (`BarraChamadaMinimizada`), e registro automático no chat e no histórico de Ligações (`ChamadaHistoricoService` + `ChatRecursosExtrasService`).
- **Padrão Mercado e Abertura Instantânea no Final:** O chat abre diretamente na última mensagem enviada com rolagem invertida natural (`reverse: true`), ancorando instantaneamente na base sem saltos visuais.
- **Gravação e Reprodução de Mensagens de Voz (Estilo WhatsApp):**
  - **Barra de Gravação Interativa:** O botão de envio exibe o ícone de microfone (`mic`) quando o campo de texto está vazio; segurar grava com animação pulsante e soltar abre a pré-escuta para o usuário decidir enviar ou descartar, enquanto arrastar para cima trava a gravação com botões de **Pausar/Retomar** (`pausarGravacao`/`retomarGravacao`), descarte seguro em fila serializada (`GravadorAudioService`, evitando travamento no desktop) e envio.
  - **Player Integrado na Bolha:** As mensagens de áudio são renderizadas com um reprodutor nativo (`_PlayerMensagemAudio`), com botão circular de Play/Pause, barra de progresso ajustável com busca temporal (`SliderTheme`), contador de tempo e microfone colorido indicativo de voz.
  - **Menu de Anexos:** Opção "Mensagem de Voz" também disponível no modal de anexos ao lado de Fotos, Documentos e Comandas de Pedidos.
- **Envio Otimista em 0ms e Fila Offline (Outbox):** Mensagens enviadas entram imediatamente na interface; quando desconectado da rede, são salvas com status pendente e sincronizadas de forma autônoma assim que restabelecida a conexão local.
- **Ciclo Completo de Confirmação Visual:** Ícone de relógio cinza (pendente na fila local), 1 check cinza (enviada e registrada na rede), 2 checks cinzas (entregue ao aparelho receptor) e 2 checks azuis WhatsApp (`#34B7F1`) para mensagens lidas.
- **Barra Superior da Conversa (AppBar / Cabeçalho):** Exibe com clareza o avatar, nome do contato (com `TextoRolante` quando o nome ultrapassa o espaço em telas móveis) e subtítulo com status de presença e `@username`. Inclui botão compacto de renomear conversa, descartando o antigo botão de 3 pontos para dar espaço máximo à identificação do contato.
- **Janela de Detalhes do Contato / Grupo Estilo WhatsApp (`DialogDetalhesContato`):** Exibe foto do contato em destaque clicável para visualização em tela cheia com zoom (`InteractiveViewer`), frase de recado/biografia importada do perfil público Nous (`usuario.biografia`), ações rápidas compactas e proporcionais ("Compartilhar", "Renomear", "Minha Ficha na Loja" para estabelecimentos e "Ver Perfil Público" para cidadãos), interruptor `ThemedSwitch` para silenciar notificações da conversa, atalho para ver mensagens favoritadas e mídias compartilhadas.
- **Autoatendimento pelo Chat (Fazer Pedido, Propostas e Ficha do Cliente):** Em conversas com estabelecimentos/lojas (`ehLoja`), o menu do clipe de anexos e os detalhes do perfil disponibilizam a opção **"Fazer Pedido"** (`DialogFazerPedidoChat`). Abre o cardápio interativo com cabeçalho padrão centralizado ("Minha Ficha" alinhada ao botão fechar), barra de pesquisa em tempo real de itens do cardápio, navegação de categorias por chips, produtos cadastrados, seleção de acompanhamentos/componentes (`GrupoComponentesLoja`), e rodapé responsivo em duas linhas (Total na linha 1; botões "Revisar" e "Despachar/Enviar Proposta" na linha 2). Se aberto pelo lado da loja/atendente, o pedido é gerado em nome do cliente da conversa e entra no chat como **proposta de comanda pendente** (`AGUARDANDO SUA APROVAÇÃO`), permitindo ao cliente adicionar observações ou aprovar; somente após a aprovação formal do cliente, o pedido é gravado na loja, entra na aba "Novos" do balcão e dispara o alerta sonoro.
- **Reações com Emojis, Seleção Múltipla, Citação Clicável e Fixar Mensagens no Chat:** Ao selecionar uma bolha (toque longo) ou abrir o menu contextual (`DialogMenuMensagem`), é exibida barra flutuante de reações rápidas (`❤️`, `👍`, `👎`, `🏴`, `😂`, `😢`) e ações no cabeçalho (`CabecalhoConversaAtivaWidget`). Com seleção múltipla ativa, toques simples alternam outras mensagens para **Copiar**, **Encaminhar** ou **Excluir** em lote (mantendo **Responder** e **Editar** para seleção única). Tocar no bloco de citação dentro da bolha rola automaticamente até a mensagem original com destaque temporário (`onTocarCitacao`). Mensagens com reações exibem chips sob a bolha com contador e mensagens fixadas exibem ícone de pino 📌 no balão e um banner fixo no topo da conversa ativa.
- **Separadores de Data Dinâmicos no Histórico do Chat:** Pílulas visuais centralizadas no histórico entre mensagens de dias distintos; para datas recentes (até 7 dias), exibe o dia da semana por extenso (ex.: "Segunda-feira", "Ontem", "Hoje"), e para períodos anteriores exibe no padrão brasileiro (`dd/MM/yyyy`).
- **Lojas Offline por Padrão e Abertura Consciente de Caixa:** Toda loja é criada e iniciada como offline (`aberta: false`). Ao alternar a loja para aberta, se o caixa estiver fechado, o sistema exibe o modal `DialogConfirmarAberturaCaixa` com as opções de abrir o caixa imediatamente (abrindo a tela de caixa para inserir o fundo) ou prosseguir mantendo a loja aberta sem abrir o caixa.
- **Gestão Soberana de Ficha de Cliente na Loja (`DialogEditarFichaClienteLoja`):** Vinculação inteligente e profilática do cliente por CPF e telefone para prevenir duplicação de cadastros no PDV; o cliente pode visualizar e editar seus próprios dados de contato e endereço na ficha cadastral da loja sem acesso aos dados financeiros restritos ao comerciante.
- **Favoritar Mensagens:** Menu contextual da mensagem na bolha (`DialogMenuMensagem`) inclui opção para favoritar/desfavoritar. Mensagens com estrela exibem um ícone sutil de estrela no balão e podem ser visualizadas na íntegra através do diálogo `DialogMensagensFavoritadas`, acessível pelos detalhes do contato.
- **Silenciamento de Conversas e Menu Contextual Posicionado:** Ao pressionar e segurar uma conversa na lista (`LongPress`), um menu contextual abre exatamente sobre o card da conversa selecionada, permitindo Silenciar/Reativar notificações, Renomear, Fixar/Desafixar no topo e Arquivar. Conversas silenciadas exibem ícone discreto de mudo no card e têm sons e alertas suprimidos no `ChatService.deveNotificarConversa`.
- **Painel de Anexos no Clipe (Estilo WhatsApp):** Tocar no ícone de clipe abre grade estilizada com botões temáticos: "Fazer Pedido" (quando em chat de loja), "Galeria" (abrindo a galeria nativa de fotos via `ImagePicker`, onde cancelar retorna imediatamente ao chat sem acionar o Google Files), "Documento", "Contato" (abre seletor de contatos Nous para compartilhamento rápido da ficha), "Comanda" de pedido, e atalhos com badge "Em construção" para Localização, Enquete, PIX e Evento.
- **Isolamento Absoluto entre Conta Pessoal e Lojas:** Grupos e conversas da conta pessoal não vazam para o atendimento das lojas, e conversas de clientes da loja ficam restritas ao escopo da loja (`lojaId`). No Modo Loja, o contato (cliente ou equipe) mantém estritamente sua identidade e foto civil (CPF), mesmo quando for o próprio dono logado, impedindo que a logo comercial da loja sobrescreva o avatar da pessoa.
- **Sincronização Pan-Dispositivo com Tombstones:** O histórico de conversas e grupos é sincronizado integralmente entre o computador (balcão) e os dispositivos móveis (terminais); conversas e grupos excluídos no computador geram registro na tabela `conversas_excluidas` e não ressuscitam no celular, garantindo paridade absoluta. Fotos de contatos e anexos ausentes no dispositivo local são autobaixadas em tempo real.
- **Campo de Busca de Mensagens:** Input de pesquisa utiliza alinhamento nativo de `hintText` com padding balanceado, posicionando o cursor perfeitamente antes da primeira letra ("P" de "Pesquisar") e suporta busca insensível a acentuação.
- **Visualizador Universal de Imagens no Chat (`VisualizadorImagemChatDialog`):** Clicar em qualquer imagem enviada no chat (seja na mensageria pessoal, chat de loja ou chat comunitário) abre a foto em tela cheia com fundo translúcido, suporte a zoom e deslocamento (`InteractiveViewer`), botão de download direto para o sistema de arquivos (com seletor no desktop ou pasta padrão no mobile), botão **Transformar em PDF** (`ImagemParaPdfService`, que converte a imagem em PDF A4 e abre o modal para enviá-lo como arquivo em qualquer chat ou salvá-lo no dispositivo) e botão de encaminhar para qualquer contato/grupo aberto.
- **Visualizador e Prévia de PDFs no Chat (`CardMensagemArquivo` + `VisualizadorPdfChatDialog`):** Documentos `.pdf` enviados no chat exibem a miniatura da primeira página diretamente na bolha (`LeitorPdfNousWidget` em modo prévia) com nome e tamanho; ao tocar (na bolha ou na aba Docs), abrem o leitor multipágina interno com zoom (`LeitorPdfNousWidget`), botões de **Baixar PDF**, **Encaminhar PDF** pelo chat e **Abrir em outro aplicativo**.
- **Saída Discreta de Grupos:** Ao optar por "Sair do grupo" no painel de detalhes da conversa, a aplicação não dispara notificações intrusivas para os demais membros; o sistema apenas insere no histórico da conversa uma mensagem discreta informando que o participante saiu.
- **Referencial Reativo de Presença no Cabeçalho do Chat:** Logo abaixo do nome do contato ou loja na conversa ativa, exibe um ponto indicador colorido e rótulo reativo em tempo real via WebSocket local: **ponto verde vibrante** (`#4CAF50`) com texto "Online" quando o usuário ou equipe da loja está ativa na rede local; **ponto suave/translúcido** com texto "Ausente" quando desconectado; para lojas, valida o expediente (`loja.aberta == true`), exibindo "Fechada" se a loja estiver inativa; para grupos, contabiliza automaticamente os membros ativos no momento.
- **Título da Conversa dentro do Chat:** Posicionado dentro da própria área de mensagens, centralizado e em destaque com ícone de edição. Ao tocar, abre o diálogo de renomear a conversa e persiste no banco SQLite e na malha da rede local.
- **Teclado no Android com Enter para Pular Linha:** O campo de texto do chat opera em modo multiline (`TextInputAction.newline`), permitindo pular linhas com o Enter do teclado virtual; o envio é acionado exclusivamente pelo botão circular "Enviar" da interface Nous.
- **Câmera Física Direta:** O botão de câmera na barra de digitação aciona diretamente a câmera nativa do celular (`ImagePicker` com `ImageSource.camera`) para fotografar e enviar fotos instantaneamente, com fallback para seletor em desktops sem câmera ativa.
- **Encaminhamento de Mensagens com Prévia e Miniaturas:** Menu contextual na bolha permite encaminhar mensagens para qualquer contato ou grupo com prévia visual da mídia/mensagem no topo do diálogo (`DialogEncaminharMensagem`) e avatares reais dos contatos, com tráfego WebSocket de até 512 KB eliminando demoras no envio.
- **Criação e Propagação de Grupos:** Criar um grupo despacha evento imediato na rede local (`grupo_criado`), abrindo o chat de grupo em tempo real para todos os membros nos outros aparelhos.
- **Navegação com Botão Voltar do Android:** Controlado por `PopScope`: ao pressionar o botão voltar do sistema operacional com uma conversa aberta, o app desmarca a conversa e retorna para a lista de conversas da mensageria (sem fechar a tela).
- **Destaque Permanente no Desktop:** A conversa selecionada no painel lateral esquerdo mantém o destaque de hover e borda temática ativo permanentemente enquanto estiver aberta.
- **Chat Universal da Comunidade Nous (Gestão do Perfil / Perfil Profissional):**
  - **Validação de Identidades (Teia de Confiança):** Botão logo abaixo de "Status da Loja" que abre o diálogo de deliberação (`DialogFilaValidacaoIdentidades`). Permite aos membros visualizar os novos CPFs solicitantes, consultar a ficha e atestar com assinatura criptográfica Ed25519 infalsificável.
  - **Tópicos Paralelos Delimitados:** Barra superior de tópicos com chips ("Geral", tópicos adicionais e botões "+ Nova Sala" e "Explorar Salas"), permitindo conversas comunitárias setorizadas sem misturar assuntos.
  - **Explorador de Salas Comunitárias:** Diálogo para pesquisar todas as salas comunitárias criadas por outros membros com filtro insensível a acentos, entrar em salas abertas, sair de salas e apagar salas criadas pelo próprio usuário (sendo `#Geral` a única sala comunitária fixa).
  - **Preservação de Títulos de Salas:** Salas comunitárias criadas pelo celular mantêm com rigor o nome definido (ex: "Desenvolver") ao sincronizar com o computador ou outros nós locais.
  - **Título Editável Centralizado:** Nome do tópico em destaque no meio do espaço do chat, com ícone de edição para renomear em tempo real com broadcast via WebSocket.
  - **Sino de Notificação por Tópico:** Ícone interativo de sino permitindo ao usuário silenciar ou ativar notificações daquele tópico específico na sua conta Nous.
  - **Suíte Completa de Mídia:** Gravação de áudio nativo com timer e cancelamento, player de áudio na bolha com busca temporal, câmera, galeria com visualizador ampliado, documentos e menu contextual de mensagens (copiar, editar e excluir para todos em até 1 min).
  - **Persistência e Sincronização Pan-Dispositivo Imediata:** Conversas abertas no celular espelham em tempo real no computador e vice-versa na mesma rede local, permanecendo sempre visíveis após reiniciar a aplicação.

---

## 2. Barra superior e Configurações

### 2.1 Barra superior
📄 `core/widgets/custom_app_bar.dart`
- **Título** da tela, centralizado com `TextoRolante`. **Seta de voltar** travada via `automaticallyImplyLeading: false` (só aparece se `showBackButton: true`).
- Lado direito, nesta ordem:
  - **Sino (Notificações)**: abre 3. Mostra ponto de sinalização vermelho ou contador. Fora da loja: convites, avisos da conta e **novas mensagens não lidas do usuário**. Dentro da loja: alertas de estoque e mensagens exclusivas daquela loja.
  - **Atualizações**: aparece **somente** se houver versão nova. Abre `AtualizacaoDialog` (5.3).
  - **Engrenagem (Configurações)**: abre 2.2.
- **Não existe** botão de perfil nem botão fixo de Wi-Fi nesta barra.

### 2.2 Janela "Configurações"
📄 aberta a partir de `custom_app_bar.dart` · rolável com altura máxima de 85% da tela (o botão **Sair** sempre fica visível no celular).
- **Botão de Sincronização Wi-Fi** (`_BarraSincronizacaoWifiSettings`): barra com hover, acima da Identidade. Mostra "Servidor Ativo", "Conectado ao Balcão" ou "Desconectado" e abre a janela 4.1.
- **Card da conta Nous integrado**: container reunindo foto, nome civil, CPF mascarado por padrão (`***.***.123-**`) com alternador de revelação no ícone de olho, e-mail ativo e o botão estilizado **"Conta Nous"** (abre a tela 2.2.1).
- **Personalizar Aparência**: abre `ThemeCustomizerDialog` (cores, fontes, tamanhos, cor de exclusão). O tema é salvo por CPF. 📄 `core/theme/theme_customizer_dialog.dart`
- **Sair**: faz logout, desconecta as redes locais e volta ao Login.

### 2.2.1 Tela "Conta Nous"
📄 `auth/views/conta_nous_view.dart` · submódulos modulares em `auth/views/widgets/conta_nous/` (`bloco_identidade_conta_widget.dart`, `bloco_privacidade_conta_widget.dart`, `bloco_emails_conta_widget.dart`, `bloco_seguranca_conta_widget.dart`, `dialog_chaves_criptograficas.dart`) · acessada pelo botão "Conta Nous" em Configurações.
- Reúne os módulos soberanos da identidade e dos dados do cidadão:
  - **Identidade do Usuário**: foto de perfil, `@username` identificador único com diálogo de edição, apelido, nome civil e CPF formatado com alternância permanente de revelação no olho para o dono, com botão "Ver / Editar Identidade Completa" (abre `FichaUsuarioDialog` 1.3).
  - **Privacidade e Transparência dos Dados**: container com interruptores `ThemedSwitch` por campo (Nome Próprio / Nome Civil, CPF, data de nascimento, filiação, local de nascimento, tipo sanguíneo, estado civil, telefone e endereço). Inclui a configuração "Mensagens Diretas" (`todos` vs `apenas_seguidos`) para controlar quem pode iniciar chat direto. Exibe a lista de membros com autorização de acesso e botão de revogação.
  - **E-mails Associados**: listagem de todos os e-mails associados ao CPF da conta com indicação do e-mail ativo da sessão e botão para adicionar novo e-mail (`AdicionarEmailDialog`).
  - **Backup Soberano dos Dados**: exportação e importação integral das lojas, convites, histórico completo do chat (`conversas_chat` e `mensagens_chat`) e todas as mídias físicas locais (fotos, áudios, logos) em arquivo JSON único.
  - **Cofre Criptográfico & Chaves E2EE**: módulo dedicado para exportar e restaurar com senha mestre o par assimétrico Ed25519 e X25519 (via AES-GCM 256 bits e PBKDF2), permitindo migrar a identidade soberana entre aparelhos sem expor a chave privada.
  - **Excluir Conta Nous Definitivamente**: botão de ação destrutiva em cor de perigo (`theme.dangerColor`) que expurga os dados do SQLite, limpa o cache persistido (`_chaveUltimoCpf`) e redireciona ao login inicial.

### 2.3 Tela cheia (F11)
📄 `main.dart` (interceptador global) + `core/services/janela_windows_service.dart`
- **F11** alterna tela cheia do Windows em qualquer lugar do app (login, loja, qualquer janela aberta). Tecla fixa, não é configurável.
- Ao sair da tela cheia, se a janela estava maximizada ela volta maximizada; senão volta ao tamanho anterior.
- **Não** muda o layout compacto/expandido (isso é feito em "Ajustes do Perfil", 6.2).

---

## 3. Notificações

📄 `notif/views/widgets/notificacoes_dialog.dart` · widgets: `notif/views/widgets/cards/card_notificacao_estoque.dart`, `card_notificacao_chat.dart`, `card_notificacao_convite.dart`, `card_notificacao_social.dart` · services: `notif/services/gerenciador_acoes_notificacao.dart`, `notif/services/convites_service.dart` · `notif/providers/notificacoes_provider.dart`

- **Sub-abas minimalistas estilo Instagram**: no modo pessoal, filtra por **Tudo**, **Mensagens**, **Convites** (colaboração em publicações + convites de loja), **Menções (`@`)** e **Atividade** (likes, deslikes, comentários, republicações e novos seguidores), com contadores discretos por categoria. O sininho da AppBar (`BotaoNotificacoesAppBar`) também contabiliza e acende para notificações sociais não lidas.
- **Cabeçalho**: botão **"Limpar todas as notificações"** (ícone `clear_all`). Dispensa todas de uma vez (fora da loja: na sessão local via `dispensarTodasNaSessao` + marcação de leitura social; dentro da loja: persiste localmente e sincroniza via WebSocket com todos os outros membros conectados na rede local via `dispensarNotificacoesLoja`), incluindo mensagens e alertas.
- **Arquitetura Modular de Cards**: cada notificação é renderizada por seu widget especializado com isolamento de estilo e responsividade (`CardNotificacaoEstoque`, `CardNotificacaoChat`, `CardNotificacaoConvite`, `CardNotificacaoSocial`), delegando confirmações e ações para o `GerenciadorAcoesNotificacao` e `TimelineService`.
- **Cada card** pode ser **arrastado para o lado** para dispensar (dentro de loja, a dispensa sincroniza imediatamente para todos os membros na rede local e persiste em disco).
- **Tipos de aviso**:
  - **Convites de Participação em Publicação (`conviteColaboracao`)**: quando alguém marca você em uma publicação, ela fica em `coautoresPendentesCpfs` e só aparece no seu perfil após tocar em **Aceitar** (ou é descartada com **Recusar**).
  - **Atividade Social & Menções `@`**: curtidas, deslikes, comentários, republicações, novos seguidores e menções `@` em comentários/posts; tocar abre diretamente a publicação ou o perfil.
  - **Mensagens Recebidas**: foto do remetente, nome e texto com `TextoRolante`, data/hora. **Clicar na notificação**: fecha a janela e abre a conversa na Mensageria na hora.
  - **Solicitação de Acesso a Dado Privado (`solicitacaoDadoUsuario`)**: remetente solicita ver dado restrito (CPF, telefone, filiação...). Ao aceitar, autoriza deliberadamente o solicitante a visualizar o dado.
  - Convite para participar de uma loja (aceitar/recusar).
  - Alteração de papel de sócio (`alteracaoPapel`): "Solicitação de [Nome]: alteração do seu papel em [Loja] para [Novo Papel]". Aceitar aplica; recusar descarta.
  - Pedido de saída de dono (`solicitacaoExclusaoDono`): só se efetiva se o dono alvo aceitar.
  - Remoção da loja (`remocaoLoja`): "Você foi removido(a) da loja [Loja] por [Nome]".
  - **Alerta de estoque baixo/esgotado** (menos de 10 unidades ou ≤ 0): mostra loja, produto e saldo com unidade.
- **Tocar num alerta de estoque**: fecha a janela e abre `MovimentoEstoqueDialog` (7.12) com o item e o tipo "Entrada" já escolhidos, para repor na hora.
- **Isolamento e Sincronização Pan-Loja**: em "Meus Perfis" e fora de loja só aparecem convites, avisos de papel e mensagens do usuário. Dentro da loja, só avisos e mensagens daquela loja. Qualquer alerta ou notificação limpa por um integrante em qualquer aparelho conectado à rede local deixa de aparecer imediatamente para todos os demais aparelhos conectados.
- **Notificações nativas no Android**: `NotificacaoAndroidService` exibe notificações nativas no sistema operacional com estilo de mensagem e ação de resposta rápida ("Responder" direta na notificação estilo WhatsApp).

---

## 4. Rede Wi-Fi

### 4.1 Janela "Sincronização em Rede"
📄 `pdv/views/widgets/sincronizacao_rede_dialog.dart` · submódulos de UI em `pdv/views/widgets/sincronizacao_rede/` (`aba_servidor_balcao_widget.dart`, `aba_terminal_movel_widget.dart`, `dialog_aprovar_conexao_terminal.dart`) · serviços em `pdv/services/rede_local/` (`servidor_rede_local.dart`, `manipulador_midia_servidor.dart`, `cliente_rede_local.dart`, `reconciliador_loja_rede.dart`, `sincronizador_usuarios_rede.dart`, `transferencia_arquivos_rede.dart`)
- Abre pelo botão em **Configurações** (2.2), no primeiro item de **Ajustes do Perfil** (6.2) ou pós-login.
- Topo: ficha do operador ativo (foto, nome, `@apelido`, CPF).
- Duas abas: **Servidor Balcão** e **Terminal Móvel**.
  - **Servidor Balcão**: liga o computador como servidor (porta 8080). A máquina balcão reflete o CPF e nome do operador ativo no momento. No Windows, inclui o cartão **Link Público (Cloudflare)** (`TunelCloudflareCard`), que baixa automaticamente o `cloudflared.exe` sob demanda em `%APPDATA%\Nous\bin\`, abre o túnel em 1 clique (Modo Rápido sem conta ou Token/Domínio Fixo opcional) e oferece o botão **Catálogo Web** para copiar o link público do cardápio. Lista os terminais conectados/pareados com tipo de conexão (Membro / Cliente), nome do aparelho, operador, CPF protegido e IP. Exibe também uma lista de **Dispositivos Não Pareados** encontrados na rede local com botão para autorizar/parear diretamente.
  - **Terminal Móvel**: o celular lista automaticamente os balcões achados na rede (botão **Conectar**) ou conecta por IP e porta manualmente. O computador que é servidor **não pode** se conectar a si mesmo. Quando conectado a um servidor (seja Loja ou Modo Usuário Nous), exibe status, endereço do host, botão de desconectar e a **Lista de Usuários Conectados na Rede no Nous** com badge de contagem centralizado acima da lista, campo de pesquisa em tempo real (filtra por nome, `@username` ou CPF com botão de limpar), avatares reais, horários de conexão com `TextoRolante` e atalho para abrir a `FichaUsuarioDialog`.
- **Aprovação Obrigatória com Seletor Cliente vs Membro**: quando um terminal tenta se conectar, o balcão exibe diálogo interativo com som de alerta, detalhes do dispositivo e um seletor para aprovação:
  - **Cliente**: conecta o aparelho exclusivamente como cliente consumidor da loja (cadastrado em clientes, sem permissões de membro/gestão, pronto para auto-atendimento de pedidos).
  - **Novo Membro da Loja**: autoriza o aparelho como membro operacional participante da loja.
  - Botão **Recusar** (ou expiração por timeout de 30s) rejeita com 403.
- **Reconexão Automática na Retomada (Ciclo de Vida):** No Android e iOS, ao destravar o celular ou voltar ao aplicativo em primeiro plano, o `ClienteRedeLocal` valida a conexão WebSocket e reconecta ao balcão memorizado instantaneamente em segundo plano.
- **Compressão Nativa de Imagens:** Fotos de câmeras de celular (8 a 12 MB) e uploads são redimensionados para até 1200px e otimizados abaixo de 250 KB (`ImagemService.otimizarBytesImagem`), prevenindo estouro de memória RAM e lentidão na rede local.
- Funcionamento interno: `docs/rede-local.md`.

---

## 5. Meus Perfis e criação de loja

### 5.1 Tela "Meus Perfis"
📄 `pdv/views/perfis_pdv_view.dart`
- Duas listas: **"Perfis que eu administro"** (Administra) e **"Perfis que eu participo"** (Participa). No desktop, em grade de 2 colunas.
- **Logos das Lojas e Assets Embutidos:** Cada card exibe a logo real da loja (com resolução automática para fotos em disco locais ou assets embutidos do app como no Perfil Nous).
- **Sincronização Mútua Pan-Dispositivo:** Ao conectar na rede local Wi-Fi, todas as lojas participadas e administradas (incluindo lojas móveis como marmitarias) sobem seus arquivos de mídia e logos fisicamente para o balcão via `_prepararLojaComUploadsParaServidor` e consolidam no SQLite sem perda de fotos.
- **Perfil Profissional Coletivo "Nous":** Sempre listado em **"Perfis que eu participo"**. Todo usuário Nous cadastrado é membro sócio deliberativo desta organização soberana voltada à governança e autogestão da aplicação, contendo chat geral da comunidade.
- Mostra as **mesmas lojas em qualquer aparelho do mesmo CPF** (fusão automática pela rede).
- A loja do próprio dono nunca aparece duplicada.
- **Sino**: só avisos da conta (convites, papéis), sem avisos de lojas.
- Tocar numa loja entra nela (6).

### 5.2 Criar perfil / loja
📄 `pdv/views/widgets/criar_perfil_dialog.dart` · `pdv/views/cadastrar_loja_view.dart` · `delivery/views/gestao_fretes_view.dart`
- Escolha de categoria: **Loja Padrão** (varejo, venda direta), **Restaurante** (cardápio, adicionais, mesas e comandas), **Fretes e Viagens** (transporte e entregas, com cadastro de CNH Digital brasileira exibindo Nome/CPF do condutor, validação SENATRAN de 11 dígitos, validade `dd/mm/aaaa`, 1ª habilitação e órgão emissor, múltiplos veículos com RENAVAM, último licenciamento, nº de segurança CRV e proprietário CPF/CNPJ, apenas abas **Dados** e **Gestão**, botão Online/Offline exclusivo por CPF, botões **Rota atual**, **Registrar Rota** com declaração de gastos para corridas externas/clientes fixos no Financeiro e Relatórios, **Impressora** (configuração térmica via `ImpressoraDialog` para registro físico de serviços), **Clientes** com **Histórico de Serviços** e **Programar um Serviço**, **Agendamentos de Hoje**, **Relatórios** completos com filtro de datas, busca, paginação no histórico, **Pendências (À prazo)** clicáveis para quitar dívidas no cliente e resumo de **Km Rodados**, **Gastos** e **Saldo Líquido** via `ResumoFretesRelatorioWidget` + `RelatoriosFretesView`, **Financeiro** contextualizado, equipamento, `R$/km`, condomínios e bairros preferenciais, atalho no mapa e marcador com foto do usuário sobre o ícone do veículo).
- Importar um backup **mescla** sem duplicar loja com o mesmo CNPJ (5.4).

### 5.3 Janela de Atualização
📄 `core/widgets/atualizacao_dialog.dart` · `core/services/atualizacao_service.dart` · `core/services/changelog_service.dart` · `core/services/sessao_retorno_service.dart`
- Mostra a versão instalada e a disponível. Se for a mesma versão, o botão sai da barra. O card **"Sistema Atualizado"** também é expansível para exibir as últimas mudanças aplicadas na versão em uso.
- Container **"Nova Atualização"**: exibe as **"Alterações"** da nova versão disponível de forma sintetizada e amigável (filtrando jargões técnicos e nomes de arquivos `.dart`), com botão de **minimizar/maximizar** para consulta das novidades pelo usuário.
- **Atualização Silenciosa In-App estilo Discord/VS Code (Windows Desktop)**: baixa o pacote leve compactado `.zip` com barra de progresso, salva a sessão transitória do operador (`sessao_retorno.json`), fecha o app, substitui os arquivos em segundo plano e reabre o `nous.exe` sozinho, retornando o operador para a exata tela ou loja de onde parou.
- No celular (Android): baixa o APK dentro do app com barra de progresso e abre a instalação nativa do Android.
- Fonte no GitHub Releases e fallback soberano na rede Wi-Fi local via balcão (`/api/download_zip`, `/api/download_exe`, `/api/download_apk`).

### 5.4 Backup
📄 `pdv/views/widgets/backup_dialog.dart` · `pdv/services/backup_service.dart`
- **Exportar**: salva contas, lojas, referências e convites num único `.json`.
- **Importar → Substituir**: zera o banco local e aplica o arquivo. **Importar → Mesclar**: junta com o que existe, sem apagar nada local.
- Backup automático diário e silencioso em `%APPDATA%\Nous\backups\backup_nous_AAAA-MM-DD.json` (até 30 cópias).
- Depois de importar, as telas atualizam sozinhas, sem reiniciar.

---

## 6. Tela da Loja (`DadosPerfilView`)

📄 `pdv/views/dados_perfil_view.dart` (< 450 linhas, altamente modular).
Controladores e componentes modulares especialistas:
- `widgets/loja/dados_perfil_loja_controller.dart`: orquestrador de estado reativo, controladores e ciclo de vida.
- `widgets/loja/layout_principal_loja_widget.dart`: gerencia atalhos de teclado (F1-F12), alternância Desktop Expandido / Balcão / Compacto.
- `widgets/loja/seletor_conteudo_abas_loja_widget.dart`: renderizador de abas isolado (Dados, Loja, Gestão, Ajustes).
- `widgets/loja/gerenciador_dialogs_loja.dart`: central de roteamento de diálogos, popups e confirmações operacionais.
- `widgets/loja/gerenciador_clientes_fornecedores_loja.dart`: regras de negócio e persistência de clientes e fornecedores.
- `widgets/loja/persistencia_loja_helper.dart`: sincronização e difusão na rede local Wi-Fi.
- `widgets/loja/gerenciador_catalogo_loja.dart`, `widgets/loja/gerenciador_pedidos_loja.dart`, `widgets/mesas/gerenciador_mesas_loja.dart`, `widgets/loja/gerenciador_membros_loja.dart`, `widgets/loja/gerenciador_anexos_loja.dart`.

Quatro abas (`AbaLoja`): **Dados**, **Ajustes do Perfil**, **Loja / Catálogo** e **Gestão de Pedidos**.
*(Exceção soberana: no Perfil Profissional Coletivo **Nous**, existem apenas duas abas: **Dados** e **Gestão**, sem botões de salvar, excluir ou sair).*

**Layout compacto (celular, ou desktop em modo compacto)**: as abas ficam numa navegação inferior/superior, coluna única.
**Layout desktop expandido**: aparece a **barra lateral fixa** à esquerda (6.0) e as janelas ficam mais largas, em duas colunas.

Esta tela atualiza **em tempo real** quando muda algo no balcão ou em outro celular: pedidos, estoque, produtos, categorias, grupos, clientes, fornecedores, mesas, membros, papéis, anexos (músicas, galeria, vídeos, arquivos), dados cadastrais e status Aberta/Fechada.

### 6.A Particularidades da Loja Coletiva Nous (`idLojaColetivaNous`)
- **Abas Restritas**: Apenas **Dados** e **Gestão** (as abas Ajustes e Loja/Catálogo são removidas).
- **Dados Institucionais Fixos**: Exibição da logo oficial (`assets/images/logo.png`) e dados fixos apenas de leitura (Nome: *Nous*, Email: *nousstudios72@gmail.com*, Redes Sociais: *@nous.studios72*, Categorias: *Autogestão, Comunidade, Software Livre*, Descrição: *Software Universal de Autogestão Comercial e Social*). Sem botões de "Salvar Dados" ou "Excluir Loja". Os usuários podem enviar fotos, vídeos e arquivos para as galerias normalmente.
- **Cargos e Permissões**: Apenas duas abas: **Sócio** e **Desenvolvedor**. A função de Desenvolvedor é voluntariamente requisitada com o botão "Se tornar Desenvolvedor" / "Deixar de ser um desenvolvedor". No container "Usuários Participantes", o membro desenvolvedor recebe o rótulo `Sócio • Desenvolvedor`.
- **Aba Gestão Modularizada da Autogestão Nous**: 📄 `aba_gestao_nous_widget.dart` com 4 eixos soberanos em formato de barras/cards:
  - **Status da Loja** (`StatusLojaView`): Exclusivamente no perfil Nous, exibe a tela *Usuários Nous* com a *Lista de Usuários* participantes da rede e contador de contas registradas no topo da lista (descontando contas excluídas). Nas lojas comerciais, traz o seletor Online/Offline e a configuração de **Funcionamento Automático** (`DialogAgendamentoFuncionamento`).
  - **Gestão** (📄 `pdv/views/gestao_financeira_nous_view.dart`): Tela de transparência radical com exposição dos custos operacionais reais (IA, Internet, Luz), Caixinha do Novo Computador, saldo do fundo comunitário e chave Pix oficial (`nousstudios72@gmail.com`).
  - **Ágora Digital** (📄 `pdv/views/agora_digital_view.dart`): Tela cheia dedicada ao chat coletivo e deliberação popular, com tópicos temáticos (`barra_topicos_comunitarios_widget.dart`), áudios, anexos, chamadas de voz e vídeo (`CabecalhoChatGestaoWidget`), mensagens em tempo real e diálogo de salas comunitárias.
  - **Validação de Identidades** (📄 `dialog_fila_validacao_identidades.dart`): Fila de atesto e validação comunitária entre pares de novos cidadãos na rede Nous.
- **Proibição de Saída**: Nenhum usuário pode sair da loja coletiva Nous nem ser excluído por terceiros. Sincronização automática na rede Wi-Fi ao conectar em qualquer loja.

### 6.0 Barra lateral (só no desktop expandido)
📄 `pdv/views/widgets/desktop_sidebar_widget.dart`
- Topo: **logo da loja**, nome e indicador de caixa **aberto/fechado**.
- Ordem dos módulos: **1. Dados da Loja → 2. Ajustes do Perfil → 3. Loja / Catálogo → 4. Gestão de Pedidos** (também alternáveis arrastando horizontalmente na tela como um todo com transição suave via `TransicaoAbaDeslizante`, respeitando as abas disponíveis de cada tipo de perfil profissional).
- Comandos rápidos: Nova Venda, Clientes, Mensagens (com ponto de atenção vermelho se houver nova mensagem), Caixa, Relatórios, Impressora, Financeiro, Status da Loja, **Modo Balcão** (abaixo de Status da Loja).
  - Cada botão mostra um selo com a tecla configurada (ex.: `F1`). Se a função está **Desativada**, mostra só um quadradinho vazio (22×18 px), para manter o alinhamento.
  - Clicar com o mouse sempre executa a ação, tenha ou não tecla.
- Quando esta barra está ativa, os botões de ação do topo da Gestão ficam **ocultos** (seriam repetidos). No layout compacto eles aparecem.

### 6.1 Aba "Dados"
Containers, de cima para baixo:
1. **Formulário de Dados da Loja** 📄 `pdv/views/widgets/formulario_dados_loja.dart`: nome, documento (CNPJ), logo, contatos e localização no mapa (`SeletorLocalizacaoMapaLojaWidget` com miniatura arrastável por toque longo ou reposicionamento imediato por toque direto no mapa, com feedback tátil e tela cheia `DialogMapaTelaCheiaLoja`; quando não há endereço nem CEP declarado, o container inicia minimizado com setinha para cima que, ao clicar, expande o mapa sem o ícone da loja).
2. **Cargos e Permissões (estilo Discord)** 📄 `pdv/views/widgets/cargos_permissoes_container.dart` · subcomponentes: `pdv/views/widgets/cargos/` (`dialogs_gerenciar_cargo.dart`, `painel_coletivo_nous_widget.dart`, `card_permissao_loja_widget.dart`)
   - Começa **minimizado**; clique expande/recolhe.
   - Abas: **Dono, Sócio, Administrador, Funcionário** e cargos criados em **"+ Novo Cargo"**.
   - Lista todas as permissões, cada uma com explicação e interruptor.
   - **Dono e Sócio**: interruptores travados com o aviso "Regra fundamental do sistema (inalterável)".
   - Dono e Sócio podem alterar livremente as permissões de Administrador, Funcionário e cargos criados (salvo em `Loja.permissoesCargosNativos`; se não houver, valem os padrões `Loja.permissoesPadraoPorPapel`).
   - Se a permissão **"Gerenciar Membros e Cargos"** for dada a Administrador/Funcionário, eles passam a poder alterar papéis de outros membros (nunca de Dono ou Sócio).
3. **Usuários Participantes** 📄 `pdv/views/widgets/usuarios_participantes_container.dart` · subcomponentes: `pdv/views/widgets/usuarios/` (`dialog_convite_membro_loja.dart`, `dialog_troca_papel_membro.dart`, `card_membro_loja_widget.dart`, `dialog_central_contrato_trabalhador.dart`, `barra_trabalhador_widget.dart`)
   - Cada membro é uma **barra com foto, nome e hover** com **layout responsivo adaptável**: no modo celular (`maxWidth < 560px`), a linha superior exibe foto, nome soberano completo e cargo/CPF com legibilidade total sem corte, enquanto os botões de ação descem para uma segunda linha alinhada à direita com espaçamentos compactos; no desktop, permanecem em linha única. A foto vem pelo CPF (`auth.buscarFotoPorCpf` e, se faltar, `pdv.buscarFotoClientePorCpf`).
   - **Clicar no card do membro**: abre a **Identidade do Usuário** (`FichaUsuarioDialog`) respeitando as permissões de privacidade configuradas pelo cidadão.
   - **Ações contextuais na barra**:
     - **Botão de Mensagem Direta**: inicia conversa via Conta Nous no chat da loja.
     - **Botão Contrato e Trabalho**: abre a modal soberana `CentralContratoTrabalhadorDialog` contendo:
       1. *Histórico financeiro completo* repassado pela empresa (total recebido, pendências e lista de pagamentos).
       2. *Módulo de Contrato de Trabalho* com tipo de contrato, valor base, forma de pagamento padrão, observações e upload/anexo de arquivos interativos (PDF, imagens, documentos via `file_selector`).
       3. *Registro de ponto eletrônico* (entrada/saída com duração calculada e botão de bater ponto).
       4. *Escala semanal de rotação de funcionários* (dias trabalhados e horários de entrada/saída).
       5. *Ficha Soberana de Identidade do Usuário*.
     - **Botão Trocar Papel**: permite escolher papel operacional e vincular um **cargo** criado.
     - **Botão Excluir / Sair**: Dono exclui Sócio, Admin e Funcionário; Sócio exclui Admin e Funcionário; Admin e Funcionário não excluem ninguém. Dono não exclui Dono: envia pedido de saída. Quem é removido recebe aviso. Qualquer um pode **sair** por conta própria. Botão de excluir em vermelho, com confirmação.
   - **Alterar papel de um Sócio**: não aplica na hora. Envia notificação e só muda se o sócio aceitar.
   - Convidar: `_ConviteDialog` mostra a foto da conta encontrada pelo CPF.
4. **Tempo de Conclusão dos Pedidos**: título centralizado; escolhe "Manual" ou 15/30/45/60 min etc. Com tempo definido, pedido **Aceito** que passar do prazo dispara a pergunta "O Pedido #N já foi concluído?" (Ainda não / Sim, concluir pedido).
5. **Galeria / Anexos** 📄 `pdv/views/widgets/galeria_estilo_container.dart` · pasta `pdv/views/widgets/midia/`
   - Cards de 156×126 px com prévia por tipo: áudio com capa de álbum (ou gradiente com selo `.MP3`), imagem, vídeo, documento (selo `PDF`/`DOCX` e tamanho).
   - **Imagem**: abre `VisualizadorGaleriaDialog` em tela cheia, com zoom, setas (tela e teclado ← →), contador e legenda.
   - **Áudio, vídeo, documento**: abre `DetalhesMidiaDialog` com contador `X / Total`, setas laterais, teclado ← → e **autoplay** da próxima faixa (se não estiver em loop). No celular conectado ao balcão, áudios e músicas são baixados automaticamente via rede local e reproduzidos normalmente.
   - **Legendas**: editáveis a qualquer momento (`editar_descricao_dialog.dart`), salvas em `Loja.descricoesAnexos`.
   - Remover foto/anexo pelo "X" pede confirmação ("Tem certeza de que deseja retirar esta imagem?").
   - Recortar foto: `AjustarImagemDialog` (zoom, +/−/reset, salva PNG).
6. **Arquivos de Áudio** e **Sons e Alertas do Sistema** (abaixo): 9 efeitos nativos, teste imediato, e escolha por evento: *Novo Pedido Recebido*, *Tempo Limite / Alerta de Pedido*, *Bip de Leitura na Venda*. Cada evento aceita Bip Padrão, Silencioso ou qualquer áudio anexado.

> Containers de **Delivery** (`delivery_container.dart`) e **Dados Bancários** (`dados_bancarios_container.dart`) existem como arquivos, mas estão **desacoplados** desta versão. (a confirmar se ainda são usados em alguma tela)

### 6.2 Aba "Ajustes do Perfil"
- **Sincronização em Rede** (abre 4.1) e, no Windows com o servidor ativo, controle direto do **Link Público (Cloudflare)** (`TunelCloudflareCard`) com o botão **Catálogo Web**. Depois:
1. **Modo de Visualização e Layout do PDV** 📄 `pdv/views/widgets/seletor_layouts_desktop_widget.dart`
   - **Desktop**: alterna entre **Layout Desktop PDV Expandido** (barra lateral + colunas duplas) e **Layout Compacto Padrão**. É preferência da máquina, sempre disponível, sem exigir ser dono.
   - **Celular**: ocultado no celular em modo compacto sem teclado físico conectado; se houver teclado físico ou no desktop, o container fica visível.
   - Não mexe na tela cheia (F11).
2. **Comandos** (atalhos de teclado)
   - Duas colunas lado a lado: **F1–F6** e **F7–F12**. No celular, 1 coluna.
   - Todas as teclas nascem **Desativadas**; o usuário escolhe. Salvo em `Loja.atalhosTeclado`.
   - **F11 é fixa** ("Tela Cheia (Padrão do Sistema)", com selo "Fixo"). **Esc** é fixa no topo ("Voltar / Fechar Janelas").
   - **Quando aparece**: some no **modo compacto em celular** (Android/iOS sem teclado físico). Aparece no Windows, mesmo em modo compacto, e quando um teclado físico é detectado.
3. **Baixa de Estoque ao Vender** (`pdv/views/widgets/ajustes_loja/bloco_baixa_estoque_venda_widget.dart`): posicionado acima de **Tempo de Conclusão dos Pedidos**, com título centralizado e interruptor (`ThemedSwitch`) para ligar ou desligar a exibição automática de `BaixaEstoqueDialog` ao finalizar uma venda (salvo em `Loja.perguntarBaixaEstoqueAoVender`, padrão `true`). Lojas que deixarem desligado não precisam confirmar baixa item a item a cada venda.
4. **Tempo de Conclusão dos Pedidos** e **Sons e Alertas do Sistema**: ver 6.1 (itens 4 e 6, quando exibidos aqui).
5. **Financeiro do Perfil**: botão **Resetar Transações** (confirmação em vermelho). Apaga vendas, turnos de caixa e pagamentos a trabalhadores; **mantém** produtos, clientes, membros e o saldo físico de estoque. Só Dono, Sócio ou quem tiver a permissão `resetarTransacoes`.
6. **Somente leitura**: quem não é Dono/Sócio vê um **banner com cadeado** e os seletores ficam esmaecidos (opacidade 0,65) e bloqueados.

### 6.3 Aba "Loja / Catálogo"
📄 partes: `categoria_loja_container.dart`, `grupo_componentes_loja_container.dart` (e `grupo_componentes_container.dart`, a confirmar qual está em uso), `produto_loja_row.dart`, `componente_loja_row.dart`, `item_loja_card.dart`, `estoque_container.dart`
- **Categorias** e **Grupos de Componentes**: lista vertical com barras padronizadas (foto/ícone 32×32 à esquerda com resolução de imagem local, nome com `TextoRolante` alinhado à esquerda com espaço priorizado, pílula de preço `R$`, interruptor compacto 28×16, chevron e menu de 3 opções).
- **Barras filhas (Itens/Produtos)** (`ProdutoLojaRow`): seguem a mesma identidade e proporção da barra pai (foto 32×32 do item, nome com `TextoRolante`, pílula arredondada de preço `R$`, switch de ativo/inativo, expansão e menu de 3 pontos com "Editar Item" e "Excluir Produto").
- **Janela "Editar Item / Novo Item"** (`NovoItemDialog`): campos de seleção ("Categorias do item" e "Grupos de componentes"), resumo da descrição e cálculos de custo/margem usam `TextoRolante` para leitura integral; botões de criação rápida possuem apenas um sinal `+` e lista de seleção múltipla com `TextoRolante` impedindo quebra de linha. Inclui interruptores para **Disponível no catálogo (Ativo)**, **Destaque na loja** (exibe o item na aba **Destaques** do Catálogo Web, Balcão e Chat), **Ocultar da procura e feeds** (oculta o item em Busca e Mapa, Feed Comércio, Vitrine Pública e Chat) e **Agendamento automático (ligar/desligar)** por dias da semana/calendário e horários (`DialogAgendamentoFuncionamento`). Itens desligados permanecem visíveis no catálogo público marcados como **Indisponível**. Itens avulsos sem categoria vinculada não são exibidos nos catálogos públicos/buscas.
- **Reordenar**: segurar **1 segundo** em um card/barra e arrastar; ele flutua, abre espaço e encaixa ao soltar (ordem salva na hora). Só quem tem `possoEditarAbaLoja`.
- **Altura das listas**: no desktop, até ~7–8 barras antes de rolar (altura máx. 440); no celular, 180.
- **Card de produto** (`ItemLojaCard`): foto, badge de saldo (`Est: X`, com kg/L automáticos) ou **"Esgotado"** em vermelho.
- **Estoque**: tocar num item abre a **Ficha Kardex** (preço de venda e custo, estoque mínimo, código de barras, saldo e histórico cronológico).
- Botões típicos: Novo Item, Nova Categoria, Novo Grupo (rótulo curto "Novo Grupo" em telas estreitas).

### 6.4 Aba "Gestão de Pedidos"
📄 `pdv/views/widgets/gestao_loja_container.dart`
- Botões de ação no topo (somem no desktop expandido): **Nova Venda, Clientes, Mensagens, Impressora, Relatórios, Caixa, Financeiro, Status da Loja**. O botão "Mensagens" exibe um ponto de atenção vermelho quando há mensagens não lidas para a loja. Tocar em "Mensagens" abre a interface de mensageria da loja. Em tela < 520 px ficam em 2×2.
- **Abas de pedidos**: **Novos, Aceitos, Concluídos, Cancelados** (alternáveis por toque ou arrastando horizontalmente dentro do container com transição suave). Lista com ~380 px de altura no desktop. Todas as abas exibem os pedidos em ordem decrescente (**mais recentes primeiro no topo**, ordenados por data/hora e número) e contam com **campo de busca** (por `#0001` ou número simples, cliente, produto/item, comanda, forma de pagamento ou data humana `dd/mm` / `dd/mm/aaaa`).
- **Sincronização em tempo real na rede local**: qualquer mudança de status (aceitar, concluir, cancelar ou adicionar observação) feita no celular ou balcão reflete imediatamente em todos os aparelhos conectados sem recarregar a tela; a comparação de pedidos na interface detecta alterações profundas de status e valores.
- **Novos**: exibe estritamente os pedidos com status `novo` **gerados na data de hoje** (com expurgo profilático e cancelamento silencioso de pedidos zumbis pendentes de dias anteriores ao abrir a loja). Tocar num pedido abre a comanda com **Recusar / Imprimir / Aceitar** e o botão de **Editar itens / observação** (`EditarItensObservacaoPedidoDialog`), permitindo alterar itens (por categoria com variantes/acompanhamentos ou por busca rápida), quantidades, observação individual por item (exibida abaixo do item na comanda) e observação final da comanda (inclusive programados do dia) sem cancelar nem interromper a fila. Na conversão de `PedidoProgramado` para `PedidoLoja`, a observação do agendamento é vinculada ao item (abaixo do item), nunca ao final da comanda. A ação de **Recusar** cancela soberanamente o pedido (`StatusPedido.cancelado`) com motivo registrado e difusão em rede local, garantindo que o pedido não seja cobrado no saldo devedor do cliente e não renasça na aba de novos pedidos. Pedidos programados do dia entram aqui sozinhos pelo nó balcão com ID determinístico, blindados contra regeneração duplicada no mesmo dia e protegidos contra ressuscitação de pedidos zumbis ao reconectar aparelhos móveis à rede local.
- **Ao entrar no app**: se houver pedidos Novos, toca o alerta sonoro e abre a comanda do primeiro; **Aceitar/Recusar** passa para o próximo; o **X** interrompe a fila sem perder nada.
- **Aceitos**: tocar abre `PedidoAceitoDialog`, com botão de **impressora** (reimprime a comanda sem concluir), **Cancelar Pedido** e **Concluir**.
- **Concluídos**: por padrão (campo de busca vazio) exibe **apenas os pedidos concluídos na data de hoje**, mantendo a tela leve ao virar o dia. Todos os pedidos anteriores permanecem preservados no SQLite e considerados nas fichas de dívida/fiado dos clientes, e reaparecem nesta aba normalmente sempre que o usuário digitar no campo de busca (por cliente, número, item, comanda, forma de pagamento ou data).
- **Cancelados**: tocar abre `PedidoCanceladoDetalhesDialog` (quem cancelou, quando, motivo, se houve estorno).
- **Mesas** (só perfil Restaurante): container retrátil **"Mesas"** entre os botões e o painel de pedidos (ver 7.8).
- Avisos de pedidos programados do dia também abrem aqui ao entrar (`PedidosProgramadosDialog`).

---

## 7. Janelas de trabalho do PDV

Todas abrem centralizadas, aceitam **F11** e, no desktop expandido, ficam em **duas colunas** (~1050 px).

### 7.1 Nova Venda
📄 `nova_venda_dialog.dart` · subwidgets modulares: `widgets/nova_venda/nova_venda_controller.dart`, `widgets/nova_venda/cliente_seletor_nova_venda_widget.dart`, `widgets/nova_venda/campos_cliente_comanda_checkbox_widget.dart`, `widgets/nova_venda/bloco_produtos_nova_venda_widget.dart`, `widgets/nova_venda/comanda_resumo_nova_venda_widget.dart`, `widgets/nova_venda/pagamento_nova_venda_widget.dart`, `widgets/nova_venda/botao_hover_forma.dart`
- **Layout Adaptativo e Responsivo (Desktop Sem Rolagem)**: no modo desktop/notebook, distribui dinamicamente os containers em 2 colunas simétricas:
  - **Coluna da Esquerda**: Nome do Cliente, Produto Solicitado, Frete / Desconto / Acréscimo.
  - **Coluna da Direita**: Comanda totalmente visível por padrão (sem corte inferior prematuro e com altura ampliada até 520 px), com o container de **Formas de Pagamento** posicionado diretamente abaixo da comanda e o botão **Concluir Venda** na base, permitindo finalizar a venda inteira diretamente por cliques sem necessidade de rolagem vertical prévia da tela. Em telas < 780 px, o layout se reorganiza fluidamente em coluna única.
- **Estado inicial limpo e busca instantânea.** Campo de busca em branco com foco → mostra **só as categorias**. Produtos soltos aparecem imediatamente a cada tecla digitada ou bipada (busca insensível a acentuação).
- **Nome do Cliente**: com foco e vazio, lista os clientes com virtualização (`ListView.builder`); filtra instantaneamente a cada tecla digitada ignorando acentos (nome, rua, número, CPF/CNPJ, telefone, e-mail, redes, descrição).
  - **Exibição completa na barra do cliente (Endereço + Telefone + Dívida)**: na lista de sugestões e no card de cliente selecionado, a barra exibe simultaneamente o **Endereço completo** (rua + número) e o **Telefone** (`Rua X, 123 • (11) 99999-0000`), além de um selo vermelho (`Deve R$ XX,XX` em `theme.dangerColor`) caso o cliente possua saldo em aberto de vendas À Prazo. Checkboxes em `CamposClienteComandaCheckboxWidget` permitem marcar/desmarcar em tempo real quais dados do cliente aparecem na comanda antes de concluir.
- **Leitor de código de barras**: digitar/bipar o código exato + Enter adiciona ao carrinho e limpa o campo.
- **Variantes**: ao escolher produto com variantes, abre seletor (Padrão + variantes com preço).
- **Frete, Desconto, Acréscimo**: aceitam R$ ou `%` (ex.: `10%`). Ao tocar, o valor inteiro fica selecionado. Em telas estreitas, quebra em linhas separadas para evitar qualquer estouro visual. Ao selecionar um cliente com taxa de frete cadastrada, o valor do frete é preenchido automaticamente na comanda.
- **Pagamento**: Dinheiro, Pix, Débito, Crédito, Voucher, À Prazo; pode combinar várias formas. Troco = excesso real sobre o total. Os botões de forma de pagamento (`BotaoHoverForma`) são navegáveis por `Tab` e selecionáveis por `Enter`/`Espaço` com destaque visual de foco.
- **Navegação Inteligente por Teclado (`Tab` / `Enter` / `Ctrl+Enter` / `Esc`)**: todo o fluxo do pedido segue ordem lógica de `FocusTraversalGroup` (`OrderedTraversalPolicy`). Pressionar `Enter` no campo de cliente seleciona o primeiro cliente sugerido (se houver busca) e avança automaticamente para a busca de produtos; `Enter` com busca de produtos vazia, ou nos campos de observação do item, frete, desconto, acréscimo e valor pago, avança o foco automaticamente para o próximo campo. `Ctrl+Enter` conclui a venda de qualquer campo; `Esc` fecha primeiro dropdowns abertos e depois o diálogo.
- **Baixa de Estoque Configurável**: ao finalizar, exibe `BaixaEstoqueDialog` somente se `Loja.perguntarBaixaEstoqueAoVender` estiver ligado (padrão `true`).
- **Rascunho**: se a janela for fechada sem querer (Esc, voltar, clique fora), tudo é guardado e volta ao reabrir. Botão **lixeira** "Limpar campos da venda". Venda concluída limpa o rascunho.
- Cada item mostra saldo (`Est: X un`) ou "Esgotado".
- Cadastro rápido de produto aqui com estoque inicial gera o movimento de estoque automaticamente.
- Ao concluir: **VendaConcluidaDialog** (cupom). Ao clicar em **Imprimir** ou **Concluído** (ou na impressão automática ao concluir), abre uma janela opcional (`DialogComentarioComanda`) exibindo acima do campo de texto a prévia da comanda (`ComandaPedido`) atualizada em tempo real conforme o comentário final (`pedido.comentario`) é digitado; ao clicar em **Sem comentário** ou **Confirmar**, o pedido é concluído imediatamente (imprimindo antes se acionado por **Imprimir**/impressão automática), enquanto **Voltar** retorna para a janela "Venda concluída". Protegido: sair pede para salvar ou descartar; tem **Voltar** e **"Voltar para edição"**.

### 7.2 Modo Balcão (frente de caixa)
📄 `modo_balcao_widget.dart` · submódulos modulares em `pdv/views/widgets/modo_balcao/` (`barra_superior_balcao_widget.dart`, `campo_bipador_balcao_widget.dart`, `catalogo_balcao_widget.dart`, `visor_ultimo_produto_widget.dart`, `cliente_ajustes_balcao_widget.dart`, `comanda_balcao_widget.dart`, `dialogo_variante_balcao.dart`, `dialogo_componentes_balcao.dart`) · abre pela barra lateral ("Modo Balcão") ou pelo botão equivalente; **Esc** volta.
- **Esquerda (Operador)**: campo de bipador sempre focado; visor do último produto (foto, quantidade, nome, valor); catálogo por categorias com badges de saldo; busca de cliente com painel flutuante (avatar, CPF/CNPJ, telefone, endereço e selo vermelho **`Deve R$ XX,XX`** se houver débito em aberto) e chip do cliente selecionado com selo de dívida e botão de desvincular.
- **Direita (Comanda ampliada)**: cada item com nome completo (categoria e variante), preço, **+ / − / remover**, resumo dos adicionais, observação em itálico (`Obs: ...`) e botões **+ Componentes** e **+ Observação / Editar Obs**.
- Campos **Frete** (acima de **Acrésc:**, preenchido automaticamente ao selecionar cliente com frete cadastrado), **Desconto**, **Acréscimo**; **TOTAL GERAL** gigante; formas de pagamento (Dinheiro, Pix, Débito, Crédito, Voucher, À Prazo) com valor recebido e **troco em verde**.
- **FINALIZAR VENDA (ENTER)**: baixa estoque (item principal e acompanhamentos via `EstoqueBaixaService`) e abre o cupom.
- **À Prazo** exige cliente: sem cliente, abre a busca; finalizar sem cliente é bloqueado. Se o cliente for desmarcado, volta para "Dinheiro".
- Venda avulsa em "Todos" cobra o preço puro do item; o preço da categoria só soma se a categoria estiver selecionada.

### 7.3 Clientes
📄 `clientes_dialog.dart` · submódulos modulares em `pdv/views/widgets/clientes/` (`painel_lista_clientes_widget.dart`, `lista_pesquisa_clientes_widget.dart`, `formulario_cadastro_cliente_widget.dart`, `dialog_acoes_cliente.dart`, `dialog_quitacao_debito_cliente.dart`)
- Lista com **busca insensível a acentuação** e formulário de cadastro; cada barra de cliente exibe nome, **endereço + telefone** e selo vermelho **`Deve R$ XX,XX`** (`theme.dangerColor`) quando o cliente possui débitos em aberto.
- **Nome do Cliente e Endereço**: formatado automaticamente com `PrimeiraLetraMaiusculaFormatter` (a primeira letra de cada palavra digitada é convertida automaticamente em maiúscula em tempo real, permitindo minúsculas intencionais caso o usuário apague e digite em minúsculo).
- Campo **"CNPJ ou CPF"** com máscara automática (até 11 dígitos = CPF, 12 a 14 = CNPJ).
- **Autopreenchimento**: ao completar o documento, busca em contas Nous, lojas e cadastros prévios e preenche nome, telefone, endereço, e-mail, redes e foto.
- Altura da lista de clientes: 490 px no desktop expandido; 200 px no compacto.
- Ao tocar num cliente: valor total já gasto, container **"Frete"** (definição da taxa de entrega padrão do cliente com aplicação automática na comanda de vendas, preservada ao salvar o cadastro, sincronizada também pelo botão **Salvar** principal e atualizada ao trocar/remover cliente), container **"A Prazo"** (quitação de débitos com registro estruturado `PagamentoFiado`), **Histórico de Compras** (carrega todo o histórico do cliente diretamente do SQLite via `PedidosRepositorioLoja.carregarPorCliente` mesclado com os pedidos recentes em memória, sem ficar limitado aos últimos 80 pedidos em RAM; organizado em dois níveis visuais limpos: linha superior com filtros de datas pré-definidas e formas de pagamento — incluindo formas usadas em abatimentos — com botão de limpar, e linha inferior com os campos de data por input `De: DD/MM/AAAA` e `Até: DD/MM/AAAA` com navegação por setas e date picker; seção **Abatimentos Registrados** listando data/hora, pedido, forma e valor de cada pagamento de fiado, com barras clicáveis que abrem a janela **Detalhes do Abatimento** exibindo quem recebeu e o comentário registrado; botão **Exportar Extrato PDF** com Total Já Pago, saldo em aberto e tabela dedicada de abatimentos incluindo operador e comentário), **Programar Pedido** (📄 `programar_pedido_dialog.dart` com `dialogs/dialog_digitar_horario.dart` e `widgets/programar_pedido/calendario_programacao_widget.dart`), **Pedidos Programados** (ver, pausar/ativar, excluir) e quitação.
- **Quitar valor / Quitar tudo**: abre confirmação mostrando cliente, valor, dívida atual e saldo restante, com seleção da forma (Dinheiro, Pix, Cartão, Outro) e campo opcional de comentário (também disponível na quitação individual em `venda_registrada_dialog.dart`). Se for dinheiro e o caixa estiver aberto, registra um **suprimento** no turno.
- **Excluir Cliente**: em vermelho, com confirmação; avisa se houver débito a prazo. O histórico de pedidos é preservado.

### 7.4 Fornecedores
📄 `fornecedores_dialog.dart` — lista e clientes vinculados à esquerda; cadastro à direita. Busca multicampo. Excluir em vermelho com confirmação. Opção "usar cliente como fornecedor" mostra a foto do cliente.

### 7.5 Caixa do Balcão
📄 `caixa_dialog.dart` · `detalhes_turno_caixa_dialog.dart` · subwidgets modulares em `pdv/views/widgets/caixa/` (`painel_abertura_turno.dart`, `painel_turno_aberto.dart`, `painel_historico_turnos.dart`, `bloco_movimentacoes_turno.dart`, `painel_lancamento_movimento.dart`, `painel_fechamento_turno.dart`, `card_operacional_turno.dart`, `card_resumo_financeiro_turno.dart`, `barra_turno_item.dart`, `card_movimento_turno.dart`, `card_venda_turno.dart`)
- **Caixa fechado**: formulário de **abertura** (`PainelAberturaTurno`: fundo de troco, responsável) e lista **"Últimos Turnos Fechados"** (`PainelHistoricoTurnos`).
  - Cada barra tem hover, seta e dica; **clicar** abre `DetalhesTurnoCaixaDialog` (< 760 linhas, decomposto com `CardOperacionalTurno` e `CardResumoFinanceiroTurno`); o botão de **impressora** reimprime o fechamento sem abrir detalhes.
- **Caixa aberto**: **Suprimento** (entrada) e **Sangria** (saída) via `PainelLancamentoMovimento`, ambos com justificativa obrigatória e botões **Confirmar** / **Confirmar e Imprimir** (comprovante com linha de assinatura). Histórico do turno com reimpressão de 2ª via.
- **Fechar caixa** (fechamento cego) via `PainelFechamentoTurno`: informa o contado em Dinheiro, Crédito, Débito, Pix e Outros; o sistema compara e mostra sobra ou falta. Emite comprovante de fechamento (58 ou 80 mm).
- **Detalhes do turno**: quem abriu e quem fechou (foto, nome, CPF), horários, duração, resumo (fundo, vendas por forma incluindo À Prazo, suprimentos, sangrias, esperado × informado, divergência em `dangerColor`), abas de **movimentações** e de **vendas do turno**, observação de fechamento e **Apagar Registro** (confirmação + auditoria).

### 7.6 Relatórios
📄 `relatorios_dialog.dart` · submódulos modulares em `pdv/views/widgets/relatorios/` (`aba_pedidos_relatorios_widget.dart`, `aba_pendencias_relatorios_widget.dart`, `aba_acoes_relatorios_widget.dart`, `dialog_detalhes_acao_relatorio.dart`)
- Carrega pedidos e registros de auditoria sob demanda do SQLite de forma paginada (150 por página, com botão **Carregar vendas mais antigas**, busca textual direta no SQLite e recarga automática ao filtrar por data) mesclados com as atualizações recentes da rede/memória.
- Filtros por data com botões `<` e `>`, calendário e campo de data.
- **Pedidos Programados** (acima de Pendências): agendamentos do dia, com foto do cliente, horário e frequência; clique abre a comanda.
- **Pendências**: pedidos a prazo em aberto **agrupados por cliente** (total devido, último pedido, selo com quantidade). Clique abre a ficha do cliente por cima de Relatórios (ou a comanda se for pedido avulso), retornando exatamente para a janela de **Relatórios** ao fechar.
- **Ações** (auditoria): cada barra abre `_DetalhesAcaoDialog` com data/hora, autor (CPF e e-mail) e descrição, com atalho **"Ver Perfil de [Cliente]"** (mantendo Relatórios aberto abaixo para retorno ao fechar) ou **"Ver Comanda do Pedido #N"** quando ainda existem.

### 7.7 Impressora e Exportação Documental PDF
📄 `impressora_dialog.dart` · submódulos de interface em `pdv/views/widgets/impressora/` (`coluna_configuracao_hardware_widget.dart`, `coluna_automacao_recibo_widget.dart`, `painel_previa_comanda_widget.dart`) · suíte de impressão térmica em `pdv/services/impressao/` (`impressao_utils.dart`, `gerador_bobina_comanda.dart`, `gerador_bobina_caixa.dart`, `gerador_bobina_mesa.dart`, `gerador_bobina_financeiro.dart`, `gerador_escpos_service.dart`, `comunicador_socket_impressora.dart`, `comunicador_windows_spooler.dart` com fachada em `impressao_service.dart`) · suíte modular de relatórios documentais PDF em `pdv/services/relatorios/` (`exportador_pdf_comanda.dart`, `exportador_pdf_financeiro.dart`, `exportador_pdf_dre.dart`, `exportador_pdf_extrato_cliente.dart`, `pdf_formatacao_util.dart` com fachada retrocompatível em `pdv/services/relatorios_pdf_service.dart`)
- Coluna 1: conexão, **largura da bobina (58 / 80 mm)**, **Tipografia da Comanda** (lista de 11 fontes com prévia), **Calibração Bilateral** (margem esquerda padrão 5 mm e direita padrão 3 mm, passos de 0,5 mm).
- Coluna 2: dados da loja/cliente no recibo, automações (**impressão automática ao concluir venda**), rodapé, **testar** e **salvar**.
- **Impressão em Bobina Contínua Sem Cortes e Fiel ao Container da Comanda**: os geradores de bobina realizam o layout com altura ilimitada (`double.infinity`) e extraem a dimensão vertical exata resolvida pelo documento (`ImpressaoUtils.formatoResolvidoDoDocumento`) antes de enviar ao spooler do Windows (`Printing.directPrintPdf`), garantindo que comandas longas com múltiplos marmitex, acompanhamentos, observações, endereço e rodapé sejam impressas integralmente do início ao fim sem truncamento e sem textos extras como `Ref:`. Além disso, a calibração física da impressora da estação (fonte, recuo esquerdo/direito, largura de bobina e impressora selecionada) é herdada automaticamente entre as lojas locais do mesmo terminal.
- **Prévia viva** da comanda dentro da calibração, com um dos 16 perfis históricos (sorteado), e botão de impressora para imprimir o exemplo respeitando a largura configurada (58 / 80 mm). Nas opções **Dados do Cliente na Comanda** (`OpcoesComandaWidget`), é possível marcar **Saldo devedor** (`'divida'`) para imprimir na comanda o valor em aberto do cliente no prazo (`PedidoLoja.calcularDividaCliente`, incluindo o pedido atual caso seja À Prazo em aberto) sempre que for maior que zero.

### 7.8 Mesas e Comandas (Restaurante)
📄 pasta `pdv/views/widgets/mesas/` — `mesas_container.dart`, `criar_mesa_dialog.dart`, `comanda_mesa_dialog.dart`, `adicionar_item_mesa_dialog.dart`, `configuracao_item_mesa_widget.dart`, `fechar_conta_mesa_dialog.dart`, `cadastro_cliente_rapido_mesa_dialog.dart`, `transferir_mesa_dialog.dart`
- Cada mesa tem status (**livre/ocupada**), número, descrição/capacidade, cliente e atendente.
- Lançar item: seleção visual desacoplada em `ConfiguracaoItemMesaWidget` (variantes, complementos, quantidades e observações); remover item gera auditoria. **Imprimir conferência** (pré-fechamento).
- **Transferir / Unir** comandas.
- **Fechar conta**: pagamento único ou **dividido** em várias formas (Dinheiro, Pix, Cartão de Crédito/Débito, Voucher, À Prazo) com saldo restante; botão de **10% de atendimento**; desconto. Se faltar quitar ou sobrar pagamento, **bloqueia**. Forma "À Prazo" exige cliente; se não existir, abre `CadastroClienteRapidoMesaDialog` desacoplado (nome obrigatório, endereço, telefone).
- Cabeçalho "Mesas" com `TextoRolante`, sem colidir com **+ Nova Mesa**.

### 7.9 Financeiro
📄 `pdv/views/financeiro_view.dart` · widgets em `pdv/views/widgets/financeiro/`: `barra_acoes_financeiro_widget.dart`, `seletor_periodo_financeiro_widget.dart`, `bloco_resumo_operacional_widget.dart`, `bloco_entradas_financeiro_widget.dart`, `bloco_balanco_financeiro_widget.dart`, `bloco_compras_financeiro_widget.dart`, `bloco_vendas_financeiro_widget.dart`, `bloco_funcionarios_financeiro_widget.dart`, `item_linha_financeira.dart`, `dialog_novo_gasto_fixo.dart`
- Ordem dos containers: **Resumo Operacional do Dia/Contexto** (primeiro, logo abaixo do filtro de período, com Faturamento, Ticket Médio, Saldo do Caixa, checkbox opcional **"Desconsiderar quitações de dívidas"** que remove recebimentos de fiado do Faturamento, das Entradas por forma e do Balanço orçamentário, Gastos Declarados do Dia, Saldo Operacional e o indicador unificado **Total Devido (A Pagar)** que agrupa todas as pendências a prazo da loja: compras de estoque a prazo, diárias pendentes e despesas operacionais a prazo) → período e balanço → **Compras do Período** (com subcontainer **"Gastos do dia"** dividido em Gastos Avulsos do Dia e **Gastos Fixos Recorrentes** com suporte a periodicidade diária, semanal, mensal, dias alternados e dias da semana fixos, com indicação de forma de pagamento e status de quitação) → **Vendas do Período** (busca, filtros por forma de pagamento incluindo Voucher e À Prazo, lista de vendas) → **Pagamento de Funcionários** (utiliza o componente padronizado `BarraTrabalhadorWidget`, exibindo nome soberano, CPF mascarado, valor da diária, forma de pagamento, status de pendência/quitação a prazo, botão de chat direto e botão para abrir histórico financeiro do trabalhador).
- **Período**: Hoje, Semana, Mês, Tudo, ou **De / Até** (um dia só, ou intervalo com máscara brasileira DD/MM/AAAA corrigida). Botões `<` `>` e calendário. Digitar uma data desmarca o botão ativo; botão `x` limpa. A cada troca de período/data, consulta **todas as vendas, movimentos de estoque e pagamentos de funcionários do intervalo diretamente no SQLite** (carregamento em lotes no modo Tudo para manter a UI responsiva) mesclados com a memória em tempo real.
- **Entradas por forma de pagamento**: inclui **À Prazo** e **Voucher** com valores reais e discriminados.
- **Sugestão de divisão igualitária** entre trabalhadores. Botão **Registrar Pagamento** (`registrar_pagamento_dialog.dart`, com foto de cada trabalhador e forma de pagamento incluindo À Prazo) registra a ação com a diferença para a sugestão.
- Botões: **Imprimir** (térmica), **DRE Simples** (popup com receita, CMV, lucro bruto, pagamentos, resultado líquido; **Exportar DRE em PDF**), **Exportar PDF** e **Exportar CSV** (`exportador_csv_financeiro.dart`, planilha UTF-8 com BOM, separador `;` e vírgula decimal para Excel/LibreOffice/contadores).
- Desktop expandido: duas colunas.

### 7.10 Status da Loja
📄 `pdv/views/status_loja_view.dart` · `pdv/views/widgets/status_loja/bloco_trabalhadores_status_widget.dart`
- Topo (acima do status): **Resumo Operacional do Dia** com Faturamento do Dia, Vendas Hoje, Ticket Médio e Situação do Caixa (Aberto/Fechado + saldo físico).
- **Interruptor Aberta/Fechada** (sincronizado em todos os aparelhos).
- **Lista de Trabalhadores**: exibe a barra tradicional com foto por CPF, nome soberano (respeitando hierarquia Nome Completo $\rightarrow$ Apelido $\rightarrow$ @Usuário Nous), hover, cargo, CPF mascarado com botão de olho para o usuário logado, status **online/offline** e a grade de dispositivos conectados em tempo real com ícones (computador balcão, smartphones, nomes e IPs individuais). Acrescenta os novos botões de ação: **Mensagem Direta** (chat da loja via Conta Nous), **Identidade do Usuário** (`FichaUsuarioDialog`) e **Horários e Escala de Trabalho** (gaveta retrátil com registro de ponto e escala semanal).
- Desktop expandido: duas colunas.

### 7.11 Programar Pedido
📄 `programar_pedido_dialog.dart` · `pedidos_programados_dialog.dart` · `widgets/clientes/pedidos_programados_cliente_widget.dart` · `widgets/relatorios/pedidos_programados_relatorio_widget.dart`
- Acesso: ficha do cliente, relatórios e aviso de agendados do dia. Suporta **criação e edição completa** de programações existentes (`pedidoExistente`), além de campos de **Desconto (R$)**, **Frete (R$)** (pré-preenchido com `fretePadrao` do cliente quando houver) e **Acréscimo (R$)** repassados à comanda gerada.
- Itens: **avulso** (preço base) ou **por categoria** (soma preço da categoria e mostra grupos de adicionais com `+`/`−`); variantes **nascem Desativadas** (opção "Desativado" pode ser religada); observações copiadas automaticamente para o `comentario` da comanda gerada.
- Dois modos: **Contrato / Dias da Semana** (Seg a Dom, com atalhos Dias Úteis, Fim de Semana, Todos os Dias) e **Calendário Visual** mensal com várias datas.
- **Horário**: digitável (`HH:mm`), rodinha do mouse (±1 min), botões `−1m`/`+1m`, e janela **"Digite o Horário"** (atalhos ±5/±10 min, Salvar/Enter). Nos cards de listagem, o badge exibe o horário (`[12:00]`) ao lado de `descricaoFrequenciaCurta` (`Seg a Sex`) sem repetição redundante.
- Entra sozinho em **Novos** no dia certo (com número sequencial real `#00XX`, resolução garantida de telefone/endereço do cliente e transmissão imediata na rede local), sem duplicar e sem ressuscitar ao pausar ou excluir.

### 7.12 Item e Estoque
- **Novo/Editar Item** 📄 `novo_item_dialog.dart` (submódulos modulares em `pdv/views/widgets/novo_item/`: `seletor_midia_item_widget.dart`, `campos_basicos_item_widget.dart`, `seletor_taxonomia_item_widget.dart`, `gestao_variantes_item_widget.dart`, `gestao_estoque_custo_widget.dart`) — ordem dos campos: Foto → Nome → Descrição (minimizada) → Tipo (Produto/Serviço) → Preço de Venda → Categorias e Grupos → Variantes → Código de Barras → Unidades (`un`, `g`, `ml`) → Consumo por Venda → **Estoque e Preço de Custo** (saldo, ajuste/inicial, mínimo, **Lançar Movimento Detalhado**, custo unitário da última compra, margem estimada) → Delivery. Largura: ~740 px (2 colunas) no expandido, ~380 px (1 coluna) no compacto.
- **Movimento de Estoque** 📄 `movimento_estoque_dialog.dart` — tipo (Entrada etc.), quantidade e **custo total da compra** (o custo unitário se calcula sozinho, e vice-versa). Seção rápida permite mudar preço de venda, código de barras e **unidade de medida**.
- **Baixa de Estoque e Estornos Unificados** 📄 `lib/src/features/pdv/services/estoque_baixa_service.dart` — serviço soberano para cálculo de saídas por vendas e entradas por estornos, ponderando rigorosamente o `consumoPorVenda` do item base e de todos os acompanhamentos selecionados em pedidos de balcão e comandas de mesas.
- **Gestão Modular de Mesas e Salão** 📄 `lib/src/features/pdv/views/widgets/mesas/gerenciador_mesas_loja.dart` — controlador desacoplado responsável por comandas de mesa (`comanda_mesa_dialog.dart`), transferências e unificações de mesas (`transferir_mesa_dialog.dart`), edição/cadastro (`criar_mesa_dialog.dart`) e fechamento de conta (`fechar_conta_mesa_dialog.dart` + `painel_troco_mesa_widget.dart`, com valor recebido/troco em Dinheiro, trava de desconto acima do bruto, respeito a `perguntarBaixaEstoqueAoVender`/`BaixaEstoqueDialog`, abertura de `VendaConcluidaDialog` e carimbo LWW `atualizadaEm` via `RelogioRedeService` + enfileiramento automático na `Outbox` quando offline).
- **Cancelar Pedido** 📄 `cancelar_pedido_dialog.dart` — motivo obrigatório e opção de devolver ao estoque com estorno recalculado via `EstoqueBaixaService`.
- Outras janelas de apoio: `nova_categoria_dialog.dart`, `novo_grupo_componentes_dialog.dart`, `opcoes_imagem_dialog.dart` ("Procurar nova imagem", "Retirar imagem", "Cancelar"; se o campo está vazio, abre direto o seletor de arquivos), `venda_registrada_dialog.dart` (comanda de venda já feita, com **Quitar Pagamento à Prazo**, exibição dos **Abatimentos registrados** com recebedor e comentário, modularizado com `barra_venda_widget.dart`, `bloco_acoes_venda_widget.dart`, `bloco_resumo_venda_widget.dart`, `bloco_itens_venda_widget.dart`, `bloco_comentario_venda_widget.dart`), `comanda_pedido.dart`, `comanda_pedido_dialog.dart`.

### 7.13 Mensageria e Chat
📄 `chat/views/mensageria_view.dart` · serviços `chat/services/chat_service.dart`, `chat/services/chat_autoatendimento_service.dart`, `chat/services/sincronizador_chat_balcao.dart`, `chat/services/comunidade_chat_service.dart` · modelos em `chat/models/` (`mensagem_chat.dart`, `conversa_chat.dart`)
- **Interface estilo WhatsApp adaptável**: lista de conversas à esquerda e conversa ativa à direita no desktop (≥ 720 px); lista ou conversa em tela cheia com botão voltar no celular.
  - **Gravação de áudio (hold/release + trava ↑):** segurar o botão de microfone inicia a gravação com animação pulsante e cronômetro; soltar envia, arrastar para a esquerda cancela e arrastar para cima trava a gravação com cadeado (`BarraEnvioMensagemWidget`).
  - **Arrastar para responder (`Swipe-to-Reply`) e cabeçalho contextual:** arrastar qualquer bolha para a esquerda seleciona para resposta (com bloco de citação na bolha e preview acima do campo de texto); segurar uma mensagem ativa a barra contextual no cabeçalho (`CabecalhoConversaAtivaWidget`) com **Responder**, **Editar** (autor), **Copiar**, **Encaminhar** e **Excluir**.
  - **Solicitações ocultas quando vazias & Apagar chat:** o container *"Solicitações de Mensagens"* só aparece quando há ao menos uma solicitação (lida ou não lida); segurar um chat na lista exibe também **"Apagar conversa"** com confirmação em `AlertDialog`.
  - **Story unificado:** o botão de adicionar Story na barra da Mensageria e no Feed de Descoberta abre diretamente `CameraCriacaoView` -> `EditorStoryView` (com modos separados **`STORY`** e **`PUBLICAÇÃO`**, prévia inline de vídeo via `PlayerVideoNousWidget`, pinça/arraste/rotação na proporção 9:16 em `StoryMidiaTransformavelWidget`, lixeira ao arrastar textos e troca de cor de fundo), e o visualizador (`DialogVisualizarStory`) suporta pausa imediata ao tocar, transição entre usuários, abertura no primeiro não visto, anel colorido/cinza por status e curtida direta. O modal **"Compartilhar"** (`DialogEnviarPublicacaoChat`) segue o padrão estilo Instagram com lista de contatos/grupos acima e ações circulares abaixo (**Seu Story**, **Feed**, **Transmissão** e **Copiar**).
- **Cabeçalho da Conversa Ativa Padrão WhatsApp**: tanto em celular/compacto quanto no desktop, o topo do chat alinha estritamente as informações do contato à esquerda (avatar circular com foto ou iniciais, nome completo do contato em negrito com `TextoRolante` e subtítulo com status de presença online/ausente/fechada ou `@username`, com toque em splash que abre os detalhes da conversa) e posiciona os botões de ação à direita (`IconButton` de chamada de vídeo, chamada de áudio e lupa `Icons.search_rounded` para pesquisar palavras-chave no histórico da conversa).
- **Chamadas de Voz e Vídeo WebRTC LAN P2P**: chamadas diretas pela rede local sem internet. Permite iniciar por voz e ativar a câmera dinamicamente no meio da chamada (`alternarCamera`). O espelhamento de vídeo é inteligente e seletivo: apenas a câmera frontal (selfie) é espelhada localmente (`mirror: true`), mantendo a câmera traseira na orientação real e a câmera do interlocutor remoto sempre fiel e desespelhada.
- **Botão de Voltar no Desktop quando chat aberto**: ao navegar para Mensagens pela barra flutuante universal no desktop e selecionar uma conversa (momento em que a barra universal é desabilitada), o `CustomAppBar` exibe automaticamente o botão de voltar no canto superior esquerdo para desmarcar a conversa atual e voltar à lista, impedindo que o usuário fique preso na tela.
- **Ordem Natural, Separadores de Dia e Rolagem Automática com Botão Flutuante**: mensagens em ordem cronológica direta (antigas no topo, recentes embaixo), com badges separadores de dia centralizados ("Hoje", "Ontem", "Anteontem" ou `dd/MM/yyyy`) entre dias diferentes, rolando suavemente até o final ao abrir o chat ou receber novas mensagens. Ao subir o histórico do chat, surge no canto inferior direito um botão flutuante (`Icons.keyboard_arrow_down_rounded`) que desce instantaneamente até a última mensagem.
- **Título da Conversa Interativo e Identidade Soberana**: conversas 1-on-1 exibem com destaque o nome real e avatar do interlocutor (com `@username` visível e filtragem soberana que nunca exibe o próprio nome do usuário logado); grupos mantêm o nome do grupo e tópicos comunitários o nome da sala; renomear a conversa fica disponível nos detalhes do contato e ao segurar a conversa na lista.
- **Barra de Conversa na Lista (`ItemConversaTile`)**: nomes e prévias de mensagem utilizam `TextoRolante` quando excedem a largura disponível e exibem os traços de status (`pendente`, `enviada`, `entregue`, `lida`) antes do texto quando a última mensagem foi enviada pelo próprio usuário.
- **Arquitetura Modular da Mensageria e Recarga Cirúrgica de Histórico**: organizada em camadas desacopladas (`MensageriaController`, `ListaConversasWidget`, `PainelConversaAtivaWidget`, `BalaoMensagemWidget`, `ItemConversaTile`, `ResolvedorFotoChat`, `SincronizadorChatBalcao`, `ComunidadeChatService`), garantindo renderização instantânea em O(1) com cache inteligente e autocura no SQLite. Mensagens da conversa aberta são atualizadas cirurgicamente em sub-5ms (`recarregarMensagensConversaAtiva`) sem acionar loops de rebuild geral de contatos.
- **Confirmação de Leitura em Check Duplo Azul**: mensagens lidas pelo destinatário exibem check duplo no azul oficial WhatsApp (`#34B7F1`).
- **Ações Contextuais de Mensagem (Toque Duplo / Clique / Toque Longo)**:
  - **Toque Duplo Rápido**: tocar duas vezes rapidamente em qualquer mensagem copia seu conteúdo imediatamente para a área de transferência.
  - **Favoritar / Desfavoritar**: marca a mensagem com estrela (`favorita: true`), consultável na lista de Mensagens Favoritadas da conversa.
  - **Copiar**: copia o texto da mensagem para a área de transferência.
  - **Encaminhar**: abre diálogo de seleção de outra conversa da lista (com prévia de miniatura) para envio imediato.
  - **Editar**: disponível para o autor da mensagem; exibe selo `(editada)` na bolha, com histórico completo de versões anteriores acessível ao tocar no selo.
  - **Excluir para todos**: disponível para o autor e **somente nos primeiros 60 segundos** após o envio.
- **Barra de Envio com Câmera, Menu de Anexos (Ícones Brancos Temáticos) e Autoatendimento ("Fazer Pedido")**:
  - **Ícone de Câmera**: captura e envio instantâneo de fotos físicas direto pelo visualizador/câmera.
  - **Botão de Anexo (`+` / clipe, `DialogMenuAnexosChat`)**: painel estilo WhatsApp com ícones brancos temáticos (`theme.textColor`):
    - **Fazer Pedido (`DialogFazerPedidoChat` + `ModalPersonalizarItemAutoatendimento`)**: visível em conversas com loja; importa o catálogo completo da loja e permite interagir com categorias, barra de pesquisa de itens, variantes, acompanhamentos (`GrupoComponentesLoja` com contadores `+`/`-`), observações, forma de pagamento e acesso à ficha do cliente (`DialogEditarFichaClienteLoja`). Se criado pelo atendente, entra no chat como proposta no nome do cliente (`AGUARDANDO SUA APROVAÇÃO`), aguardando a aprovação do cliente para entrar na aba **"Novos"**; se criado pelo próprio cliente, cai direto em **"Novos"** com alerta sonoro.
    - **Galeria**: seleção de imagens nativa com retorno direto ao chat ao fechar.
    - **Documento**: envio de PDFs e arquivos gerais com ícone do tipo e tamanho formatado.
    - **Contato**: compartilhamento de contatos Nous cadastrados.
    - **Comanda de Pedido**: visível no menu do clipe apenas para funcionários da loja entre si ou da loja para algum funcionário dela (`_podeExibirComandaNoClipe`). Envia card interativo (`CardMensagemComanda`) com título **"Comanda"** centralizado no topo, renderizando a comanda oficial idêntica à impressa pela loja (`ComandaPedido`), englobada no balão da mensagem com remetente no topo esquerdo e horário + ticks de confirmação visual (`enviada`, `entregue`, `lida`) no canto inferior direito, status na parte inferior com `TextoRolante` e, quando for proposta enviada pela loja ao cliente, botões para **"Aprovar Pedido"**, **"Adicionar Observação"** e **"Recusar Pedido"**.
    - **Localização, Enquete, PIX e Evento**: atalhos com aviso de "Funcionalidade em construção".
- **Compartilhamento de Comanda direto do PDV** (`ComandaPedidoDialog` e `VendaRegistradaDialog` / `BlocoAcoesVendaWidget`): no pedido em andamento, o botão "Chat" permite enviar a comanda interativa com 1 clique para o cliente ou equipe da loja; na janela **Venda Registrada**, o botão **Compartilhar** renderiza o pedido registrado em imagem PNG (`ComandaImagemService`) e abre a mesma lista de contatos/grupos do chat social (`DialogEnviarPublicacaoChat`) para envio como imagem, enquanto **Exportar como PDF** salva o arquivo e aciona o compartilhamento nativo no celular (`PdfFormatacaoUtil.salvarArquivoPdf`).
- **Título da Conversa no Início do Chat (`BannerTituloConversaWidget`)**: exibido sempre no início do histórico do chat, perfeitamente incorporado ao próprio fundo sem bordas ou containers, centralizado com letras maiores (`fontSize: 18`) e respiro superior generoso. Tem por padrão o nome **"Nova Conversa"** e permite renomear a conversa com um simples toque direto no próprio título.
- **Painel limpo por padrão**: ao abrir a tela de Mensagens, nenhuma conversa é auto-selecionada; o painel direito exibe o espaço limpo e receptivo convidando o usuário a escolher ou iniciar um chat.
- **Nuvem de Pensamento (24h) na Barra de Stories da Mensageria (`BarraStoriesMensageriaWidget` + `DialogNotaPensamento`):** Acima da miniatura de perfil do usuário (e de contatos com nota ativa), exibe uma pequena nuvem estilo balão de pensamento; quando o usuário ainda não publicou nota, exibe uma frase aleatória sorteada a cada entrada na tela (`kFrasesPensamentoChat`), e ao tocar permite publicar ou limpar um pensamento de até 60 caracteres visível aos contatos por 24 horas (com espaço reservado para futura música).
- **Destaque Permanente da Conversa Ativa**: o chat selecionado na barra lateral desktop recebe destaque visual fixo (borda nítida de 4px e fundo aceso contrastante) e efeito suave de hover nos demais contatos.
- **Busca de Contatos com `TextoRolante`**: placeholder rolante e filtragem dinâmica de contatos e lojas.
- **Resolução de fotos da equipe**: fotos dos membros da equipe e de clientes são resolvidas automaticamente por CPF (`auth.buscarFotoPorCpf`, `pdv.buscarFotoClientePorCpf`), garantindo fotos reais nos avatares e transmissão com autocura prévia ao balcão.
- **Detalhes do Contato e Gestão da Conversa (`DialogDetalhesContato`)**: clique no cabeçalho abre janela estilo WhatsApp com:
  - Foto ampliada (com toque para tela cheia com zoom), frase da biografia em destaque sem container, botão compacto **"Compartilhar"** centralizado (e **"Minha Ficha"** em lojas), botão **"Ver Perfil Público"** e botão **"Identidade do Usuário"** (abre `FichaUsuarioDialog` respeitando a transparência/privacidade da conta Nous).
  - **Mensagens Favoritadas** e **Silenciar notificações** (`ThemedSwitch`).
  - **Mídias, Links e Docs**: grade de imagens trocadas, lista de documentos e detecção automática de links web clicáveis.
  - **Exportar backup da conversa**: exporta todo o histórico em arquivo JSON estruturado.
  - **Excluir conversa deliberativa**: solicita exclusão com consentimento mútuo entre as partes via notificação deliberativa.
- **Envio Otimista Instantâneo em 0ms**: ao tocar em enviar, a mensagem surge imediatamente na bolha, o campo de digitação é limpo e a rolagem avança; a persistência SQLite e a transmissão pela malha ocorrem de forma não-bloqueante em segundo plano.
- **Fila de Saída Offline (*Outbox*) com Autodrenagem**: se o dispositivo estiver offline, a mensagem é armazenada com status pendente (ícone de relógio cinza) e é automaticamente drenada e transmitida no momento da reconexão (cliente ou servidor).
- **Notificações Android Nativas Estilo WhatsApp**:
  - Banner suspenso (heads-up) descendo no topo da tela com logo oficial Nous em canal de máxima prioridade (`Importance.max`), som e vibração.
  - Agrupamento nativo por conversa em gaveta expansível (`groupKey: 'com.nous.app.CHAT_NOTIF'`), exibindo avatar do contato ou logo da loja, nome real, histórico encadeado e resumo coletivo no cabeçalho ("Nous • X mensagens • [tempo]").
  - 3 Ações diretas funcionais tanto com o app em primeiro plano quanto em segundo plano: **"RESPONDER"** (com digitação inline nativa sem abrir o app), **"MARCAR COMO LIDA"** e **"SILENCIAR"**. Toque no corpo da notificação abre diretamente a conversa na `MensageriaView`.
- **Ciclo Completo de Confirmação Visual de Envio/Entrega/Leitura**:
  - *Relógio cinza* (`Icons.access_time_rounded`): pendente na fila local.
  - *1 check cinza* (`Icons.check`): transmitida e gravada na rede.
  - *2 checks cinzas* (`Icons.done_all`): entregue fisicamente e confirmada apenas pelo dispositivo do verdadeiro destinatário.
  - *2 checks azuis* (`#34B7F1`, `Icons.done_all`): visualizada e marcada como lida pelo destinatário.
- **Fixação, Silenciamento e Arquivamento de Conversas**:
  - Clique com botão direito ou toque longo no item da conversa abre menu posicionado diretamente sobre a conversa selecionada com "Renomear conversa", "Fixar/Desafixar", "Silenciar/Reativar notificações" e "Arquivar/Desarquivar".
  - Conversas fixadas exibem ícone discreto de alfinete (`Icons.push_pin_rounded`) e têm prioridade no topo da lista.
- **Fonte Única da Verdade, Persistência Imediata e Arquitetura Modular**: novas conversas abertas são imediatamente gravadas na tabela `conversas_chat` do SQLite com índices aceleradores (`idx_chat_lida`), garantindo que nunca desapareçam da lista de chats ativos e que a troca de conversa seja instantânea sem travamentos. O subsistema de chat foi modularizado e desacoplado em responsabilidades únicas:
  - 📄 `chat/services/chat_repositorio_sqlite.dart`: persistência SQLite soberana, batch updates atômicos de leitura e carregamento paginado leve.
  - 📄 `chat/services/chat_media_service.dart`: gestão segura de anexos em disco, leitura protegida em Base64 e formatação de resumos.
  - 📄 `chat/services/chat_sincronizacao_service.dart`: despacho via malha de rede local Wi-Fi (servidor/cliente), eventos de entrega/leitura e drenagem de fila.
  - 📄 `chat/services/chat_service.dart`: fachada soberana e unificada de mensageria retrocompatível.
  - 📄 `pdv/providers/helpers/pdv_vendas_estoque_helper.dart` e `pdv_sincronizacao_rede_helper.dart`: módulos especialistas desacoplados do `PdvProvider` para gerenciamento soberano de baixas de estoque e tráfego de sincronização de rede local.
- **Modo Loja**: remetente é a Loja atual; bolhas de mensagem exibem o atendente responsável; carrega membros da equipe e clientes cadastrados de forma desduplicada.
- **Modo Usuário Nous**: remetente é o cidadão/CPF logado; acessado pelo botão "Mensagens" do Perfil Social; conversa com lojas que participa e outros contatos da rede.

### 7.14 Perfil Social e Identidade do Usuário
📄 `auth/views/perfil_social_view.dart` · `auth/views/widgets/editar_perfil_dialog.dart` · `auth/views/widgets/ficha_usuario_dialog.dart` · `auth/models/usuario_nous.dart`
- **Acesso principal**: segundo ícone da barra flutuante universal inferior (ícone pessoinha); ao abrir por essa barra, a tela **não exibe botão de voltar** no topo esquerdo.
- **Visual centralizado**: foto do perfil em círculo (raio 50), `@apelido`, nome de exibição em negrito, métricas ("Posts", "Seguidores", "Seguindo") e biografia do usuário, todos alinhados ao centro.
- **Separação Soberana entre Identidade Civil e Perfil Social**:
  - **Identidade do Usuário (`FichaUsuarioDialog`)**: contém os dados civis e cadastrais oficiais do cidadão (`nome`, `apelido`, `foto`, `cpf`, filiação, tipo sanguíneo, etc.) para verificação e integridade do sistema. O Nome de Usuário Nous (`@username`) é exibido de forma imutável logo acima do CPF com a mesma tipografia secundária, deixando evidente a imutabilidade dessas credenciais, enquanto Apelido e Nome Próprio permanecem editáveis pelo próprio titular.
  - **Edição do Perfil Público (`EditarPerfilDialog`)**: acessado pelo botão "Editar Perfil" no Perfil Social. Altera exclusivamente os dados de exibição pública (`nomePublico`, `apelidoPublico`, `fotoPublica`, `biografia`), com fallback transparente para a Identidade caso não personalizados. Garante total liberdade estética ao usuário sem comprometer ou sobrescrever os dados oficiais de sua Identidade.
### 7.15 Arquitetura Modular e Otimizada do PDV e Financeiro (v1.0.66)
- **Catálogo de Produtos (`AbaCatalogoLojaWidget`)**: Decomposto em módulos coesos para categorias e grupos (`PainelCategoriasGruposWidget`) e grade de cards com drag & drop reordenável (`PainelItensCatalogoWidget`).
- **Módulo Financeiro (`FinanceiroView`)**: Operações de DRE, fluxo de caixa, pagamentos de equipe, compras e balanço desacopladas via `FinanceiroOperacoesHelper`.
- **Gestão Operacional de Pedidos (`GestaoLojaContainer`)**: Desacoplado em barra de atalhos rápidos (`BlocoBotoesGestaoWidget`) e listagem paginada de pedidos com filtros e abas (`BlocoPedidosGestaoWidget`).
- **Resumo Operacional e Fornecedores**: Telas `StatusLojaView` e `FornecedoresDialog` estruturadas em subcomponentes reutilizáveis de formulário, importação e listagem.
- **Auditoria de Memória**: `PedidosRepositorioLoja` com retenção inteligente de pedidos e `ImagemService` com política LRU (cota de 500 MB) para sanitização automática de cache.

### 7.16 Blindagem de Longo Prazo, Persistência Estruturada e Otimização Assintótica (v1.0.67)
- **Reconciliação Instantânea em O(1) na Rede Local P2P (`ReconciliadorLojaRede`)**:
  - Eliminação de pesquisas lineares e aninhadas ($O(N \times M)$) por indexações em hash sets (`Set<String>`) e mapas diretos para mesclagem instantânea sem jank ao receber dados via Wi-Fi.
  - Teto de retenção de tráfego de rede: protege a largura de banda LAN limitando transferências de histórico a 2.000 ações e movimentos mais recentes e 1.000 pagamentos mais recentes.
- **Persistência Estruturada e Retenção em Memória no SQLite**:
  - 📄 `pdv/services/loja/movimentos_repositorio_loja.dart`: Repositório dedicado de movimentações de estoque, gravando em lotes atômicos e mantendo apenas a janela recente em RAM com consultas paginadas sob demanda.
  - 📄 `pdv/services/loja/pagamentos_repositorio_loja.dart`: Repositório dedicado de pagamentos e salários de funcionários, garantindo integridade de balanço plurianual.
- **Refatoração com Paginação Progressiva e Cadeia de Auditoria SHA-256**:
  - 📄 `pdv/views/widgets/relatorios/auditoria_relatorio_widget.dart`: Renderização em lotes progressivos (50 itens por página) com rolagem infinita, selo visual de integridade da cadeia SHA-256 (`RegistroAcao.verificarIntegridadeCadeia`), detalhes em `detalhes_acao_dialog.dart` e barra em `barra_acao_widget.dart`.
  - 📄 `pdv/services/rede_local/helpers/validador_integridade_pdv.dart`, `core/services/assinatura_rede_service.dart` e `pdv/services/backup_service.dart`: Validação de integridade de pedidos no balcão (incluindo checagem no SQLite), proteção anti-replay (`nonce`) e assinaturas Ed25519, lacre `integridadeSha256` + assinatura Ed25519 nos backups e bloqueio de `.json`/backups nas rotas de mídia (`seguranca_servidor_relay.dart`).
  - 📄 `pdv/views/widgets/estoque_container.dart`: Reduzido para 357 linhas. Cálculo de saldos otimizado de $O(I \times M)$ para $O(M)$ por pré-computação em mapa hash. Subcomponentes `ficha_kardex_dialog.dart` e `linha_movimento_widget.dart` extraídos para `views/widgets/estoque/`.

### 7.17 Concorrência Aditiva em Mesas, Manutenção de Banco e Desacoplamento do PdvProvider (v1.0.68)
- **Blindagem de Concorrência em Mesas na Rede Local P2P**:
  - 📄 `pdv/services/rede_local/reconciliador_loja_rede.dart` e `pdv/services/rede_local/handlers/roteador_loja_pedidos.dart`:
    - Mesclagem aditiva e granular de consumos (`ItemComandaMesa`) nas mesas.
    - Quando dois garçons ou terminais lançam pedidos concorrentemente na mesma mesa, os itens são combinados por ID único sem perda de consumo e sem sobrescrever comanda.
- **Manutenção Preventiva e Saúde do SQLite**:
  - 📄 `core/services/banco_dados_service.dart`: Método `executarManutencaoPreventiva()` executando `PRAGMA integrity_check`, `VACUUM` (compactação física de páginas e liberação de espaço em disco ao sistema) e `PRAGMA optimize`.
  - Execução periódica automática em segundo plano a cada 7 dias de uso contínuo.
- **Desacoplamento do PdvProvider**:
  - 📄 `pdv/providers/helpers/pdv_lojas_cofre_helper.dart`: Extraído helper de carregamento de lojas, referências, sucessão de dono e consolidação da Loja Coletiva Nous, reduzindo a complexidade de `PdvProvider`.

### 7.18 Criptografia de Ponta a Ponta Soberana (E2EE) e Blindagem do Relay Local (v1.1.7)
- **Criptografia de Ponta a Ponta P2P (X25519 + AES-256-GCM)**:
  - 📄 `core/services/criptografia_service.dart` e `chat/services/chat_e2ee_service.dart`: Mensagens diretas entre cidadãos (`user_{cpf1}_user_{cpf2}`) nascem cifradas na origem, repousam cifradas no SQLite e são decifradas exclusivamente no dispositivo legítimo via segredo compartilhado Diffie-Hellman em curva X25519.
  - **Cifragem de Mídias e Anexos (Fotos, Áudios, PDFs, Documentos)**: Cada arquivo anexo recebe uma chave simétrica AES-GCM (256-bit) efêmera e é armazenado/transmitido como `.enc` cifrado; a chave simétrica viaja encapsulada dentro do envelope E2EE da mensagem. Intermediários (servidor relay no PC residencial ou túnel Cloudflare) enxergam apenas bytes criptográficos aleatórios, sem acesso visual ou auditivo ao conteúdo.
  - **Decifragem Transparente na Recepção**: O destinatário decifra o envelope, extrai a chave simétrica e restaura os bytes nítidos do arquivo em disco de forma imperceptível, com suporte a notificações Android em segundo plano com texto claro.

### 7.19 Rede Social Nous, Stories 24h, Feeds por `#tags` e Perfil Público Unificado (v1.1.34)
- **Perfil Social e Perfil Público de Lojas (`PerfilSocialView` e `VitrineLojaView`)**:
  - 📄 `auth/views/widgets/cabecalho_perfil_publico_widget.dart`: cabeçalho unificado para cidadãos e lojas (avatar com anel de Story ativo — toque abre Story, segurar abre foto em tela cheia — `@handle`, nome, 3 métricas, biografia/links e fila rolante de botões).
  - No próprio perfil, a fila rolante traz o botão **"Conta"** à esquerda (`CentralContaSocialView`: Calendário mensal de stories, Arquivo de stories passados com fixação em Destaques e Configurações de timelines) e o escudinho de denúncia à direita.
  - Nas lojas (`VitrineLojaView`, acessível em *Busca & Mapa -> Visitar* ou pelo botão **"Perfil Público"** no PDV Desktop/Mobile), há aba obrigatória **Compras** (catálogo + carrinho) e aba **Publicações** (timeline social própria da loja).
- **Publicações, Carrossel e Comentários em Árvore (`timeline/views/`)**:
  - **Nova Publicação (`DialogCriarPublicacao` + `EditorFotosCarrosselWidget`)**: fluxo em tela cheia em 2 etapas (Etapa 1: mídia com tira de miniaturas, zoom `1.0x–3.0x`, arrasto em 4 direções, enquadramento e espaço de música; Etapa 2: legenda/`#tags`, colaboradores e permissão de download).
  - **Detalhes da Publicação (`DialogDetalhesPublicacao`, `CarrosselFotosPublicacao`, `ArvoreComentariosWidget`, `DialogMapaComentarios`)**: carrossel horizontal com duplo toque para Like, cabeçalho com autor + até 2 colaboradores clicáveis (`DialogColaboradoresPublicacao` com *"Seguir todos"*), opções `...` (editar/excluir/baixar/denunciar), envio pelo chat no padrão WhatsApp (`DialogEnviarPublicacaoChat`), sub-respostas de sub-respostas com múltiplos fixados e **Mapa da Conversa** em árvore.
- **Stories 24h (`DialogCriarStory`, `DialogVisualizarStory`)**: animação de expansão/sucção estilo Instagram, barra segmentada de 5s, pausa ao segurar, resposta direta ao Chat e anel de Story persistindo nos avatares do Chat (`ResolvedorFotoChat`) e no topo do `FeedDescobertaView`.
- **Feed de Descoberta & Amigos (`FeedDescobertaView`)**: abas por `#tags` (*Rede Local*, *Memes*, *Notícias*, *Comércio* + abas personalizadas no `+`), Pull-to-Refresh (`RefreshIndicator`) e faixa horizontal de Stories. Na aba **Comércio**, os produtos próximos das lojas locais também aparecem como publicações da loja (`CardProdutoFeedComercioWidget`) no padrão visual da rede social, ordenados por distância e clicáveis para abrir `DetalhesProdutoMercadoView` ou `VitrineLojaView`.
- **Arquitetura Modular & Delta Sync (`timeline/services/`)**:
  - `TimelineService` (fachada) delega para `TimelineMidiaService` (cache síncrono e limpeza de mídias expiradas de terceiros), `TimelineStoriesService`, `TimelineSyncService` (WebSocket + Delta Sync HTTP incremental em `/api/timeline/sincronizar`) e `TimelineRepositorioSqlite` / `TimelineSyncRepositorio` (LWW com propagação de exclusões).
- **Blindagem do Servidor Relay Local para Exposição Segura via Túnel**:
  - 📄 `pdv/services/rede_local/seguranca_servidor_relay.dart`: Guarda modular de proteção contra DoS, scans e floods de pacotes:
    - **Rate Limiting por IP**: Limite de 50 requisições HTTP a cada 2 segundos e 35 mensagens WebSocket por segundo por cliente, acionando cooldown automático de 15 segundos para IPs abusivos.
    - **Teto Estrito de Payload**: Limite de 2 MB para requisições gerais/frames WS e 15 MB para uploads de mídia, rejeitando pacotes anômalos antes da alocação de heap.
    - **Headers Defensivos**: Inclusão de `X-Content-Type-Options: nosniff`, `X-Frame-Options: DENY`, `X-XSS-Protection: 1; mode=block` e identidade de servidor `Nous-Sovereign-Relay`.

### 7.19 Sandbox de Arquivos e Segregação de Cardápio Digital Público (v1.1.8)
- **Sandbox Estrito e Proteção contra Path Traversal**:
  - 📄 `pdv/services/rede_local/seguranca_servidor_relay.dart` e `pdv/services/rede_local/manipulador_midia_servidor.dart`:
    - Confinamento rígido de leitura de arquivos nos endpoints `/api/imagem` e `/api/audio`: bloqueio sumário (código HTTP 403 Forbidden) para qualquer caminho que aponte para fora das pastas oficiais de mídia do Nous, pastas de sistema do Windows/Linux (`/windows/`, `/system32/`, `/etc/`) ou para o banco SQLite `nous.db`.
    - Proibição de extensões perigosas (`.db`, `.sqlite`, `.key`, `.env`, `.exe`, `.bat`, `.ps1`, `.dll`).
    - Sanitização de uploads em `/api/upload_imagem` e `/api/upload_anexo`, extraindo estritamente o basename via `p.basename` e restringindo subpastas a caracteres alfanuméricos seguros.
- **Segregação de Cardápio Digital Público (`Loja.toVisaoPublica`)**:
  - 📄 `pdv/models/loja.dart` e `pdv/services/rede_local/handlers/roteador_loja_pedidos.dart`:
    - Método soberano `toVisaoPublica()` preserva o cardápio (produtos, preços, fotos, descrições, complementos, mesas) e zera completamente dados sigilosos da empresa (`clientesLoja`, `fornecedoresLoja`, `pedidosLoja`, `turnosCaixa`, `movimentosEstoque`, `acoes`, `membros`, `configuracoesImpressora`).
    - Requisições `/api/loja` de clientes entregam estritamente o cardápio público; bloqueadas alterações remotas não autorizadas da Loja Coletiva Nous.
    - WebSocket `retransmitirParaOutros` isola clientes de eventos internos de estoque, novos clientes e pedidos de terceiros.
- **Identidade Visual de Notificação Android**:
  - 📄 `chat/services/notificacao_android_service.dart`: Badge circular de notificação configurado com `color: const Color(0xFF000000)`, exibindo o círculo em preto sólido com o **N** branco centralizado em todos os launchers e sistemas com tema escuro.

### 7.21 Conexões Sociais, Solicitações de Mensagens & Onboarding de Identidade (v1.1.10)
- **Listas de Conexões Sociais estilo Instagram**:
  - 📄 `auth/views/dialogs/dialog_lista_conexoes.dart`: Diálogo interativo exibido ao tocar nas métricas de "Seguidores" e "Seguindo" do `PerfilSocialView`. Exibe avatares, `@username`, nome de exibição, botão dinâmico para seguir/deixar de seguir e busca em tempo real.
- **Caixa de Solicitações de Mensagens na Mensageria**:
  - 📄 `chat/controllers/helpers/mensageria_solicitacoes_helper.dart` e `chat/views/widgets/lista_conversas_widget.dart`:
  - Conversas iniciadas por contatos que o usuário não segue caem na aba separada de **"Solicitações de Mensagens"**, não poluindo a lista principal.
  - Card de aviso no topo da lista com contador de solicitações pendentes.
  - No painel da conversa ativa, enquanto não aceita, o usuário dispõe de ações claras para **Aceitar** (liberando a conversa direta) ou **Excluir** (removendo a solicitação).
- **Onboarding Completo de Criação de Conta & Registro de Verificação**:
  - 📄 `auth/views/dialogs/dialog_onboarding_identidade_nous.dart` e `auth/views/widgets/ficha_usuario/bloco_registro_conta_usuario.dart`:
  - Fluxo de boas-vindas pós-CPF e `@username` permitindo personalizar foto de perfil, apelido, nome completo, biografia e as **Regras de Transparência** (quais dados pessoais são públicos/privados).
  - Seção **Registro Soberano da Conta** na Identidade do Usuário com data de adesão à rede ("Membro desde"), validador comunitário ("Validado por"), data de validação e o selo oficial de **Conta Verificada** (`Icons.verified`).

### 7.22 Evolução da Rede Social: Player de Vídeo, Reels, Escritos, Livros, PDF Nativo & Insights Transparentes (v1.1.42)
- **Player de Vídeo Interno & Capa por Frame (`PlayerVideoNousWidget`, `DialogEscolherFrameVideo`)**:
  - Reprodução nativa via `media_kit` com streaming HTTP Range (`/api/video`), continuidade de posição entre Feed e Janela de Comentários, barra vertical de volume no hover/toque, atalhos de **2x** nos quadrantes superiores (direita avança 2x, esquerda volta 2x) e seleção de qualquer frame do vídeo como capa durante a publicação (com captura automática do 1º frame).
- **Modo Reels Compacto (`VisualizadorReelsCompactoWidget`)**:
  - No celular/janela estreita (`< 820px`), Fotos e Vídeos abrem em tela cheia com rolagem vertical por arrasto ou roda do mouse, barra lateral compacta sem bordas (Like, Deslike, Comentários, Republicar, Chat, Salvar, Modo Limpo/Full) e abas expansíveis centralizadas de Comentários (arrastar para cima) e Descrição.
- **Escritos, Citação (*Quote*), Republicações, Livros, Músicas & PDF Nativo**:
  - **Escritos (`CardEscritoWidget`)**: layout estilo microblog/tweet (avatar, nome, data/hora, `@username`, corpo alinhado ao nome, visualizações e ações Like > Deslike > Comentário > Republicar > Chat > Salvar), suporte a `@menções` na criação, citação com comentário (`DialogRepublicarOpcoes`) e exibição de Projetos/Pastas compartilhados no feed de **Republicações** (`CardEntidadeCompartilhadaWidget` com navegação direta aos detalhes).
  - **PDF Nativo (`LeitorPdfNousWidget`) & Documentos (`DialogVisualizarDocumento`)**: prévia visual da 1ª página no feed sobre folha clara (`Color(0xFFF7F7F7)`), abertura direta na janela da Publicação com leitura completa e botão **Full Screen** (em Full Screen a rolagem percorre as páginas do PDF; fora dele, troca de publicação). Adicionada timeline **Livros** (`TipoFeedSocial.livros`).
  - **Músicas (`DialogPlayerMusicaCifra`)**: campo opcional de **Letra / Cifra / Tablatura** (`cifraLetra`) e player dedicado com alternância Áudio/Cifra e controle de fonte.
- **Timelines do Perfil, Busca & Insights Transparentes (`TimelinePerfilSection`, `FeedDescobertaView`, `InsightsPublicacaoView`)**:
  - Alternância **Galeria (3 por linha) / Feed Completo** ao segurar qualquer timeline de mídia/lista (Fotos, Vídeos, Documentos, Livros, Músicas, Republicações, Salvos, Likes e Deslikes), troca de timeline ao arrastar horizontalmente dentro do container com pré-visualização lado a lado sem espaço vazio, indicador deslizante abaixo das abas e cache por aba (`TransicaoAbaDeslizante`), sem conflito com o arraste da câmera, e capas automáticas na galeria de vídeos.
  - **Interações** registra também publicações próprias, publicações excluídas e comentários excluídos pelo autor; **Descoberta** unifica busca de texto, `#tags` e `@pessoas`.
  - **Insights da Publicação** contabiliza visualizações únicas por CPF (`visualizadoresCpfs`) e tempo real por visualizador (`tempoPorVisualizador`), com todos os containers clicáveis e **gráfico de barras de engajamento** no "Tempo médio".

---

## 8. Atalhos de teclado (resumo)
- **F11** tela cheia (fixa, global). **Esc** fecha janelas / sai do Modo Balcão (fixa).
- **F1 a F10 e F12**: configuráveis em "Ajustes do Perfil → Comandos" (inclui Mensagens), todas começam desativadas.
- **Enter** no Modo Balcão finaliza venda; no bipador, adiciona item.
- **← →** nos visualizadores de mídia.
- Leitores USB de código de barras funcionam como teclado.

## 9. O que ainda não existe (pastas reservadas)
`features/banco`. (Módulos `chat`, `timeline`, `delivery` e `autogestao` implementados).
