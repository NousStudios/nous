---
name: modelo-persistido
description: Use whenever adding or modifying a field on a persisted model in the Nous project.
---

# Modelos Persistidos e Serialização JSON no Nous

Guia rápido e cirúrgico para criação e alteração de campos em modelos serializados e persistidos (SQLite local e backups JSON).

---

## 1. Modelos Principais do Projeto

- **Auth (`auth/models/`):** `UsuarioNous`, `BiometriaDispositivo`, `RegistroIdentidade`, `SolicitacaoValidacaoIdentidade`.
- **PDV (`pdv/models/`):** `Loja`, `LojaExcluidaNous`, `Cliente`, `Fornecedor`, `PedidoLoja`, `PagamentoFiado`, `PedidoProgramado`, `ItemLoja`, `CategoriaLoja`, `GrupoComponentesLoja`, `MembroLoja`, `CargoLoja`, `MesaLoja`, `ReferenciaLoja`, `MovimentoEstoque`, `PagamentoFuncionario`, `TurnoCaixa`, `MovimentoCaixa`, `GastoDiario`, `GastoFixo`, `ConfiguracoesImpressora`, `RegistroAcao`, `ConviteLoja`, `AgendamentoFuncionamento`, `FaixaFreteKm`, `ContratoTrabalhoMembro`, `EscalaTrabalhoMembro`, `RegistroPontoMembro`, `TerminalConectadoInfo`.
- **Chat (`chat/models/`):** `ConversaChat`, `MensagemChat`, `ChamadaSessao`, `ComunidadeUsuario` (+ `CanalVozComunidade`), `FiltroChatPersonalizado`, `ListaTransmissao`, `RegistroChamada`.
- **Timeline (`timeline/models/`):** `PublicacaoSocial`, `StorySocial`, `CamadaTextoStory`, `ComentarioSocial`, `ReacaoSocial`, `RegistroInteracaoUsuario`, `NotificacaoSocial`, `MidiaPublicacao`, `FeedPersonalizado`, `ListaSalvosSocial`, `ItemSalvoSocial`, `DenunciaSocial`, `ProjetoComunitario`, `AvaliacaoProduto`.
- **Delivery (`delivery/models/`):** `ConfiguracaoMotorista`, `TaxaCondominio`, `CorridaFrete`, `VeiculoMotorista`, `MultaVeiculo`, `PedagioVeiculo`, `RevisaoVeiculo`, `PendenciaVeiculo`.
- **Autogestão, Educação e Saúde (`autogestao/**/models/`):** `PastaSocial`, `AtuacaoCargoPublico`, `MovimentoOrcamentoSocial`, `ServicoPublicoItem`, `VotoProjeto` (+ `HistoricoEdicaoVoto`, `DocumentoProjeto`, `DenunciaProjeto`), `PrestadorServicoPublico`, `ProblemaServicoPublico`, `DemandaServicoPublico`, `CursoAutogerido` (+ `LivroBibliografiaCurso`, `CanalForumCurso`, `CargoCurso`, `AulaCurso`, `ModuloCurso`, `EventoCalendarioCurso`, `NotaAvaliacaoAluno`, `RelatorioTurmaCurso`), `ConsultaSaude`, `DadosClinicosSigilosos`, `AgendaDisponibilidadeSaude`.
- **Submodelos comuns:** `ItemVendido`, `PagamentoParcial`, `AcompanhamentoEscolhido`, `ItemComandaMesa` (`mesa_loja.dart`), `VarianteItem` (`item_loja.dart`), `GrupoComponentesLoja` (`grupo_componentes_loja.dart`). *(Obs.: em `MensagemChat`, `historicoEdicoes` é `List<Map<String, dynamic>>`.)*

---

## 2. Checklist Obrigatório dos 4 Passos

Ao adicionar ou modificar qualquer campo, altere **sempre os quatro pontos**:

1. **Construtor:** declare o parâmetro nomeado (com padrão se não for `required`).
2. **`copyWith`:** adicione o parâmetro e resolva `campo ?? this.campo`.
3. **`toJson`:** mapeie `'campo': campo`.
4. **`fromJson`:** leitura segura com fallback contra nulos:
   ```dart
   campoString: json['campoString'] as String? ?? '',
   campoDouble: (json['campoDouble'] as num?)?.toDouble() ?? 0.0,
   campoInt: (json['campoInt'] as num?)?.toInt() ?? 0,
   campoBool: json['campoBool'] as bool? ?? false,
   campoEnum: StatusEnum.values.firstWhere(
     (e) => e.name == json['status'],
     orElse: () => StatusEnum.padrao,
   ),
   listaItens: (json['listaItens'] as List<dynamic>?)
       ?.map((e) => SubModelo.fromJson(e as Map<String, dynamic>))
       .toList() ?? const [],
   ```

---

## 3. Aviso de Cache e Migração

Sempre que alterar campos em modelos persistidos, avise o desenvolvedor para rodar no terminal:
```bash
flutter clean && flutter pub get
```
