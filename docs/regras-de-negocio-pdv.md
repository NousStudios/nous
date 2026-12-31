# Regras de Negócio do PDV

O que cada tela mostra está em `MAPA_DO_APP.md`. Aqui ficam **as regras de cálculo e de comportamento**.

## 1. Perfis profissionais

- **Loja Padrão:** varejo em geral, venda direta no balcão.
- **Restaurante:** cardápio, componentes/adicionais, mesas e comandas abertas.
- **Fretes e Viagens:** transporte individual e entregas (com salvamento incremental de rota via `registrarPedidoRotaIncremental`).
- **Educação / Professor**, **Saúde / Clínica** e **Serviço Público / Coletivo:** perfis profissionais especializados integrados aos módulos de Autogestão.

## 2. Vendas

- **Destaques na loja e venda categorizada:** desde a `v1.2.7`, a aba `"Todos"` foi substituída por **"Destaques na loja"** (`ItemLoja.destaque`), priorizando o preço da categoria vinculada em `roteador_cardapio_web.dart` e bloqueando itens avulsos sem categoria nos catálogos públicos/buscas. No lançamento interno por busca/bipador, o valor da categoria só soma se ela foi selecionada antes (ex.: Açaí R$ 17,00 + Copo R$ 2,00 = R$ 19,00).
- **Checkboxes de dados do cliente na Nova Venda:** `CamposClienteComandaCheckboxWidget` (em `nova_venda_dialog.dart`) permite alternar em tempo real quais dados do cliente serão exibidos/impressos na comanda.
- **Frete por km, Agendamento Web e Abertura Manual (`v1.2.11`):** lojas podem configurar faixas de frete por distância (`FaixaFreteKm` / `faixasFreteKm`), habilitar pedidos agendados no Catálogo Web (`permitirAgendamentoWeb`) e preservar o estado manual de loja aberta/fechada (`sobrescritaManualAte` / `Loja.abertaEfetiva`).
- **Variantes:** `ItemLoja.variantes`. O item vendido (`ItemVendido`) guarda `varianteNome` (SQLite e JSON), exibido como `Nome ($varianteNome)` no carrinho, comanda, relatórios e cupom. Rascunhos (`_ItemRascunho`) preservam a variante.
- **Itens vendidos** guardam a foto do produto. Também `nomeCategoria`, `precoCategoria`, `nomeExibicao`, `precoUnitario`.
- **Desconto e acréscimo:** valor em R$ ou `%` (ex.: `10%`, `2.5%`); % sobre o subtotal dos itens; cupom discrimina `Desconto (X%)` / `Acréscimo (X%)`.
- **Frete:** `PedidoLoja.frete`, somado ao total e discriminado na comanda térmica.
- **Pagamentos múltiplos:** `List<PagamentoParcial>`, lidos por `pedido.todosPagamentos`. `PedidoLoja.pagamentosExtras` guarda todos os pagamentos de fechamento de mesa (sem descartar o índice 0).
- **Troco:** excesso real sobre o total (`TotalPagamentos - Total`); grava o valor líquido recebido. `PedidoLoja.pagamentosLiquidos` desconta o troco prioritariamente das parcelas em Dinheiro para que vendas mistas não inflem o Caixa nem o Financeiro.
- **À Prazo:** nome padronizado `'À Prazo'`; `PedidoLoja.temAPrazo` tolera `'A Prazo'` e `'Fiado / A Prazo'`.
  - Venda quitada ou sem débito a prazo nasce com `quitado: true` e `valorPago: total` (com tolerância de `0.005` para ponto flutuante).
  - Venda a prazo ou mista registra em `valorPago` o recebido na hora (`valorPagoNaoPrazo`), para `valorRestante` ser exato.
  - Cancelados são excluídos de `aPrazoEmAberto`, relatórios e faturamento.
  - Modo Balcão: À Prazo exige cliente cadastrado (não existe "Consumidor Final" pendente), grava `valorRecebido: 0.0` e bloqueia pagamentos em Dinheiro abaixo do total.
  - Fechamento de mesa à prazo exige cliente (cadastro rápido se necessário); `clienteId` é vinculado automaticamente se existir cliente com o nome da comanda.
