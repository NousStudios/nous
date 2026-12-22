import 'package:nous/src/features/pdv/services/rede_local/handlers/helpers/cardapio_web_chat_historico_snippet.dart';
import 'package:nous/src/features/pdv/services/rede_local/handlers/helpers/cardapio_web_mapa_frete_snippet.dart';

/// Template HTML/CSS/JS soberano do Cardápio Web ("Anota Aí" do Nous),
/// servido diretamente pelo ServidorRedeLocal do balcão (via LAN ou túnel Cloudflare).
class CardapioWebHtmlTemplate {
  CardapioWebHtmlTemplate._();

  static String get html => _htmlBase
      .replaceFirst('/*__CSS_CHAT_HIST__*/', CardapioWebChatHistoricoSnippet.css)
      .replaceFirst('<!--__MODAIS_CHAT_HIST__-->', CardapioWebChatHistoricoSnippet.modaisHtml)
      .replaceFirst('/*__JS_CHAT_HIST__*/', CardapioWebChatHistoricoSnippet.js)
      .replaceFirst('/*__CSS_MAPA_FRETE__*/', CardapioWebMapaFreteSnippet.css)
      .replaceFirst('<!--__HTML_MAPA_FRETE__-->', CardapioWebMapaFreteSnippet.html)
      .replaceFirst('/*__JS_MAPA_FRETE__*/', CardapioWebMapaFreteSnippet.js);

