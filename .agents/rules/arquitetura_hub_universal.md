# DIRETRIZ ARQUITETURAL: NOUS HUB UNIVERSAL & ESCALABILIDADE LOCAL-FIRST

1. **Sem "Big Blob" no SQLite:** No banco local (`lib/src/features/pdv/services/loja/`), listas históricas (`pedidosLoja`, `movimentosEstoque`, `pagamentosFuncionarios`, `turnosCaixa`) ficam em tabelas SQLite próprias com consultas paginadas/filtradas por período (`LIMIT/OFFSET`) e persistência pontual. *(Em memória, o modelo `Loja` ainda mantém essas coleções por compatibilidade durante a transição gradual.)*
2. **Padrão Outbox e Latência Zero:** mutações locais gravam no SQLite e enfileiram na `outbox_eventos` para despacho assíncrono (LAN WebSocket/HTTP, futura Nuvem Soberana, adaptadores). A UI nunca trava esperando rede.
3. **Portas e Adaptadores:** A base de contratos de rede/outbox fica em `lib/src/core/services/rede/contrato_rede_e_outbox.dart` (`RoteadorHttpRedeFn` e `OutboxFilaContrato<T>`). Futuros canais externos (WhatsApp, feeds externos, nuvem federada) devem entrar via gateways/adaptadores isolados, sem acoplar o domínio.
4. **Identificadores e Idempotência:** novas entidades usam UUID v4 + timestamp monotônico UTC; sincronização e reprocessamento devem ser idempotentes (sem `DELETE NOT IN` cegos).
5. **Mídias Relativas:** proibido persistir caminho absoluto (`C:\...` ou `/data/user/0/...`). Usar caminhos relativos normalizados (`/`) com autocura em background (`ImagemService`).