- **Quitação universal (`aplicarPagamentoAPrazo`) e `PagamentoFiado`:** `PedidoLoja.pertenceAoCliente` / `calcularDividaCliente` exigem `clienteId` quando preenchido (evitando misturar clientes homônimos) e só comparam nome normalizado em pedidos legados sem `clienteId`. Todo abate atualiza `atualizadaEm` e grava um `PagamentoFiado` estruturado (`id`, `dataHora`, `valor`, `formaPagamento`, `autorCpf`, `autorNome`), que é mesclado aditivamente e nunca regride em `ConsolidadorLojaLocal.mesclarDoisPedidos`. Os getters `totalAbatimentosFiado`, `valorPagoEfetivo`, `estaQuitado`, `aPrazoEmAberto` e `valorRestante` (além da autocura em `PedidoLoja.fromJson`) garantem que um pedido com abatimentos registrados que cubram o total nunca reapareça em aberto. **Quitação rápida** na comanda (`quitarPedidoLoja`): confirma valor, escolhe forma, persiste o pedido antes de gerar suprimento no caixa (se dinheiro), propaga na rede local e registra auditoria. Telas de histórico/relatórios e salvamentos no SQLite usam sempre `ConsolidadorLojaLocal` (sem sobrescrita bruta da RAM sobre o banco), e o sync inicial reconcilia também pedidos `aPrazoEmAberto` ausentes do snapshot.
- **Venda concluída:** `VendaConcluidaDialog` protegido (`PopScope(canPop: false)`); sair pergunta salvar ou descartar.
- **Impressão automática ao concluir:** `ConfiguracoesImpressora.imprimirAutomaticoAoConcluir`.

## 3. Pedidos

- Status: **Novo → Aceito → Concluído**, ou **Cancelado** (de Novo ou Aceito).
- **Aba "Concluídos" do dia (`bloco_pedidos_gestao_widget.dart`):** com a busca vazia, exibe por padrão apenas os pedidos concluídos na data atual; pedidos anteriores permanecem íntegros no SQLite e aparecem normalmente ao pesquisar.
- **Cancelar** (`CancelarPedidoDialog`): motivo obrigatório; opção de devolver ao estoque. Pedido vai para "Cancelados" e **nunca é apagado**. Gera auditoria (`pedidoCancelado`, `movimentoEstoqueRegistrado`). Não conta no faturamento nem nas entradas do Financeiro.
- **Estorno de estoque** devolve a quantidade ponderada pela receita (`quantidade * consumoPorVenda`) e estorna recursivamente os acompanhamentos.
- **Excluir pedido** da lista: pergunta se estorna o estoque; registra entrada com autor e justificativa.
- **Tempo de conclusão:** `Loja.tempoConclusaoMinutos`; pedido `aceito` **do dia atual** (não excluído) que passar do prazo dispara "O Pedido #N já foi concluído?" (pedidos antigos de dias passados não abrem pop-up ao conectar/sincronizar terminais, e há controle em memória por sessão/dia para evitar repetição ao sair e voltar para a mesma loja).
- **Pedidos programados:** `PedidoProgramado` (`id`, `lojaId`, `clienteId`, `clienteNome`, `clienteTelefone`, `clienteEndereco`, `itens`, `valorTotal`, `formaPagamento`, `horario`, `diasSemana` 1=Seg…7=Dom, `datasEspecificas`, `modoProgramacao` ('dias_semana' | 'datas_especificas'), `ativo`, `dataCriacao`, `ultimaDataGerado`, `camposClienteComanda`). `coincideComData` decide se roda na data; `descricaoFrequencia` gera textos como "Qua, Qui, Sex às 12:00". Gera `PedidoLoja` `novo` sem duplicar (usa `ultimaDataGerado`). `toPedidoLoja` recebe `nomeVendedor` e `cnpjVendedor` da loja e repassa `camposClienteComanda` (ou `null` para herdar da ficha do cliente ou do padrão global da loja). Só o balcão roda o timer de geração.
- **Precedência dos dados do cliente na comanda (`ConfiguracoesImpressora.resolverCamposClienteComanda`):** (1) `PedidoLoja.camposClienteComanda` (quando ajustado especificamente na comanda/edição do pedido ou programação), (2) `Cliente.camposClienteComanda` (configuração própria na ficha do cliente, inclusive lista vazia explícita), (3) `ConfiguracoesImpressora.camposClienteComanda` (padrão global da loja).

