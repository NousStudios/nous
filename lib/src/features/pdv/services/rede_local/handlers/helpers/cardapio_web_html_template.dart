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
      --bg: #000000;
      --card: #000000;
      --border: #2f2f2f;
      --text: #ffffff;
      --muted: #a0a0a0;
      --accent: #ffffff;
      --accent-text: #000000;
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
      background: #000000; margin: 0 auto 10px; display: block;
      cursor: zoom-in; transition: transform 0.15s, border-color 0.15s;
    }
    .logo:hover { transform: scale(1.04); border-color: var(--text); }
    .header-top {
      display: flex; justify-content: flex-end; margin-bottom: 6px;
    }
    .btn-perfil {
      display: inline-flex; align-items: center; gap: 6px;
      background: #000000; color: var(--text); border: 1px solid var(--border);
      border-radius: 999px; padding: 6px 12px; font-size: 12px; cursor: pointer;
    }
    .btn-perfil:hover { border-color: var(--text); }
    .btn-perfil.reconhecido { border-color: var(--green); }
    .logo-fullscreen-bg {
      position: fixed; inset: 0; background: rgba(0, 0, 0, 0.94);
      display: none; align-items: center; justify-content: center; padding: 20px; z-index: 80;
      cursor: zoom-out;
    }
    .logo-fullscreen-bg.aberto { display: flex; }
    .logo-fullscreen-img {
      max-width: 92vw; max-height: 88vh; border-radius: 16px;
      border: 1px solid var(--border); object-fit: contain;
    }
    .footer-nous {
      text-align: center; margin-top: 28px; padding-top: 14px;
      border-top: 1px solid var(--border); font-size: 12px;
    }
    .footer-nous a {
      color: var(--muted); text-decoration: none;
    }
    .footer-nous a:hover { color: var(--text); text-decoration: underline; }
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
      justify-content: center; flex-wrap: wrap;
    }
    .chip {
      background: transparent; color: var(--muted); border: 1px solid var(--border);
      padding: 6px 14px; border-radius: 10px; font-size: 12px; cursor: pointer;
      white-space: nowrap;
    }
    .chip.ativo {
      background: #000000; color: var(--text); border-color: var(--text); font-weight: 600;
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
    .btn-pedir:hover { border-color: var(--text); background: #141414; }
    .comanda-painel {
      background: var(--card); border: 1px solid var(--border);
      border-radius: 14px; padding: 14px; position: sticky; top: 16px;
    }
    .comanda-titulo {
      font-size: 14px; font-weight: 700; margin-bottom: 10px;
      display: flex; justify-content: center; align-items: center; gap: 10px;
      text-align: center;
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
      background: #000000; color: var(--text); cursor: pointer; font-weight: 700;
    }
    .comanda-obs { color: var(--muted); font-size: 11px; margin-top: 3px; font-style: italic; }
    .comanda-preview {
      background: #000000; border: 1px solid #3a3a3a; border-radius: 12px;
      padding: 10px; margin-bottom: 12px;
    }
    .recibo-caixa {
      background: #000000; border: 1px solid var(--border); border-radius: 10px;
      padding: 16px 14px; font-size: 12px; color: var(--text); line-height: 1.45;
    }
    .recibo-centro { text-align: center; }
    .recibo-loja { font-size: 13px; font-weight: 700; text-transform: uppercase; letter-spacing: 0.3px; }
    .recibo-sub { font-size: 11px; color: #d4d4d4; }
    .recibo-hr { border: none; border-top: 1px solid var(--border); margin: 10px 0; }
    .recibo-row {
      display: flex; justify-content: space-between; align-items: flex-start;
      gap: 10px; margin: 4px 0; font-size: 12px;
    }
    .recibo-row-lbl { color: var(--muted); flex-shrink: 0; }
    .recibo-row-val { text-align: right; word-break: break-word; }
    .recibo-item-extra { font-size: 11px; color: #d4d4d4; padding-left: 10px; }
    .recibo-total { font-size: 13px; font-weight: 700; margin-top: 4px; }
    .recibo-rodape { text-align: center; font-size: 11px; color: var(--muted); margin-top: 12px; }
    .btn-primario {
      width: 100%; background: transparent; color: var(--text);
      border: 1px solid var(--text); border-radius: 10px; padding: 12px;
      font-size: 13px; font-weight: 700; cursor: pointer;
      transition: background 0.15s, border-color 0.15s;
    }
    .btn-primario:hover:not(:disabled) { background: #141414; }
    .btn-primario:disabled { opacity: 0.4; border-color: var(--border); cursor: not-allowed; }
    .modal-bg {
      position: fixed; inset: 0; background: rgba(0,0,0,0.85);
      display: none; align-items: center; justify-content: center; padding: 16px; z-index: 50;
    }
    .modal-bg.aberto { display: flex; }
    .modal {
      width: 100%; max-width: 460px; max-height: 90vh; overflow-y: auto;
      background: #000000; border: 1px solid #3a3a3a;
      border-radius: 16px; padding: 18px;
    }
    .modal h3 { font-size: 16px; margin-bottom: 8px; }
    .campo {
      width: 100%; background: #000000; color: var(--text);
      border: 1px solid var(--border); border-radius: 8px;
      padding: 10px 12px; font-size: 13px; margin-top: 6px; margin-bottom: 10px; outline: none;
    }
    .campo:focus { border-color: var(--text); }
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
      <div class="header-top">
        <button id="btnPerfilCliente" class="btn-perfil" onclick="abrirModalClienteSomentePerfil()">
          <span>👤</span>
          <span id="btnPerfilTexto">Meu Perfil</span>
        </button>
      </div>
      <img id="lojaLogo" class="logo" alt="Logo" style="display:none" onclick="abrirLogoFullscreen()" />
      <div id="lojaSegmento" class="segmento">Restaurante</div>
      <div id="lojaNome" class="nome-loja">Carregando catálogo...</div>
      <div class="meta-row" style="flex-direction:column;gap:4px">
        <span id="lojaStatus" class="badge">...</span>
        <span id="lojaHorario"></span>
      </div>
      <div id="lojaEndereco" class="meta-row"></div>
      <div id="lojaContato" class="meta-row"></div>
    </div>

    <div class="layout">
      <div>
        <div id="chipsCategorias" class="chips"></div>
        <input id="campoBusca" class="busca" placeholder="Pesquisar itens no catálogo..." />
        <div id="listaItens" class="itens"></div>
      </div>

      <div class="comanda-painel">
        <div class="comanda-titulo">
          <span>Comanda</span>
          <span id="comandaTotalTopo" style="color:var(--muted)">• R$ 0,00</span>
        </div>
        <div id="comandaItens" class="comanda-lista">
          <div style="font-size:12px;color:var(--muted)">Nenhum item adicionado ainda.</div>
        </div>
        <div id="comandaPreview" class="comanda-preview"></div>
        <label class="label">Comentário geral do pedido (opcional)</label>
        <input id="obsGeral" class="campo" placeholder="Ex: Troco para R$ 50, tocar campainha..." />
        <button id="btnDespachar" class="btn-primario" disabled>Despachar Pedido</button>
      </div>
    </div>

    <div class="footer-nous">
      <a href="https://linktr.ee/nous72" target="_blank" rel="noopener noreferrer">linktr.ee/nous72</a>
    </div>
  </div>

  <div id="modalLogoFullscreen" class="logo-fullscreen-bg" onclick="fecharLogoFullscreen()">
    <img id="logoFullscreenImg" class="logo-fullscreen-img" alt="Logo em tela cheia" />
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
      <div id="confirmadoComanda" class="comanda-preview" style="text-align:left;white-space:pre-wrap;font-family:monospace;font-size:11.5px"></div>
      <button class="btn-primario" onclick="fecharConfirmado()">Fazer Novo Pedido</button>
    </div>
  </div>

  <script>
    let catalogo = null;
    let categoriaAtiva = 'Destaques';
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
      renderizarComanda();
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

    function abrirLogoFullscreen() {
      const src = document.getElementById('lojaLogo').src;
      if (!src) return;
      document.getElementById('logoFullscreenImg').src = src;
      document.getElementById('modalLogoFullscreen').classList.add('aberto');
    }
    function fecharLogoFullscreen() {
      document.getElementById('modalLogoFullscreen').classList.remove('aberto');
    }

    function renderizarCategorias() {
      const box = document.getElementById('chipsCategorias');
      const nomes = ['Destaques', ...(catalogo.categorias || []).map(c => c.nome)];
      box.innerHTML = '';
      nomes.forEach((nome) => {
        const btn = document.createElement('button');
        btn.className = 'chip' + (categoriaAtiva === nome ? ' ativo' : '');
        btn.textContent = nome;
        btn.onclick = () => { categoriaAtiva = nome; renderizarCategorias(); renderizarItens(); };
        box.appendChild(btn);
      });
    }

    function resolverCategoriaDoItem(it) {
      const cats = catalogo.categorias || [];
      if (categoriaAtiva !== 'Destaques') {
        const ativa = cats.find(c => c.nome === categoriaAtiva && (c.itemIds || []).includes(it.id));
        if (ativa) return ativa;
      }
      if (it.categoriaId) {
        const porId = cats.find(c => c.id === it.categoriaId);
        if (porId) return porId;
      }
      return cats.find(c => (c.itemIds || []).includes(it.id)) || null;
    }

    function precoBaseComCategoria(it, cat) {
      const precoCat = cat ? Number(cat.preco || 0) : Number(it.precoCategoria || 0);
      return Number(it.preco || 0) + precoCat;
    }

    function renderizarItens() {
      const busca = (document.getElementById('campoBusca').value || '').trim().toLowerCase();
      const box = document.getElementById('listaItens');
      box.innerHTML = '';
      const catSel = categoriaAtiva === 'Destaques'
        ? null
        : (catalogo.categorias || []).find(c => c.nome === categoriaAtiva) || null;
      const filtrados = (catalogo.itens || []).filter((it) => {
        if (busca) {
          if (!(it.nome.toLowerCase().includes(busca) || (it.descricao || '').toLowerCase().includes(busca))) return false;
        } else if (categoriaAtiva === 'Destaques') {
          if (!it.destaque) return false;
        } else if (catSel) {
          const pertence = (catSel.itemIds || []).includes(it.id) || (it.categoria || '') === categoriaAtiva;
          if (!pertence) return false;
        }
        return true;
      });
      if (!filtrados.length) {
        const msg = (!busca && categoriaAtiva === 'Destaques')
          ? 'Nenhum item em destaque no momento. Escolha uma categoria acima ou pesquise.'
          : 'Nenhum item encontrado.';
        box.innerHTML = `<div style="text-align:center;color:var(--muted);padding:24px;font-size:13px">${msg}</div>`;
        return;
      }
      filtrados.forEach((it) => {
        const catObj = resolverCategoriaDoItem(it);
        const precoExibido = precoBaseComCategoria(it, catObj);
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
            <div class="item-preco">${brl(precoExibido)}</div>
          </div>
          <button class="btn-pedir">Pedir</button>
        `;
        card.querySelector('.btn-pedir').onclick = () => abrirModalItem(it, catObj);
        box.appendChild(card);
      });
    }

    let categoriaEmEdicao = null;
    function abrirModalItem(it, catObj) {
      itemEmEdicao = it;
      categoriaEmEdicao = catObj || resolverCategoriaDoItem(it);
      qtdModal = 1;
      const precoBase = precoBaseComCategoria(it, categoriaEmEdicao);
      document.getElementById('modalItemTitulo').textContent = it.nome + ' • ' + brl(precoBase);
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
      const precoBase = precoBaseComCategoria(itemEmEdicao, categoriaEmEdicao);
      carrinho.push({
        itemId: itemEmEdicao.id,
        categoriaId: categoriaEmEdicao ? categoriaEmEdicao.id : (itemEmEdicao.categoriaId || ''),
        nome: itemEmEdicao.nome,
        precoBase: precoBase,
        precoUnitario: precoBase + extra,
        quantidade: qtdModal,
        comentario: document.getElementById('modalItemObs').value.trim(),
        opcoes: selecionados,
      });
      fecharModalItem();
      renderizarComanda();
    }

    function montarComandaPadraoNous(total) {
      const loja = (catalogo && catalogo.loja) ? catalogo.loja : {};
      const agora = new Date();
      const dd = String(agora.getDate()).padStart(2, '0');
      const mm = String(agora.getMonth() + 1).padStart(2, '0');
      const yyyy = agora.getFullYear();
      const hh = String(agora.getHours()).padStart(2, '0');
      const mi = String(agora.getMinutes()).padStart(2, '0');

      const cliNome = (document.getElementById('cliNome')?.value || '').trim();
      const cliTel = (document.getElementById('cliTelefone')?.value || '').trim();
      const cliTipo = document.getElementById('cliTipoEntrega')?.value || 'entrega';
      const cliEnd = (document.getElementById('cliEndereco')?.value || '').trim();
      const cliCep = (document.getElementById('cliCep')?.value || '').trim();
      const endCompleto = cliTipo === 'retirada'
        ? 'Retirada no balcão'
        : (cliCep && cliEnd ? `${cliEnd} (CEP ${cliCep})` : cliEnd);
      const obsGeral = document.getElementById('obsGeral').value.trim();

      let itensHtml = '';
      if (!carrinho.length) {
        itensHtml = '<div class="recibo-centro" style="color:var(--muted);padding:6px 0">Nenhum item selecionado</div>';
      } else {
        itensHtml = carrinho.map((c) => {
          const baseItem = Number(c.precoBase != null ? c.precoBase : c.precoUnitario) * c.quantidade;
          const opsHtml = (c.opcoes || []).map((op) => {
            const subOp = Number(op.precoAdicional || 0) * c.quantidade;
            return `<div class="recibo-row recibo-item-extra"><span>+ 1x ${escapeHtml(op.nome)} por unidade</span><span>${brl(subOp)}</span></div>`;
          }).join('');
          const obsHtml = c.comentario
            ? `<div class="recibo-item-extra">Obs: ${escapeHtml(c.comentario)}</div>`
            : '';
          return `
            <div style="margin-bottom:8px">
              <div class="recibo-row"><span>${c.quantidade}x ${escapeHtml(c.nome)}</span><span style="flex-shrink:0">${brl(baseItem)}</span></div>
              ${opsHtml}
              ${obsHtml}
            </div>
          `;
        }).join('');
      }

      return `
        <div class="recibo-caixa">
          <div class="recibo-centro">
            <div class="recibo-loja">${escapeHtml(loja.nome || 'Loja')}</div>
            ${loja.cnpj ? `<div class="recibo-sub">CNPJ: ${escapeHtml(loja.cnpj)}</div>` : ''}
          </div>
          <hr class="recibo-hr" />
          <div class="recibo-centro">
            <div style="font-weight:700">Novo Pedido</div>
            <div class="recibo-sub">Data: ${dd}/${mm}/${yyyy} ${hh}:${mi}</div>
          </div>
          <div style="margin-top:8px">
            <div class="recibo-row"><span class="recibo-row-lbl">Cliente:</span><span class="recibo-row-val">${escapeHtml(cliNome)}</span></div>
            <div class="recibo-row"><span class="recibo-row-lbl">Telefone:</span><span class="recibo-row-val">${escapeHtml(cliTel)}</span></div>
            <div class="recibo-row"><span class="recibo-row-lbl">Endereço:</span><span class="recibo-row-val">${escapeHtml(endCompleto)}</span></div>
          </div>
          <hr class="recibo-hr" />
          <div class="recibo-centro" style="font-weight:700;margin-bottom:8px">ITENS</div>
          ${itensHtml}
          <hr class="recibo-hr" />
          <div class="recibo-row"><span>Subtotal</span><span>${brl(total)}</span></div>
          <div class="recibo-row"><span>Frete</span><span>${brl(0)}</span></div>
          <div class="recibo-row recibo-total"><span>TOTAL</span><span>${brl(total)}</span></div>
          ${obsGeral ? `<div class="recibo-item-extra" style="padding-left:0;margin-top:6px">Obs: ${escapeHtml(obsGeral)}</div>` : ''}
          <div class="recibo-rodape">linktr.ee/nous72</div>
        </div>
      `;
    }

    function renderizarComanda() {
      const lista = document.getElementById('comandaItens');
      const preview = document.getElementById('comandaPreview');
      let total = 0;
      carrinho.forEach((c) => { total += c.precoUnitario * c.quantidade; });

      document.getElementById('comandaTotalTopo').textContent = brl(total);

      const podeEnviar = carrinho.length > 0 && catalogo && catalogo.loja.aberta;
      const btnDesp = document.getElementById('btnDespachar');
      btnDesp.disabled = !podeEnviar;
      btnDesp.textContent = (catalogo && !catalogo.loja.aberta)
        ? 'Loja Fechada no Momento'
        : 'Despachar Pedido';

      if (!carrinho.length) {
        lista.innerHTML = '<div style="font-size:12px;color:var(--muted)">Nenhum item adicionado ainda.</div>';
      } else {
        lista.innerHTML = '';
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
        });
      }

      preview.innerHTML = montarComandaPadraoNous(total);
      preview.style.display = 'block';
    }

    function atualizarBotaoPerfil(nome) {
      const btn = document.getElementById('btnPerfilCliente');
      const txt = document.getElementById('btnPerfilTexto');
      if (nome && nome.trim()) {
        btn.classList.add('reconhecido');
        txt.textContent = nome.trim().split(' ')[0];
      } else {
        btn.classList.remove('reconhecido');
        txt.textContent = 'Meu Perfil';
      }
    }

    function carregarDadosClienteSalvos() {
      try {
        const salvo = JSON.parse(localStorage.getItem('nous_web_cliente') || '{}');
        if (salvo.nome) document.getElementById('cliNome').value = salvo.nome;
        if (salvo.telefone) document.getElementById('cliTelefone').value = salvo.telefone;
        if (salvo.endereco) document.getElementById('cliEndereco').value = salvo.endereco;
        if (salvo.cep) document.getElementById('cliCep').value = salvo.cep;
        if (salvo.tipoEntrega) document.getElementById('cliTipoEntrega').value = salvo.tipoEntrega;
        atualizarBotaoPerfil(salvo.nome || '');
        alternarCamposEntrega();
      } catch (_) {}
    }

    function alternarCamposEntrega() {
      const tipo = document.getElementById('cliTipoEntrega').value;
      document.getElementById('boxEndereco').style.display = tipo === 'entrega' ? 'block' : 'none';
    }

    let modoSomentePerfil = false;
    function abrirModalClienteSomentePerfil() {
      modoSomentePerfil = true;
      document.getElementById('modalClienteErro').textContent = '';
      document.getElementById('btnConfirmarEnvio').textContent = 'Salvar Meus Dados';
      document.getElementById('modalCliente').classList.add('aberto');
    }

    function abrirModalCliente() {
      modoSomentePerfil = false;
      document.getElementById('cliObsFinal').value = document.getElementById('obsGeral').value;
      document.getElementById('modalClienteErro').textContent = '';
      document.getElementById('btnConfirmarEnvio').textContent = 'Enviar ao Balcão';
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
        atualizarBotaoPerfil(nome);
        renderizarComanda();
      } catch (_) {}

      if (modoSomentePerfil) {
        fecharModalCliente();
        return;
      }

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
              categoriaId: c.categoriaId || '',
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
    document.getElementById('btnDespachar').onclick = abrirModalCliente;
    carregarCatalogo();
  </script>
</body>
</html>
''';
}
