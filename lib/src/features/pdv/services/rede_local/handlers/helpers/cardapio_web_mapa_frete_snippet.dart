/// Snippet modular de CSS, HTML e JS para exibir o mapa visto de cima com
/// animação da rota no modal de cálculo de frete do Catálogo Web.
///
/// Padrão visual dark Nous (`#000000`), animação idêntica à do mapa do app
/// (`easeOutCubic`, `750ms`, linha dupla azul `#1A56DB`/`#4285F4`), suporte a
/// **fullscreen**, **zoom por pinça** (2 dedos), **pan** (arrastar) e scroll.
class CardapioWebMapaFreteSnippet {
  CardapioWebMapaFreteSnippet._();

  static const String css = r'''
    .frete-mapa-wrap {
      display: none;
      position: relative;
      width: 100%;
      height: 220px;
      border-radius: 12px;
      overflow: hidden;
      border: 1px solid var(--border);
      background: #000000;
      margin-bottom: 10px;
      touch-action: none;
      user-select: none;
    }
    .frete-mapa-wrap.visivel { display: block; }
    .frete-mapa-wrap.fullscreen {
      position: fixed;
      inset: 0;
      width: 100vw;
      height: 100vh;
      border-radius: 0;
      border: none;
      margin: 0;
      z-index: 95;
    }
    .frete-mapa-canvas {
      display: block;
      width: 100%;
      height: 100%;
      cursor: grab;
    }
    .frete-mapa-canvas:active { cursor: grabbing; }
    .frete-mapa-rodape {
      position: absolute;
      left: 8px;
      right: 8px;
      bottom: 8px;
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: 6px;
      pointer-events: none;
    }
    .frete-mapa-acoes {
      display: flex;
      align-items: center;
      gap: 6px;
      pointer-events: auto;
    }
    .frete-mapa-badge {
      background: rgba(0, 0, 0, 0.88);
      border: 1px solid rgba(255, 255, 255, 0.16);
      color: var(--text);
      border-radius: 999px;
      padding: 4px 10px;
      font-size: 11px;
      font-weight: 600;
      backdrop-filter: blur(4px);
    }
    .frete-mapa-btn {
      pointer-events: auto;
      background: rgba(0, 0, 0, 0.88);
      border: 1px solid rgba(255, 255, 255, 0.22);
      color: var(--text);
      border-radius: 999px;
      padding: 4px 10px;
      font-size: 11px;
      cursor: pointer;
    }
    .frete-mapa-btn:hover {
      border-color: var(--text);
      background: rgba(20, 20, 20, 0.96);
    }
    .frete-mapa-topo {
      position: absolute;
      top: 8px;
      left: 8px;
      right: 8px;
      display: flex;
      align-items: center;
      justify-content: space-between;
      pointer-events: none;
    }
    .frete-mapa-atrib {
      font-size: 9px;
      color: rgba(255, 255, 255, 0.42);
      pointer-events: none;
      text-shadow: 0 1px 2px #000;
    }
''';

  static const String html = r'''
      <div id="calcFreteMapaWrap" class="frete-mapa-wrap">
        <canvas id="calcFreteMapaCanvas" class="frete-mapa-canvas"></canvas>
        <div class="frete-mapa-topo">
          <span class="frete-mapa-atrib">© OpenStreetMap</span>
          <button type="button" id="btnMapaFullscreen" class="frete-mapa-btn" onclick="alternarFullscreenMapaFrete()" title="Tela cheia">⤢ Tela cheia</button>
        </div>
        <div class="frete-mapa-rodape">
          <span id="calcFreteMapaBadge" class="frete-mapa-badge">Calculando trajeto...</span>
          <div class="frete-mapa-acoes">
            <button type="button" class="frete-mapa-btn" onclick="repetirAnimacaoRotaFrete()" title="Repetir animação">↻ Ver rota</button>
          </div>
        </div>
      </div>
''';

