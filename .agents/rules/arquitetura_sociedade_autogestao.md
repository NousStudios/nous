# Regra de Arquitetura: Sociedade Autogerida Interligada, Trindade e Sigilo

> Aprendizado permanente consolidado a partir da visão do criador do Nous (`/learn`).
> Todo agente que atuar neste projeto deve partir destes princípios ao projetar modelos, telas e sincronizações.

## 1. Tudo no Nous é uma Rede Social Interligada
- O Nous não é uma coleção de módulos isolados: é um **Software Universal de Autogestão Comercial e Social** onde **Cidadãos (`CPF`)**, **Perfis Profissionais / Organizações (`Loja`)**, **Pastas Sociais** e **Projetos na Ágora** se conectam diretamente.
- **Curso, Escola, Clínica ou Consultório** são extensões naturais de Perfis Profissionais e/ou Projetos, com financiamento **livre**: voluntário/gratuito, financiado por qualquer Pasta Social deliberada na Ágora, pagamento direto ou misto.
- **Perfis Profissionais Compostos:** Um Perfil Profissional (ex.: Clínica ou Escola) pode ter como membros tanto **pessoas físicas (`CPF`)** quanto **outros Perfis Profissionais** (ex.: o Perfil Profissional do Médico vinculado à Clínica).
  - Buscas de membros aceitam **CPF, CNPJ, Nome e `@username`**.
  - Em `MembroLoja`, mesclagens (`ConsolidadorConfigEOperacao`, `BackupMergeHelper`), reatividade (`SincronizadorEstadoLoja`) e remoções SEMPRE diferenciam pessoa física (`cpf:<digitos>`) de perfil profissional (`perfil:<id>`) para evitar colisões quando o mesmo CPF participa nos dois papéis.

## 2. Separação Clara do Slot 4: Ágora × Autogestão
- **Ágora** (`AutogestaoSocialView`, Slot 4 sub 0): praça de deliberação direta, saldo consolidado e voto público justificado com termo de responsabilidade e histórico imutável.
- **Autogestão** (`GovernancaGestaoView`, Slot 4 sub 1): painel operacional com **Serviços Públicos**, **Pastas Sociais**, **Projetos** e **Meus Projetos**.

## 3. A Trindade Dialética nos Serviços Públicos
- Todo Serviço Público (`ServicoPublicoDetalheView`) apresenta em destaque os **3 pilares**:
  1. **Solicitante / Usuário** (ex.: *Aluno*, *Paciente*, *Passageiro*, *Tutor*) — usa e avalia o serviço.
  2. **Prestador** (ex.: *Professor*, *Médico*, *Veterinário*, *Técnico*) — habilitado via Perfil Profissional + documentos/registros (CRM, diploma, etc.) + contrato transparente.
  3. **Gerência** (`GerenciaServicoPublicoView`) — o processo dialético transparente entre os dois: sustentabilidade econômica (Pastas/contratos/voluntariado), qualificação dos prestadores, avaliações e registro de **problemas humanos e técnicos da plataforma**, que podem ser encaminhados diretamente para votação como Projeto na **Ágora**.
- O botão **Propor Projeto** permanece disponível na tela do serviço, abaixo da Trindade.

## 4. Cargos Fixados e Timeline de Cargos
- Todo cargo assumido por um cidadão (em Perfil Profissional ou Serviço Público) é fixado no cabeçalho do Perfil Público (`CargosFixadosPerfilWidget`) e alimenta a timeline dedicada **`TipoFeedSocial.cargos`** (`ListaAtuacoesCargoWidget`, `AtuacaoCargosService`), respeitando a chave de privacidade `cargosPublicos` (e autorizações individuais por CPF).

## 5. Transparência Radical × Sigilo Estrito (Invariante de Segurança)
- **Sempre Público (Gerência e Timeline de Cargos):** economia, saldos de pastas, remunerações/contratos declarados, registros profissionais, relatórios coletivos de turma, problemas humanos/técnicos e comprovação de que um atendimento/aula ocorreu.
- **Sempre Sigiloso:** prontuários médicos (queixa, anamnese, diagnóstico, prescrição, encaminhamento), identidade do paciente para terceiros (incluindo anonimização de `avaliacaoPaciente`) e notas individuais de alunos (`NotaAvaliacaoAluno`).
- **Fail-Closed no WebSocket e na Mesclagem:** `ServidorWsMessageHandler` e `ServidorWsAutogestaoServicosHelper` sanitizam por CPF destinatário (nunca caem em broadcast bruto no `catch`), impedem alteração/hijack de consulta por terceiro não autorizado e `SaudeService.mesclarConsultasRemotas` preserva identidades imutáveis (`medicoCpf`, `pacienteCpf`, `pacienteNome`) e prontuário local.

## 6. Roteiro Vivo de Vídeos e Tutoriais
- Manter `docs/roteiro-tutorial.md` atualizado em paralelo a cada grande módulo entregue, no formato de Reels/tutoriais de até 3 minutos com personagem-guia explicando a aplicação e sua filosofia (Makhno, Plataformismo Brasileiro, Nous Studios, *Friends vs Pigs*, *Arkhein*).
