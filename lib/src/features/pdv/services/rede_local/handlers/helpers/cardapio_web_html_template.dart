/// Template HTML/CSS/JS soberano do Cardápio Web ("Anota Aí" do Nous),
/// servido diretamente pelo ServidorRedeLocal do balcão (via LAN ou túnel Cloudflare).
class CardapioWebHtmlTemplate {
  CardapioWebHtmlTemplate._();

  static const String html = r'''<!DOCTYPE html>
<html lang="pt-BR">
<head>
  <meta charset="UTF-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no" />
  <title>Cardápio • Nous</title>
  <style>
    :root {
      --bg: #080808;
      --card: #111111;
      --border: #2a2a2a;
      --text: #f5f5f5;
      --muted: #a0a0a0;
      --accent: #f5f5f5;
      --accent-text: #080808;
      --green: #22c55e;
      --red: #ef4444;
    }
    * { box-sizing: border-box; margin: 0; padding: 0; }
    body {
      background: var(--bg);
      color: var(--text);
      font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif;
      min-height: 100vh;
      padding-bottom: 130px;
    }
    .container { max-width: 980px; margin: 0 auto; padding: 20px 16px; }
    .header {
      text-align: center;
      padding-bottom: 18px;
      border-bottom: 1px solid var(--border);
      margin-bottom: 16px;
    }
    .logo {
      width: 82px; height: 82px; border-radius: 50%;
      object-fit: cover; border: 2px solid var(--border);
      background: #181818; margin: 0 auto 10px; display: block;
    }
    .segmento { font-size: 12px; color: var(--muted); margin-bottom: 4px; }
    .nome-loja { font-size: 22px; font-weight: 700; margin-bottom: 8px; }
    .meta-row {
      display: flex; justify-content: center; align-items: center;
      gap: 10px; flex-wrap: wrap; font-size: 12px; color: var(--muted);
      margin-bottom: 6px;
    }
    .badge {
      padding: 3px 10px; border-radius: 999px; font-weight: 600; font-size: 11px;
      border: 1px solid currentColor;
    }
    .badge.aberta { color: var(--green); }
    .badge.fechada { color: var(--red); }
    .layout {
      display: grid;
      grid-template-columns: 1fr;
      gap: 18px;
    }
    @media (min-width: 820px) {
      .layout { grid-template-columns: 1.45fr 1fr; align-items: start; }
      body { padding-bottom: 32px; }
    }
    .chips {
      display: flex; gap: 8px; overflow-x: auto; padding-bottom: 8px; margin-bottom: 10px;
    }
    .chip {
      background: transparent; color: var(--muted); border: 1px solid var(--border);
      padding: 6px 14px; border-radius: 10px; font-size: 12px; cursor: pointer;
      white-space: nowrap;
    }
    .chip.ativo {
      background: #1c1c1c; color: var(--text); border-color: var(--text); font-weight: 600;
    }
    .busca {
      width: 100%; background: var(--card); color: var(--text);
      border: 1px solid var(--border); border-radius: 10px;
      padding: 11px 14px; font-size: 13px; margin-bottom: 12px; outline: none;
    }
    .busca:focus { border-color: var(--text); }
    .itens { display: flex; flex-direction: column; gap: 10px; }
    .item-card {
      display: flex; align-items: center; gap: 12px;
      background: var(--card); border: 1px solid var(--border);
      border-radius: 12px; padding: 12px;
    }
    .item-img {
      width: 52px; height: 52px; border-radius: 10px; object-fit: cover;
      background: #1b1b1b; flex-shrink: 0;
    }
    .item-info { flex: 1; min-width: 0; }
    .item-nome { font-size: 14px; font-weight: 600; margin-bottom: 3px; }
    .item-desc { font-size: 12px; color: var(--muted); margin-bottom: 4px; }
    .item-preco { font-size: 13px; font-weight: 700; }
    .btn-pedir {
      background: transparent; color: var(--text); border: 1px solid var(--border);
      border-radius: 8px; padding: 8px 14px; font-size: 12px; font-weight: 600;
      cursor: pointer; flex-shrink: 0;
    }
    .btn-pedir:hover { border-color: var(--text); background: #1d1d1d; }
    .comanda-painel {
      background: var(--card); border: 1px solid var(--border);
      border-radius: 14px; padding: 14px; position: sticky; top: 16px;
    }
    .comanda-titulo {
      font-size: 14px; font-weight: 700; margin-bottom: 10px;
      display: flex; justify-content: space-between; align-items: center;
    }
    .comanda-lista { display: flex; flex-direction: column; gap: 8px; margin-bottom: 10px; }
    .comanda-linha {
      border-bottom: 1px dashed var(--border); padding-bottom: 8px;
      font-size: 12px;
    }
    .comanda-topo {
      display: flex; justify-content: space-between; align-items: center; gap: 8px;
    }
    .qtd-ctrl { display: flex; align-items: center; gap: 6px; margin-top: 6px; }
    .btn-qtd {
      width: 24px; height: 24px; border-radius: 6px; border: 1px solid var(--border);
      background: #1a1a1a; color: var(--text); cursor: pointer; font-weight: 700;
    }
    .comanda-obs { color: var(--muted); font-size: 11px; margin-top: 3px; font-style: italic; }
    .comanda-preview {
      background: #0c0c0c; border: 1px solid var(--border); border-radius: 8px;
      padding: 10px; font-family: monospace; font-size: 11px; color: #d4d4d4;
      white-space: pre-wrap; max-height: 180px; overflow-y: auto; margin-bottom: 10px;
    }
    .barra-mobile {
      position: fixed; left: 0; right: 0; bottom: 0;
      background: #0e0e0e; border-top: 1px solid var(--border);
      padding: 12px 16px; z-index: 20;
    }
    @media (min-width: 820px) { .barra-mobile { display: none; } }
    .btn-primario {
      width: 100%; background: var(--accent); color: var(--accent-text);
      border: none; border-radius: 10px; padding: 12px; font-size: 13px;
      font-weight: 700; cursor: pointer;
    }
    .btn-primario:disabled { opacity: 0.45; cursor: not-allowed; }
    .modal-bg {
      position: fixed; inset: 0; background: rgba(0,0,0,0.78);
      display: none; align-items: center; justify-content: center; padding: 16px; z-index: 50;
    }
    .modal-bg.aberto { display: flex; }
    .modal {
      width: 100%; max-width: 460px; max-height: 90vh; overflow-y: auto;
      background: #121212; border: 1px solid var(--border);
      border-radius: 16px; padding: 18px;
    }
    .modal h3 { font-size: 16px; margin-bottom: 8px; }
    .campo {
      width: 100%; background: #0a0a0a; color: var(--text);
      border: 1px solid var(--border); border-radius: 8px;
      padding: 10px 12px; font-size: 13px; margin-top: 6px; margin-bottom: 10px;
    }
    .label { font-size: 12px; color: var(--muted); display: block; margin-top: 6px; }
    .grupo-box {
      border: 1px solid var(--border); border-radius: 10px; padding: 10px; margin-bottom: 10px;
    }
    .opcao-row {
      display: flex; justify-content: space-between; align-items: center;
      padding: 5px 0; font-size: 13px;
    }
    .row-btns { display: flex; gap: 8px; margin-top: 10px; }
    .btn-sec {
      flex: 1; background: transparent; color: var(--text);
      border: 1px solid var(--border); border-radius: 10px; padding: 11px;
      font-size: 13px; cursor: pointer;
    }
    .erro-txt { color: var(--red); font-size: 12px; margin-top: 6px; }
    .ok-box { text-align: center; padding: 14px 4px; }
  </style>
</head>
<body>
  <div class="container">
    <div class="header">
      <img id="lojaLogo" class="logo" alt="Logo" style="display:none" />
      <div id="lojaSegmento" class="segmento">Restaurante</div>
      <div id="lojaNome" class="nome-loja">Carregando cardápio...</div>
      <div class="meta-row">
        <span id="lojaStatus" class="badge">...</span>
        <span id="lojaHorario"></span>
      </div>
      <div id="lojaEndereco" class="meta-row"></div>
      <div id="lojaContato" class="meta-row"></div>
    </div>

    <div class="layout">
      <div>
        <div id="chipsCategorias" class="chips"></div>
        <input id="campoBusca" class="busca" placeholder="Pesquisar itens no cardápio..." />
        <div id="listaItens" class="itens"></div>
      </div>

      <div class="comanda-painel">
        <div class="comanda-titulo">
          <span>Comanda em Tempo Real</span>
          <span id="comandaTotalTopo">R$ 0,00</span>
        </div>
        <div id="comandaItens" class="comanda-lista">
          <div style="font-size:12px;color:var(--muted)">Nenhum item adicionado ainda.</div>
        </div>
        <div id="comandaPreview" class="comanda-preview" style="display:none"></div>
        <label class="label">Comentário geral do pedido (opcional)</label>
        <input id="obsGeral" class="campo" placeholder="Ex: Troco para R$ 50, tocar campainha..." />
        <button id="btnDespacharDesktop" class="btn-primario" disabled>Despachar Pedido</button>
      </div>
    </div>
  </div>

  <div class="barra-mobile">
    <div style="display:flex;justify-content:space-between;font-size:13px;margin-bottom:8px">
      <strong id="mobileTotal">Total: R$ 0,00</strong>
      <span id="mobileQtd" style="color:var(--muted)">0 itens selecionados</span>
    </div>
    <button id="btnDespacharMobile" class="btn-primario" disabled>Despachar Pedido</button>
  </div>

  <div id="modalItem" class="modal-bg">
    <div class="modal">
      <h3 id="modalItemTitulo">Item</h3>
      <div id="modalItemDesc" style="font-size:12px;color:var(--muted);margin-bottom:10px"></div>
      <div id="modalItemGrupos"></div>
      <label class="label">Quantidade</label>
      <div class="qtd-ctrl" style="margin-bottom:10px">
        <button class="btn-qtd" onclick="alterarQtdModal(-1)">-</button>
        <strong id="modalItemQtd" style="min-width:24px;text-align:center">1</strong>
        <button class="btn-qtd" onclick="alterarQtdModal(1)">+</button>
      </div>
      <label class="label">Comentário deste item (opcional)</label>
      <input id="modalItemObs" class="campo" placeholder="Ex: Sem cebola, caprichar no molho..." />
      <div id="modalItemErro" class="erro-txt"></div>
      <div class="row-btns">
        <button class="btn-sec" onclick="fecharModalItem()">Cancelar</button>
        <button class="btn-primario" style="flex:1" onclick="confirmarItemModal()">Adicionar à Comanda</button>
      </div>
    </div>
  </div>

  <div id="modalCliente" class="modal-bg">
    <div class="modal">
      <h3>Seus Dados para o Pedido</h3>
      <div style="font-size:12px;color:var(--muted);margin-bottom:8px">
        Seus dados ficam salvos neste navegador para os próximos pedidos.
      </div>
      <label class="label">Nome *</label>
      <input id="cliNome" class="campo" placeholder="Seu nome completo" />
      <label class="label">Telefone / WhatsApp *</label>
      <input id="cliTelefone" class="campo" placeholder="(00) 00000-0000" />
      <label class="label">Tipo de entrega</label>
      <select id="cliTipoEntrega" class="campo" onchange="alternarCamposEntrega()">
        <option value="entrega">Entrega no endereço</option>
        <option value="retirada">Retirar no balcão</option>
      </select>
      <div id="boxEndereco">
        <label class="label">Endereço completo *</label>
        <input id="cliEndereco" class="campo" placeholder="Rua, número, bairro, complemento" />
        <label class="label">CEP</label>
        <input id="cliCep" class="campo" placeholder="00000-000" />
      </div>
      <label class="label">Forma de pagamento</label>
      <select id="cliPagamento" class="campo"></select>
      <label class="label">Comentário final do pedido</label>
      <input id="cliObsFinal" class="campo" placeholder="Observações adicionais..." />
      <div id="modalClienteErro" class="erro-txt"></div>
      <div class="row-btns">
        <button class="btn-sec" onclick="fecharModalCliente()">Voltar</button>
        <button id="btnConfirmarEnvio" class="btn-primario" style="flex:1" onclick="enviarPedidoFinal()">Enviar ao Balcão</button>
      </div>
    </div>
  </div>

  <div id="modalConfirmado" class="modal-bg">
    <div class="modal ok-box">
      <h3 style="color:var(--green);margin-bottom:8px">Pedido Enviado!</h3>
      <p id="confirmadoTexto" style="font-size:13px;margin-bottom:12px"></p>
      <div id="confirmadoComanda" class="comanda-preview" style="text-align:left"></div>
      <button class="btn-primario" onclick="fecharConfirmado()">Fazer Novo Pedido</button>
    </div>
  </div>

  <script>
    let catalogo = null;
    let categoriaAtiva = 'Todos';
    let carrinho = [];
    let itemEmEdicao = null;
    let qtdModal = 1;

    const brl = (v) => 'R$ ' + Number(v || 0).toFixed(2).replace('.', ',');

    async function carregarCatalogo() {
      const resp = await fetch('/api/web/catalogo' + window.location.search);
      const data = await resp.json();
      if (!data.sucesso) {
        document.getElementById('lojaNome').textContent = data.mensagem || 'Loja indisponível';
        return;
      }
      catalogo = data;
      renderizarCabecalho();
      renderizarCategorias();
      renderizarItens();
      carregarDadosClienteSalvos();
    }

    function renderizarCabecalho() {
      const l = catalogo.loja;
      document.title = l.nome + ' • Cardápio';
      document.getElementById('lojaSegmento').textContent = l.segmento || 'Restaurante';
      document.getElementById('lojaNome').textContent = l.nome;
      if (l.logo) {
        const img = document.getElementById('lojaLogo');
        img.src = '/api/imagem?caminho=' + encodeURIComponent(l.logo);
        img.style.display = 'block';
      }
      const st = document.getElementById('lojaStatus');
      st.textContent = l.aberta ? 'Aberta' : 'Fechada';
      st.className = 'badge ' + (l.aberta ? 'aberta' : 'fechada');
      document.getElementById('lojaHorario').textContent = l.horario || '';
      document.getElementById('lojaEndereco').textContent = l.endereco || '';
      document.getElementById('lojaContato').textContent =
        [l.cnpj ? 'CNPJ: ' + l.cnpj : '', l.telefone ? 'Tel: ' + l.telefone : ''].filter(Boolean).join(' • ');

      const selPag = document.getElementById('cliPagamento');
      selPag.innerHTML = '';
      (catalogo.formasPagamento || ['Pix', 'Dinheiro', 'Cartão']).forEach((f) => {
        const opt = document.createElement('option');
        opt.value = f; opt.textContent = f;
        selPag.appendChild(opt);
      });
    }

    function renderizarCategorias() {
      const box = document.getElementById('chipsCategorias');
      const nomes = ['Todos', ...(catalogo.categorias || []).map(c => c.nome)];
      box.innerHTML = '';
      nomes.forEach((nome) => {
        const btn = document.createElement('button');
        btn.className = 'chip' + (categoriaAtiva === nome ? ' ativo' : '');
        btn.textContent = nome;
        btn.onclick = () => { categoriaAtiva = nome; renderizarCategorias(); renderizarItens(); };
        box.appendChild(btn);
      });
    }

    function renderizarItens() {
      const busca = (document.getElementById('campoBusca').value || '').trim().toLowerCase();
      const box = document.getElementById('listaItens');
      box.innerHTML = '';
      const filtrados = (catalogo.itens || []).filter((it) => {
        if (categoriaAtiva !== 'Todos' && (it.categoria || '') !== categoriaAtiva) return false;
        if (busca && !(it.nome.toLowerCase().includes(busca) || (it.descricao || '').toLowerCase().includes(busca))) return false;
        return true;
      });
      if (!filtrados.length) {
        box.innerHTML = '<div style="text-align:center;color:var(--muted);padding:24px;font-size:13px">Nenhum item encontrado.</div>';
        return;
      }
      filtrados.forEach((it) => {
        const card = document.createElement('div');
        card.className = 'item-card';
        const imgHtml = it.foto
          ? `<img class="item-img" src="/api/imagem?caminho=${encodeURIComponent(it.foto)}" alt="" />`
          : `<div class="item-img" style="display:flex;align-items:center;justify-content:center;color:var(--muted)">🍽️</div>`;
        card.innerHTML = `
          ${imgHtml}
          <div class="item-info">
            <div class="item-nome">${escapeHtml(it.nome)}</div>
            ${it.descricao ? `<div class="item-desc">${escapeHtml(it.descricao)}</div>` : ''}
            <div class="item-preco">${brl(it.preco)}</div>
          </div>
          <button class="btn-pedir">Pedir</button>
        `;
        card.querySelector('.btn-pedir').onclick = () => abrirModalItem(it);
        box.appendChild(card);
      });
    }

    function abrirModalItem(it) {
      itemEmEdicao = it;
      qtdModal = 1;
      document.getElementById('modalItemTitulo').textContent = it.nome + ' • ' + brl(it.preco);
      document.getElementById('modalItemDesc').textContent = it.descricao || '';
      document.getElementById('modalItemQtd').textContent = '1';
      document.getElementById('modalItemObs').value = '';
      document.getElementById('modalItemErro').textContent = '';

      const boxGrupos = document.getElementById('modalItemGrupos');
      boxGrupos.innerHTML = '';
      const grupos = (catalogo.gruposComponentes || []).filter(g => (it.gruposIds || []).includes(g.id));
      grupos.forEach((g) => {
        const div = document.createElement('div');
        div.className = 'grupo-box';
        div.innerHTML = `<div style="font-size:12px;font-weight:700;margin-bottom:6px">${escapeHtml(g.nome)}${g.obrigatorio ? ' *' : ''}</div>`;
        (g.opcoes || []).forEach((op) => {
          const row = document.createElement('label');
          row.className = 'opcao-row';
          const tipoInput = g.maxEscolhas === 1 ? 'radio' : 'checkbox';
          row.innerHTML = `
            <span><input type="${tipoInput}" name="grp_${g.id}" value="${op.id}" data-nome="${escapeHtml(op.nome)}" data-preco="${op.precoAdicional || 0}" /> ${escapeHtml(op.nome)}</span>
            <span style="color:var(--muted)">${op.precoAdicional > 0 ? '+ ' + brl(op.precoAdicional) : ''}</span>
          `;
          div.appendChild(row);
        });
        boxGrupos.appendChild(div);
      });
      document.getElementById('modalItem').classList.add('aberto');
    }

    function fecharModalItem() { document.getElementById('modalItem').classList.remove('aberto'); }
    function alterarQtdModal(delta) {
      qtdModal = Math.max(1, qtdModal + delta);
      document.getElementById('modalItemQtd').textContent = String(qtdModal);
    }

    function confirmarItemModal() {
      const grupos = (catalogo.gruposComponentes || []).filter(g => (itemEmEdicao.gruposIds || []).includes(g.id));
      const selecionados = [];
      let extra = 0;
      for (const g of grupos) {
        const marcados = Array.from(document.querySelectorAll(`input[name="grp_${g.id}"]:checked`));
        if (g.obrigatorio && marcados.length === 0) {
          document.getElementById('modalItemErro').textContent = 'Selecione uma opção em "' + g.nome + '".';
          return;
        }
        if (g.maxEscolhas > 0 && marcados.length > g.maxEscolhas) {
          document.getElementById('modalItemErro').textContent = 'Máximo de ' + g.maxEscolhas + ' em "' + g.nome + '".';
          return;
        }
        marcados.forEach((m) => {
          const p = Number(m.dataset.preco || 0);
          extra += p;
          selecionados.push({ grupoId: g.id, opcaoId: m.value, nome: m.dataset.nome, precoAdicional: p });
        });
      }
      carrinho.push({
        itemId: itemEmEdicao.id,
        nome: itemEmEdicao.nome,
        precoUnitario: Number(itemEmEdicao.preco) + extra,
        quantidade: qtdModal,
        comentario: document.getElementById('modalItemObs').value.trim(),
        opcoes: selecionados,
      });
      fecharModalItem();
      renderizarComanda();
    }

    function renderizarComanda() {
      const lista = document.getElementById('comandaItens');
      const preview = document.getElementById('comandaPreview');
      let total = 0;
      let qtdTotal = 0;
      carrinho.forEach((c) => { total += c.precoUnitario * c.quantidade; qtdTotal += c.quantidade; });

      document.getElementById('comandaTotalTopo').textContent = brl(total);
      document.getElementById('mobileTotal').textContent = 'Total: ' + brl(total);
      document.getElementById('mobileQtd').textContent = qtdTotal + (qtdTotal === 1 ? ' item selecionado' : ' itens selecionados');

      const podeEnviar = carrinho.length > 0 && catalogo && catalogo.loja.aberta;
      document.getElementById('btnDespacharDesktop').disabled = !podeEnviar;
      document.getElementById('btnDespacharMobile').disabled = !podeEnviar;
      if (catalogo && !catalogo.loja.aberta) {
        document.getElementById('btnDespacharDesktop').textContent = 'Loja Fechada no Momento';
        document.getElementById('btnDespacharMobile').textContent = 'Loja Fechada no Momento';
      } else {
        document.getElementById('btnDespacharDesktop').textContent = 'Despachar Pedido';
        document.getElementById('btnDespacharMobile').textContent = 'Despachar Pedido';
      }

      if (!carrinho.length) {
        lista.innerHTML = '<div style="font-size:12px;color:var(--muted)">Nenhum item adicionado ainda.</div>';
        preview.style.display = 'none';
        return;
      }

      lista.innerHTML = '';
      const linhasComanda = [];
      carrinho.forEach((c, idx) => {
        const sub = c.precoUnitario * c.quantidade;
        const div = document.createElement('div');
        div.className = 'comanda-linha';
        const opsTexto = (c.opcoes || []).map(o => o.nome).join(', ');
        div.innerHTML = `
          <div class="comanda-topo">
            <strong>${c.quantidade}x ${escapeHtml(c.nome)}</strong>
            <span>${brl(sub)}</span>
          </div>
          ${opsTexto ? `<div class="comanda-obs">${escapeHtml(opsTexto)}</div>` : ''}
          ${c.comentario ? `<div class="comanda-obs">Obs: ${escapeHtml(c.comentario)}</div>` : ''}
          <div class="qtd-ctrl">
            <button class="btn-qtd">-</button>
            <span>${c.quantidade}</span>
            <button class="btn-qtd">+</button>
          </div>
        `;
        const btns = div.querySelectorAll('.btn-qtd');
        btns[0].onclick = () => { if (c.quantidade > 1) c.quantidade--; else carrinho.splice(idx, 1); renderizarComanda(); };
        btns[1].onclick = () => { c.quantidade++; renderizarComanda(); };
        lista.appendChild(div);

        linhasComanda.push(`${c.quantidade}x ${c.nome} - ${brl(sub)}`);
        if (opsTexto) linhasComanda.push(`   + ${opsTexto}`);
        if (c.comentario) linhasComanda.push(`   Obs: ${c.comentario}`);
      });

      const obsGeral = document.getElementById('obsGeral').value.trim();
      if (obsGeral) linhasComanda.push('\nObs geral: ' + obsGeral);
      linhasComanda.push('----------------------------');
      linhasComanda.push('TOTAL: ' + brl(total));
      preview.textContent = linhasComanda.join('\n');
      preview.style.display = 'block';
    }

    function carregarDadosClienteSalvos() {
      try {
        const salvo = JSON.parse(localStorage.getItem('nous_web_cliente') || '{}');
        if (salvo.nome) document.getElementById('cliNome').value = salvo.nome;
        if (salvo.telefone) document.getElementById('cliTelefone').value = salvo.telefone;
        if (salvo.endereco) document.getElementById('cliEndereco').value = salvo.endereco;
        if (salvo.cep) document.getElementById('cliCep').value = salvo.cep;
        if (salvo.tipoEntrega) document.getElementById('cliTipoEntrega').value = salvo.tipoEntrega;
        alternarCamposEntrega();
      } catch (_) {}
    }

    function alternarCamposEntrega() {
      const tipo = document.getElementById('cliTipoEntrega').value;
      document.getElementById('boxEndereco').style.display = tipo === 'entrega' ? 'block' : 'none';
    }

    function abrirModalCliente() {
      document.getElementById('cliObsFinal').value = document.getElementById('obsGeral').value;
      document.getElementById('modalClienteErro').textContent = '';
      document.getElementById('modalCliente').classList.add('aberto');
    }
    function fecharModalCliente() { document.getElementById('modalCliente').classList.remove('aberto'); }

    async function enviarPedidoFinal() {
      const nome = document.getElementById('cliNome').value.trim();
      const telefone = document.getElementById('cliTelefone').value.trim();
      const tipoEntrega = document.getElementById('cliTipoEntrega').value;
      const endereco = document.getElementById('cliEndereco').value.trim();
      const cep = document.getElementById('cliCep').value.trim();
      const formaPagamento = document.getElementById('cliPagamento').value;
      const comentario = document.getElementById('cliObsFinal').value.trim();

      const err = document.getElementById('modalClienteErro');
      if (!nome) { err.textContent = 'Informe seu nome.'; return; }
      if (telefone.replace(/\D/g, '').length < 8) { err.textContent = 'Informe um telefone válido.'; return; }
      if (tipoEntrega === 'entrega' && !endereco) { err.textContent = 'Informe o endereço de entrega.'; return; }

      try {
        localStorage.setItem('nous_web_cliente', JSON.stringify({ nome, telefone, endereco, cep, tipoEntrega }));
      } catch (_) {}

      const btn = document.getElementById('btnConfirmarEnvio');
      btn.disabled = true; btn.textContent = 'Enviando...';
      try {
        const resp = await fetch('/api/web/pedido' + window.location.search, {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({
            cliente: { nome, telefone, endereco, cep, tipoEntrega },
            formaPagamento,
            comentario,
            itens: carrinho.map(c => ({
              itemId: c.itemId,
              quantidade: c.quantidade,
              comentario: c.comentario,
              opcoesIds: (c.opcoes || []).map(o => o.opcaoId),
            })),
          }),
        });
        const data = await resp.json();
        if (!data.sucesso) {
          err.textContent = data.mensagem || 'Não foi possível enviar o pedido.';
          return;
        }
        fecharModalCliente();
        document.getElementById('confirmadoTexto').textContent =
          `Pedido #${String(data.numero).padStart(4, '0')} recebido pelo balcão!`;
        document.getElementById('confirmadoComanda').textContent = data.comanda || '';
        document.getElementById('modalConfirmado').classList.add('aberto');
        carrinho = [];
        document.getElementById('obsGeral').value = '';
        renderizarComanda();
      } catch (e) {
        err.textContent = 'Erro de conexão ao enviar o pedido.';
      } finally {
        btn.disabled = false; btn.textContent = 'Enviar ao Balcão';
      }
    }

    function fecharConfirmado() { document.getElementById('modalConfirmado').classList.remove('aberto'); }
    function escapeHtml(s) {
      return String(s || '').replace(/[&<>"']/g, m => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[m]));
    }

    document.getElementById('campoBusca').addEventListener('input', renderizarItens);
    document.getElementById('obsGeral').addEventListener('input', renderizarComanda);
    document.getElementById('btnDespacharDesktop').onclick = abrirModalCliente;
    document.getElementById('btnDespacharMobile').onclick = abrirModalCliente;
    carregarCatalogo();
  </script>
</body>
</html>
''';
}
