/// Snippet JS de catálogo, CPF, frete e renderização de itens do Cardápio Web.
class CardapioWebJsCatalogoSnippet {
  CardapioWebJsCatalogoSnippet._();

  static const String js = r'''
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
    let enderecosSalvosWeb = [];
    let enderecoSalvoIdx = -1;
    let telefonesSalvosWeb = [];
    let nomePrincipalSalvoWeb = '';
    let telPrincipalSalvoWeb = '';
    let ultimoPedidoBannerCache = null;

    const brl = (v) => 'R$ ' + Number(v || 0).toFixed(2).replace('.', ',');
    const somenteDigitos = (s) => String(s || '').replace(/\D/g, '');

    function formatarCpf(v) {
      const d = somenteDigitos(v).slice(0, 14);
      if (d.length <= 11) {
        if (d.length <= 3) return d;
        if (d.length <= 6) return d.slice(0, 3) + '.' + d.slice(3);
        if (d.length <= 9) return d.slice(0, 3) + '.' + d.slice(3, 6) + '.' + d.slice(6);
        return d.slice(0, 3) + '.' + d.slice(3, 6) + '.' + d.slice(6, 9) + '-' + d.slice(9);
      }
      if (d.length <= 12) return d.slice(0, 2) + '.' + d.slice(2, 5) + '.' + d.slice(5, 8) + '/' + d.slice(8);
      return d.slice(0, 2) + '.' + d.slice(2, 5) + '.' + d.slice(5, 8) + '/' + d.slice(8, 12) + '-' + d.slice(12);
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

    function validarCnpjJs(v) {
      const cnpj = somenteDigitos(v);
      if (cnpj.length !== 14 || /^(\d)\1{13}$/.test(cnpj)) return false;
      const calc = (pesos) => {
        let soma = 0;
        for (let i = 0; i < pesos.length; i++) soma += Number(cnpj[i]) * pesos[i];
        const r = soma % 11;
        return r < 2 ? 0 : 11 - r;
      };
      const d1 = calc([5,4,3,2,9,8,7,6,5,4,3,2]);
      const d2 = calc([6,5,4,3,2,9,8,7,6,5,4,3,2]);
      return d1 === Number(cnpj[12]) && d2 === Number(cnpj[13]);
    }

    function validarCpfOuCnpjJs(v) {
      const d = somenteDigitos(v);
      if (d.length === 11) return validarCpfJs(d);
      if (d.length === 14) return validarCnpjJs(d);
      return false;
    }

    function formatarEnderecoResumo(end) {
      const base = [end.endereco || '', end.numero ? `nº ${end.numero}` : ''].filter(Boolean).join(', ');
      const extras = [end.complemento || '', end.cep ? `CEP ${end.cep}` : ''].filter(Boolean).join(' • ');
      if (!base) return extras;
      return extras ? `${base} (${extras})` : base;
    }

    function renderizarEnderecosSalvosWeb() {
      const box = document.getElementById('boxEnderecosSalvos');
      const lista = document.getElementById('listaEnderecosSalvos');
      const infoNovo = document.getElementById('txtNovoEndInfo');
      if (!box || !lista) return;
      if (!enderecosSalvosWeb.length) {
        box.style.display = 'none';
        lista.innerHTML = '';
        if (infoNovo) infoNovo.style.display = 'none';
        return;
      }
      box.style.display = 'block';
      const botoes = enderecosSalvosWeb.map((end, idx) => {
        const tagBase = end.principal ? 'Endereço principal' : (end.rotulo || `Endereço ${idx + 1}`);
        const freteTag = end.freteFixo == null
          ? ''
          : (Number(end.freteFixo) <= 0 ? ' • Frete isento' : ` • Frete ${brl(end.freteFixo)}`);
        const tag = `${tagBase}${freteTag}`;
        const ativo = idx === enderecoSalvoIdx ? ' ativo' : '';
        return `<button type="button" class="end-opcao${ativo}" onclick="selecionarEnderecoSalvoWeb(${idx})">
          <span class="end-opcao-tag">${escapeHtml(tag)}</span>
          <span>${escapeHtml(formatarEnderecoResumo(end))}</span>
        </button>`;
      });
      const novoAtivo = enderecoSalvoIdx === -1 ? ' ativo' : '';
      botoes.push(`<button type="button" class="end-opcao${novoAtivo}" onclick="iniciarNovoEnderecoWeb()">
        <strong>+ Adicionar novo endereço</strong>
      </button>`);
      lista.innerHTML = botoes.join('');
      if (infoNovo) infoNovo.style.display = enderecoSalvoIdx === -1 ? 'block' : 'none';
    }

    function selecionarEnderecoSalvoWeb(idx) {
      const end = enderecosSalvosWeb[idx];
      if (!end) return;
      enderecoSalvoIdx = idx;
      const inpEnd = document.getElementById('cliEndereco');
      const inpNum = document.getElementById('cliNumero');
      const inpComp = document.getElementById('cliComplemento');
      const inpCep = document.getElementById('cliCep');
      if (inpEnd) inpEnd.value = end.endereco || '';
      if (inpNum) inpNum.value = end.numero || '';
      if (inpComp) inpComp.value = end.complemento || '';
      if (inpCep) inpCep.value = end.cep || '';
      renderizarEnderecosSalvosWeb();
      atualizarFreteWeb();
      renderizarComanda();
    }

    function iniciarNovoEnderecoWeb() {
      enderecoSalvoIdx = -1;
      const inpEnd = document.getElementById('cliEndereco');
      const inpNum = document.getElementById('cliNumero');
      const inpComp = document.getElementById('cliComplemento');
      const inpCep = document.getElementById('cliCep');
      if (inpEnd) inpEnd.value = '';
      if (inpNum) inpNum.value = '';
      if (inpComp) inpComp.value = '';
      if (inpCep) inpCep.value = '';
      renderizarEnderecosSalvosWeb();
      if (inpEnd) inpEnd.focus();
      atualizarFreteWeb();
      renderizarComanda();
    }

    function renderizarTelefonesSalvosWeb() {
      const box = document.getElementById('boxTelefonesSalvos');
      if (!box) return;
      if (telefonesSalvosWeb.length < 2) {
        box.style.display = 'none';
        box.innerHTML = '';
        return;
      }
      box.style.display = 'flex';
      box.innerHTML = telefonesSalvosWeb.map((tel) =>
        `<button type="button" class="btn-mini" onclick="document.getElementById('cliTelefone').value='${escapeHtml(tel)}';verificarAlteracaoDadosPrincipais();atualizarFreteWeb();">${escapeHtml(tel)}</button>`
      ).join('');
    }

    function verificarAlteracaoDadosPrincipais() {
      const box = document.getElementById('boxConfirmarAtualizacaoDados');
      if (!box) return;
      const nomeAtual = (document.getElementById('cliNome')?.value || '').trim();
      const telAtualDig = somenteDigitos(document.getElementById('cliTelefone')?.value || '');
      const telSalvoDig = somenteDigitos(telPrincipalSalvoWeb);
      const mudouNome = !!nomePrincipalSalvoWeb && nomeAtual && nomeAtual.toLowerCase() !== nomePrincipalSalvoWeb.toLowerCase();
      const mudouTel = !!telSalvoDig && telAtualDig.length >= 8 && telAtualDig !== telSalvoDig;
      box.style.display = (mudouNome || mudouTel) ? 'block' : 'none';
    }

    async function verificarUltimoPedidoBannerWeb() {
      const box = document.getElementById('boxUltimoPedidoWeb');
      if (!box || typeof lerPedidosSalvos !== 'function') return;
      const salvos = lerPedidosSalvos();
      if (!salvos.length) {
        box.style.display = 'none';
        return;
      }
      try {
        const resp = await fetch('/api/web/pedidos/historico' + window.location.search, {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({ itens: salvos.slice(0, 1).map(p => ({ pedidoId: p.pedidoId, token: p.token })) }),
        });
        const data = await resp.json();
        const primeiro = (data && data.sucesso && Array.isArray(data.pedidos) && data.pedidos.length) ? data.pedidos[0] : null;
        if (!primeiro || !Array.isArray(primeiro.itens) || !primeiro.itens.length) {
          box.style.display = 'none';
          return;
        }
        ultimoPedidoBannerCache = primeiro;
        document.getElementById('ultimoPedidoTitulo').textContent = `Seu último pedido (#${String(primeiro.numero).padStart(4, '0')})`;
        document.getElementById('ultimoPedidoResumo').textContent = `${primeiro.produtoNome || ''} • ${brl(primeiro.valor)}`;
        box.style.display = 'block';
      } catch (_) {}
    }

    function repetirUltimoPedidoWeb() {
      if (ultimoPedidoBannerCache && typeof aplicarItensNoCarrinho === 'function') {
        aplicarItensNoCarrinho(ultimoPedidoBannerCache.itens || []);
      }
    }

    function rotuloFreteAtual() {
      const tipo = document.getElementById('cliTipoEntrega')?.value || 'entrega';
      if (tipo === 'retirada') return 'Grátis (retirada)';
      if (freteAtual.origem === 'isento_endereco' || freteAtual.origem === 'isento_cliente') return 'Isento (R$ 0,00)';
      if (freteAtual.origem === 'ficha_endereco' || freteAtual.origem === 'ficha_cliente') return brl(freteAtual.valor);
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
      if (!validarCpfOuCnpjJs(cpfFmt)) {
        ultimoCpfConsultado = '';
        enderecosSalvosWeb = [];
        enderecoSalvoIdx = -1;
        renderizarEnderecosSalvosWeb();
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
          if (data.requerConfirmacao) {
            if (infoEl) {
              infoEl.textContent = 'Cadastro encontrado nesta loja' +
                (data.telefoneMascarado ? ' (tel. ' + data.telefoneMascarado + ')' : '') +
                '. Para autopreencher, informe os 4 últimos dígitos do telefone cadastrado.';
            }
            return;
          }
          const inpNome = document.getElementById('cliNome');
          const inpTel = document.getElementById('cliTelefone');
          const inpEmail = document.getElementById('cliEmail');
          const inpEnd = document.getElementById('cliEndereco');
          const inpNum = document.getElementById('cliNumero');
          const inpComp = document.getElementById('cliComplemento');
          const inpCep = document.getElementById('cliCep');
          nomePrincipalSalvoWeb = data.nome || '';
          telPrincipalSalvoWeb = data.telefone || '';
          telefonesSalvosWeb = Array.isArray(data.telefones) ? data.telefones : (data.telefone ? [data.telefone] : []);
          if (data.nome && inpNome) inpNome.value = data.nome;
          if (data.telefone && inpTel) inpTel.value = data.telefone;
          if (data.email && inpEmail && !inpEmail.value) inpEmail.value = data.email;
          renderizarTelefonesSalvosWeb();
          verificarAlteracaoDadosPrincipais();
          enderecosSalvosWeb = Array.isArray(data.enderecos) ? data.enderecos : [];
          if (!enderecosSalvosWeb.length && (data.endereco || data.numero)) {
            enderecosSalvosWeb = [{
              id: 'principal',
              endereco: data.endereco || '',
              numero: data.numero || '',
              complemento: data.complemento || '',
              cep: data.cep || '',
              principal: true,
            }];
          }
          if (enderecosSalvosWeb.length) {
            selecionarEnderecoSalvoWeb(0);
          } else {
            if (data.endereco && inpEnd) inpEnd.value = data.endereco;
            if (data.numero && inpNum) inpNum.value = data.numero;
            if (data.complemento && inpComp) inpComp.value = data.complemento;
            if (data.cep && inpCep) inpCep.value = data.cep;
            renderizarEnderecosSalvosWeb();
          }
          if (data.nome) atualizarBotaoPerfil(data.nome);
          if (infoEl) {
            infoEl.style.display = 'block';
            infoEl.style.color = 'var(--green)';
            infoEl.textContent = data.contaNous
              ? '✓ Conta Nous encontrada — dados preenchidos automaticamente.'
              : '✓ Cliente encontrado — escolha um endereço ou adicione um novo.';
          }
          atualizarFreteWeb();
          renderizarComanda();
        } else {
          enderecosSalvosWeb = [];
          enderecoSalvoIdx = -1;
          telefonesSalvosWeb = [];
          nomePrincipalSalvoWeb = '';
          telPrincipalSalvoWeb = '';
          renderizarEnderecosSalvosWeb();
          renderizarTelefonesSalvosWeb();
          verificarAlteracaoDadosPrincipais();
          if (infoEl) {
            infoEl.style.display = 'none';
            infoEl.textContent = '';
          }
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
      const endSelId = (enderecoSalvoIdx >= 0 && enderecosSalvosWeb[enderecoSalvoIdx])
        ? (enderecosSalvosWeb[enderecoSalvoIdx].id || '')
        : '';
      try {
        const resp = await fetch('/api/web/calcular-frete' + window.location.search, {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({
            cpf,
            telefone,
            endereco,
            enderecoSelecionadoId: endSelId,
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
      if (freteAtual.origem === 'isento_endereco') {
        el.style.color = 'var(--green)';
        el.textContent = 'Isento de frete para este endereço (R$ 0,00).';
      } else if (freteAtual.origem === 'ficha_endereco') {
        el.style.color = 'var(--green)';
        el.textContent = `Frete fixo deste endereço: ${brl(freteAtual.valor)}`;
      } else if (freteAtual.origem === 'isento_cliente') {
        el.style.color = 'var(--green)';
        el.textContent = 'Cliente isento de frete (R$ 0,00).';
      } else if (freteAtual.origem === 'ficha_cliente') {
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
        if (freteAtual.origem === 'isento_cliente') {
          resEl.style.borderColor = 'var(--green)';
          resEl.innerHTML = `<div style="font-size:16px;font-weight:700;color:var(--green)">Frete Isento</div><div style="font-size:11.5px;color:var(--muted);margin-top:3px">Cliente isento pela loja (liberado mesmo fora da área)${kmTxt}${tipoRotaTxt}</div>`;
        } else if (freteAtual.origem === 'ficha_cliente') {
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
''';
}
