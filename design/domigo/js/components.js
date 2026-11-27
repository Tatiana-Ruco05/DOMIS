/* =========================================================================
   DOMIGO · COMPONENTES DE INTERFAZ
   Cada función recibe datos y devuelve el HTML de un componente.
   Equivalencia prevista en Flutter: un Widget por función (ver README).
   ========================================================================= */
(function () {
  const C = () => window.MOCK.courier;

  /* ---------- utilidades ---------- */
  const fmt = (n) => (n == null ? '—' : '$ ' + Math.round(n).toLocaleString('es-CO'));
  const num = (n) => (n == null ? '' : Math.round(n).toLocaleString('es-CO'));
  const esc = (s) => String(s ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));

  /* ---------- iconos (trazo 2px, 24x24) ---------- */
  const P = (...d) => d.map((x) => `<path d="${x}"/>`).join('');
  const ICONS = {
    menu: P('M4 6h16', 'M4 12h16', 'M4 18h16'),
    bell: P('M6 8a6 6 0 0 1 12 0c0 7 3 9 3 9H3s3-2 3-9', 'M10.3 21a1.94 1.94 0 0 0 3.4 0'),
    refresh: P('M21 12a9 9 0 1 1-2.6-6.4L21 8', 'M21 3v5h-5'),
    check: P('M20 6 9 17l-5-5'),
    x: P('M18 6 6 18', 'M6 6l12 12'),
    pin: P('M12 21s-7-6.1-7-11a7 7 0 0 1 14 0c0 4.9-7 11-7 11z', 'M12 12.5a2.5 2.5 0 1 0 0-5 2.5 2.5 0 0 0 0 5z'),
    phone: P('M22 16.9v3a2 2 0 0 1-2.2 2 19.8 19.8 0 0 1-8.6-3.1 19.5 19.5 0 0 1-6-6A19.8 19.8 0 0 1 2.1 4.2 2 2 0 0 1 4.1 2h3a2 2 0 0 1 2 1.7c.1.9.4 1.8.7 2.7a2 2 0 0 1-.5 2.1L8 9.8a16 16 0 0 0 6 6l1.3-1.3a2 2 0 0 1 2.1-.4c.9.3 1.8.6 2.7.7a2 2 0 0 1 1.7 2z'),
    nav: P('M3 11l19-9-9 19-2-8-8-2z'),
    camera: P('M14.5 4h-5L7 7H4a2 2 0 0 0-2 2v9a2 2 0 0 0 2 2h16a2 2 0 0 0 2-2V9a2 2 0 0 0-2-2h-3l-2.5-3z', 'M12 16.5a3.5 3.5 0 1 0 0-7 3.5 3.5 0 0 0 0 7z'),
    clock: P('M12 22a10 10 0 1 0 0-20 10 10 0 0 0 0 20z', 'M12 6v6l4 2'),
    chevR: P('M9 18l6-6-6-6'),
    chevL: P('M15 18l-6-6 6-6'),
    home: P('M3 10.5 12 3l9 7.5V20a1 1 0 0 1-1 1h-5v-6h-6v6H4a1 1 0 0 1-1-1z'),
    history: P('M3 12a9 9 0 1 0 2.6-6.4L3 8', 'M3 3v5h5', 'M12 7v5l3 2'),
    user: P('M20 21a8 8 0 0 0-16 0', 'M12 13a4 4 0 1 0 0-8 4 4 0 0 0 0 8z'),
    sliders: P('M4 21v-7', 'M4 10V3', 'M12 21v-9', 'M12 8V3', 'M20 21v-5', 'M20 12V3', 'M1 14h6', 'M9 8h6', 'M17 16h6'),
    logout: P('M9 21H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h4', 'M16 17l5-5-5-5', 'M21 12H9'),
    eye: P('M2 12s3.5-7 10-7 10 7 10 7-3.5 7-10 7S2 12 2 12z', 'M12 15a3 3 0 1 0 0-6 3 3 0 0 0 0 6z'),
    eyeOff: P('M17.9 17.9A10.4 10.4 0 0 1 12 19c-6.5 0-10-7-10-7a18.5 18.5 0 0 1 5.1-5.9', 'M9.9 4.2A9.6 9.6 0 0 1 12 4c6.5 0 10 7 10 7a18.6 18.6 0 0 1-2.2 3.2', 'M14.1 14.1a3 3 0 1 1-4.2-4.2', 'M2 2l20 20'),
    mail: P('M4 4h16a2 2 0 0 1 2 2v12a2 2 0 0 1-2 2H4a2 2 0 0 1-2-2V6a2 2 0 0 1 2-2z', 'M22 6l-10 7L2 6'),
    lock: P('M5 11h14a2 2 0 0 1 2 2v7a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-7a2 2 0 0 1 2-2z', 'M7 11V7a5 5 0 0 1 10 0v4'),
    search: P('M11 19a8 8 0 1 0 0-16 8 8 0 0 0 0 16z', 'M21 21l-4.3-4.3'),
    wallet: P('M19 7V5a2 2 0 0 0-2-2H5a2 2 0 0 0-2 2v14a2 2 0 0 0 2 2h14a2 2 0 0 0 2-2v-3', 'M21 9h-5a3 3 0 0 0 0 6h5z', 'M16 12h.01'),
    store: P('M3 9l1.5-5h15L21 9', 'M3 9h18v1.5a3 3 0 0 1-6 0 3 3 0 0 1-6 0 3 3 0 0 1-6 0z', 'M5 13.5V21h14v-7.5', 'M10 21v-5h4v5'),
    package: P('M21 8l-9-5-9 5 9 5 9-5z', 'M3 8v8l9 5 9-5V8', 'M12 13v8'),
    flag: P('M4 22V4', 'M4 4h12l-2 4 2 4H4'),
    info: P('M12 22a10 10 0 1 0 0-20 10 10 0 0 0 0 20z', 'M12 16v-4', 'M12 8h.01'),
    help: P('M12 22a10 10 0 1 0 0-20 10 10 0 0 0 0 20z', 'M9.1 9a3 3 0 0 1 5.8 1c0 2-3 3-3 3', 'M12 17h.01'),
    volume: P('M11 5 6 9H2v6h4l5 4V5z', 'M15.5 8.5a5 5 0 0 1 0 7', 'M19 5a10 10 0 0 1 0 14'),
    edit: P('M12 20h9', 'M16.5 3.5a2.1 2.1 0 0 1 3 3L7 19l-4 1 1-4z'),
    arrowR: P('M5 12h14', 'M13 6l6 6-6 6'),
    arrowUpRight: P('M7 17 17 7', 'M8 7h9v9'),
    alert: P('M10.3 3.9 1.8 18a2 2 0 0 0 1.7 3h17a2 2 0 0 0 1.7-3L13.7 3.9a2 2 0 0 0-3.4 0z', 'M12 9v4', 'M12 17h.01'),
    map: P('M9 4 3 6v14l6-2 6 2 6-2V4l-6 2-6-2z', 'M9 4v14', 'M15 6v14'),
    bike: P('M5.5 20a3.5 3.5 0 1 0 0-7 3.5 3.5 0 0 0 0 7z', 'M18.5 20a3.5 3.5 0 1 0 0-7 3.5 3.5 0 0 0 0 7z', 'M5.5 16.5 9 9h6l3.5 7.5', 'M14 5h3l1.5 4'),
    crosshair: P('M12 19a7 7 0 1 0 0-14 7 7 0 0 0 0 14z', 'M12 2v3', 'M12 19v3', 'M2 12h3', 'M19 12h3', 'M12 13.5a1.5 1.5 0 1 0 0-3 1.5 1.5 0 0 0 0 3z'),
    checkCircle: P('M22 11.1V12a10 10 0 1 1-5.9-9.1', 'M22 4 12 14l-3-3'),
    send: P('M22 2 11 13', 'M22 2l-7 20-4-9-9-4z'),
    trash: P('M3 6h18', 'M8 6V4h8v2', 'M19 6l-1 14H6L5 6')
  };
  const Icon = (n, cls = '') =>
    `<svg class="ic ${cls}" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${ICONS[n] || ''}</svg>`;

  /* ---------- marca ---------- */
  // Isotipo: pin de ubicación en movimiento (líneas de velocidad) con flecha "GO".
  function LogoMark(h = 32, tone = 'orange') {
    const pin = tone === 'ink' ? '#14161F' : '#FF6B1A';
    const chev = tone === 'ink' ? '#FF6B1A' : '#14161F';
    const w = Math.round((h * 56) / 48);
    return `<svg class="logomark" width="${w}" height="${h}" viewBox="0 0 56 48" aria-hidden="true">
      <path d="M3 16h7M1 23.5h9M4 31h6" stroke="${pin}" stroke-width="3.4" stroke-linecap="round"/>
      <path d="M34 3c-9.6 0-17.4 7.6-17.4 17C16.6 32.6 34 45 34 45s17.4-12.4 17.4-25C51.4 10.6 43.6 3 34 3z" fill="${pin}"/>
      <path d="M30 13.5l8 7-8 7" fill="none" stroke="${chev}" stroke-width="4.6" stroke-linecap="round" stroke-linejoin="round"/>
    </svg>`;
  }
  function Brand(size = 20, dark = false) {
    return `<span class="brand ${dark ? 'dark' : ''}" role="img" aria-label="DOMIGO">${LogoMark(Math.round(size * 1.35))}<span class="wordmark" style="font-size:${size}px" aria-hidden="true">DOMI<b>GO</b></span></span>`;
  }

  /* Foto de perfil: si hay fotoUrl se usa la imagen; si no, ilustración por defecto. */
  function Avatar(size = 44, ring = false) {
    const url = C().fotoUrl;
    const inner = url
      ? `<img src="${esc(url)}" alt="Foto de ${esc(C().nombre)}">`
      : `<svg viewBox="0 0 64 64" width="100%" height="100%" role="img" aria-label="Foto de ${esc(C().nombre)}">
          <rect width="64" height="64" fill="#FFE3D1"/>
          <path d="M10 64c0-12.5 9.8-20 22-20s22 7.5 22 20z" fill="#14161F"/>
          <path d="M27 43h10v4.5l-5 3.5-5-3.5z" fill="#B97A55"/>
          <circle cx="32" cy="31" r="11.5" fill="#C98B63"/>
          <path d="M20 30c0-7.6 5.4-12.6 12-12.6S44 22.4 44 30h-3.6c-1.1-3.8-4-6-8.4-6s-7.3 2.2-8.4 6z" fill="#FF6B1A"/>
          <path d="M19 30h27.5" stroke="#E2560C" stroke-width="3" stroke-linecap="round"/>
          <path d="M44 51l4-6" stroke="#FF6B1A" stroke-width="3" stroke-linecap="round"/>
        </svg>`;
    return `<span class="avatar ${ring ? 'ring' : ''}" style="width:${size}px;height:${size}px">${inner}</span>`;
  }

  /* ---------- controles ---------- */
  const Switch = (on, act, label, extra = '') =>
    `<button class="switch" role="switch" aria-checked="${on}" aria-label="${esc(label)}" data-act="${act}" ${extra}></button>`;

  function Tabbar(active) {
    const tabs = [['home', 'inicio', 'Inicio'], ['history', 'historial', 'Historial'], ['user', 'perfil', 'Perfil']];
    return `<nav class="tabbar" aria-label="Navegación principal">${tabs
      .map(([ic, id, l]) => `<button class="tab ${active === id ? 'on' : ''}" data-go="${id === 'inicio' ? 'home' : id}" ${active === id ? 'aria-current="page"' : ''}><span class="tab-ico">${Icon(ic)}</span>${l}</button>`)
      .join('')}</nav>`;
  }

  function Appbar(title, { back = null, actions = '' } = {}) {
    return `<header class="appbar">${back ? `<button class="icon-btn" data-go="${back}" aria-label="Volver">${Icon('chevL')}</button>` : ''}<h1>${title}</h1>${actions}</header>`;
  }

  /* ---------- pedidos ---------- */
  function RouteStops(o, { mini = false } = {}) {
    return `<div class="route ${mini ? 'mini' : ''}">
      <div class="stop"><span class="dot pick" aria-hidden="true"></span><small>Recogida${mini ? ' · ' + esc(o.recogida.nombre) : ''}</small><strong>${esc(o.recogida.direccion)}</strong></div>
      <div class="stop"><span class="dot drop" aria-hidden="true"></span><small>Entrega${mini ? ' · ' + esc(o.entrega.nombre) : ''}</small><strong>${esc(o.entrega.direccion)}</strong></div>
    </div>`;
  }

  function OrderCard(o, S) {
    const isNew = S && S.newId === o.id;
    return `<article class="ocard ${isNew ? 'is-new' : ''}" data-order="${o.id}" aria-label="Pedido ${o.id}">
      <div class="ocard-top"><span class="oid">#${o.id}</span>${isNew ? '<span class="chip chip-new">Nuevo</span>' : ''}<span class="otime">${esc(o.recibido)}</span></div>
      ${RouteStops(o)}
      <div class="ocard-actions">
        <button class="btn btn-outline-red" data-act="reject" data-id="${o.id}">${Icon('x')}Rechazar</button>
        <button class="btn btn-green" data-act="accept" data-id="${o.id}">${Icon('check')}Aceptar</button>
      </div>
    </article>`;
  }

  const SkeletonCard = () => `<div class="ocard skel-card" aria-hidden="true">
      <div class="skel" style="width:110px;height:18px"></div>
      <div class="skel" style="width:86%;height:14px;margin-top:18px"></div>
      <div class="skel" style="width:70%;height:14px;margin-top:10px"></div>
      <div style="display:grid;grid-template-columns:1fr 1.4fr;gap:10px;margin-top:18px"><div class="skel" style="height:52px;border-radius:16px"></div><div class="skel" style="height:52px;border-radius:16px"></div></div>
    </div>`;

  function StageBar(stage) {
    const pick = stage === 'recogida';
    return `<div class="stagebar" aria-label="Progreso del pedido: ${pick ? 'etapa 1 de 2, recogida' : 'etapa 2 de 2, entrega'}">
      <div class="seg-wrap"><span class="seg ${pick ? 'act-pick' : 'done'}"></span><span class="seg-l ${pick ? 'pick' : 'done'}">${pick ? '1 · Recogida' : Icon('check') + 'Recogido'}</span></div>
      <div class="seg-wrap"><span class="seg ${pick ? '' : 'act-drop'}"></span><span class="seg-l ${pick ? 'locked' : 'drop'}">${pick ? Icon('lock') + '2 · Entrega' : '2 · Entrega'}</span></div>
    </div>`;
  }

  function ContactCard({ kind, label, title, phone }) {
    return `<div class="contact ${kind}">
      <span class="c-ico">${Icon(kind === 'pick' ? 'store' : 'user')}</span>
      <div class="c-main"><small>${label}</small><b>${esc(title)}</b><span class="c-phone">${Icon('phone')}${esc(phone)}</span></div>
      <button class="call-btn" data-act="call" data-num="${esc(phone)}" aria-label="Llamar a ${esc(title)}">${Icon('phone')}</button>
    </div>`;
  }

  const AddressRow = (label, dir, ref) =>
    `<div class="addr"><span class="a-ico">${Icon('pin')}</span><div><small>${label}</small><b>${esc(dir)}</b>${ref ? `<span>${esc(ref)}</span>` : ''}</div></div>`;

  const MoneyPay = (v) => `<div class="mcard pay">
      <span class="lbl">${Icon('arrowUpRight')}Pagas en la recogida</span>
      <b class="amt">${v ? fmt(v) : '$ 0'}</b>
      <span class="hint">${v ? 'Entrega este valor al recoger' : 'No debes pagar nada'}</span></div>`;

  const MoneyFee = (d) => `<div class="mcard fee">
      <span class="lbl">${Icon('bike')}Valor del domicilio</span>
      <b class="amt ${d.valor == null ? 'amt-empty' : ''}">${d.valor != null ? fmt(d.valor) : 'Sin registrar'}</b>
      <span class="hint">${d.valor != null ? feeOrigin(d) : 'Lo registras en la entrega'}</span></div>`;

  const feeOrigin = (d) => (d.origen === 'central' ? 'Fijado por la central' : d.origen === 'modificado' ? 'Modificado por ti' : 'Registrado por ti');

  /* ---------- mapa ilustrativo (placeholder del mapa real) ---------- */
  const ROUTES = {
    recogida: { me: [92, 300], dst: [300, 150], path: 'M92 300 L92 262 L200 262 L200 140 L300 140 L300 150', color: '#FF6B1A' },
    entrega: { me: [150, 300], dst: [300, 160], path: 'M150 300 L150 262 L238 262 L238 200 L300 200 L300 160', color: '#14161F' }
  };
  /* Encuadre automático: la ruta queda en la zona visible entre lo que tapa
     el mapa arriba (insets[0]) y abajo (insets[1]). h = alto del mapa en px. */
  function MapView(kind, h = 250, insets = [104, 30]) {
    const r = ROUTES[kind];
    const H = [-260, -200, -140, -80, -20, 40, 140, 200, 262, 318, 372, 430, 490, 550, 610, 680];
    const V = [-330, -270, -210, -150, -90, -30, 30, 92, 150, 200, 238, 300, 356, 410, 470, 530, 600, 660, 720];
    const [dx, dy] = r.dst, [mx, my] = r.me;
    const [it, ib] = insets;
    const minY = Math.min(dy - 50, my - 30), maxY = Math.max(my + 30, dy + 8);
    const minX = Math.min(dx, mx) - 44, maxX = Math.max(dx, mx) + 44;
    const availH = h - it - ib;
    const k = Math.max((maxY - minY) / availH, (maxX - minX) / 390, 1);
    const vw = 390 * k, vh = h * k;
    const x0 = (minX + maxX) / 2 - vw / 2;
    const y0 = minY - it * k - (availH * k - (maxY - minY)) / 2;
    const vb = [x0, y0, vw, vh].map((n) => Math.round(n)).join(' ');
    return `<svg class="mapsvg" viewBox="${vb}" preserveAspectRatio="xMidYMid slice" role="img" aria-label="Mapa con tu ubicación y el punto de ${kind}">
      <rect x="-400" y="-400" width="1200" height="1200" fill="#E8ECF1"/>
      <rect x="306" y="206" width="44" height="50" rx="6" fill="#D2EAD8"/>
      <rect x="36" y="146" width="50" height="48" rx="6" fill="#D2EAD8"/>
      <rect x="160" y="330" width="34" height="36" rx="6" fill="#D2EAD8"/>
      <path d="M-400 450 C 110 410, 250 480, 800 430 L800 800 L-400 800z" fill="#CBE0F4"/>
      <g stroke="#fff" fill="none">${H.map((y) => `<path d="M-400 ${y}H800" stroke-width="9"/>`).join('')}${V.map((x) => `<path d="M${x} -400V800" stroke-width="9"/>`).join('')}</g>
      <path d="M-400 171 L800 -65" stroke="#FFF1CF" stroke-width="15"/>
      <g font-family="Instrument Sans, sans-serif" font-size="10" font-weight="600" fill="#7C8394">
        <text x="96" y="204">Cl. 93</text><text x="356" y="80" transform="rotate(90 356 80)">Cra. 15</text><text x="244" y="322">Cl. 90</text>
      </g>
      <path d="${r.path}" stroke="#fff" stroke-width="13" fill="none" stroke-linejoin="round" stroke-linecap="round"/>
      <path class="route-line" d="${r.path}" stroke="#1D5BD8" stroke-width="6" fill="none" stroke-linejoin="round" stroke-linecap="round"/>
      <g class="map-pin" transform="translate(${dx} ${dy})">
        <path d="M0 0C-4-8-16-14-16-27a16 16 0 1 1 32 0C16-14 4-8 0 0z" fill="${r.color}" stroke="#fff" stroke-width="3"/>
        ${kind === 'recogida' ? '<circle cx="0" cy="-27" r="6" fill="#fff"/>' : '<rect x="-6" y="-33" width="12" height="12" rx="3" fill="#FF6B1A"/>'}
      </g>
      <circle class="me-halo" cx="${mx}" cy="${my}" r="24" fill="#1D5BD8" opacity=".16"/>
      <circle cx="${mx}" cy="${my}" r="10" fill="#1D5BD8" stroke="#fff" stroke-width="4"/>
    </svg>`;
  }

  /* ---------- feedback ---------- */
  const CheckAnim = (color = '#15803D', size = 112) => `<svg class="check-anim" width="${size}" height="${size}" viewBox="0 0 112 112" aria-hidden="true">
      <circle class="ca-bg" cx="56" cy="56" r="52" fill="${color}" opacity=".12"/>
      <circle class="ca-ring" cx="56" cy="56" r="44" fill="${color}"/>
      <path class="ca-tick" d="M36 57l13 13 27-28" fill="none" stroke="#fff" stroke-width="8" stroke-linecap="round" stroke-linejoin="round"/>
    </svg>`;

  function Confetti() {
    const cols = ['#FF6B1A', '#15803D', '#1D5BD8', '#14161F', '#FFB385'];
    let out = '';
    for (let i = 0; i < 22; i++) {
      const a = (i / 22) * Math.PI * 2, d = 90 + (i % 4) * 22;
      out += `<i class="cf" style="--x:${Math.round(Math.cos(a) * d)}px;--y:${Math.round(Math.sin(a) * d)}px;--r:${i * 37}deg;background:${cols[i % cols.length]};${i % 3 ? '' : 'border-radius:50%;'}"></i>`;
    }
    return `<div class="confetti" aria-hidden="true">${out}</div>`;
  }

  /* Foto de evidencia simulada */
  const PhotoScene = () => `<svg viewBox="0 0 360 240" preserveAspectRatio="xMidYMid slice" width="100%" height="100%" role="img" aria-label="Vista previa: paquete entregado en la puerta">
      <rect width="360" height="240" fill="#E9DFD3"/><rect y="180" width="360" height="60" fill="#B9A894"/>
      <rect x="118" y="20" width="124" height="166" rx="4" fill="#7A4E35"/><rect x="128" y="30" width="104" height="70" rx="3" fill="#8C5C40"/><rect x="128" y="108" width="104" height="70" rx="3" fill="#8C5C40"/>
      <circle cx="222" cy="112" r="5" fill="#E6C27A"/><rect x="104" y="186" width="152" height="14" rx="4" fill="#4E5A3F"/>
      <rect x="150" y="146" width="66" height="46" rx="3" fill="#D99A5B"/><rect x="150" y="146" width="66" height="12" fill="#C9874A"/><rect x="178" y="146" width="10" height="46" fill="#F2D3A6"/>
      <rect x="20" y="40" width="60" height="80" rx="4" fill="#F4EEE6"/><rect x="280" y="40" width="60" height="80" rx="4" fill="#F4EEE6"/>
    </svg>`;

  window.UI = { fmt, num, esc, Icon, LogoMark, Brand, Avatar, Switch, Tabbar, Appbar, RouteStops, OrderCard, SkeletonCard, StageBar, ContactCard, AddressRow, MoneyPay, MoneyFee, feeOrigin, MapView, CheckAnim, Confetti, PhotoScene };
})();