## 4. Mesas (Restaurante)

- Mesa: `livre`/`ocupada`, número, descrição/capacidade, cliente, atendente.
- Auditoria: `itemAdicionadoMesa`, `itemRemovidoMesa` (obrigatório ao remover), `mesaLiberada`, `mesaTransferida`.
- **Fechamento:** pagamento único ou dividido; 10% de atendimento opcional; desconto travado ao valor bruto (`subtotal + acréscimo`, idem em Nova Venda, Balcão, Pedidos Programados e Edição de Pedido); campo de **Valor Recebido e Troco** em Dinheiro (único ou dividido); bloqueia excesso sem cobertura em Dinheiro e parcelas `À Prazo` duplicadas; gera `PedidoLoja` padronizado (`formaPagamento: ''` em múltiplos, `comanda`, `nomeExibicao`, `valorRecebido`, `troco`, `atualizadaEm` via `RelogioRedeService`), respeita `perguntarBaixaEstoqueAoVender` (`BaixaEstoqueDialog`) e abre `VendaConcluidaDialog` ao concluir.
- **Sincronização LWW e Anti-Ressurreição de Mesas:** toda mutação (criar, editar, abrir, lançar/remover item, transferir, fechar, excluir) carimba `atualizadaEm: RelogioRedeService.agora().toUtc()` e despacha para `OutboxPdvService` quando offline. `ConsolidadorConfigEOperacao.mesclarDuasMesas`, `POST /api/mesa` (`atenderMesa`) e WS `mesa_atualizada` resolvem conflitos por LWW (em empate exato, mesa `livre` vazia prevalece sobre `ocupada`, impedindo reabertura indevida ao trocar de rede).
- **Auditoria e integridade:** `RegistroAcao` usa ID único e hash SHA-256 encadeado (`hashAnterior` -> `hash`), persistido com imutabilidade (`ConflictAlgorithm.ignore`). Exclusões de `MovimentoEstoque` e `TurnoCaixa` usam tombstones monotônicos protegidos no SQLite (`_protegerColecoesBanco`), e fusões de clientes duplicados no backup remapeiam automaticamente `clienteId` nos pedidos e programados.
- **Baixa de estoque proporcional:** `item.quantidade * itemCadastrado.consumoPorVenda` e, para adicionais, `acomp.quantidadePorUnidade * item.quantidade * acompCadastrado.consumoPorVenda` (sem truncar g/ml).
- Impressão de conferência: `ImpressaoService.imprimirConferenciaMesa`.

## 5. Estoque

