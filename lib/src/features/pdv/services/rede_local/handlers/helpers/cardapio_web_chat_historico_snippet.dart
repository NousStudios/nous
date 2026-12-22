/// Fragmento modular HTML/CSS/JS para Histórico de Pedidos no Perfil do Cliente,
/// Acompanhamento ao vivo (com aviso de cancelamento + refazer) e Chat Provisório.
class CardapioWebChatHistoricoSnippet {
  CardapioWebChatHistoricoSnippet._();

  static const String css = r'''
    .tabs-perfil {
      display: flex; gap: 6px; margin-bottom: 12px;
      border-bottom: 1px solid var(--border); padding-bottom: 8px;
    }
    .tab-perfil {
      flex: 1; background: transparent; color: var(--muted);
      border: 1px solid var(--border); border-radius: 8px;
      padding: 8px; font-size: 12px; font-weight: 600; cursor: pointer;
    }
    .tab-perfil.ativa { color: var(--text); border-color: var(--text); background: #141414; }
    .step-track {
      display: flex; align-items: center; gap: 4px; margin-bottom: 10px;
      font-size: 11px;
    }
    .step-item {
      flex: 1; text-align: center; padding: 6px 4px; border-radius: 8px;
      border: 1px solid var(--border); color: var(--muted); background: #050505;
      font-weight: 600;
    }
    .step-item.ativo {
      border-color: #38bdf8; color: #38bdf8; background: #081822;
    }
    .step-item.concluido {
      border-color: var(--green); color: var(--green); background: #071b10;
    }
    .step-item.cancelado {
      border-color: var(--red); color: var(--red); background: #1c0808;
    }
    .hist-item {
      border: 1px solid var(--border); border-radius: 10px; padding: 10px;
      margin-bottom: 10px; background: #000000;
      cursor: pointer; transition: background 0.15s ease, border-color 0.15s ease, transform 0.12s ease;
    }
    .hist-item:hover {
      background: #141414; border-color: var(--text); transform: translateY(-1px);
    }
    .hist-comanda-box {
      margin: 0 auto 12px auto; width: 100%; max-width: 390px;
      overflow-y: auto; scrollbar-width: none; -ms-overflow-style: none;
    }
    .hist-comanda-box::-webkit-scrollbar { display: none; }
    #modalDetalhesPedidoWeb .modal {
      scrollbar-width: none; -ms-overflow-style: none;
    }
    #modalDetalhesPedidoWeb .modal::-webkit-scrollbar { display: none; }
    #modalDetalhesPedidoWeb .recibo-caixa {
      margin: 0 auto; text-align: left;
    }
    .st-info-box {
      border: 1px solid var(--border); border-radius: 10px; padding: 10px;
      font-size: 12px; margin-bottom: 10px; text-align: left; color: var(--text);
      background: #0a0a0a;
    }
    .st-info-box.cancelado { border-color: var(--red); color: var(--red); }
    .st-info-box.aceito { border-color: #38bdf8; color: #38bdf8; }
    .st-info-box.concluido { border-color: var(--green); color: var(--green); }
    .st-info-box.novo { border-color: #f59e0b; color: #f59e0b; }
    .hist-topo { display: flex; justify-content: space-between; align-items: center; gap: 8px; margin-bottom: 4px; }
    .st-pill {
      font-size: 10.5px; font-weight: 700; padding: 2px 8px; border-radius: 999px;
      border: 1px solid currentColor; text-transform: uppercase;
    }
    .st-novo { color: #f59e0b; }
    .st-aceito { color: #38bdf8; }
    .st-concluido { color: var(--green); }
    .st-cancelado { color: var(--red); }
    .alerta-cancelado {
      border: 1px solid var(--red); color: var(--red);
      border-radius: 10px; padding: 10px; font-size: 12px; margin-bottom: 10px;
      text-align: left;
    }
    .chat-box {
      border: 1px solid var(--border); border-radius: 10px;
      height: 220px; overflow-y: auto; padding: 10px; margin-bottom: 8px;
      display: flex; flex-direction: column; gap: 6px; background: #050505;
      text-align: left;
    }
    .msg-bolha {
      max-width: 85%; padding: 7px 10px; border-radius: 10px; font-size: 12px; line-height: 1.35;
      word-break: break-word;
    }
    .msg-cli { align-self: flex-end; background: #1f2937; border: 1px solid #374151; color: var(--text); }
    .msg-loja { align-self: flex-start; background: #111111; border: 1px solid var(--border); color: var(--text); }
    .msg-meta { font-size: 10px; color: var(--muted); margin-top: 2px; }
    .chat-envio { display: flex; gap: 6px; }
    .chat-envio input { margin: 0; flex: 1; }
    .btn-mini {
      background: transparent; color: var(--text); border: 1px solid var(--border);
      border-radius: 8px; padding: 6px 10px; font-size: 11.5px; cursor: pointer;
    }
    .btn-mini:hover { border-color: var(--text); }
    .btn-mini.perigo { color: var(--red); border-color: var(--red); }
  ''';

