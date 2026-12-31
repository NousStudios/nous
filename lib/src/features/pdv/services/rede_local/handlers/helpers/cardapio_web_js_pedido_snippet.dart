/// Snippet JS de modal de item, comanda, dados do cliente e envio de pedido do Cardápio Web.
class CardapioWebJsPedidoSnippet {
  CardapioWebJsPedidoSnippet._();

  static const String js = r'''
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
        if (salvo.email && document.getElementById('cliEmail')) document.getElementById('cliEmail').value = salvo.email;
        if (salvo.endereco) document.getElementById('cliEndereco').value = salvo.endereco;
        if (salvo.numero) document.getElementById('cliNumero').value = salvo.numero;
        if (salvo.complemento) document.getElementById('cliComplemento').value = salvo.complemento;
        if (salvo.cep) document.getElementById('cliCep').value = salvo.cep;
        if (salvo.tipoEntrega) document.getElementById('cliTipoEntrega').value = salvo.tipoEntrega;
        atualizarBotaoPerfil(salvo.nome || '');
        alternarCamposEntrega();
        if (salvo.cpf) agendarBuscaClientePorCpf();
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
      const email = (document.getElementById('cliEmail')?.value || '').trim();
      const atualizarDadosPrincipais = !!(document.getElementById('chkAtualizarDadosPrincipais')?.checked);
      const confirmacaoUltimosDigitos = (document.getElementById('cliConfirmacaoUlt4')?.value || '').trim();
      const enderecoSelecionadoId = (enderecoSalvoIdx >= 0 && enderecosSalvosWeb[enderecoSalvoIdx])
        ? (enderecosSalvosWeb[enderecoSalvoIdx].id || '')
        : '';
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
      if (!validarCpfOuCnpjJs(cpf)) { err.textContent = 'Informe um CPF ou CNPJ válido.'; return; }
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
        localStorage.setItem('nous_web_cliente', JSON.stringify({ nome, cpf, telefone, email, endereco: enderecoBase, numero, complemento, cep, tipoEntrega }));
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
              email,
              atualizarDadosPrincipais,
              confirmacaoUltimosDigitos,
              enderecoSelecionadoId,
              endereco,
              enderecoBase,
              numero,
              complemento,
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
        ultimoCpfConsultado = '';
        ultimoPedidoEnviado = { pedidoId: data.pedidoId, token: data.token, numero: data.numero, comanda: data.comanda || '' };
        salvarPedidoNoHistorico(data.pedidoId, data.token, data.numero);
        if (typeof verificarUltimoPedidoBannerWeb === 'function') verificarUltimoPedidoBannerWeb();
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
    document.getElementById('cliNome').addEventListener('input', verificarAlteracaoDadosPrincipais);
    document.getElementById('cliTelefone').addEventListener('input', () => {
      verificarAlteracaoDadosPrincipais();
      agendarCalculoFrete();
    });
    document.getElementById('cliEndereco').addEventListener('input', agendarCalculoFrete);
    document.getElementById('cliNumero').addEventListener('input', agendarCalculoFrete);
    document.getElementById('cliCep').addEventListener('input', agendarCalculoFrete);
    document.getElementById('btnDespachar').onclick = abrirModalCliente;
    const chatInp = document.getElementById('chatInputTexto');
    if (chatInp) {
      chatInp.addEventListener('keydown', (e) => { if (e.key === 'Enter') enviarMensagemChatWeb(); });
    }
    carregarCatalogo();
    if (typeof verificarUltimoPedidoBannerWeb === 'function') verificarUltimoPedidoBannerWeb();
''';
}