- Unidades `un`, `g`, `ml`. Formatação automática (`formatarQuantidadeComUnidade`): ≥ 1000 g → kg, ≥ 1000 ml → L (1500 g → 1,5 kg; −1000 g → −1 kg); abaixo mantém a unidade base.
- **Baixa automática é sugestão** (`BaixaEstoqueDialog`); o humano confirma. A exibição automática dessa janela ao finalizar vendas pode ser ligada ou desligada por loja em **Ajustes do Perfil → Baixa de Estoque ao Vender** (`Loja.perguntarBaixaEstoqueAoVender`, padrão `true`).
- **Custo unitário:** `C_unit = C_total / Q` (ex.: 50 copos por R$ 35,00 = R$ 0,70/un), calculado nos dois sentidos, salvo em `ItemLoja.precoCusto`. Mostra "Custo Unitário da Última Compra".
- **Estoque baixo/esgotado:** `PdvProvider.todosItensEstoqueBaixo` (produto não-serviço com saldo < 10 ou ≤ 0). Alimenta o sino. Ao repor (entrada): `pdv.adicionarMovimentoEstoque` + `pdv.registrarAcao` (`TipoAcao.movimentoEstoqueRegistrado`) + recálculo; com saldo ≥ 10 o alerta some.
- `ItemLoja` implementa `operator ==` e `hashCode` por `id` (necessário para `DropdownButton`).
- **Estoque inicial** no cadastro rápido gera `MovimentoEstoque.ajuste` de entrada.
- `ItemLoja` guarda `codigoBarras` e `precoCusto`.
- **Reset de transações:** consolida o saldo físico de cada item com movimentos de ajuste (`custoUnitario: 0.0`, `custoTotal: 0.0`); o saldo permanece intocado, o histórico de compras com custo some do Financeiro.
- **Saldos e Ficha Kardex 100% SQLite (sem limite da RAM):** `PdvProvider` mantém cache leve de saldos reais (`_saldosEstoquePorLoja`, hidratado via `MovimentosRepositorioLoja.calcularMapaSaldosPorLoja(lojaId)` com `SELECT item_id, SUM(quantidade_assinada) ... GROUP BY item_id` direto no SQLite) consumido por Estoque, Catálogo e Alertas de Estoque Baixo; `FichaKardexDialog` consulta o histórico integral do produto via `WHERE loja_id = ? AND item_id = ?`.
- **Compactação de tombstones e centavos exatos:** `ConsolidadorConfigEOperacao.compactarTombstonesAntigos` expurga tombstones com mais de 365 dias na poda em memória; `DinheiroUtils` arredonda centavos exatos nos somatórios financeiros; `ExportadorCsvFinanceiro` gera planilhas CSV no padrão brasileiro (UTF-8 com BOM, separador `;`).
- **Funil Único de Finalização de Venda (`ServicoFinalizacaoVenda`):** Nova Venda (`FinalizadorNovaVenda`), Modo Balcão (`BalcaoLogicaHelper`) e Mesas (`GerenciadorMesasLoja`) validam e montam `PedidoLoja` pela mesma porta única (`servico_finalizacao_venda.dart`), garantindo regras idênticas de desconto, troco, centavos, `pagamentosExtras` e carimbo `RelogioRedeService`.
- **Backup em Isolate + Aviso de Restauração:** `BackupService` serializa JSON em `Isolate.run` com escrita via `IOSink` (sem travar a UI), e `BackupDialog` alerta explicitamente o usuário para conferir a data do arquivo antes de mesclar ou substituir.
- **LWW e Tombstones em 100% do PDV:** `ItemLoja`, `CategoriaLoja`, `GrupoComponentesLoja`, `Fornecedor`, `CargoLoja`, `MovimentoCaixa`, `ContratoTrabalhoMembro` e `EscalaTrabalhoMembro` carregam `atualizadaEm` e `excluido`, com tombstones gravados nas telas de exclusão, getters `*Ativos` em `Loja` (`toVisaoPublica()` já filtra tombstones) e filtro `!excluido` em todos os consumidores (Catálogo, Estoque, Balcão, Nova Venda, Mesas, Vitrine, Busca/Mapa, Chat Autoatendimento e Cargos).
- **Histórico completo no Financeiro, Caixa e Auditoria:** `FinanceiroAcoesHelper.carregarDadosLocaisPeriodo` carrega `turnos_caixa` do SQLite local (não só da rede), `CaixaDialog` carrega todos os turnos antigos sem teto de 150, e `RelatoriosDialog` + `AuditoriaRelatorioWidget` paginam ações antigas sob demanda no SQLite.

## 6. Caixa (turno)

