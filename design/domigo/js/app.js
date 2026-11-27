/* =========================================================================
   DOMIGO · CONTROLADOR DEL PROTOTIPO
   Estado de la app + navegación + reglas de UX.
   En Flutter esto corresponde a los providers / controladores de estado.
   ========================================================================= */
(function () {
  const M = window.MOCK;
  const { Icon, Brand, LogoMark, fmt, OrderCard, MoneyPay, MoneyFee, StageBar, Avatar } = window.UI;
  const clone = (o) => JSON.parse(JSON.stringify(o));
  const nowStr = () => new Date().toLocaleTimeString('es-CO', { hour: 'numeric', minute: '2-digit' });
  const ACTIVE_SCREENS = ['aceptado', 'recogida', 'entrega', 'navRecogida', 'navEntrega', 'confirmar'];

  /* ---------------- Estado ---------------- */
  function freshState() {
    return {
      screen: 'login', back: null, online: true,
      orders: clone(M.newOrders), newId: null, incoming: null,
      active: null, stage: null, editingFee: false, photo: null, photoTime: null, lastDelivered: null,
      drawer: false, drawerClosing: false, sheet: null, overlay: null, toast: null,
      showPwd: false, loggingIn: false, recoverySent: false, loading: false, bellRing: false,
      cash: clone(M.cash), history: clone(M.history), notifications: clone(M.notifications),
      notifUnread: M.notifications.filter((n) => !n.leida).length,
      settings: clone(M.settings), detailId: null
    };
  }
  let feeScenario = 'pedido';
  function applyFeeScenario(o) {
    if (feeScenario === 'central') o.domicilio = { valor: 7000, origen: 'central', editable: true };
    if (feeScenario === 'bloqueado') o.domicilio = { valor: 7000, origen: 'central', editable: false };
    if (feeScenario === 'vacio') o.domicilio = { valor: null, origen: null, editable: true };
    o.domicilioOriginal = o.domicilio.valor;
    return o;
  }
  function demoActive(scn) {
    const o = clone(M.newOrders[0]);
    if (scn === 'vacio') o.domicilio = { valor: null, origen: null, editable: true };
    o.domicilioOriginal = o.domicilio.valor;
    return o;
  }

  let S = freshState();
  let lastScreen = null;
  const app = document.getElementById('app');
  const timers = {};
  const later = (k, ms, fn) => { clearTimeout(timers[k]); timers[k] = setTimeout(fn, ms); };

  /* ---------------- Render ---------------- */
  function render() {
    const sc = app.querySelector('.scroll, .as-scroll');
    const keep = sc && lastScreen === S.screen ? sc.scrollTop : 0;
    app.innerHTML = window.renderPhone(S);
    const scr = app.querySelector('.scr');
    if (scr && lastScreen !== S.screen) scr.classList.add('enter');
    if (keep) { const n = app.querySelector('.scroll, .as-scroll'); if (n) n.scrollTop = keep; }
    lastScreen = S.screen;
    renderSide();
  }

  function toast(text, icon = 'info', kind = '') {
    S.toast = { text, icon, kind };
    later('toast', 2600, () => { S.toast = null; render(); });
  }

  /* ---------------- Navegación ---------------- */
  function go(t) {
    if (t === 'home') t = S.active && S.stage ? S.stage : 'inicio';
    if (ACTIVE_SCREENS.includes(t) && !S.active) t = 'inicio';
    // Regla: no se avanza a la entrega sin confirmar la recogida.
    if (['entrega', 'navEntrega', 'confirmar'].includes(t) && S.stage !== 'entrega') { toast('Primero confirma la recogida', 'lock'); return render(); }
    // Regla: con pedido activo, "Inicio" muestra la etapa del pedido.
    if (t === 'inicio' && S.active && S.stage) t = S.stage;
    if (t === 'pedidos' && S.active && S.stage) t = S.stage;
    S.back = S.screen; S.screen = t;
    S.drawer = false; S.sheet = null; S.editingFee = false;
    if (t === 'notificaciones') S.bellRing = false;
    if (t !== 'recuperar') S.recoverySent = false;
    render();
  }

  const digits = (id) => { const el = app.querySelector('#' + id); const v = el ? parseInt(el.value.replace(/\D/g, ''), 10) : NaN; return isNaN(v) ? null : v; };

  function addNotification(tipo, titulo, texto) {
    S.notifications.unshift({ id: 'n' + Date.now(), grupo: 'Hoy', tipo, titulo, texto, hora: 'Ahora', leida: false });
    S.notifUnread++;
  }

  function beep() {
    if (!S.settings.sonido) return;
    try {
      const ctx = new (window.AudioContext || window.webkitAudioContext)();
      [[880, 0], [1175, 0.16]].forEach(([f, t]) => {
        const o = ctx.createOscillator(), g = ctx.createGain();
        o.type = 'sine'; o.frequency.value = f; o.connect(g); g.connect(ctx.destination);
        g.gain.setValueAtTime(0.0001, ctx.currentTime + t);
        g.gain.exponentialRampToValueAtTime(0.18, ctx.currentTime + t + 0.02);
        g.gain.exponentialRampToValueAtTime(0.0001, ctx.currentTime + t + 0.22);
        o.start(ctx.currentTime + t); o.stop(ctx.currentTime + t + 0.25);
      });
    } catch (e) { /* sin audio */ }
  }

  /* Llegada de un pedido nuevo (en producción: evento push / socket) */
  let incomingSeq = 0;
  function arrive() {
    if (!S.online) { toast('Estás desconectado: no recibes pedidos nuevos', 'bike'); return render(); }
    const o = clone(M.incoming);
    if (incomingSeq++) o.id = 'DMG-' + (2424 + incomingSeq);
    if (S.orders.some((x) => x.id === o.id)) return;
    S.orders.unshift(o); S.newId = o.id;
    addNotification('nuevo', 'Nuevo pedido asignado', `#${o.id} · Recoge en ${o.recogida.nombre}`);
    S.bellRing = true;
    beep();
    if (!S.active && S.settings.nuevos) { S.incoming = o.id; later('incoming', 5200, () => { S.incoming = null; render(); }); }
    later('newId', 6000, () => { S.newId = null; S.bellRing = false; render(); });
    render();
  }

  /* ---------------- Acciones ---------------- */
  const ACTIONS = {
    login() {
      S.loggingIn = true; render();
      later('login', 900, () => { S.loggingIn = false; go('inicio'); later('auto', 8000, () => { if (['inicio', 'pedidos'].includes(S.screen) && !S.active) arrive(); }); });
    },
    togglePwd() { S.showPwd = !S.showPwd; render(); },
    sendRecovery() { S.recoverySent = true; render(); },
    resend() { toast('Enlace reenviado', 'send'); render(); },
    toggleOnline() {
      S.online = !S.online;
      // Animación: se mueve el interruptor antes de redibujar.
      app.querySelectorAll('.switch[data-act="toggleOnline"]').forEach((s) => s.setAttribute('aria-checked', S.online));
      app.querySelectorAll('.avail, .drawer-status, .pc-status').forEach((el) => { el.classList.toggle('on', S.online); el.classList.toggle('off', !S.online); });
      later('online', 360, () => { toast(S.online ? 'Conectado: ya puedes recibir pedidos' : 'Desconectado: no recibirás nuevas asignaciones', S.online ? 'check' : 'bike', S.online ? 'ok' : ''); render(); });
    },
    refresh() {
      if (!S.online) return;
      S.loading = true; render();
      later('refresh', 1100, () => { S.loading = false; toast('Pedidos actualizados', 'refresh'); render(); });
    },
    accept(el) {
      if (S.active) { toast('Ya tienes un pedido activo', 'alert'); return render(); }
      const o = S.orders.find((x) => x.id === el.dataset.id);
      S.orders = S.orders.filter((x) => x.id !== o.id);
      S.active = applyFeeScenario(clone(o)); S.stage = null; S.incoming = null;
      go('aceptado');
    },
    reject(el) {
      const id = el.dataset.id;
      const card = el.closest('.ocard'); if (card) card.classList.add('leaving');
      later('reject', 320, () => { S.orders = S.orders.filter((x) => x.id !== id); toast(`Pedido #${id} rechazado`, 'x'); render(); });
    },
    continue() { S.stage = 'recogida'; go('recogida'); },
    pickedUp() {
      S.overlay = 'pickup'; render();
      later('pick', 1500, () => {
        S.overlay = null; S.stage = 'entrega';
        const p = S.active.pagoRecogida || 0;
        S.cash.pagosRecogidaHoy += p; S.cash.disponible -= p;
        go('entrega');
      });
    },
    arrived() { S.photo = null; go('confirmar'); },
    editFee() { S.editingFee = true; render(); },
    cancelFee() { S.editingFee = false; render(); },
    saveFee() {
      const v = digits('feeIn');
      if (v == null || v <= 0) { toast('Ingresa un valor válido', 'alert', 'err'); return render(); }
      const d = S.active.domicilio;
      d.origen = d.valor == null ? 'domiciliario' : v === S.active.domicilioOriginal ? d.origen : 'modificado';
      d.valor = v; S.editingFee = false;
      toast('Valor del domicilio guardado', 'check', 'ok'); render();
    },
    takePhoto() {
      S.overlay = 'flash'; render();
      later('photo', 380, () => { S.overlay = null; S.photo = 'taken'; S.photoTime = 'Hoy, ' + nowStr(); render(); });
    },
    skipPhoto() { S.photo = 'skipped'; render(); },
    confirmDelivery() {
      const o = S.active;
      S.lastDelivered = { ...clone(o), hora: nowStr(), foto: S.photo === 'taken' };
      S.history.unshift({
        id: o.id, grupo: 'Hoy · viernes 27 nov', fecha: '27 nov 2026', hora: S.lastDelivered.hora, estado: 'entregado',
        recogida: { nombre: o.recogida.nombre, direccion: o.recogida.direccion }, entrega: { nombre: o.entrega.nombre, direccion: o.entrega.direccion },
        pagoRecogida: o.pagoRecogida, domicilio: o.domicilio.valor, foto: S.lastDelivered.foto,
        linea: [['Aceptado', '—'], ['Recogido', '—'], ['Entregado', S.lastDelivered.hora]]
      });
      S.active = null; S.stage = null; S.photo = null;
      go('entregado');
    },
    openDrawer() { S.drawer = true; S.drawerClosing = false; render(); },
    closeDrawer() { S.drawerClosing = true; render(); later('drawer', 230, () => { S.drawer = false; S.drawerClosing = false; render(); }); },
    openCash() { S.sheet = 'cash'; render(); },
    closeSheet() { S.sheet = null; render(); },
    saveCash() {
      const v = digits('cashIn');
      if (v == null) { toast('Ingresa un valor válido', 'alert', 'err'); return render(); }
      S.cash.registrado = v; S.cash.disponible = v - S.cash.pagosRecogidaHoy; S.cash.actualizado = 'Hoy, ' + nowStr();
      S.sheet = null; toast('Efectivo actualizado', 'check', 'ok'); render();
    },
    logout() { const st = S.settings; S = freshState(); S.settings = st; lastScreen = null; render(); },
    openDetail(el) { S.detailId = el.dataset.id; go('detalle'); },
    markRead() { S.notifications.forEach((n) => (n.leida = true)); S.notifUnread = 0; render(); },
    toggleSetting(el) { const k = el.dataset.key; S.settings[k] = !S.settings[k]; el.setAttribute('aria-checked', S.settings[k]); later('set', 300, render); },
    setMap(el) { S.settings.mapa = el.dataset.v; render(); },
    openApp(el) { toast(`Abriendo ${el.dataset.app} con la ruta…`, 'nav'); render(); },
    startNav() { toast(`Abriendo ${S.settings.mapa === 'waze' ? 'Waze' : 'Google Maps'} con la ruta…`, 'nav'); render(); },
    call(el) { toast('Llamando al ' + el.dataset.num + '…', 'phone'); render(); },
    locate() { toast('Mapa centrado en tu ubicación', 'crosshair'); render(); },
    viewIncoming() { S.incoming = null; go('pedidos'); },
    help() { S.overlay = 'help'; render(); },
    closeOverlay() { S.overlay = null; render(); }
  };

  app.addEventListener('click', (e) => {
    const el = e.target.closest('[data-go],[data-act]');
    if (!el || !app.contains(el) || el.disabled) return;
    if (el.dataset.go) return go(el.dataset.go);
    const fn = ACTIONS[el.dataset.act];
    if (fn) fn(el);
  });
  app.addEventListener('keydown', (e) => {
    if (e.key === 'Enter' && e.target.id === 'lgPass') ACTIONS.login();
  });

  /* ---------------- Escenas predefinidas (lista lateral y galería) ---------------- */
  const PRESETS = [
    { k: 'login', g: 'Acceso', t: 'Inicio de sesión', st: () => ({ screen: 'login' }) },
    { k: 'recuperar', g: 'Acceso', t: 'Recuperar contraseña', st: () => ({ screen: 'recuperar' }) },
    { k: 'recuperarOk', g: 'Acceso', t: 'Recuperación · enlace enviado', st: () => ({ screen: 'recuperar', recoverySent: true }) },

    { k: 'inicio', g: 'Inicio y cuenta', t: 'Inicio · conectado', st: () => ({ screen: 'inicio' }) },
    { k: 'inicioOff', g: 'Inicio y cuenta', t: 'Inicio · desconectado', st: () => ({ screen: 'inicio', online: false }) },
    { k: 'cargando', g: 'Inicio y cuenta', t: 'Inicio · actualizando pedidos', st: () => ({ screen: 'inicio', loading: true }) },
    { k: 'efectivo', g: 'Inicio y cuenta', t: 'Actualizar efectivo', st: () => ({ screen: 'inicio', sheet: 'cash' }) },
    { k: 'menu', g: 'Inicio y cuenta', t: 'Menú lateral', st: () => ({ screen: 'inicio', drawer: true }) },
    { k: 'perfil', g: 'Inicio y cuenta', t: 'Perfil', st: () => ({ screen: 'perfil' }) },

    { k: 'pedidos', g: 'Pedidos nuevos', t: 'Pedidos nuevos · llega uno', st: () => { const i = clone(M.incoming); return { screen: 'pedidos', orders: [i, ...clone(M.newOrders)], newId: i.id, incoming: i.id, notifUnread: 4, bellRing: true }; } },
    { k: 'aceptado', g: 'Pedidos nuevos', t: 'Pedido aceptado', st: () => ({ screen: 'aceptado', active: demoActive(), orders: clone(M.newOrders).slice(1) }) },

    { k: 'recogida', g: 'Pedido activo', t: 'Recogida', st: () => ({ screen: 'recogida', active: demoActive(), stage: 'recogida' }) },
    { k: 'navRecogida', g: 'Pedido activo', t: 'Navegación hacia recogida', st: () => ({ screen: 'navRecogida', active: demoActive(), stage: 'recogida' }) },
    { k: 'recogidaOk', g: 'Pedido activo', t: 'Recogida confirmada', st: () => ({ screen: 'recogida', active: demoActive(), stage: 'recogida', overlay: 'pickup' }) },
    { k: 'entrega', g: 'Pedido activo', t: 'Entrega · valor de la central', st: () => ({ screen: 'entrega', active: demoActive(), stage: 'entrega' }) },
    { k: 'entregaEdit', g: 'Pedido activo', t: 'Entrega · modificando valor', st: () => ({ screen: 'entrega', active: demoActive(), stage: 'entrega', editingFee: true }) },
    { k: 'entregaVacio', g: 'Pedido activo', t: 'Entrega · sin valor registrado', st: () => ({ screen: 'entrega', active: demoActive('vacio'), stage: 'entrega' }) },
    { k: 'navEntrega', g: 'Pedido activo', t: 'Navegación hacia entrega', st: () => ({ screen: 'navEntrega', active: demoActive(), stage: 'entrega' }) },
    { k: 'confirmar', g: 'Pedido activo', t: 'Confirmar entrega · sin foto', st: () => ({ screen: 'confirmar', active: demoActive(), stage: 'entrega' }) },
    { k: 'confirmarFoto', g: 'Pedido activo', t: 'Confirmar entrega · con foto', st: () => ({ screen: 'confirmar', active: demoActive(), stage: 'entrega', photo: 'taken', photoTime: 'Hoy, 10:51 a. m.' }) },
    { k: 'entregado', g: 'Pedido activo', t: 'Entrega completada', st: () => ({ screen: 'entregado', lastDelivered: { ...demoActive(), hora: '10:52 a. m.', foto: true } }) },

    { k: 'historial', g: 'Historial, avisos y ajustes', t: 'Historial', st: () => ({ screen: 'historial' }) },
    { k: 'detalle', g: 'Historial, avisos y ajustes', t: 'Detalle · entregado', st: () => ({ screen: 'detalle', detailId: 'DMG-2412' }) },
    { k: 'detalleCancel', g: 'Historial, avisos y ajustes', t: 'Detalle · cancelado', st: () => ({ screen: 'detalle', detailId: 'DMG-2405' }) },
    { k: 'notificaciones', g: 'Historial, avisos y ajustes', t: 'Notificaciones', st: () => ({ screen: 'notificaciones' }) },
    { k: 'configuraciones', g: 'Historial, avisos y ajustes', t: 'Configuraciones', st: () => ({ screen: 'configuraciones' }) }
  ];
  const presetState = (p) => Object.assign(freshState(), p.st());
  let currentPreset = 'login';

  function jump(k) {
    const p = PRESETS.find((x) => x.k === k);
    Object.values(timers).forEach(clearTimeout);
    S = presetState(p); currentPreset = k; lastScreen = null;
    render();
  }

  /* ---------------- Notas de UX por pantalla ---------------- */
  const NOTES = {
    login: ['Inicio de sesión', ['Cabecera oscura con el isotipo y el eslogan: transmite marca y confianza desde el primer segundo.', 'Campos de 56 px de alto, iconos de apoyo y botón para mostrar u ocultar la contraseña.', 'El botón muestra un estado de carga mientras valida.']],
    recuperar: ['Recuperar contraseña', ['Un solo campo y una sola acción.', 'La confirmación indica a qué correo se envió y cuánto dura el enlace.']],
    inicio: ['Inicio', ['Encabezado: menú, logo, campana con contador, foto y nombre.', 'La tarjeta de disponibilidad cambia de color (verde / gris) y anima el interruptor.', 'Efectivo en tarjeta oscura compacta: el valor disponible domina, el registrado y la hora quedan como apoyo.', 'Pedidos con recorrido visual (círculo naranja = recogida, cuadro oscuro = entrega). Aceptar en verde y más ancho; Rechazar en rojo y contorno.', 'Desconectado: la lista se reemplaza por un aviso. No llegan pedidos (regla 15).']],
    pedidos: ['Pedidos nuevos', ['Lista completa con actualización manual (icono) y llegada automática.', 'Un pedido que llega entra con brillo naranja, banner superior, sonido y campana animada.']],
    aceptado: ['Pedido aceptado', ['El check se dibuja con un pulso verde.', 'Se recuerda el recorrido para que el domiciliario sepa a dónde ir antes de continuar.', 'El pedido ya queda asociado al domiciliario y sale de la lista.']],
    recogida: ['Pedido activo · Recogida', ['Color de etapa: naranja. Indicador “Etapa 1 de 2” sobre el mapa y en la barra de progreso (la entrega aparece bloqueada).', 'Valores separados: “Pagas en la recogida” (naranja, sale de tu bolsillo) frente a “Valor del domicilio” (verde).', 'Los botones quedan fijos abajo, siempre visibles aunque se desplace la información.', 'Sin números de cédula: solo nombre, teléfono y dirección.']],
    entrega: ['Pedido activo · Entrega', ['Color de etapa: oscuro (tinta). Cambia el marcador del mapa, el chip y el botón principal para evitar confusiones con la recogida.', 'Valor del domicilio: fijado por la central, modificable con permiso, o vacío para ingresarlo a mano.', 'Se muestra como referencia lo que se pagó en la recogida.']],
    navRecogida: ['Navegación hacia recogida', ['Mapa a pantalla completa con ubicación actual, destino y ruta.', 'Buscador manual de direcciones con sugerencias.', 'Un toque abre la app preferida (Configuraciones). También se puede elegir Google Maps o Waze.']],
    navEntrega: ['Navegación hacia entrega', ['Misma estructura que la recogida, con el color de la etapa de entrega.']],
    confirmar: ['Confirmar entrega', ['La fotografía es opcional: tomar, ver vista previa, volver a tomar u omitir.', 'Resumen de quién recibe y del valor del domicilio antes de confirmar.', 'Solo se llega aquí después de “Ya llegué” (regla 15).']],
    entregado: ['Entrega completada', ['Animación de cierre con check y confeti contenido.', 'Confirma el estado Entregado y que pasó al historial.']],
    historial: ['Historial', ['Agrupado por día. Cada tarjeta: número, fecha y hora, destino, estado y valor del domicilio.', 'Estados con color y forma: Entregado (check verde) y Cancelado (x roja).']],
    detalle: ['Detalle de pedido', ['Línea de tiempo, puntos del servicio, valores y evidencia.', 'Si fue cancelado se muestra el motivo.']],
    notificaciones: ['Notificaciones', ['Cuatro tipos con color propio: pedido nuevo (naranja), cambio (azul), alerta (rojo), sistema (gris).', 'Las no leídas tienen fondo cálido y punto naranja. Acceso directo al ajuste de sonido.']],
    perfil: ['Perfil', ['Foto, nombre, rol y estado con interruptor.', 'Datos de contacto (sin cédula) y accesos a Historial, Configuraciones y Cerrar sesión.']],
    configuraciones: ['Configuraciones', ['Solo lo solicitado: notificaciones, mapa preferido, información de la app y ayuda.', 'El contenido de Ayuda y soporte queda pendiente de definir contigo.']]
  };

  function renderSide() {
    const list = document.getElementById('screenList');
    let g = '', html = '';
    PRESETS.forEach((p) => {
      if (p.g !== g) { html += `${g ? '</div>' : ''}<h4>${p.g}</h4><div class="sl-group">`; g = p.g; }
      const on = p.k === currentPreset && p.st().screen === S.screen;
      html += `<button class="${on ? 'on' : ''}" data-k="${p.k}">${p.t}</button>`;
    });
    list.innerHTML = html + '</div>';

    const n = NOTES[S.screen] || ['', []];
    document.getElementById('notes').innerHTML = `
      <h3>${n[0]}</h3>
      <ul class="note-list">${n[1].map((x) => `<li>${x}</li>`).join('')}</ul>
      <div class="ctl">
        <h4>Simular eventos</h4>
        <p class="small">Estos controles no forman parte de la app: simulan lo que enviaría la central.</p>
        <button class="sbtn" data-ctl="arrive">${Icon('bell')}Simular nuevo pedido</button>
        <label class="small" for="feeScn">Valor del domicilio al aceptar</label>
        <select id="feeScn" class="sselect">
          <option value="pedido" ${feeScenario === 'pedido' ? 'selected' : ''}>Según el pedido (datos de prueba)</option>
          <option value="central" ${feeScenario === 'central' ? 'selected' : ''}>Fijado por la central · modificable</option>
          <option value="bloqueado" ${feeScenario === 'bloqueado' ? 'selected' : ''}>Fijado por la central · no modificable</option>
          <option value="vacio" ${feeScenario === 'vacio' ? 'selected' : ''}>Sin valor registrado</option>
        </select>
        <button class="sbtn ghost" data-ctl="reset">${Icon('refresh')}Reiniciar recorrido</button>
      </div>
      <div class="ctl">
        <h4>Recorrido sugerido</h4>
        <ol class="small tour"><li>Inicia sesión.</li><li>Espera unos segundos: llega un pedido nuevo.</li><li>Acepta un pedido → Continuar.</li><li>Navegar → volver → Ya recogí.</li><li>Ajusta el valor del domicilio → Ya llegué.</li><li>Toma u omite la foto → Confirmar entrega.</li><li>Revisa Historial, Notificaciones y Perfil.</li></ol>
      </div>`;
  }

  document.getElementById('screenList').addEventListener('click', (e) => { const b = e.target.closest('[data-k]'); if (b) jump(b.dataset.k); });
  document.getElementById('notes').addEventListener('click', (e) => {
    const b = e.target.closest('[data-ctl]'); if (!b) return;
    if (b.dataset.ctl === 'arrive') {
      if (S.screen === 'login' || S.screen === 'recuperar') { jump('inicio'); }
      arrive();
    }
    if (b.dataset.ctl === 'reset') { Object.values(timers).forEach(clearTimeout); S = freshState(); currentPreset = 'login'; lastScreen = null; render(); }
  });
  document.getElementById('notes').addEventListener('change', (e) => { if (e.target.id === 'feeScn') feeScenario = e.target.value; });

  /* ---------------- Galería: todas las pantallas ---------------- */
  function buildGallery() {
    const groups = {};
    PRESETS.forEach((p) => (groups[p.g] = groups[p.g] || []).push(p));
    const flow = (arr) => arr.map((x, i) => `${i ? `<span class="farrow" aria-hidden="true">${Icon('arrowR')}</span>` : ''}<span class="fnode ${x[1] || ''}">${x[0]}</span>`).join('');
    document.getElementById('gallery').innerHTML = `
      <section class="flow">
        <h2>Cómo se navega</h2>
        <h3>Flujo principal de un pedido</h3>
        <div class="flow-row">${flow([['Inicio de sesión'], ['Inicio', 'key'], ['Aceptar', 'green'], ['Pedido aceptado'], ['Recogida', 'pick'], ['Ya recogí', 'pick'], ['Entrega', 'drop'], ['Ya llegué', 'drop'], ['Confirmar entrega + foto'], ['Entregado', 'green'], ['Historial']])}</div>
        <div class="flow-cols">
          <div><h3>Durante el pedido</h3><div class="flow-row">${flow([['Recogida / Entrega'], ['Navegar'], ['Navegación (mapa)'], ['Google Maps o Waze']])}</div></div>
          <div><h3>Menú lateral (☰)</h3><div class="flow-row">${flow([['Menú'], ['Historial · Configuraciones · Cerrar sesión']])}</div></div>
          <div><h3>Barra inferior</h3><div class="flow-row">${flow([['Inicio*'], ['Historial'], ['Perfil']])}</div><p class="small">* Con un pedido activo, Inicio abre la etapa en curso (recogida o entrega).</p></div>
          <div><h3>Campana</h3><div class="flow-row">${flow([['Campana con contador'], ['Notificaciones']])}</div></div>
        </div>
      </section>
      ${Object.entries(groups).map(([g, ps]) => `<section class="g-section"><h2>${g}</h2><div class="g-grid">${ps.map((p) => `
        <figure class="g-item">
          <div class="g-scale"><div class="phone static"><div class="screen-root">${window.renderPhone(presetState(p))}</div></div></div>
          <figcaption class="g-cap">${p.t}</figcaption>
          <button class="g-open" data-k="${p.k}" aria-label="Abrir “${p.t}” en el prototipo"></button>
        </figure>`).join('')}</div></section>`).join('')}`;
  }
  document.getElementById('gallery').addEventListener('click', (e) => { const b = e.target.closest('.g-open'); if (b) { setView('proto'); jump(b.dataset.k); } });

  /* ---------------- Sistema visual ---------------- */
  function buildSystem() {
    const sw = (hex, name, role, dark) => `<div class="swatch"><span style="background:${hex};${dark ? 'color:#fff' : ''}">${hex}</span><b>${name}</b><small>${role}</small></div>`;
    const sample = M.newOrders[0];
    document.getElementById('system').innerHTML = `
      <section class="sys-block brand-block">
        <div class="bb-dark">${LogoMark(88)}<div class="wordmark xxl">DOMI<b>GO</b></div><p>Tu ruta, tu trabajo, tu tiempo</p></div>
        <div class="bb-text"><h2>Identidad</h2><p>El isotipo es un <b>pin de ubicación en movimiento</b>: las líneas de velocidad hablan del recorrido y la flecha interior es el “GO” del nombre. Funciona solo (icono de la app) o junto al logotipo.</p>
        <p>La personalidad sale del contraste <b>tinta + naranja</b>: superficies oscuras para los momentos de marca (inicio de sesión, menú, efectivo) y blanco para el trabajo diario. El naranja nunca se usa para texto pequeño sobre blanco; los botones naranjas llevan texto oscuro para que se lean a pleno sol.</p>
        <div class="bb-icons">${LogoMark(40)}${LogoMark(40, 'ink')}<span class="app-icon">${LogoMark(44, 'ink')}</span></div></div>
      </section>
      <section class="sys-block"><h2>Color</h2><div class="swatches">
        ${sw('#FF6B1A', 'Naranja DOMIGO', 'Marca, acción principal, etapa de recogida')}
        ${sw('#14161F', 'Tinta', 'Texto, superficies de marca, etapa de entrega', 1)}
        ${sw('#FFFFFF', 'Blanco', 'Fondo principal')}
        ${sw('#F4F5F7', 'Gris claro', 'Fondos secundarios')}
        ${sw('#E6E8EC', 'Línea', 'Bordes y divisiones')}
        ${sw('#15803D', 'Verde', 'Aceptar, confirmar, valor del domicilio', 1)}
        ${sw('#1D5BD8', 'Azul', 'Navegación, ruta y mapas', 1)}
        ${sw('#D92D20', 'Rojo', 'Rechazar, errores, cancelado', 1)}
      </div></section>
      <section class="sys-block"><h2>Tipografía · Instrument Sans</h2>
        <p class="small">La misma fuente que ya incluye la app Flutter (assets/fonts), así el diseño pasa a código sin cambios.</p>
        <div class="type-scale">
          <div><span class="t-meta">Display · 30/700</span><span style="font-size:30px;font-weight:700;letter-spacing:-.02em">¡Pedido aceptado!</span></div>
          <div><span class="t-meta">Título · 20/700</span><span style="font-size:20px;font-weight:700">Pedidos nuevos</span></div>
          <div><span class="t-meta">Valor · 24/700 tabular</span><span style="font-size:24px;font-weight:700;font-variant-numeric:tabular-nums">$ 38.500</span></div>
          <div><span class="t-meta">Cuerpo · 15/500</span><span style="font-size:15px;font-weight:500">Cra. 15 # 93-47, Chicó</span></div>
          <div><span class="t-meta">Etiqueta · 12/700 mayúsculas</span><span style="font-size:12px;font-weight:700;letter-spacing:.06em;text-transform:uppercase;color:#626878">Recogida</span></div>
        </div>
      </section>
      <section class="sys-block"><h2>Componentes</h2>
        <div class="comp-grid">
          <div class="comp"><h4>Botones (56 px de alto)</h4><div class="stack-sm">
            <button class="btn btn-primary">Ya recogí</button><button class="btn btn-ink">Ya llegué</button><button class="btn btn-green">Aceptar</button>
            <button class="btn btn-outline-blue">Navegar</button><button class="btn btn-outline-red">Rechazar</button></div></div>
          <div class="comp"><h4>Tarjeta de pedido</h4><div class="comp-phone">${OrderCard(sample, {})}</div></div>
          <div class="comp"><h4>Valores económicos</h4><div class="comp-phone pad"><div class="money">${MoneyPay(38500)}${MoneyFee({ valor: 7000, origen: 'central' })}</div></div>
            <h4 style="margin-top:20px">Progreso de etapas</h4><div class="comp-phone pad stack">${StageBar('recogida')}${StageBar('entrega')}</div></div>
          <div class="comp"><h4>Estados</h4><div class="chips"><span class="chip chip-new">Nuevo</span><span class="chip chip-or">Ve a recoger</span><span class="chip chip-ink">Ve a entregar</span><span class="chip chip-green">Entregado</span><span class="chip chip-red">Cancelado</span><span class="chip chip-blue">Modificado por ti</span><span class="chip chip-gray">Opcional</span></div>
            <h4 style="margin-top:20px">Interruptor de disponibilidad</h4><div class="chips"><button class="switch" role="switch" aria-checked="true" aria-label="Conectado"></button><button class="switch" role="switch" aria-checked="false" aria-label="Desconectado"></button></div></div>
        </div>
      </section>
      <section class="sys-block"><h2>Movimiento</h2><ul class="motion">
        <li><b>Transición entre pantallas</b> · 320 ms, deslizamiento corto + aparición.</li>
        <li><b>Pedido aceptado / entrega</b> · check que se dibuja (600 ms) con pulso o confeti contenido.</li>
        <li><b>Nuevo pedido</b> · tarjeta con brillo naranja ×2, banner superior, campana que se balancea y sonido.</li>
        <li><b>Conectado / desconectado</b> · el interruptor rebota, la tarjeta cambia de color en 350 ms y el punto verde late.</li>
        <li><b>Recogida confirmada</b> · capa de confirmación de 1,5 s antes de pasar a la entrega.</li>
        <li><b>Carga</b> · esqueletos con brillo y botón con indicador giratorio.</li>
        <li><b>Menú lateral</b> · entra desde la izquierda en 320 ms con fondo atenuado.</li>
        <li>Se respeta “reducir movimiento” del sistema operativo.</li></ul></section>`;
  }

  /* ---------------- Vistas ---------------- */
  let built = { gallery: false, system: false };
  function setView(v) {
    document.querySelectorAll('.view').forEach((el) => el.classList.toggle('on', el.id === 'view-' + v));
    document.querySelectorAll('.tabs [data-view]').forEach((b) => b.setAttribute('aria-selected', b.dataset.view === v));
    if (v === 'gallery' && !built.gallery) { buildGallery(); built.gallery = true; }
    if (v === 'system' && !built.system) { buildSystem(); built.system = true; }
    window.scrollTo(0, 0);
  }
  document.querySelector('.tabs').addEventListener('click', (e) => { const b = e.target.closest('[data-view]'); if (b) setView(b.dataset.view); });

  /* Enlaces directos: index.html#recogida (pantalla) · #galeria · #sistema */
  const h = decodeURIComponent(location.hash.slice(1));
  if (h === 'galeria') setView('gallery');
  else if (h === 'sistema') setView('system');
  if (PRESETS.some((p) => p.k === h)) jump(h); else render();
})();