  static const String js = r'''
    let _rotaMapaRaf = null;
    let _rotaMapaDados = null;
    let _rotaMapaTiles = {};
    let _rotaMapaUltimoProgresso = 0;
    let _rotaMapaFullscreen = false;
    let _rotaMapaGestosProntos = false;
    let _rotaMapaCam = { zoom: 14, centerLat: 0, centerLng: 0, inicializado: false };

    function _mercX(lon, z) {
      return ((lon + 180) / 360) * Math.pow(2, z) * 256;
    }

    function _mercY(lat, z) {
      const clamped = Math.max(-85.0511, Math.min(85.0511, lat));
      const rad = (clamped * Math.PI) / 180;
      const n = Math.log(Math.tan(Math.PI / 4 + rad / 2));
      return ((1 - n / Math.PI) / 2) * Math.pow(2, z) * 256;
    }

    function _invMercLon(x, z) {
      return (x / (Math.pow(2, z) * 256)) * 360 - 180;
    }

    function _invMercLat(y, z) {
      const n = Math.PI - (2 * Math.PI * y) / (Math.pow(2, z) * 256);
      return (180 / Math.PI) * Math.atan(0.5 * (Math.exp(n) - Math.exp(-n)));
    }

    function pararAnimacaoRotaFrete() {
      if (_rotaMapaRaf != null) {
        cancelAnimationFrame(_rotaMapaRaf);
        _rotaMapaRaf = null;
      }
    }

    function alternarFullscreenMapaFrete() {
      const wrap = document.getElementById('calcFreteMapaWrap');
      const btn = document.getElementById('btnMapaFullscreen');
      if (!wrap) return;
      _rotaMapaFullscreen = !_rotaMapaFullscreen;
      wrap.classList.toggle('fullscreen', _rotaMapaFullscreen);
      if (btn) btn.textContent = _rotaMapaFullscreen ? '× Fechar' : '⤢ Tela cheia';
      if (_rotaMapaDados) {
        requestAnimationFrame(() => _redesenhandoAtual());
      }
    }

    function ocultarMapaRotaFrete() {
      pararAnimacaoRotaFrete();
      _rotaMapaDados = null;
      _rotaMapaFullscreen = false;
      const wrap = document.getElementById('calcFreteMapaWrap');
      const btn = document.getElementById('btnMapaFullscreen');
      if (wrap) {
        wrap.classList.remove('visivel');
        wrap.classList.remove('fullscreen');
      }
      if (btn) btn.textContent = '⤢ Tela cheia';
    }

    function repetirAnimacaoRotaFrete() {
      if (!_rotaMapaDados) return;
      _iniciarAnimacaoRota(_rotaMapaDados);
    }

    function _redesenhandoAtual() {
      const canvas = document.getElementById('calcFreteMapaCanvas');
      if (!canvas || !_rotaMapaDados) return;
      _desenharQuadroRota(canvas, _rotaMapaDados, _rotaMapaUltimoProgresso);
    }

    function _ajustarCameraInicial(dados, canvas) {
      const rect = canvas.getBoundingClientRect();
      const w = Math.max(240, Math.round(rect.width || 380));
      const h = Math.max(160, Math.round(rect.height || 220));
      const fit = _calcularEnquadramento(dados.pontos, w, h);
      _rotaMapaCam = {
        zoom: fit.zoom,
        centerLat: _invMercLat(fit.centerY, fit.zoom),
        centerLng: _invMercLon(fit.centerX, fit.zoom),
        inicializado: true,
      };
    }

    function _ligarGestosMapa(canvas) {
      if (_rotaMapaGestosProntos) return;
      _rotaMapaGestosProntos = true;

      let arrastando = false;
      let ultX = 0;
      let ultY = 0;
      let pinçaDist = null;
      let pinçaZoomBase = 14;

      function moverPorDelta(dx, dy) {
        const z = _rotaMapaCam.zoom;
        const cx = _mercX(_rotaMapaCam.centerLng, z) - dx;
        const cy = _mercY(_rotaMapaCam.centerLat, z) - dy;
        _rotaMapaCam.centerLng = _invMercLon(cx, z);
        _rotaMapaCam.centerLat = _invMercLat(cy, z);
        _redesenhandoAtual();
      }

      canvas.addEventListener('pointerdown', (e) => {
        if (e.pointerType === 'touch') return;
        arrastando = true;
        ultX = e.clientX;
        ultY = e.clientY;
        canvas.setPointerCapture(e.pointerId);
      });
      canvas.addEventListener('pointermove', (e) => {
        if (!arrastando || e.pointerType === 'touch') return;
        moverPorDelta(e.clientX - ultX, e.clientY - ultY);
        ultX = e.clientX;
        ultY = e.clientY;
      });
      canvas.addEventListener('pointerup', () => { arrastando = false; });
      canvas.addEventListener('pointercancel', () => { arrastando = false; });

      canvas.addEventListener('wheel', (e) => {
        e.preventDefault();
        const delta = e.deltaY < 0 ? 0.5 : -0.5;
        _rotaMapaCam.zoom = Math.max(4, Math.min(18, _rotaMapaCam.zoom + delta));
        _redesenhandoAtual();
      }, { passive: false });

      canvas.addEventListener('touchstart', (e) => {
        if (e.touches.length === 1) {
          pinçaDist = null;
          ultX = e.touches[0].clientX;
          ultY = e.touches[0].clientY;
        } else if (e.touches.length === 2) {
          const dx = e.touches[0].clientX - e.touches[1].clientX;
          const dy = e.touches[0].clientY - e.touches[1].clientY;
          pinçaDist = Math.hypot(dx, dy);
          pinçaZoomBase = _rotaMapaCam.zoom;
        }
      }, { passive: false });

      canvas.addEventListener('touchmove', (e) => {
        e.preventDefault();
        if (e.touches.length === 1 && pinçaDist == null) {
          const nx = e.touches[0].clientX;
          const ny = e.touches[0].clientY;
          moverPorDelta(nx - ultX, ny - ultY);
          ultX = nx;
          ultY = ny;
        } else if (e.touches.length === 2 && pinçaDist && pinçaDist > 0) {
          const dx = e.touches[0].clientX - e.touches[1].clientX;
          const dy = e.touches[0].clientY - e.touches[1].clientY;
          const novaDist = Math.hypot(dx, dy);
          const dz = Math.log2(novaDist / pinçaDist);
          _rotaMapaCam.zoom = Math.max(4, Math.min(18, pinçaZoomBase + dz));
          _redesenhandoAtual();
        }
      }, { passive: false });

      canvas.addEventListener('touchend', (e) => {
        if (e.touches.length < 2) pinçaDist = null;
        if (e.touches.length === 1) {
          ultX = e.touches[0].clientX;
          ultY = e.touches[0].clientY;
        }
      });
    }

    function mostrarMapaRotaFrete(data) {
      const wrap = document.getElementById('calcFreteMapaWrap');
      const canvas = document.getElementById('calcFreteMapaCanvas');
      const badge = document.getElementById('calcFreteMapaBadge');
      if (!wrap || !canvas) return;

      let pontos = Array.isArray(data.rotaPontos) ? data.rotaPontos : [];
      if (pontos.length < 2 && data.origemCoord && data.destinoCoord) {
        pontos = [
          [Number(data.origemCoord.lat), Number(data.origemCoord.lng)],
          [Number(data.destinoCoord.lat), Number(data.destinoCoord.lng)],
        ];
      }
      if (pontos.length < 2) {
        ocultarMapaRotaFrete();
        return;
      }

      wrap.classList.add('visivel');
      _ligarGestosMapa(canvas);

      const kmVal = data.distanciaKm != null ? String(data.distanciaKm).replace('.', ',') + ' km' : '';
      const minVal = data.duracaoSegundos != null ? Math.max(1, Math.round(Number(data.duracaoSegundos) / 60)) + ' min' : '';
      const tipoLabel = data.distanciaTipo === 'rota_real' ? 'Rota real' : 'Estimativa urbana';
      if (badge) {
        badge.textContent = [tipoLabel, kmVal, minVal ? '~' + minVal : ''].filter(Boolean).join(' • ');
      }

      _rotaMapaDados = {
        pontos: pontos.map((p) => [Number(p[0]), Number(p[1])]),
        ehReal: data.distanciaTipo === 'rota_real',
      };
      requestAnimationFrame(() => {
        _ajustarCameraInicial(_rotaMapaDados, canvas);
        _iniciarAnimacaoRota(_rotaMapaDados);
      });
    }

    function _calcularEnquadramento(pontos, w, h) {
      let minLat = Infinity, maxLat = -Infinity, minLng = Infinity, maxLng = -Infinity;
      for (const p of pontos) {
        if (p[0] < minLat) minLat = p[0];
        if (p[0] > maxLat) maxLat = p[0];
        if (p[1] < minLng) minLng = p[1];
        if (p[1] > maxLng) maxLng = p[1];
      }
      const pad = 42;
      const targetW = Math.max(40, w - pad * 2);
      const targetH = Math.max(40, h - pad * 2 - 14);
      let zoom = 15;
      for (let z = 16; z >= 4; z--) {
        const dx = Math.abs(_mercX(maxLng, z) - _mercX(minLng, z));
        const dy = Math.abs(_mercY(minLat, z) - _mercY(maxLat, z));
        if (dx <= targetW && dy <= targetH) {
          zoom = z;
          break;
        }
      }
      const centerX = (_mercX(minLng, zoom) + _mercX(maxLng, zoom)) / 2;
      const centerY = (_mercY(minLat, zoom) + _mercY(maxLat, zoom)) / 2;
      return { zoom, centerX, centerY };
    }

    function _obterTile(z, x, y, onReady) {
      const maxIdx = Math.pow(2, z);
      if (y < 0 || y >= maxIdx) return null;
      const wx = ((x % maxIdx) + maxIdx) % maxIdx;
      const key = `${z}/${wx}/${y}`;
      const existing = _rotaMapaTiles[key];
      if (existing) return existing;
      const img = new Image();
      img.crossOrigin = 'anonymous';
      const entry = { img, loaded: false, failed: false };
      img.onload = () => { entry.loaded = true; onReady(); };
      img.onerror = () => { entry.failed = true; };
      img.src = `https://tile.openstreetmap.org/${z}/${wx}/${y}.png`;
      _rotaMapaTiles[key] = entry;
      return entry;
    }

    function _desenharQuadroRota(canvas, dados, progresso) {
      const rect = canvas.getBoundingClientRect();
      const dpr = window.devicePixelRatio || 1;
      const w = Math.max(240, Math.round(rect.width || 380));
      const h = Math.max(160, Math.round(rect.height || 220));
      if (canvas.width !== Math.round(w * dpr) || canvas.height !== Math.round(h * dpr)) {
        canvas.width = Math.round(w * dpr);
        canvas.height = Math.round(h * dpr);
      }
      const ctx = canvas.getContext('2d');
      ctx.setTransform(dpr, 0, 0, dpr, 0, 0);

      // Fundo preto absoluto (padrão visual Nous) + grade sutil offline
      ctx.fillStyle = '#000000';
      ctx.fillRect(0, 0, w, h);
      ctx.strokeStyle = 'rgba(255,255,255,0.035)';
      ctx.lineWidth = 1;
      for (let gx = 0; gx < w; gx += 28) {
        ctx.beginPath(); ctx.moveTo(gx, 0); ctx.lineTo(gx, h); ctx.stroke();
      }
      for (let gy = 0; gy < h; gy += 28) {
        ctx.beginPath(); ctx.moveTo(0, gy); ctx.lineTo(w, gy); ctx.stroke();
      }

      if (!_rotaMapaCam.inicializado) _ajustarCameraInicial(dados, canvas);
      const zFloat = _rotaMapaCam.zoom;
      const zTile = Math.max(4, Math.min(18, Math.round(zFloat)));
      const scale = Math.pow(2, zFloat - zTile);
      const centerX = _mercX(_rotaMapaCam.centerLng, zTile);
      const centerY = _mercY(_rotaMapaCam.centerLat, zTile);
      const tilePx = 256 * scale;
      const offsetX = w / 2 - centerX * scale;
      const offsetY = (h - 6) / 2 - centerY * scale;

      const minTX = Math.floor((centerX - (w / 2) / scale) / 256);
      const maxTX = Math.floor((centerX + (w / 2) / scale) / 256);
      const minTY = Math.floor((centerY - (h / 2) / scale) / 256);
      const maxTY = Math.floor((centerY + (h / 2) / scale) / 256);

      // Tiles OpenStreetMap em modo dark monocromático Nous
      ctx.save();
      ctx.filter = 'invert(1) hue-rotate(180deg) brightness(0.72) contrast(1.18) saturate(0.12)';
      for (let ty = minTY; ty <= maxTY; ty++) {
        for (let tx = minTX; tx <= maxTX; tx++) {
          const entry = _obterTile(zTile, tx, ty, () => {
            if (_rotaMapaDados && _rotaMapaRaf == null) {
              _desenharQuadroRota(canvas, _rotaMapaDados, _rotaMapaUltimoProgresso);
            }
          });
          if (entry && entry.loaded) {
            ctx.drawImage(
              entry.img,
              tx * tilePx + offsetX,
              ty * tilePx + offsetY,
              tilePx + 0.5,
              tilePx + 0.5,
            );
          }
        }
      }
      ctx.restore();

      const telaPts = dados.pontos.map((p) => ({
        x: _mercX(p[1], zTile) * scale + offsetX,
        y: _mercY(p[0], zTile) * scale + offsetY,
      }));

      const acum = [0];
      let totalLen = 0;
      for (let i = 1; i < telaPts.length; i++) {
        totalLen += Math.hypot(
          telaPts[i].x - telaPts[i - 1].x,
          telaPts[i].y - telaPts[i - 1].y,
        );
        acum.push(totalLen);
      }

      if (!dados.ehReal) {
        ctx.save();
        ctx.beginPath();
        telaPts.forEach((pt, idx) => (idx === 0 ? ctx.moveTo(pt.x, pt.y) : ctx.lineTo(pt.x, pt.y)));
        ctx.strokeStyle = 'rgba(66, 133, 244, 0.25)';
        ctx.lineWidth = 4;
        ctx.setLineDash([7, 7]);
        ctx.lineCap = 'round';
        ctx.lineJoin = 'round';
        ctx.stroke();
        ctx.restore();
      }

      // Revelação progressiva idêntica ao mapa do Nous (easeOutCubic, 750ms)
      const alvoLen = totalLen * Math.max(0, Math.min(1, progresso));
      const drawPts = [telaPts[0]];
      for (let i = 1; i < telaPts.length; i++) {
        if (acum[i] <= alvoLen) {
          drawPts.push(telaPts[i]);
        } else {
          const seg = acum[i] - acum[i - 1];
          const t = seg > 0 ? (alvoLen - acum[i - 1]) / seg : 0;
          drawPts.push({
            x: telaPts[i - 1].x + (telaPts[i].x - telaPts[i - 1].x) * t,
            y: telaPts[i - 1].y + (telaPts[i].y - telaPts[i - 1].y) * t,
          });
          break;
        }
      }

      if (drawPts.length >= 2) {
        ctx.save();
        ctx.beginPath();
        drawPts.forEach((pt, idx) => (idx === 0 ? ctx.moveTo(pt.x, pt.y) : ctx.lineTo(pt.x, pt.y)));
        ctx.lineCap = 'round';
        ctx.lineJoin = 'round';
        ctx.strokeStyle = '#1A56DB';
        ctx.lineWidth = 8;
        ctx.stroke();
        ctx.strokeStyle = '#4285F4';
        ctx.lineWidth = 5;
        ctx.stroke();
        ctx.restore();
      }

      const inicio = telaPts[0];
      ctx.beginPath();
      ctx.arc(inicio.x, inicio.y, 7, 0, Math.PI * 2);
      ctx.fillStyle = '#000000';
      ctx.fill();
      ctx.lineWidth = 3;
      ctx.strokeStyle = '#4285F4';
      ctx.stroke();

      const fim = telaPts[telaPts.length - 1];
      ctx.beginPath();
      ctx.arc(fim.x, fim.y, 7.5, 0, Math.PI * 2);
      ctx.fillStyle = '#ef4444';
      ctx.fill();
      ctx.lineWidth = 2;
      ctx.strokeStyle = '#000000';
      ctx.stroke();
      ctx.beginPath();
      ctx.arc(fim.x, fim.y, 2.5, 0, Math.PI * 2);
      ctx.fillStyle = '#ffffff';
      ctx.fill();
    }

    function _iniciarAnimacaoRota(dados) {
      pararAnimacaoRotaFrete();
      const canvas = document.getElementById('calcFreteMapaCanvas');
      if (!canvas) return;
      const duracaoMs = 750;
      const inicio = performance.now();

      function tick(agora) {
        const dt = agora - inicio;
        if (dt < duracaoMs) {
          const t = Math.max(0, Math.min(1, dt / duracaoMs));
          const ease = 1 - Math.pow(1 - t, 3);
          _rotaMapaUltimoProgresso = ease;
          _desenharQuadroRota(canvas, dados, ease);
          _rotaMapaRaf = requestAnimationFrame(tick);
        } else {
          _rotaMapaUltimoProgresso = 1;
          _desenharQuadroRota(canvas, dados, 1);
          _rotaMapaRaf = null;
        }
      }
      _rotaMapaRaf = requestAnimationFrame(tick);
    }
''';
}