- **Abertura:** fundo de troco, CPF e nome do responsável, data/hora.
- **Suprimento** (entrada) e **Sangria** (saída): justificativa obrigatória, auditadas em `RegistroAcao`, integradas ao turno. Quitação de fiado em dinheiro com caixa aberto gera suprimento automático.
- **Fechamento cego:** conta Dinheiro, Crédito, Débito, PIX e Outros sem ver o esperado.
- **Dinheiro líquido:** `FinanceiroOperacoesHelper.calcularVendasTurno` soma `pagamentosLiquidos` dos pedidos `aceito` e `concluido` do turno (excluindo `cancelado` e `novo`), descontando o troco prioritariamente do Dinheiro **sem dupla dedução**. `obterUltimoTurno` seleciona sempre o turno mais recente por `dataAbertura`.
- **Saldo em mãos:** `Saldo Inicial + Suprimentos − Sangrias + Vendas em Dinheiro Líquidas`.
- **Discriminação no fechamento e cupom:** `Vendas em Dinheiro (+)`, `Vendas Pix / Cartão (+)`, `Vendas à Prazo / Fiado (a receber)` (não entra no saldo de caixa).
- **Turnos antigos e reconciliação:** `CaixaDialog` (reimpressão), `DetalhesTurnoCaixaDialog`, `FinanceiroView` e `StatusLoja` consultam pedidos desde `turnoAberto.dataAbertura` (mesmo quando o turno atravessa a meia-noite) e no intervalo `[dataAbertura, dataFechamento]` diretamente no SQLite, evitando perda de vendas fora da janela de memória. Pedidos atrasados (HTTP ou WS) e cancelamentos/exclusões de pedidos na janela de um turno fechado reconciliam todos os totais (`Dinheiro`, `Eletrônico`, `À Prazo` e `Saldo Esperado`) atualizando `atualizadaEm`.
- Comprovantes: `imprimirFechamentoCaixa`, `imprimirMovimentoCaixa` (com linha de assinatura).
- **Apagar turno:** `PdvProvider.excluirTurnoCaixa`, registra `TipoAcao.turnoCaixaExcluido`.

## 7. Financeiro

- **Regime de Caixa e Recebimentos de Fiado:** `FinanceiroOperacoesHelper.calcularEntradasPorForma` usa `PedidoLoja.mesmaFormaPagamento` (reconhecendo `'Cartão de Crédito'`, `'Cartão de Débito'`, `'PIX'`, etc.) e `pagamentosLiquidos` (sem inflar troco). No quadro **Entradas por forma de pagamento** (tela, PDF e bobina térmica), apenas formas reais somam no `Total de entradas`, enquanto `Vendas À Prazo (informativo)` aparece separadamente abaixo do total; os abatimentos (`PagamentoFiado`) entram nas formas reais (`Dinheiro`, `Pix`, `Débito`, `Crédito`, `Voucher`) na data do recebimento (inclusive no PDF Financeiro), e o **Ticket Médio** considera apenas o valor das vendas do período. Na Balança Orçamentária, Saldo Operacional e DRE, saídas de estoque (`obterSaidaEstoquePagaDoPeriodo`), pagamentos a trabalhadores (`obterTotalPagamentosPagos`) e gastos do dia (`obterTotalGastosPagos`) consideram apenas despesas efetivamente pagas (`despesaPaga`), enquanto qualquer despesa com `!despesaPaga` compõe **Total Devido**.
- **Busca Universal e Otimização de Memória:** buscas por termo, número (com ou sem zeros à esquerda), data humana ou cliente em `PedidosRepositorioLoja` são insensíveis a acentos diretamente no SQLite (encontrando registros de anos anteriores sem sobrecarregar a RAM). `LojasService.salvarLojaIndividual` carrega apenas a base da loja e os IDs afetados (`_protegerColecoesBanco`), e `ConsolidadorLojaLocal.podarJanelaMemoria` poda o histórico excedente em RAM após a persistência preservando 100% dos pedidos ativos, dívidas `aPrazoEmAberto`, despesas `!pago` e turnos abertos.
- **Transparência:** o trabalhador vê os mesmos números do dono.
- **Total Devido (A Pagar) Unificado:** o resumo operacional agrega em um único indicador soberano todas as contas a pagar da loja: diárias de trabalhadores pendentes (`!pagamento.pago`), compras de estoque a prazo de fornecedores (`movimento.formaPagamento == 'À Prazo' && !movimento.pago`) e compras/gastos do dia declarados pendentes (`!gasto.pago`).
- **Gastos do Dia e Gastos Fixos Recorrentes (`GastoFixo`):** suporta despesas operacionais avulsas de abertura de portas e despesas fixas com periodicidade configurável (diária, semanal, mensal, dias alternados e dias específicos da semana como toda quinta-feira), com controle de forma de pagamento e status de quitação.
- **Sugestão de divisão igualitária:** `Cota = BaseRateio / Membros`, com `BaseRateio = Entradas − ComprasEstoque` (resultado operacional do período), **constante** (não degrada conforme os anteriores recebem). Ajustes manuais permitidos e auditados com o delta em relação à sugestão.
- **Filtro de período:** Hoje, Semana, Mês, Tudo (`PeriodoFinanceiro`) ou personalizado (`PeriodoFinanceiro.personalizado`): um dia (só "De") ou intervalo ("De" e "Até"). Imprimir, DRE e PDF respeitam o período escolhido.
- **DRE:** Receita Operacional Bruta, (−) CMV, (=) Lucro Bruto + margem %, (−) Pagamentos a Trabalhadores, (=) Resultado Líquido + margem %. PDF próprio de página única (`dre_AAAAMMDD_HHMM.pdf`), separado do relatório geral (`financeiro_AAAAMMDD_HHMM.pdf`).
- Filtros de data: `DataInputFormatterBR` mantém a posição do cursor baseada estritamente nos dígitos digitados antes da inserção, prevenindo inversão de caracteres na máscara brasileira DD/MM/AAAA.

