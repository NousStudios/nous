---
name: sincronizacao-contexto
description: Use at the completion of ANY implementation, refactoring, bugfix, or architectural decision to automatically update MAPA_DO_APP.md, CHANGELOG.md, and docs without touching AGENTS.md.
---

# Sincronização Contínua de Contexto e Documentação

Regra **MANDATÓRIA E AUTOMÁTICA** para todo agente atuando no ecossistema Nous. Execute sempre ao finalizar qualquer ciclo de trabalho, sem esperar solicitação do desenvolvedor.

---

## 1. Roteiro de Atualização (Onde Atualizar)

1. **Mudou tela, container, botão, aba, atalho ou comportamento visível?**
   - Atualize `MAPA_DO_APP.md` na tela correspondente (uma vez só; nunca repita a informação).
2. **Mudou regra de negócio, rede, design ou pipeline de build?**
   - Atualize o arquivo específico em `docs/`:
     - `docs/rede-local.md`: Wi-Fi, autocura, endpoints e WebSockets.
     - `docs/regras-de-negocio-pdv.md`: Vendas, estoque, caixa, mesas e financeiro.
     - `docs/design-system.md`: Cores, componentes visuais e mídias.
     - `docs/build-e-distribuicao.md`: Scripts, instaladores, APK e compilação.
     - `docs/filosofia.md`: Ontologia e política.
3. **Novo ciclo de versão ou entrega finalizada?**
   - Adicione **1 linha por mudança** no topo de `CHANGELOG.md` com a versão e data.
4. **`AGENTS.md` NUNCA deve ser inflado:**
   - Só altere o `AGENTS.md` se surgir uma regra nova inegociável de trabalho ou se uma invariante de sistema mudar. Meta: manter sempre menos de 200 linhas.

---

## 2. Build, Instaladores e Releases (Somente sob Pedido Explícito)

Conforme `AGENTS.md`: **NÃO** compile instaladores automaticamente ao fechar um ciclo. Execute o pipeline **somente quando o desenvolvedor pedir explicitamente** para atualizar `dist/` ou gerar instaladores:

1. **Antes** de compilar, revise e atualize `README.md`, `MAPA_DO_APP.md`, `docs/` e `CHANGELOG.md` de acordo com o estado atual.
2. Atualize a versão no `pubspec.yaml` (regra `0–99` por casa decimal, sempre incrementando `+build`; ex.: `1.2.11+213` → `1.2.12+214`, `1.2.99` → `1.3.0`).
3. Valide com `flutter analyze` / `flutter test` e execute o compilador:
   ```powershell
   powershell -ExecutionPolicy Bypass -File "scripts/gerar_instalador.ps1"
   ```
   O script apaga versões antigas de `dist/` e mantém apenas os 3 artefatos mais recentes (instalador Windows `.exe`, `.zip` Windows e `.apk` Android).
4. Faça o commit das alterações no Git e publique a GitHub Release correspondente no mesmo ciclo (`gh release create`), seguindo o padrão estruturado da `v1.1.55`. Detalhes em `docs/build-e-distribuicao.md`.