  static const String _htmlBase = r'''<!DOCTYPE html>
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
    * { box-sizing: border-box; margin: 0; padding: 0; scrollbar-width: none; -ms-overflow-style: none; }
    *::-webkit-scrollbar { display: none; }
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
    .logo-fallback {
      width: 82px; height: 82px; border-radius: 50%;
      border: 2px solid var(--border); background: #000000;
      margin: 0 auto 10px; display: none;
      align-items: center; justify-content: center;
      font-size: 30px; font-weight: 700; color: var(--text);
    }
    .header-top {
      display: flex; justify-content: flex-end; gap: 8px; flex-wrap: wrap; margin-bottom: 6px;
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
    .banners-web { display: flex; flex-direction: column; gap: 8px; margin-bottom: 12px; }
    .banner-card {
      background: #0d0d0d; border: 1px solid #3a3a3a; border-radius: 12px;
      padding: 12px 14px; text-align: left;
    }
    .banner-titulo { font-size: 13.5px; font-weight: 700; color: var(--text); margin-bottom: 4px; }
    .banner-texto { font-size: 12.5px; color: #d4d4d4; white-space: pre-wrap; line-height: 1.4; }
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
    /*__CSS_CHAT_HIST__*/
    /*__CSS_MAPA_FRETE__*/
  </style>
</head>
<body>
  <div class="container">
    <div class="header">
      <div class="header-top">
        <button id="btnCalcularFreteTopo" class="btn-perfil" onclick="abrirModalCalcularFrete()">
          <span>🚚</span>
          <span>Calcular Frete</span>
        </button>
        <button id="btnPerfilCliente" class="btn-perfil" onclick="abrirModalClienteSomentePerfil()">
          <span>👤</span>
          <span id="btnPerfilTexto">Meu Perfil</span>
        </button>
      </div>
      <img id="lojaLogo" class="logo" alt="" style="display:none" onclick="abrirLogoFullscreen()" onerror="aoFalharLogoLoja()" />
      <div id="lojaLogoFallback" class="logo-fallback" aria-hidden="true"></div>
      <div id="lojaSegmento" class="segmento">Restaurante</div>
      <div id="lojaNome" class="nome-loja">Carregando catálogo...</div>
      <div class="meta-row" style="flex-direction:column;gap:4px">
        <span id="lojaStatus" class="badge">...</span>
        <span id="lojaHorario"></span>
        <span id="lojaInfoOperacional" style="font-size:11.5px;color:var(--muted)"></span>
      </div>
      <div id="lojaEndereco" class="meta-row"></div>
      <div id="lojaContato" class="meta-row"></div>
    </div>

    <div class="layout">
      <div>
        <div id="bannersWeb" class="banners-web" style="display:none"></div>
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
      <a href="https://nousstudios.com.br" target="_blank" rel="noopener noreferrer">nousstudios.com.br</a>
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
      <h3 id="modalClienteTitulo">Seus Dados para o Pedido</h3>
      <div id="tabsPerfilBox" class="tabs-perfil" style="display:none">
        <button id="tabPerfilDados" type="button" class="tab-perfil ativa" onclick="alternarAbaPerfil('dados')">Meus Dados</button>
        <button id="tabPerfilHistorico" type="button" class="tab-perfil" onclick="alternarAbaPerfil('historico')">Histórico de Pedidos</button>
      </div>
      <div id="abaPerfilHistorico" style="display:none">
        <div id="listaHistoricoPedidos"></div>
        <div class="row-btns">
          <button type="button" class="btn-sec" onclick="fecharModalCliente()">Fechar</button>
        </div>
      </div>
      <div id="abaPerfilDados">
      <div style="font-size:12px;color:var(--muted);margin-bottom:8px">
        Seus dados ficam salvos neste navegador para os próximos pedidos.
      </div>
      <label class="label">CPF *</label>
      <input id="cliCpf" class="campo" inputmode="numeric" maxlength="14" placeholder="000.000.000-00" />
      <div id="txtCpfInfo" style="font-size:11.5px;color:var(--green);margin-top:-6px;margin-bottom:8px;display:none"></div>
      <label class="label">Nome *</label>
      <input id="cliNome" class="campo" placeholder="Seu nome completo" />
      <label class="label">Telefone / WhatsApp *</label>
      <input id="cliTelefone" class="campo" placeholder="(00) 00000-0000" />
      <div id="boxTipoEntrega">
        <label class="label">Tipo de entrega</label>
        <select id="cliTipoEntrega" class="campo" onchange="alternarCamposEntrega(); atualizarFreteWeb();">
          <option value="entrega">Entrega no endereço</option>
          <option value="retirada">Retirar no balcão</option>
        </select>
      </div>
      <div id="boxEndereco">
        <label class="label">Endereço completo *</label>
        <input id="cliEndereco" class="campo" placeholder="Rua, bairro, cidade" />
        <div style="display:flex;gap:8px">
          <div style="flex:0 0 110px">
            <label class="label">Número *</label>
            <input id="cliNumero" class="campo" placeholder="Ex: 123" />
          </div>
          <div style="flex:1">
            <label class="label">Complemento (opcional)</label>
            <input id="cliComplemento" class="campo" placeholder="Apto, bloco, ref..." />
          </div>
        </div>
        <label class="label">CEP</label>
        <input id="cliCep" class="campo" placeholder="00000-000" />
        <div style="display:flex;align-items:center;gap:8px;margin-bottom:8px;flex-wrap:wrap">
          <button type="button" id="btnLocalizacao" class="btn-sec" style="flex:none;padding:8px 12px;font-size:12px" onclick="usarMinhaLocalizacao()">📍 Usar minha localização</button>
          <span id="txtFreteInfo" style="font-size:11.5px;color:var(--muted)"></span>
        </div>
      </div>
      <div id="boxAgendamentoWeb" style="display:none">
        <label class="label">Quando deseja receber / retirar?</label>
        <select id="cliModoHorario" class="campo" onchange="alternarModoAgendamento()">
          <option value="agora">Agora (assim que possível)</option>
          <option value="agendar">Agendar data e hora</option>
        </select>
        <div id="boxDataHoraAgendada" style="display:none">
          <label class="label">Data e hora desejada *</label>
          <input id="cliAgendadoPara" type="datetime-local" class="campo" />
        </div>
      </div>
      <div id="boxFormaPagamento">
        <label class="label">Forma de pagamento</label>
        <select id="cliPagamento" class="campo" onchange="alternarCampoTroco()"></select>
        <div id="boxTrocoPara" style="display:none">
          <label class="label">Troco para quanto? (opcional)</label>
          <input id="cliTrocoPara" class="campo" inputmode="decimal" placeholder="Ex: 50,00" oninput="renderizarComanda()" />
          <div id="txtTrocoCalculado" style="font-size:11.5px;color:var(--green);margin-top:-6px;margin-bottom:8px;display:none"></div>
        </div>
      </div>
      <div id="boxObsFinal">
        <label class="label">Comentário final do pedido</label>
        <input id="cliObsFinal" class="campo" placeholder="Observações adicionais..." />
      </div>
      <div id="modalClienteErro" class="erro-txt"></div>
      <div class="row-btns">
        <button class="btn-sec" onclick="fecharModalCliente()">Voltar</button>
        <button id="btnConfirmarEnvio" class="btn-primario" style="flex:1" onclick="enviarPedidoFinal()">Enviar ao Balcão</button>
      </div>
      </div>
    </div>
  </div>

  <div id="modalConfirmado" class="modal-bg">
    <div class="modal ok-box">
      <h3 style="color:var(--green);margin-bottom:8px">Pedido Enviado!</h3>
      <p id="confirmadoTexto" style="font-size:13px;margin-bottom:12px"></p>
      <div id="confirmadoComanda" class="hist-comanda-box"></div>
      <div class="row-btns" style="flex-wrap:wrap">
        <button class="btn-sec" onclick="abrirChatUltimoPedido()">💬 Acompanhar / Chat</button>
        <button id="btnWhatsappConfirmado" class="btn-sec" style="display:none" onclick="enviarUltimoPedidoWhatsapp()">📲 WhatsApp da Loja</button>
        <button class="btn-primario" style="flex:1;min-width:150px" onclick="fecharConfirmado()">Fazer Novo Pedido</button>
      </div>
    </div>
  </div>

  <div id="modalCalcularFrete" class="modal-bg">
    <div class="modal">
      <h3>Calcular Frete Estimado</h3>
      <div style="font-size:12px;color:var(--muted);margin-bottom:8px">
        Informe seu endereço ou use o GPS para ver o valor estimado antes de montar o pedido.
      </div>
      <label class="label">Endereço</label>
      <input id="calcFreteEndereco" class="campo" placeholder="Rua, bairro, cidade" />
      <div style="display:flex;gap:8px">
        <div style="flex:0 0 110px">
          <label class="label">Número</label>
          <input id="calcFreteNumero" class="campo" placeholder="Ex: 123" />
        </div>
        <div style="flex:1">
          <label class="label">CEP</label>
          <input id="calcFreteCep" class="campo" placeholder="00000-000" />
        </div>
      </div>
      <div style="display:flex;align-items:center;gap:8px;margin-bottom:10px;flex-wrap:wrap">
        <button type="button" class="btn-sec" style="flex:none;padding:8px 12px;font-size:12px" onclick="usarLocalizacaoCalculoFrete()">📍 Usar minha localização</button>
        <span id="calcFreteGpsStatus" style="font-size:11.5px;color:var(--muted)"></span>
      </div>
      <!--__HTML_MAPA_FRETE__-->
      <div id="calcFreteResultado" style="display:none;border:1px solid var(--border);border-radius:10px;padding:12px;text-align:center;margin-bottom:10px;background:#0a0a0a"></div>
      <div class="row-btns">
        <button type="button" class="btn-sec" onclick="fecharModalCalcularFrete()">Fechar</button>
        <button type="button" id="btnExecutarCalculoFrete" class="btn-primario" style="flex:1" onclick="executarCalculoFreteModal()">Calcular</button>
      </div>
    </div>
  </div>

  <!--__MODAIS_CHAT_HIST__-->

  <script>
    let catalogo = null;
    let categoriaAtiva = 'Destaques';
    let carrinho = [];
    let itemEmEdicao = null;
    let qtdModal = 1;
    let freteAtual = { valor: 0, origem: 'a_combinar', distanciaKm: null, foraDaArea: false, clienteReconhecido: false };
    let coordsCliente = { lat: null, lng: null };
    let timerFrete = null;
    let timerBuscaCpf = null;
    let ultimoCpfConsultado = '';

    const brl = (v) => 'R$ ' + Number(v || 0).toFixed(2).replace('.', ',');
    const somenteDigitos = (s) => String(s || '').replace(/\D/g, '');

    function formatarCpf(v) {
      const d = somenteDigitos(v).slice(0, 11);
      if (d.length <= 3) return d;
      if (d.length <= 6) return d.slice(0, 3) + '.' + d.slice(3);
      if (d.length <= 9) return d.slice(0, 3) + '.' + d.slice(3, 6) + '.' + d.slice(6);
      return d.slice(0, 3) + '.' + d.slice(3, 6) + '.' + d.slice(6, 9) + '-' + d.slice(9);
    }

    function validarCpfJs(v) {
      const cpf = somenteDigitos(v);
      if (cpf.length !== 11 || /^(\d)\1{10}$/.test(cpf)) return false;
      const calc = (peso) => {
        let soma = 0;
        for (let i = 0; i < peso - 1; i++) soma += Number(cpf[i]) * (peso - i);
        const r = (soma * 10) % 11;
        return r === 10 ? 0 : r;
      };
      return calc(10) === Number(cpf[9]) && calc(11) === Number(cpf[10]);
    }

    function rotuloFreteAtual() {
      const tipo = document.getElementById('cliTipoEntrega')?.value || 'entrega';
      if (tipo === 'retirada') return 'Grátis (retirada)';
      if (freteAtual.origem === 'ficha_cliente') return brl(freteAtual.valor);
      if (freteAtual.origem === 'tabela_km') {
        return freteAtual.valor <= 0 ? 'Grátis' : brl(freteAtual.valor);
      }
      if (freteAtual.origem === 'fora_da_area') return 'Fora da área';
      return 'A combinar';
    }

    function agendarCalculoFrete() {
      if (timerFrete) clearTimeout(timerFrete);
      timerFrete = setTimeout(atualizarFreteWeb, 350);
    }

    function agendarBuscaClientePorCpf() {
      const cpfFmt = document.getElementById('cliCpf')?.value || '';
      const cpfDig = somenteDigitos(cpfFmt);
      const infoEl = document.getElementById('txtCpfInfo');
      if (cpfDig.length < 11 || !validarCpfJs(cpfFmt)) {
        ultimoCpfConsultado = '';
        if (infoEl) {
          infoEl.style.display = 'none';
          infoEl.textContent = '';
        }
        return;
      }
      if (cpfDig === ultimoCpfConsultado) return;
      if (timerBuscaCpf) clearTimeout(timerBuscaCpf);
      timerBuscaCpf = setTimeout(() => buscarClientePorCpfWeb(cpfFmt, cpfDig), 250);
    }

    async function buscarClientePorCpfWeb(cpfFmt, cpfDig) {
      if (!catalogo) return;
      const infoEl = document.getElementById('txtCpfInfo');
      try {
        const resp = await fetch('/api/web/cliente-por-cpf' + window.location.search, {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({ cpf: cpfFmt }),
        });
        const data = await resp.json();
        const atualDig = somenteDigitos(document.getElementById('cliCpf')?.value || '');
        if (atualDig !== cpfDig) return;
        ultimoCpfConsultado = cpfDig;
        if (data.sucesso && data.encontrado) {
          const inpNome = document.getElementById('cliNome');
          const inpTel = document.getElementById('cliTelefone');
          const inpEnd = document.getElementById('cliEndereco');
          const inpCep = document.getElementById('cliCep');
          if (data.nome && inpNome) inpNome.value = data.nome;
          if (data.telefone && inpTel) inpTel.value = data.telefone;
          if (data.endereco && inpEnd) inpEnd.value = data.endereco;
          if (data.cep && inpCep) inpCep.value = data.cep;
          if (data.nome) atualizarBotaoPerfil(data.nome);
          if (infoEl) {
            infoEl.style.display = 'block';
            infoEl.style.color = 'var(--green)';
            infoEl.textContent = data.contaNous
              ? '✓ Conta Nous encontrada — dados preenchidos automaticamente.'
              : '✓ Cliente encontrado — dados preenchidos automaticamente.';
          }
          atualizarFreteWeb();
          renderizarComanda();
        } else if (infoEl) {
          infoEl.style.display = 'none';
          infoEl.textContent = '';
        }
      } catch (_) {}
    }

    async function atualizarFreteWeb() {
      if (!catalogo) return;
      const cpf = document.getElementById('cliCpf')?.value || '';
      const telefone = document.getElementById('cliTelefone')?.value || '';
      const endBase = (document.getElementById('cliEndereco')?.value || '').trim();
      const numEnd = (document.getElementById('cliNumero')?.value || '').trim();
      const endereco = endBase && numEnd ? `${endBase}, ${numEnd}` : endBase;
      const cep = (document.getElementById('cliCep')?.value || '').trim();
      const tipoEntrega = document.getElementById('cliTipoEntrega')?.value || 'entrega';
      try {
        const resp = await fetch('/api/web/calcular-frete' + window.location.search, {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({
            cpf,
            telefone,
            endereco,
            cep,
            tipoEntrega,
            latitude: coordsCliente.lat,
            longitude: coordsCliente.lng,
          }),
        });
        const data = await resp.json();
        if (data.sucesso) {
          freteAtual = {
            valor: Number(data.frete || 0),
            origem: data.origem || 'a_combinar',
            distanciaKm: data.distanciaKm ?? null,
            foraDaArea: !!data.foraDaArea,
            clienteReconhecido: !!data.clienteReconhecido,
          };
          atualizarTextoFreteInfo();
          renderizarComanda();
        }
      } catch (_) {}
    }

    function atualizarTextoFreteInfo() {
      const el = document.getElementById('txtFreteInfo');
      if (!el) return;
      if (freteAtual.origem === 'ficha_cliente') {
        el.style.color = 'var(--green)';
        el.textContent = `Frete fixo da sua ficha: ${brl(freteAtual.valor)}`;
      } else if (freteAtual.origem === 'tabela_km') {
        el.style.color = 'var(--green)';
        const kmTxt = freteAtual.distanciaKm != null ? `${String(freteAtual.distanciaKm).replace('.', ',')} km • ` : '';
        el.textContent = `${kmTxt}${freteAtual.valor <= 0 ? 'Frete grátis' : 'Frete ' + brl(freteAtual.valor)}`;
      } else if (freteAtual.origem === 'fora_da_area') {
        el.style.color = 'var(--red)';
        const kmTxt = freteAtual.distanciaKm != null ? ` (${String(freteAtual.distanciaKm).replace('.', ',')} km)` : '';
        el.textContent = `Distância fora das faixas da loja${kmTxt}.`;
      } else {
        el.style.color = 'var(--muted)';
        el.textContent = catalogo?.loja?.temCoordenadasLoja
          ? 'Use sua localização para calcular o frete.'
          : 'Frete a combinar com a loja.';
      }
    }

    function usarMinhaLocalizacao() {
      const el = document.getElementById('txtFreteInfo');
      if (!navigator.geolocation) {
        if (el) { el.style.color = 'var(--red)'; el.textContent = 'Navegador sem suporte a GPS.'; }
        return;
      }
      if (el) { el.style.color = 'var(--muted)'; el.textContent = 'Obtendo localização...'; }
      navigator.geolocation.getCurrentPosition(
        (pos) => {
          coordsCliente = { lat: pos.coords.latitude, lng: pos.coords.longitude };
          atualizarFreteWeb();
        },
        () => {
          if (el) { el.style.color = 'var(--red)'; el.textContent = 'Permissão de localização negada.'; }
        },
        { enableHighAccuracy: true, timeout: 10000 }
      );
    }

    function abrirModalCalcularFrete() {
      const endAtual = (document.getElementById('cliEndereco')?.value || '').trim();
      const numAtual = (document.getElementById('cliNumero')?.value || '').trim();
      const cepAtual = (document.getElementById('cliCep')?.value || '').trim();
      if (endAtual) document.getElementById('calcFreteEndereco').value = endAtual;
      if (numAtual) document.getElementById('calcFreteNumero').value = numAtual;
      if (cepAtual) document.getElementById('calcFreteCep').value = cepAtual;
      const gps = document.getElementById('calcFreteGpsStatus');
      if (gps) {
        gps.style.color = coordsCliente.lat != null ? 'var(--green)' : 'var(--muted)';
        gps.textContent = coordsCliente.lat != null ? 'Localização GPS pronta.' : '';
      }
      const res = document.getElementById('calcFreteResultado');
      if (res) { res.style.display = 'none'; res.innerHTML = ''; }
      if (typeof ocultarMapaRotaFrete === 'function') ocultarMapaRotaFrete();
      document.getElementById('modalCalcularFrete').classList.add('aberto');
    }

    function fecharModalCalcularFrete() {
      if (typeof pararAnimacaoRotaFrete === 'function') pararAnimacaoRotaFrete();
      document.getElementById('modalCalcularFrete').classList.remove('aberto');
    }

    function usarLocalizacaoCalculoFrete() {
      const gps = document.getElementById('calcFreteGpsStatus');
      if (!navigator.geolocation) {
        if (gps) { gps.style.color = 'var(--red)'; gps.textContent = 'Navegador sem suporte a GPS.'; }
        return;
      }
      if (gps) { gps.style.color = 'var(--muted)'; gps.textContent = 'Obtendo localização...'; }
      navigator.geolocation.getCurrentPosition(
        (pos) => {
          coordsCliente = { lat: pos.coords.latitude, lng: pos.coords.longitude };
          if (gps) { gps.style.color = 'var(--green)'; gps.textContent = 'Localização obtida!'; }
          executarCalculoFreteModal();
        },
        () => {
          if (gps) { gps.style.color = 'var(--red)'; gps.textContent = 'Permissão de localização negada.'; }
        },
        { enableHighAccuracy: true, timeout: 10000 }
      );
    }

    async function executarCalculoFreteModal() {
      if (!catalogo) return;
      const btn = document.getElementById('btnExecutarCalculoFrete');
      const resEl = document.getElementById('calcFreteResultado');
      const endBase = (document.getElementById('calcFreteEndereco')?.value || '').trim();
      const numEnd = (document.getElementById('calcFreteNumero')?.value || '').trim();
      const cep = (document.getElementById('calcFreteCep')?.value || '').trim();
      const endereco = endBase && numEnd ? `${endBase}, ${numEnd}` : endBase;

      if (!endereco && !cep && coordsCliente.lat == null) {
        resEl.style.display = 'block';
        resEl.style.borderColor = 'var(--red)';
        resEl.innerHTML = '<div style="font-size:12px;color:var(--red)">Informe um endereço, CEP ou use sua localização.</div>';
        return;
      }

      // Aproveita o que o usuário informou para já deixar preenchido no pedido
      if (endBase) document.getElementById('cliEndereco').value = endBase;
      if (numEnd) document.getElementById('cliNumero').value = numEnd;
      if (cep) document.getElementById('cliCep').value = cep;

      btn.disabled = true; btn.textContent = 'Calculando...';
      try {
        const cpf = document.getElementById('cliCpf')?.value || '';
        const telefone = document.getElementById('cliTelefone')?.value || '';
        const resp = await fetch('/api/web/calcular-frete' + window.location.search, {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({
            cpf,
            telefone,
            endereco,
            cep,
            tipoEntrega: 'entrega',
            latitude: coordsCliente.lat,
            longitude: coordsCliente.lng,
            incluirRota: true,
          }),
        });
        const data = await resp.json();
        if (!data.sucesso) {
          if (typeof ocultarMapaRotaFrete === 'function') ocultarMapaRotaFrete();
          resEl.style.display = 'block';
          resEl.style.borderColor = 'var(--red)';
          resEl.innerHTML = `<div style="font-size:12px;color:var(--red)">${escapeHtml(data.mensagem || 'Não foi possível calcular.')}</div>`;
          return;
        }
        if (typeof mostrarMapaRotaFrete === 'function') {
          mostrarMapaRotaFrete(data);
        }
        freteAtual = {
          valor: Number(data.frete || 0),
          origem: data.origem || 'a_combinar',
          distanciaKm: data.distanciaKm ?? null,
          foraDaArea: !!data.foraDaArea,
          clienteReconhecido: !!data.clienteReconhecido,
        };
        atualizarTextoFreteInfo();
        renderizarComanda();

        const kmTxt = freteAtual.distanciaKm != null ? ` • ${String(freteAtual.distanciaKm).replace('.', ',')} km` : '';
        const tipoRotaTxt = data.distanciaTipo === 'rota_real' ? ' (rota real)' : (data.distanciaTipo === 'estimada_urbana' ? ' (estimativa urbana)' : '');
        resEl.style.display = 'block';
        if (freteAtual.origem === 'ficha_cliente') {
          resEl.style.borderColor = 'var(--border)';
          resEl.innerHTML = `<div style="font-size:16px;font-weight:700;color:var(--text)">${brl(freteAtual.valor)}</div><div style="font-size:11.5px;color:var(--muted);margin-top:3px">Frete fixo da sua ficha na loja${kmTxt}${tipoRotaTxt}</div>`;
        } else if (freteAtual.origem === 'tabela_km') {
          resEl.style.borderColor = 'var(--border)';
          resEl.innerHTML = `<div style="font-size:16px;font-weight:700;color:var(--text)">${freteAtual.valor <= 0 ? 'Frete Grátis' : brl(freteAtual.valor)}</div><div style="font-size:11.5px;color:var(--muted);margin-top:3px">Estimativa pela distância${kmTxt}${tipoRotaTxt}</div>`;
        } else if (freteAtual.origem === 'fora_da_area') {
          resEl.style.borderColor = 'var(--red)';
          resEl.innerHTML = `<div style="font-size:14px;font-weight:700;color:var(--red)">Fora da área de entrega</div><div style="font-size:11.5px;color:var(--muted);margin-top:3px">Distância estimada${kmTxt}${tipoRotaTxt}</div>`;
        } else {
          resEl.style.borderColor = 'var(--border)';
          resEl.innerHTML = `<div style="font-size:14px;font-weight:700">A combinar com a loja</div><div style="font-size:11.5px;color:var(--muted);margin-top:3px">Não foi possível estimar automaticamente${kmTxt}${tipoRotaTxt}.</div>`;
        }
      } catch (_) {
        resEl.style.display = 'block';
        resEl.style.borderColor = 'var(--red)';
        resEl.innerHTML = '<div style="font-size:12px;color:var(--red)">Erro de conexão ao calcular o frete.</div>';
      } finally {
        btn.disabled = false; btn.textContent = 'Calcular';
      }
    }

    async function carregarCatalogo() {
      const resp = await fetch('/api/web/catalogo' + window.location.search);
      const data = await resp.json();
      if (!data.sucesso) {
        document.getElementById('lojaNome').textContent = data.mensagem || 'Loja indisponível';
        return;
      }
      catalogo = data;
      renderizarCabecalho();
      renderizarBanners();
      renderizarCategorias();
      renderizarItens();
      carregarDadosClienteSalvos();
      renderizarComanda();
    }

    function _urlImagemWeb(src, extraQuery) {
      const s = String(src || '').trim();
      if (!s) return '';
      if (/^(https?:|data:image\/)/i.test(s)) return s;
      return '/api/imagem?caminho=' + encodeURIComponent(s) + (extraQuery || '');
    }

    function aoFalharLogoLoja() {
      const img = document.getElementById('lojaLogo');
      const fb = document.getElementById('lojaLogoFallback');
      if (img) img.style.display = 'none';
      if (fb) fb.style.display = 'flex';
    }

    function renderizarCabecalho() {
      const l = catalogo.loja;
      document.title = l.nome + ' • Cardápio';
      document.getElementById('lojaSegmento').textContent = l.segmento || 'Restaurante';
      document.getElementById('lojaNome').textContent = l.nome;
      const img = document.getElementById('lojaLogo');
      const fb = document.getElementById('lojaLogoFallback');
      if (fb) {
        const inicial = String(l.nome || 'N').trim().charAt(0).toUpperCase() || 'N';
        fb.textContent = inicial;
      }
      if (l.logo) {
        const extra = l.id ? '&loja_id=' + encodeURIComponent(l.id) : '';
        img.onload = () => {
          img.style.display = 'block';
          if (fb) fb.style.display = 'none';
        };
        img.src = _urlImagemWeb(l.logo, extra);
      } else {
        if (img) img.style.display = 'none';
        if (fb) fb.style.display = 'flex';
      }
      const st = document.getElementById('lojaStatus');
      st.textContent = l.aberta ? 'Aberta' : 'Fechada';
      st.className = 'badge ' + (l.aberta ? 'aberta' : 'fechada');
      document.getElementById('lojaHorario').textContent = l.horario || '';
      const infoOp = [];
      if (Number(l.tempoConclusaoMinutos || 0) > 0) {
        infoOp.push(`⏱ Tempo estimado: ~${Number(l.tempoConclusaoMinutos)} min`);
      }
      if (Number(l.pedidoMinimoEntrega || 0) > 0) {
        infoOp.push(`Pedido mínimo (entrega): ${brl(l.pedidoMinimoEntrega)}`);
      }
      const elInfoOp = document.getElementById('lojaInfoOperacional');
      if (elInfoOp) elInfoOp.textContent = infoOp.join(' • ');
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
      alternarCampoTroco();

      const boxAg = document.getElementById('boxAgendamentoWeb');
      if (boxAg) {
        boxAg.style.display = l.permitirAgendamentoWeb ? 'block' : 'none';
        if (!l.aberta && l.permitirAgendamentoWeb) {
          document.getElementById('cliModoHorario').value = 'agendar';
          alternarModoAgendamento();
        }
      }
      atualizarTextoFreteInfo();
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

    function renderizarBanners() {
      const box = document.getElementById('bannersWeb');
      if (!box) return;
      const lista = (catalogo && Array.isArray(catalogo.banners)) ? catalogo.banners : [];
      if (!lista.length) {
        box.style.display = 'none';
        box.innerHTML = '';
        return;
      }
      box.style.display = 'flex';
      box.innerHTML = lista.map((b) => `
        <div class="banner-card">
          ${b.titulo ? `<div class="banner-titulo">📢 ${escapeHtml(b.titulo)}</div>` : ''}
          ${b.texto ? `<div class="banner-texto">${escapeHtml(b.texto)}</div>` : ''}
        </div>
      `).join('');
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
      const cliNum = (document.getElementById('cliNumero')?.value || '').trim();
      const cliComp = (document.getElementById('cliComplemento')?.value || '').trim();
      const cliCep = (document.getElementById('cliCep')?.value || '').trim();
      const endMontado = [
        cliEnd + (cliEnd && cliNum ? `, ${cliNum}` : (cliNum ? cliNum : '')),
        cliComp ? `(${cliComp})` : '',
      ].filter(Boolean).join(' ');
      const endCompleto = cliTipo === 'retirada'
        ? 'Retirada no balcão'
        : (cliCep && endMontado ? `${endMontado} (CEP ${cliCep})` : endMontado);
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

      const freteValor = Number(freteAtual.valor || 0);
      const totalComFrete = total + freteValor;
      const fpAtual = document.getElementById('cliPagamento')?.value || '';
      const trocoParaNum = lerTrocoPara();
      const ehDinheiro = fpAtual.toLowerCase().includes('dinheiro');
      const trocoPrev = (ehDinheiro && trocoParaNum > totalComFrete) ? (trocoParaNum - totalComFrete) : 0;
      const trocoEl = document.getElementById('txtTrocoCalculado');
      if (trocoEl) {
        if (trocoPrev > 0) {
          trocoEl.style.display = 'block';
          trocoEl.textContent = `Troco a levar: ${brl(trocoPrev)}`;
        } else {
          trocoEl.style.display = 'none';
          trocoEl.textContent = '';
        }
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
          <div class="recibo-row"><span>Frete</span><span>${escapeHtml(rotuloFreteAtual())}</span></div>
          <div class="recibo-row recibo-total"><span>TOTAL</span><span>${brl(totalComFrete)}</span></div>
          ${trocoPrev > 0 ? `<div class="recibo-row recibo-item-extra" style="padding-left:0"><span>Troco para</span><span>${brl(trocoParaNum)}</span></div><div class="recibo-row recibo-item-extra" style="padding-left:0"><span>Troco</span><span>${brl(trocoPrev)}</span></div>` : ''}
          ${obsGeral ? `<div class="recibo-item-extra" style="padding-left:0;margin-top:6px">Obs: ${escapeHtml(obsGeral)}</div>` : ''}
          <div class="recibo-rodape">nousstudios.com.br</div>
        </div>
      `;
    }

    function renderizarComanda() {
      const lista = document.getElementById('comandaItens');
      const preview = document.getElementById('comandaPreview');
      let total = 0;
      carrinho.forEach((c) => { total += c.precoUnitario * c.quantidade; });

      const totalExibido = total + Number(freteAtual.valor || 0);
      document.getElementById('comandaTotalTopo').textContent = '• ' + brl(totalExibido);

      const permiteAgendar = !!(catalogo && catalogo.loja && catalogo.loja.permitirAgendamentoWeb);
      const lojaAberta = !!(catalogo && catalogo.loja && catalogo.loja.aberta);
      const podeEnviar = carrinho.length > 0 && (lojaAberta || permiteAgendar);
      const btnDesp = document.getElementById('btnDespachar');
      btnDesp.disabled = !podeEnviar;
      btnDesp.textContent = !lojaAberta
        ? (permiteAgendar ? 'Agendar Pedido' : 'Loja Fechada no Momento')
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
        if (salvo.cpf) document.getElementById('cliCpf').value = formatarCpf(salvo.cpf);
        if (salvo.telefone) document.getElementById('cliTelefone').value = salvo.telefone;
        if (salvo.endereco) document.getElementById('cliEndereco').value = salvo.endereco;
        if (salvo.numero) document.getElementById('cliNumero').value = salvo.numero;
        if (salvo.complemento) document.getElementById('cliComplemento').value = salvo.complemento;
        if (salvo.cep) document.getElementById('cliCep').value = salvo.cep;
        if (salvo.tipoEntrega) document.getElementById('cliTipoEntrega').value = salvo.tipoEntrega;
        atualizarBotaoPerfil(salvo.nome || '');
        alternarCamposEntrega();
        atualizarFreteWeb();
      } catch (_) {}
    }

    function alternarCampoTroco() {
      const fp = document.getElementById('cliPagamento')?.value || '';
      const box = document.getElementById('boxTrocoPara');
      if (box) box.style.display = fp.toLowerCase().includes('dinheiro') ? 'block' : 'none';
      renderizarComanda();
    }

    function lerTrocoPara() {
      const raw = (document.getElementById('cliTrocoPara')?.value || '').trim();
      if (!raw) return 0;
      const norm = raw.replace(/\./g, '').replace(',', '.').replace(/[^0-9.]/g, '');
      const n = parseFloat(norm);
      return Number.isFinite(n) && n > 0 ? n : 0;
    }

    function alternarModoAgendamento() {
      const modo = document.getElementById('cliModoHorario')?.value || 'agora';
      const box = document.getElementById('boxDataHoraAgendada');
      if (box) box.style.display = modo === 'agendar' ? 'block' : 'none';
    }

    function alternarCamposEntrega() {
      const tipo = document.getElementById('cliTipoEntrega').value;
      document.getElementById('boxEndereco').style.display = tipo === 'entrega' ? 'block' : 'none';
    }

    let modoSomentePerfil = false;
    function abrirModalClienteSomentePerfil() {
      modoSomentePerfil = true;
      document.getElementById('modalClienteTitulo').textContent = 'Meu Perfil';
      const tabs = document.getElementById('tabsPerfilBox');
      if (tabs) tabs.style.display = 'flex';
      alternarAbaPerfil('dados');
      const boxTipo = document.getElementById('boxTipoEntrega');
      const boxPag = document.getElementById('boxFormaPagamento');
      const boxObs = document.getElementById('boxObsFinal');
      const boxAgend = document.getElementById('boxAgendamentoWeb');
      const boxEnd = document.getElementById('boxEndereco');
      if (boxTipo) boxTipo.style.display = 'none';
      if (boxPag) boxPag.style.display = 'none';
      if (boxObs) boxObs.style.display = 'none';
      if (boxAgend) boxAgend.style.display = 'none';
      if (boxEnd) boxEnd.style.display = 'block';
      document.getElementById('modalClienteErro').textContent = '';
      document.getElementById('btnConfirmarEnvio').textContent = 'Salvar Meus Dados';
      document.getElementById('modalCliente').classList.add('aberto');
    }

    function abrirModalCliente() {
      modoSomentePerfil = false;
      document.getElementById('modalClienteTitulo').textContent = 'Seus Dados para o Pedido';
      const tabs = document.getElementById('tabsPerfilBox');
      if (tabs) tabs.style.display = 'none';
      const boxDados = document.getElementById('abaPerfilDados');
      const boxHist = document.getElementById('abaPerfilHistorico');
      if (boxDados) boxDados.style.display = 'block';
      if (boxHist) boxHist.style.display = 'none';
      const boxTipo = document.getElementById('boxTipoEntrega');
      const boxPag = document.getElementById('boxFormaPagamento');
      const boxObs = document.getElementById('boxObsFinal');
      const boxAgend = document.getElementById('boxAgendamentoWeb');
      if (boxTipo) boxTipo.style.display = 'block';
      if (boxPag) boxPag.style.display = 'block';
      if (boxObs) boxObs.style.display = 'block';
      if (boxAgend) {
        const permiteAgendar = !!(catalogo && catalogo.loja && catalogo.loja.permitirAgendamentoWeb);
        boxAgend.style.display = permiteAgendar ? 'block' : 'none';
      }
      alternarCamposEntrega();
      document.getElementById('cliObsFinal').value = document.getElementById('obsGeral').value;
      document.getElementById('modalClienteErro').textContent = '';
      document.getElementById('btnConfirmarEnvio').textContent = 'Enviar ao Balcão';
      document.getElementById('modalCliente').classList.add('aberto');
    }
    function fecharModalCliente() { document.getElementById('modalCliente').classList.remove('aberto'); }

    async function enviarPedidoFinal() {
      const nome = document.getElementById('cliNome').value.trim();
      const cpf = document.getElementById('cliCpf').value.trim();
      const telefone = document.getElementById('cliTelefone').value.trim();
      const tipoEntrega = document.getElementById('cliTipoEntrega').value;
      const enderecoBase = document.getElementById('cliEndereco').value.trim();
      const numero = document.getElementById('cliNumero').value.trim();
      const complemento = document.getElementById('cliComplemento').value.trim();
      const cep = document.getElementById('cliCep').value.trim();
      const endereco = [
        enderecoBase + (enderecoBase && numero ? `, ${numero}` : (numero ? numero : '')),
        complemento ? `(${complemento})` : '',
      ].filter(Boolean).join(' ');
      const formaPagamento = document.getElementById('cliPagamento').value;
      const trocoPara = formaPagamento.toLowerCase().includes('dinheiro') ? lerTrocoPara() : 0;
      const comentario = document.getElementById('cliObsFinal').value.trim();
      const permiteAgendar = !!(catalogo && catalogo.loja && catalogo.loja.permitirAgendamentoWeb);
      const modoHorario = permiteAgendar ? (document.getElementById('cliModoHorario')?.value || 'agora') : 'agora';
      const agendadoParaRaw = modoHorario === 'agendar' ? (document.getElementById('cliAgendadoPara')?.value || '').trim() : '';

      const err = document.getElementById('modalClienteErro');
      if (!nome) { err.textContent = 'Informe seu nome.'; return; }
      if (!validarCpfJs(cpf)) { err.textContent = 'Informe um CPF válido.'; return; }
      if (telefone.replace(/\D/g, '').length < 8) { err.textContent = 'Informe um telefone válido.'; return; }
      if (tipoEntrega === 'entrega' && !enderecoBase) { err.textContent = 'Informe o endereço de entrega.'; return; }
      if (tipoEntrega === 'entrega' && !numero) { err.textContent = 'Informe o número do local.'; return; }
      if (!modoSomentePerfil && tipoEntrega === 'entrega') {
        const pedMin = Number(catalogo?.loja?.pedidoMinimoEntrega || 0);
        const subtotalItens = carrinho.reduce((s, c) => s + (c.precoUnitario * c.quantidade), 0);
        if (pedMin > 0 && subtotalItens < pedMin) {
          err.textContent = `O pedido mínimo para entrega é ${brl(pedMin)}. Adicione mais itens ou escolha Retirar no balcão.`;
          return;
        }
      }
      if (!modoSomentePerfil && modoHorario === 'agendar' && !agendadoParaRaw) {
        err.textContent = 'Escolha a data e hora do agendamento.';
        return;
      }

      try {
        localStorage.setItem('nous_web_cliente', JSON.stringify({ nome, cpf, telefone, endereco: enderecoBase, numero, complemento, cep, tipoEntrega }));
        atualizarBotaoPerfil(nome);
        renderizarComanda();
      } catch (_) {}

      if (modoSomentePerfil) {
        await atualizarFreteWeb();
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
            cliente: {
              nome,
              cpf,
              telefone,
              endereco,
              cep,
              tipoEntrega,
              latitude: coordsCliente.lat,
              longitude: coordsCliente.lng,
            },
            formaPagamento,
            trocoPara: trocoPara > 0 ? trocoPara : undefined,
            comentario,
            agendadoPara: agendadoParaRaw || undefined,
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
        ultimoPedidoEnviado = { pedidoId: data.pedidoId, token: data.token, numero: data.numero, comanda: data.comanda || '' };
        salvarPedidoNoHistorico(data.pedidoId, data.token, data.numero);
        document.getElementById('confirmadoTexto').textContent =
          `Pedido #${String(data.numero).padStart(4, '0')} recebido pelo balcão!`;
        const confComanda = document.getElementById('confirmadoComanda');
        if (data.pedido && typeof montarReciboPadraoNousDePedido === 'function') {
          confComanda.innerHTML = montarReciboPadraoNousDePedido(data.pedido);
        } else {
          confComanda.textContent = data.comanda || '';
        }
        const btnWa = document.getElementById('btnWhatsappConfirmado');
        if (btnWa) {
          btnWa.style.display = obterTelefoneWhatsappLoja() ? 'block' : 'none';
        }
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

    let ultimoPedidoEnviado = null;
    function obterTelefoneWhatsappLoja() {
      const tel = somenteDigitos(catalogo?.loja?.telefone || '');
      if (tel.length < 8) return '';
      if (tel.length >= 12 && tel.startsWith('55')) return tel;
      return '55' + tel;
    }

    function abrirWhatsappPedidoWeb(textoComanda) {
      const numero = obterTelefoneWhatsappLoja();
      if (!numero) return;
      const texto = encodeURIComponent(String(textoComanda || '').trim());
      window.open(`https://wa.me/${numero}?text=${texto}`, '_blank', 'noopener,noreferrer');
    }

    function enviarUltimoPedidoWhatsapp() {
      if (!ultimoPedidoEnviado) return;
      abrirWhatsappPedidoWeb(ultimoPedidoEnviado.comanda || '');
    }

    function abrirChatUltimoPedido() {
      if (!ultimoPedidoEnviado) return;
      fecharConfirmado();
      abrirChatPedido(ultimoPedidoEnviado.pedidoId, ultimoPedidoEnviado.token, ultimoPedidoEnviado.numero, null);
    }

    /*__JS_CHAT_HIST__*/
    /*__JS_MAPA_FRETE__*/

    document.getElementById('campoBusca').addEventListener('input', renderizarItens);
    document.getElementById('obsGeral').addEventListener('input', renderizarComanda);
    document.getElementById('cliCpf').addEventListener('input', (e) => {
      e.target.value = formatarCpf(e.target.value);
      agendarBuscaClientePorCpf();
      agendarCalculoFrete();
    });
    document.getElementById('cliTelefone').addEventListener('input', agendarCalculoFrete);
    document.getElementById('cliEndereco').addEventListener('input', agendarCalculoFrete);
    document.getElementById('cliNumero').addEventListener('input', agendarCalculoFrete);
    document.getElementById('cliCep').addEventListener('input', agendarCalculoFrete);
    document.getElementById('btnDespachar').onclick = abrirModalCliente;
    const chatInp = document.getElementById('chatInputTexto');
    if (chatInp) {
      chatInp.addEventListener('keydown', (e) => { if (e.key === 'Enter') enviarMensagemChatWeb(); });
    }
    carregarCatalogo();
  </script>
</body>
</html>
''';
}