## 8. Clientes e fornecedores

- Documento: `CpfOuCnpjInputFormatter` (11 dígitos CPF `000.000.000-00`; 12–14 dígitos CNPJ `00.000.000/0000-00`). Catálogo Web aceita e valida tanto CPF quanto CNPJ (`validarCpfOuCnpj`), exibindo todos os endereços e telefones da ficha, oferecendo card **Repetir pedido** do último pedido autorizado (token em `localStorage` ou `POST /api/web/ultimo-pedido` com os 4 últimos dígitos do telefone) e acrescentando novos endereços, telefones e e-mails sem sobrescrever os dados principais sem confirmação.
- **Múltiplos endereços, telefones e e-mails (`EnderecoCliente`, `telefonesAdicionais`, `emailsAdicionais`):** além de `endereco`, `numero`, `telefone` e `email` principais, a ficha armazena listas adicionais sem duplicatas normalizadas. Cada `EnderecoCliente` aceita `rotulo` e `freteFixo` opcional (`null` herda cliente/loja; `0.0` isenta aquele endereço; `> 0.0` define frete fixo daquele endereço). Prioridade de frete: retirada → frete do endereço → isenção/frete da ficha do cliente → tabela por km → a combinar. `NormalizadorEnderecoClienteHelper` oferece separação manual de endereços legados concatenados.
- **Autopreenchimento (`DadosLocaisService`):** cruza contas Nous, lojas locais e cadastros prévios (por CPF do cofre, e-mails associados — inclusive `emailsAdicionais` — e nome).
- **Busca universal (`correspondeABusca`):** nome, rua, número, endereços adicionais, CPF/CNPJ (com ou sem pontuação), telefone e telefones adicionais (com ou sem pontuação), e-mail e e-mails adicionais, redes, descrição. Usada em Clientes, Fornecedores e Nova Venda.
- **Extrato PDF:** `ImpressaoService.exportarExtratoClientePDF` (A4: dados, dívida a prazo, tabela de pedidos).
- Foto do usuário por CPF propaga para clientes e fornecedores originados dele.
- Exclusão de cliente preserva o histórico de pedidos concluídos.

## 9. Membros, papéis e permissões