  static const String modaisHtml = r'''
  <div id="modalDetalhesPedidoWeb" class="modal-bg">
    <div class="modal">
      <div style="display:flex;justify-content:space-between;align-items:center;gap:8px;margin-bottom:10px">
        <h3 id="detPedidoTitulo" style="margin:0">Pedido</h3>
        <span id="detPedidoBadge" class="st-pill st-novo">NOVO</span>
      </div>
      <div id="detPedidoEtapas" class="step-track"></div>
      <div id="detPedidoInfoStatus" class="st-info-box novo"></div>
      <div id="detPedidoComanda" class="hist-comanda-box"></div>
      <div style="font-size:11.5px;color:var(--muted);margin-bottom:8px;text-align:center">
        Precisa tirar dúvida ou reportar algum problema neste pedido?
      </div>
      <div class="row-btns" style="flex-wrap:wrap">
        <button type="button" class="btn-sec" onclick="voltarDoDetalheParaHistorico()">Voltar</button>
        <button type="button" class="btn-sec" onclick="refazerPedidoDoDetalhe()">↻ Refazer</button>
        <button type="button" id="btnWhatsappDetalhe" class="btn-sec" style="display:none" onclick="enviarDetalhePedidoWhatsapp()">📲 WhatsApp</button>
        <button type="button" class="btn-primario" style="flex:1;min-width:160px" onclick="reportarProblemaPedidoDetalhe()">⚠ Reportar / Falar com a loja</button>
      </div>
    </div>
  </div>

  <div id="modalChatPedido" class="modal-bg">
    <div class="modal">
      <div style="display:flex;justify-content:space-between;align-items:center;gap:8px;margin-bottom:8px">
        <h3 id="chatTitulo" style="margin:0">Pedido</h3>
        <span id="chatStatusBadge" class="st-pill st-novo">NOVO</span>
      </div>
      <div id="chatEtapas" class="step-track"></div>
      <div id="chatAlertaCancelado" class="alerta-cancelado" style="display:none"></div>
      <div id="chatMensagens" class="chat-box">
        <div style="color:var(--muted);font-size:12px;text-align:center;margin:auto">Nenhuma mensagem ainda. Fale com a loja por aqui.</div>
      </div>
      <div class="chat-envio">
        <input id="chatInputTexto" class="campo" placeholder="Escreva uma mensagem para a loja..." maxlength="1000" />
        <button class="btn-mini" onclick="enviarMensagemChatWeb()">Enviar</button>
      </div>
      <div id="chatErro" class="erro-txt"></div>
      <div class="row-btns">
        <button class="btn-sec" onclick="fecharModalChatPedido()">Fechar</button>
        <button id="btnRefazerNoChat" class="btn-primario" style="flex:1;display:none" onclick="refazerPedidoAtual()">Refazer / Ajustar Pedido</button>
      </div>
    </div>
  </div>
  ''';

