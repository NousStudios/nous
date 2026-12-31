import 'package:nous/src/features/pdv/services/rede_local/handlers/helpers/cardapio_web_chat_historico_snippet.dart';
import 'package:nous/src/features/pdv/services/rede_local/handlers/helpers/cardapio_web_js_catalogo_snippet.dart';
import 'package:nous/src/features/pdv/services/rede_local/handlers/helpers/cardapio_web_js_pedido_snippet.dart';
import 'package:nous/src/features/pdv/services/rede_local/handlers/helpers/cardapio_web_mapa_frete_snippet.dart';

/// Template HTML/CSS/JS soberano do Cardápio Web ("Anota Aí" do Nous),
/// servido diretamente pelo ServidorRedeLocal do balcão (via LAN ou túnel Cloudflare).
class CardapioWebHtmlTemplate {
  CardapioWebHtmlTemplate._();

  static String get html => _htmlBase
      .replaceFirst('/*__CSS_CHAT_HIST__*/', CardapioWebChatHistoricoSnippet.css)
      .replaceFirst('<!--__MODAIS_CHAT_HIST__-->', CardapioWebChatHistoricoSnippet.modaisHtml)
      .replaceFirst('/*__CSS_MAPA_FRETE__*/', CardapioWebMapaFreteSnippet.css)
      .replaceFirst('<!--__HTML_MAPA_FRETE__-->', CardapioWebMapaFreteSnippet.html)
      .replaceFirst('/*__JS_CATALOGO_WEB__*/', CardapioWebJsCatalogoSnippet.js)
      .replaceFirst('/*__JS_PEDIDO_WEB__*/', CardapioWebJsPedidoSnippet.js)
      .replaceFirst('/*__JS_CHAT_HIST__*/', CardapioWebChatHistoricoSnippet.js)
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
    .enderecos-salvos {
      display: flex; flex-direction: column; gap: 6px; margin-top: 6px; margin-bottom: 10px;
    }
    .end-opcao {
      text-align: left; width: 100%; background: #000000; color: var(--text);
      border: 1px solid var(--border); border-radius: 10px; padding: 9px 11px;
      font-size: 12px; cursor: pointer; transition: border-color 0.15s, background 0.15s;
    }
    .end-opcao:hover { border-color: var(--text); background: #141414; }
    .end-opcao.ativo { border-color: var(--green); }
    .end-opcao-tag {
      font-size: 10px; color: var(--muted); display: block; margin-bottom: 2px;
    }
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
        <div id="boxUltimoPedidoWeb" style="display:none;border:1px solid var(--border);border-radius:12px;padding:11px 12px;margin-bottom:12px">
          <div style="display:flex;justify-content:space-between;align-items:center;gap:8px;flex-wrap:wrap">
            <div style="font-size:12px">
              <strong id="ultimoPedidoTitulo">Seu último pedido</strong>
              <div id="ultimoPedidoResumo" style="color:var(--muted);font-size:11px;margin-top:2px"></div>
            </div>
            <button type="button" class="btn-sec" style="flex:none;padding:7px 11px;font-size:12px" onclick="repetirUltimoPedidoWeb()">↻ Repetir pedido</button>
          </div>
        </div>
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
      <label class="label">CPF ou CNPJ *</label>
      <input id="cliCpf" class="campo" inputmode="numeric" maxlength="18" placeholder="000.000.000-00 ou 00.000.000/0000-00" />
      <div id="txtCpfInfo" style="font-size:11.5px;color:var(--green);margin-top:-6px;margin-bottom:8px;display:none"></div>
      <label class="label">Nome *</label>
      <input id="cliNome" class="campo" placeholder="Seu nome completo" />
      <label class="label">Telefone / WhatsApp *</label>
      <div id="boxTelefonesSalvos" style="display:none;margin-top:4px;margin-bottom:6px;gap:6px;flex-wrap:wrap"></div>
      <input id="cliTelefone" class="campo" placeholder="(00) 00000-0000" />
      <label class="label">Email (opcional)</label>
      <input id="cliEmail" class="campo" type="email" placeholder="voce@email.com" />
      <div id="boxConfirmarAtualizacaoDados" style="display:none;border:1px solid var(--border);border-radius:10px;padding:9px;margin-bottom:10px;font-size:11.5px;color:var(--muted)">
        <div>Detectamos um nome ou telefone diferente do cadastro principal. Por segurança, o novo telefone será adicionado como contato extra sem apagar o principal.</div>
        <label style="display:flex;align-items:center;gap:6px;margin-top:6px;color:var(--text)">
          <input id="chkAtualizarDadosPrincipais" type="checkbox" />
          <span>Quero atualizar meu nome e telefone principal</span>
        </label>
        <input id="cliConfirmacaoUlt4" class="campo" inputmode="numeric" maxlength="4" placeholder="4 últimos dígitos do telefone cadastrado" style="margin-top:6px;margin-bottom:0" />
      </div>
      <div id="boxTipoEntrega">
        <label class="label">Tipo de entrega</label>
        <select id="cliTipoEntrega" class="campo" onchange="alternarCamposEntrega(); atualizarFreteWeb();">
          <option value="entrega">Entrega no endereço</option>
          <option value="retirada">Retirar no balcão</option>
        </select>
      </div>
      <div id="boxEndereco">
        <div id="boxEnderecosSalvos" style="display:none;margin-bottom:10px">
          <label class="label">Endereços cadastrados</label>
          <div id="listaEnderecosSalvos" class="enderecos-salvos"></div>
          <div id="txtNovoEndInfo" style="font-size:11px;color:var(--muted);display:none;margin-top:-4px;margin-bottom:6px">
            Preencha abaixo o novo endereço — ele será adicionado à sua ficha ao enviar o pedido.
          </div>
        </div>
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
/*__JS_CATALOGO_WEB__*/
/*__JS_PEDIDO_WEB__*/
  </script>
</body>
</html>
''';
}