- Papéis: `Dono`, `Sócio`, `Admin`, `Funcionário`. Regras de exclusão e consentimento: ver `AGENTS.md` (invariante 4).
- Notificações: `TipoNotificacao.solicitacaoExclusaoDono`, `remocaoLoja`, `alteracaoPapel`.
- `ConviteLoja` persiste `cpfDonoOriginal`, para convite enviado por Sócio/Admin salvar a loja no cofre do dono titular (evita "A loja deste convite não está mais disponível").
- Permissões em `PermissaoLojaConst` (inclui `gerenciarMembros`, `resetarTransacoes`). Padrões por papel em `Loja.permissoesPadraoPorPapel`; personalizações em `Loja.permissoesCargosNativos`; cargos criados em `Loja.cargosPersonalizados` (`vincularCargoAoMembro`, `atribuirCargoMembro`, `adicionarCargoLoja`, `atualizarPapelMembro`).
- **Normalização de CPF** (`ValidadoresDocumentosBr.mesmoCpf` / `PdvGestaoLojaHelper.mesmoCpf`): `meuMembro`, `lojasQueAdministro`, `lojasQueParticipo` e `sairDaLoja` funcionam independentemente de máscara.
- `AuthProvider` mantém cache de fotos de todas as contas locais (`ContasNousService.carregarTodas()`); foto por `auth.buscarFotoPorCpf` com fallback `pdv.buscarFotoClientePorCpf`.
- **Barra do Trabalhador e Central de Contrato (`BarraTrabalhadorWidget`, `CentralContratoTrabalhadorDialog`):** padronização do componente de trabalhador nos módulos Status da Loja, Financeiro e Dados do Perfil, integrando:
  - Registro de ponto eletrônico soberano (`RegistroPontoMembro`) com cálculo automático de horas/minutos trabalhados.
  - Escala semanal de trabalho (`EscalaTrabalhoMembro`) com dias ativos e horários programados.
  - Contrato de trabalho (`ContratoTrabalhoMembro`) com anexo de documentos interativos via `file_selector`.
  - Transparência radical com respeito à soberania do indivíduo: cada trabalhador pode manter suas informações de diárias, ponto, escala e contrato privadas através do painel de Privacidade da Conta Nous, exigindo autorização expressa para visualização por outros membros.
  - Hierarquia universal de nomes em toda a aplicação: Nome Completo (se autorizado) $\rightarrow$ Apelido $\rightarrow$ @Usuário Nous.

## 10. Persistência e backup

- **SQLite** (`nous.db`, `BancoDadosService`, `sqflite_common_ffi`): tabelas `lojas`, `pedidos` (índices `loja_id`, `data_hora DESC`, `status`), `movimentos_estoque` (índices `loja_id`, `data_hora DESC`), `pagamentos_funcionarios`, `turnos_caixa`, `acoes_loja`, `gastos_diarios_loja`, `clientes_loja`, `registros_ponto_loja`, `lojas_excluidas_nous`, `outbox_eventos`, `referencias_loja`, `contas_usuarios`, `convites`. Migração automática dos dados legados de `shared_preferences` na primeira execução.
- **Blindagem com `SAVEPOINT` e alerta visual (`v1.2.9`):** `LojasPersistenciaHelper.persistirLojaBaseEColecoes` protege gravações de pedidos e coleções com `SAVEPOINT`s individuais, e falhas disparam alerta visual via `pdv_persistencia_alerta_helper.dart`.
- **Salvamento individual e exclusão de loja:** `LojasService.salvarLojaIndividual` e `LojasService.excluirLojaFisicamenteDoBanco` (que apaga em cascata as coleções vinculadas à loja excluída).
- **Backup** (`BackupService`): substituir ou mesclar. Mescla compara CNPJ ignorando pontuação (`mesmoDocumento`) ou `id`; **nunca duplica loja**. Categoria mais especializada prevalece (ex.: `Restaurante` com mesas sobre `Loja Padrão`). Unifica itens, clientes, categorias, grupos, `RegistroAcao`, pedidos, movimentos, turnos, pagamentos e anexos, e (`mesclarLojas`) `turnosCaixa`, `atalhosTeclado`, `tempoConclusaoMinutos`, `codigoBarras`, `precoCusto`, `unidadeBase`, `consumoPorVenda`. Depois recarrega `AuthProvider`, `PdvProvider`, `NotificacoesProvider`.
- Backup automático diário em `%APPDATA%\Nous\backups`, até 30 versões (`realizarBackupAutomaticoSeNecessario()` no `main.dart`).

## 11. Impressão térmica

- Bobinas 58 mm e 80 mm (`larguraPapelMm`). Calibração bilateral: `margemEsquerdaMm` (padrão 5.0) e `margemDireitaMm` (padrão 3.0), passos de 0,5 mm.
- Serviço: `ImpressaoService` (PDF). Funções: comanda, conferência de mesa, fechamento de caixa, movimento de caixa, extrato de cliente, DRE, financeiro, exemplo.
- **`linhaDupla` / `linhaComanda`:**
  - Se a coluna direita é valor monetário (`R$ ...`): esquerda em `Expanded` com respiro de 8 px; valor à direita com largura fixa.
  - Se a direita **não** é preço (pagamento, operador, observação): o rótulo da esquerda mantém largura natural (`Text('$rotulo:')`) e a direita recebe `Expanded` alinhada à direita (evita "Pa/ga/m/en/to").
  - Dados do cliente (`linhaDadoCliente`): rótulo intacto, valor em `Expanded(softWrap: true)`.