  static const String js = r'''
    const CHAVE_PEDIDOS_WEB = 'nous_web_pedidos';
    let pedidoChatAtual = null;
    let pedidoChatResumo = null;
    let pedidoDetalheAtual = null;
    let timerPollingChat = null;

    function lerPedidosSalvos() {
      try {
        const lista = JSON.parse(localStorage.getItem(CHAVE_PEDIDOS_WEB) || '[]');
        return Array.isArray(lista) ? lista : [];
      } catch (_) { return []; }
    }

    function salvarPedidoNoHistorico(pedidoId, token, numero) {
      if (!pedidoId || !token) return;
      const atual = lerPedidosSalvos().filter(p => p.pedidoId !== pedidoId);
      atual.unshift({ pedidoId, token, numero, dataHora: new Date().toISOString() });
      try {
        localStorage.setItem(CHAVE_PEDIDOS_WEB, JSON.stringify(atual.slice(0, 40)));
      } catch (_) {}
    }

    function rotuloStatus(st) {
      const m = { novo: 'Novo', aceito: 'Aceito / Em preparo', concluido: 'Concluído', cancelado: 'Cancelado' };
      return m[st] || st || 'Novo';
    }

    function alternarAbaPerfil(aba) {
      const boxDados = document.getElementById('abaPerfilDados');
      const boxHist = document.getElementById('abaPerfilHistorico');
      const tabDados = document.getElementById('tabPerfilDados');
      const tabHist = document.getElementById('tabPerfilHistorico');
      if (!boxDados || !boxHist) return;
      const ehHist = aba === 'historico';
      boxDados.style.display = ehHist ? 'none' : 'block';
      boxHist.style.display = ehHist ? 'block' : 'none';
      tabDados.className = 'tab-perfil' + (!ehHist ? ' ativa' : '');
      tabHist.className = 'tab-perfil' + (ehHist ? ' ativa' : '');
      if (ehHist) carregarHistoricoPedidosWeb();
    }

    async function carregarHistoricoPedidosWeb() {
      const cont = document.getElementById('listaHistoricoPedidos');
      if (!cont) return;
      const salvos = lerPedidosSalvos();
      if (!salvos.length) {
        cont.innerHTML = '<div style="text-align:center;color:var(--muted);padding:18px;font-size:12px">Você ainda não fez pedidos neste navegador.</div>';
        return;
      }
      cont.innerHTML = '<div style="text-align:center;color:var(--muted);padding:14px;font-size:12px">Atualizando pedidos...</div>';
      try {
        const resp = await fetch('/api/web/pedidos/historico' + window.location.search, {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({ itens: salvos.map(p => ({ pedidoId: p.pedidoId, token: p.token })) }),
        });
        const data = await resp.json();
        const lista = (data && data.sucesso && Array.isArray(data.pedidos)) ? data.pedidos : [];
        if (!lista.length) {
          cont.innerHTML = '<div style="text-align:center;color:var(--muted);padding:18px;font-size:12px">Nenhum pedido localizado para esta loja.</div>';
          return;
        }
        const mapaTok = {};
        salvos.forEach(s => { mapaTok[s.pedidoId] = s.token; });
        cont.innerHTML = '';
        lista.forEach((p) => {
          const tok = mapaTok[p.pedidoId] || '';
          const dt = p.dataHora ? new Date(p.dataHora) : null;
          const dtFmt = dt ? dt.toLocaleString('pt-BR', { day: '2-digit', month: '2-digit', hour: '2-digit', minute: '2-digit' }) : '';
          const card = document.createElement('div');
          card.className = 'hist-item';
          card.innerHTML = `
            <div class="hist-topo">
              <strong style="font-size:13px">Pedido #${String(p.numero).padStart(4, '0')}</strong>
              <span class="st-pill st-${escapeHtml(p.status)}">${escapeHtml(rotuloStatus(p.status))}</span>
            </div>
            <div style="font-size:11.5px;color:var(--muted);margin-bottom:4px">${escapeHtml(dtFmt)} • ${escapeHtml(p.produtoNome || '')}</div>
            <div style="font-size:12.5px;font-weight:700;margin-bottom:6px">${brl(p.valor)}</div>
            ${p.status === 'cancelado' ? `<div style="font-size:11.5px;color:var(--red);margin-bottom:6px">Cancelado${p.motivoCancelamento ? ': ' + escapeHtml(p.motivoCancelamento) : '. Fale com a loja para negociar ou refaça o pedido.'}</div>` : ''}
            <div style="display:flex;gap:6px;flex-wrap:wrap">
              <button type="button" class="btn-mini">💬 Chat / Status</button>
              <button type="button" class="btn-mini">↻ Refazer</button>
            </div>
          `;
          card.onclick = () => {
            fecharModalCliente();
            abrirDetalhesPedidoWeb(p.pedidoId, tok, p.numero, p);
          };
          const btns = card.querySelectorAll('button');
          btns[0].onclick = (e) => {
            e.stopPropagation();
            fecharModalCliente();
            abrirChatPedido(p.pedidoId, tok, p.numero, p);
          };
          btns[1].onclick = (e) => {
            e.stopPropagation();
            fecharModalCliente();
            aplicarItensNoCarrinho(p.itens || []);
          };
          cont.appendChild(card);
        });
      } catch (_) {
        cont.innerHTML = '<div style="text-align:center;color:var(--red);padding:14px;font-size:12px">Erro ao carregar histórico.</div>';
      }
    }

    function aplicarItensNoCarrinho(itens) {
      if (!Array.isArray(itens) || !itens.length) return;
      carrinho = itens.map(it => {
        const ops = Array.isArray(it.opcoes) ? it.opcoes : [];
        const extra = ops.reduce((s, o) => s + Number(o.precoAdicional || 0), 0);
        const base = Number(it.precoBase || 0);
        return {
          itemId: it.itemId,
          categoriaId: it.categoriaId || '',
          nome: it.nome || 'Item',
          precoBase: base,
          precoUnitario: base + extra,
          quantidade: Number(it.quantidade || 1),
          comentario: it.comentario || '',
          opcoes: ops.map(o => ({ opcaoId: o.opcaoId, nome: o.nome, precoAdicional: Number(o.precoAdicional || 0) })),
        };
      });
      renderizarComanda();
      window.scrollTo({ top: 0, behavior: 'smooth' });
    }

    function refazerPedidoAtual() {
      if (pedidoChatResumo && Array.isArray(pedidoChatResumo.itens)) {
        aplicarItensNoCarrinho(pedidoChatResumo.itens);
        fecharModalChatPedido();
      }
    }

    function renderizarEtapasPedido(elId, status) {
      const el = document.getElementById(elId);
      if (!el) return;
      if (status === 'cancelado') {
        el.innerHTML = `<div class="step-item cancelado">✕ Pedido Cancelado</div>`;
        return;
      }
      const c1 = status === 'novo' ? 'ativo' : 'concluido';
      const c2 = status === 'aceito' ? 'ativo' : (status === 'concluido' ? 'concluido' : '');
      const c3 = status === 'concluido' ? 'concluido' : '';
      el.innerHTML = `
        <div class="step-item ${c1}">1. Recebido</div>
        <div class="step-item ${c2}">2. Em preparo</div>
        <div class="step-item ${c3}">3. Concluído</div>
      `;
    }

    function descricaoStatusDetalhada(st, motivo) {
      if (st === 'cancelado') {
        return 'Este pedido foi cancelado pela loja'
          + (motivo ? `: ${motivo}` : '.')
          + ' Você pode reportar ou conversar com a loja, ou refazer o pedido.';
      }
      if (st === 'aceito') {
        return 'Seu pedido foi aceito e está em preparo na loja.';
      }
      if (st === 'concluido') {
        return 'Pedido concluído! Se houve algum problema, use o botão abaixo para reportar à loja.';
      }
      return 'Pedido recebido e aguardando confirmação da loja.';
    }

    function montarReciboPadraoNousDePedido(p) {
      const loja = (catalogo && catalogo.loja) ? catalogo.loja : {};
      const dt = p.dataHora ? new Date(p.dataHora) : null;
      const dtFmt = dt ? dt.toLocaleString('pt-BR', { day: '2-digit', month: '2-digit', year: 'numeric', hour: '2-digit', minute: '2-digit' }) : '';
      const numFmt = '#' + String(p.numero || '').padStart(4, '0');
      const itens = Array.isArray(p.itens) ? p.itens : [];
      let subtotal = 0;

      const itensHtml = itens.length
        ? itens.map((it) => {
            const qtd = Number(it.quantidade || 1);
            const baseUnit = Number(it.precoBase || 0);
            const subBase = baseUnit * qtd;
            subtotal += subBase;
            const ops = Array.isArray(it.opcoes) ? it.opcoes : [];
            const opsHtml = ops.map((op) => {
              const subOp = Number(op.precoAdicional || 0) * qtd;
              subtotal += subOp;
              return `<div class="recibo-row recibo-item-extra"><span>+ 1x ${escapeHtml(op.nome || '')} por unidade</span><span>${brl(subOp)}</span></div>`;
            }).join('');
            const obsHtml = it.comentario
              ? `<div class="recibo-item-extra">Obs: ${escapeHtml(it.comentario)}</div>`
              : '';
            return `
              <div style="margin-bottom:8px">
                <div class="recibo-row"><span>${qtd}x ${escapeHtml(it.nome || 'Item')}</span><span style="flex-shrink:0">${brl(subBase)}</span></div>
                ${opsHtml}
                ${obsHtml}
              </div>
            `;
          }).join('')
        : '<div class="recibo-centro" style="color:var(--muted);padding:6px 0">Sem itens registrados</div>';

      const frete = Number(p.frete || 0);
      const total = Number(p.valor != null ? p.valor : (subtotal + frete));
      const troco = Number(p.troco || 0);
      const pagLinha = p.formaPagamento
        ? `<div class="recibo-row" style="margin-top:4px"><span class="recibo-row-lbl">${escapeHtml(p.formaPagamento)}</span><span class="recibo-row-val">${brl(total)}</span></div>`
        : '';
      const trocoLinha = troco > 0
        ? `<div class="recibo-row recibo-item-extra" style="padding-left:0"><span>Troco para</span><span>${brl(total + troco)}</span></div><div class="recibo-row recibo-item-extra" style="padding-left:0"><span>Troco</span><span>${brl(troco)}</span></div>`
        : '';
      const obsLinha = p.comentario
        ? `<div class="recibo-item-extra" style="padding-left:0;margin-top:6px">Obs: ${escapeHtml(p.comentario)}</div>`
        : '';

      return `
        <div class="recibo-caixa">
          <div class="recibo-centro">
            <div class="recibo-loja">${escapeHtml(loja.nome || 'Loja')}</div>
            ${loja.cnpj ? `<div class="recibo-sub">CNPJ: ${escapeHtml(loja.cnpj)}</div>` : ''}
          </div>
          <hr class="recibo-hr" />
          <div class="recibo-centro">
            <div style="font-weight:700">Pedido ${numFmt}</div>
            ${dtFmt ? `<div class="recibo-sub">Data: ${escapeHtml(dtFmt)}</div>` : ''}
          </div>
          <hr class="recibo-hr" />
          <div class="recibo-centro" style="font-weight:700;margin-bottom:8px">ITENS</div>
          ${itensHtml}
          <hr class="recibo-hr" />
          <div class="recibo-row"><span>Subtotal</span><span>${brl(subtotal)}</span></div>
          <div class="recibo-row"><span>Frete</span><span>${frete > 0 ? brl(frete) : 'Grátis / A combinar'}</span></div>
          <div class="recibo-row recibo-total"><span>TOTAL</span><span>${brl(total)}</span></div>
          ${pagLinha}
          ${trocoLinha}
          ${obsLinha}
          <div class="recibo-rodape">nousstudios.com.br</div>
        </div>
      `;
    }

    function renderizarDetalhesPedidoWeb(p) {
      const st = p.status || 'novo';
      document.getElementById('detPedidoTitulo').textContent =
        `Pedido #${String(p.numero || '').padStart(4, '0')}`;
      const badge = document.getElementById('detPedidoBadge');
      badge.className = 'st-pill st-' + st;
      badge.textContent = rotuloStatus(st).toUpperCase();

      renderizarEtapasPedido('detPedidoEtapas', st);
      const info = document.getElementById('detPedidoInfoStatus');
      info.className = 'st-info-box ' + st;
      info.textContent = descricaoStatusDetalhada(st, p.motivoCancelamento || '');

      const comandaBox = document.getElementById('detPedidoComanda');
      comandaBox.innerHTML = montarReciboPadraoNousDePedido(p);

      const btnWa = document.getElementById('btnWhatsappDetalhe');
      if (btnWa) {
        btnWa.style.display = obterTelefoneWhatsappLoja() ? 'block' : 'none';
      }
    }

    function enviarDetalhePedidoWhatsapp() {
      const p = pedidoDetalheAtual?.resumo;
      if (!p) return;
      abrirWhatsappPedidoWeb(p.comanda || `Pedido #${String(p.numero || '').padStart(4, '0')}`);
    }

    async function abrirDetalhesPedidoWeb(pedidoId, token, numero, resumoInicial) {
      pedidoDetalheAtual = { pedidoId, token, numero, resumo: resumoInicial || null };
      if (resumoInicial) renderizarDetalhesPedidoWeb(resumoInicial);
      document.getElementById('modalDetalhesPedidoWeb').classList.add('aberto');
      try {
        const qs = `pedidoId=${encodeURIComponent(pedidoId)}&token=${encodeURIComponent(token)}`;
        const resp = await fetch('/api/web/pedido/status?' + qs);
        const data = await resp.json();
        if (data && data.sucesso && data.pedido && pedidoDetalheAtual && pedidoDetalheAtual.pedidoId === pedidoId) {
          pedidoDetalheAtual.resumo = data.pedido;
          renderizarDetalhesPedidoWeb(data.pedido);
        }
      } catch (_) {}
    }

    function fecharModalDetalhesPedidoWeb() {
      document.getElementById('modalDetalhesPedidoWeb').classList.remove('aberto');
    }

    function voltarDoDetalheParaHistorico() {
      fecharModalDetalhesPedidoWeb();
      abrirModalClienteSomentePerfil();
      alternarAbaPerfil('historico');
    }

    function refazerPedidoDoDetalhe() {
      if (pedidoDetalheAtual && pedidoDetalheAtual.resumo && Array.isArray(pedidoDetalheAtual.resumo.itens)) {
        fecharModalDetalhesPedidoWeb();
        aplicarItensNoCarrinho(pedidoDetalheAtual.resumo.itens);
      }
    }

    function reportarProblemaPedidoDetalhe() {
      if (!pedidoDetalheAtual) return;
      const { pedidoId, token, numero, resumo } = pedidoDetalheAtual;
      fecharModalDetalhesPedidoWeb();
      abrirChatPedido(pedidoId, token, numero, resumo);
      const inp = document.getElementById('chatInputTexto');
      if (inp) {
        inp.placeholder = `Descreva sua dúvida ou problema sobre o pedido #${String(numero || '').padStart(4, '0')}...`;
        inp.focus();
      }
    }

    function abrirChatPedido(pedidoId, token, numero, resumoInicial) {
      pedidoChatAtual = { pedidoId, token, numero };
      pedidoChatResumo = resumoInicial || null;
      document.getElementById('chatTitulo').textContent = `Pedido #${String(numero || '').padStart(4, '0')}`;
      document.getElementById('chatErro').textContent = '';
      document.getElementById('modalChatPedido').classList.add('aberto');
      atualizarStatusEMensagensChat();
      if (timerPollingChat) clearInterval(timerPollingChat);
      timerPollingChat = setInterval(atualizarStatusEMensagensChat, 6000);
    }

    function fecharModalChatPedido() {
      document.getElementById('modalChatPedido').classList.remove('aberto');
      if (timerPollingChat) { clearInterval(timerPollingChat); timerPollingChat = null; }
    }

    async function atualizarStatusEMensagensChat() {
      if (!pedidoChatAtual) return;
      const { pedidoId, token } = pedidoChatAtual;
      try {
        const qs = `pedidoId=${encodeURIComponent(pedidoId)}&token=${encodeURIComponent(token)}`;
        const [rSt, rMsg] = await Promise.all([
          fetch('/api/web/pedido/status?' + qs),
          fetch('/api/web/pedido/mensagens?' + qs),
        ]);
        const dSt = await rSt.json();
        if (dSt && dSt.sucesso && dSt.pedido) {
          pedidoChatResumo = dSt.pedido;
          const st = dSt.pedido.status || 'novo';
          const badge = document.getElementById('chatStatusBadge');
          badge.className = 'st-pill st-' + st;
          badge.textContent = rotuloStatus(st).toUpperCase();
          renderizarEtapasPedido('chatEtapas', st);

          const alerta = document.getElementById('chatAlertaCancelado');
          const btnRef = document.getElementById('btnRefazerNoChat');
          if (st === 'cancelado') {
            alerta.style.display = 'block';
            alerta.textContent = 'Este pedido foi cancelado pela loja'
              + (dSt.pedido.motivoCancelamento ? `: ${dSt.pedido.motivoCancelamento}` : '.')
              + ' Você pode conversar abaixo para negociar ou refazer o pedido.';
            btnRef.style.display = 'block';
          } else {
            alerta.style.display = 'none';
            btnRef.style.display = 'none';
          }
        }
        const dMsg = await rMsg.json();
        if (dMsg && dMsg.sucesso && Array.isArray(dMsg.mensagens)) {
          const box = document.getElementById('chatMensagens');
          if (!dMsg.mensagens.length) {
            box.innerHTML = '<div style="color:var(--muted);font-size:12px;text-align:center;margin:auto">Nenhuma mensagem ainda. Fale com a loja por aqui.</div>';
          } else {
            box.innerHTML = dMsg.mensagens.map(m => {
              const cls = m.enviadaPeloCliente ? 'msg-cli' : 'msg-loja';
              const hr = m.dataHora ? new Date(m.dataHora).toLocaleTimeString('pt-BR', { hour: '2-digit', minute: '2-digit' }) : '';
              return `<div class="msg-bolha ${cls}"><div>${escapeHtml(m.texto)}</div><div class="msg-meta">${escapeHtml(m.autorNome || '')} • ${hr}</div></div>`;
            }).join('');
            box.scrollTop = box.scrollHeight;
          }
        }
      } catch (_) {}
    }

    async function enviarMensagemChatWeb() {
      if (!pedidoChatAtual) return;
      const inp = document.getElementById('chatInputTexto');
      const err = document.getElementById('chatErro');
      const texto = (inp.value || '').trim();
      if (!texto) return;
      err.textContent = '';
      inp.disabled = true;
      try {
        const resp = await fetch('/api/web/pedido/mensagem' + window.location.search, {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({ pedidoId: pedidoChatAtual.pedidoId, token: pedidoChatAtual.token, texto }),
        });
        const data = await resp.json();
        if (!data.sucesso) {
          err.textContent = data.mensagem || 'Não foi possível enviar.';
          return;
        }
        inp.value = '';
        await atualizarStatusEMensagensChat();
      } catch (_) {
        err.textContent = 'Erro de conexão ao enviar mensagem.';
      } finally {
        inp.disabled = false;
        inp.focus();
      }
    }
  ''';
}