- Prévia: 10 perfis históricos do anarquismo (Makhno, Bakunin, Malatesta, Kropotkin, Emma Goldman, Durruti, Maria Lacerda de Moura, Comuna de Paris, CNT/FAI, Nous Autogestão), com canais oficiais do Nous (`nousstudios72@gmail.com`, `@nous.studios72`).

## 12. Auditoria, Transparência Radical e Arquitetura Blockchain

- **Registro Universal e Transparência Radical:** Toda ação relevante registra autor (nome, CPF, e-mail), data/hora e descrição/delta: movimentos de estoque, cancelamentos, itens de mesa, pagamentos a membros, sangrias, suprimentos, exclusão de turno, deliberações, etc. A aba "Ações" em Relatórios permite auditar e navegar até o cliente ou pedido relacionado.
- **Execução Local-First Ultrarrápida no SQLite:** Para garantir máxima fluidez de interface (60 fps), respostas em milissegundos e usabilidade de rede social massiva, os registros operacionais do PDV e da mensageria são persistidos diretamente no banco SQLite local, sem amarras de processamento pesado no fluxo rotineiro.
- **Blockchain Reservado para Autogestão Social (`features/autogestao`):** A arquitetura de livro-razão imutável, encadeamento criptográfico estrito (hashes de blocos, bloco gênese e validação de cadeia) fica reservada especificamente para as ferramentas de governança social soberana — assembleias deliberativas, votações de urnas populares e auditoria de contratos coletivos —, onde o custo computacional de validação criptográfica é justificado pela inviolabilidade do consenso social.
- **Hardening Adicional de Autenticidade PDV (v1.1.84+):**
  - `AssinaturaRedeService` inclui `nonce` anti-replay (janela de 30 min com expiração por idade) e bloqueio de `assinadoEm` no futuro (> 5 min).
  - `ValidadorIntegridadePdv` sanitiza valores numéricos, limites de desconto e preços de catálogo (em autoatendimento) no servidor balcão antes de persistir pedidos e movimentos de estoque, além de registrar `RegistroAcao` encadeado atomicamente dentro de `mutarLojaAsyncInterno`.
  - `SegurancaServidorRelay`, `ServidorWsUpgradeHandler`, `RoteadorLojaMutacaoHttpHelper`, `FinanceiroPeriodoServidorHelper`, `RoteadorHistoricoRemoto`, `HistoricoRemotoClienteHelper`, `EnvioHttpClienteHelper`, `ManipuladorMidiaServidor` (validação de *magic bytes* em imagens, limite chunked `lerBytesComLimite`, sandbox estrito com barra final, HTTP 416 em vídeos e `/api/versao` assinado) e `ServidorWsIdentificacaoUsuariosHelper`/`ServidorWsPdvConvitesHelper` (autoatendimento WS restrito a pedidos novos não quitados e `exigirAssinatura: true` + `exigirChavePublica: true` ao exportar `chaves_proprias_cpf`) reforçam RBAC granular, bloqueiam spoofing de proxy/IP e assinam consultas/mutações Ed25519.
  - `RegistroAcao.verificarIntegridadeCadeia` valida a cadeia SHA-256 e aponta adulterações ou ramificações offline na aba de auditoria (`AuditoriaRelatorioWidget`).
  - `RelogioRedeService.agoraComUltimoOffset()`, teto de timestamp futuro no LWW (`ConsolidadorLwwEMidias`), recálculo de `saldoEsperadoFechamento` em movimentos/pedidos atrasados de `TurnoCaixa` (`ConsolidadorPedidosETurnos` + `RoteadorOperacoesPdvHttpHelper`), saldo SQLite completo (`MovimentosRepositorioLoja.calcularMapaSaldosPorLoja` conectado em `PdvEstoqueFinanceiroHelper.executarResetTransacoes`), salt `Random.secure()` no cofre (`CriptografiaService`) e lacre SHA-256 + assinatura Ed25519 ligada no `BackupDialog` e validada contra `ContasNousService` em `BackupService`.
