/* =========================================================================
   DOMIGO · PANTALLAS
   Cada pantalla es una función pura del estado S -> HTML.
   ========================================================================= */
(function () {
  const { fmt, num, esc, Icon, Brand, LogoMark, Avatar, Switch, Tabbar, Appbar, RouteStops, OrderCard, SkeletonCard, StageBar, ContactCard, AddressRow, MoneyPay, MoneyFee, feeOrigin, MapView, CheckAnim, Confetti, PhotoScene } = window.UI;
  const C = () => window.MOCK.courier;

  /* ---------------- 1. Inicio de sesión ---------------- */
  function login(S) {
    return `<div class="scr login">
      <div class="login-hero">
        <svg class="route-deco" viewBox="0 0 390 330" preserveAspectRatio="none" aria-hidden="true">
          <path d="M150 330 C 210 270, 250 320, 300 250 S 360 150, 420 170" stroke="#FF6B1A" stroke-width="2.5" stroke-dasharray="2 10" stroke-linecap="round" fill="none"/>
          <path d="M260 40 C 300 90, 330 60, 360 110 S 400 150, 420 140" stroke="#4A5060" stroke-width="2" stroke-dasharray="2 10" stroke-linecap="round" fill="none"/>
          <circle cx="300" cy="250" r="6" fill="#FF6B1A"/><circle cx="360" cy="110" r="5" fill="#4A5060"/>
        </svg>
        <div class="brand-big">
          ${LogoMark(64)}
          <div class="wordmark xl">DOMI<b>GO</b></div>
          <p class="slogan">Tu ruta, tu trabajo, tu tiempo</p>
        </div>
      </div>
      <div class="login-body">
        <h1 class="login-title">Inicia sesión</h1>
        <div>
          <label class="field-label" for="lgMail">Correo electrónico</label>
          <div class="field">${Icon('mail')}<input id="lgMail" type="email" autocomplete="email" placeholder="tu@correo.com" value="${esc(C().correo)}"></div>
        </div>
        <div>
          <label class="field-label" for="lgPass">Contraseña</label>
          <div class="field">${Icon('lock')}<input id="lgPass" type="${S.showPwd ? 'text' : 'password'}" autocomplete="current-password" value="domigo2026">
            <button class="icon-btn sm" data-act="togglePwd" aria-label="${S.showPwd ? 'Ocultar' : 'Mostrar'} contraseña" aria-pressed="${!!S.showPwd}">${Icon(S.showPwd ? 'eyeOff' : 'eye')}</button></div>
        </div>
        <button class="btn btn-primary" data-act="login" ${S.loggingIn ? 'disabled aria-busy="true"' : ''}>${S.loggingIn ? '<span class="spin"></span>Ingresando…' : 'Iniciar sesión'}</button>
        <button class="link-btn center" data-go="recuperar">¿Olvidaste tu contraseña?</button>
      </div>
    </div>`;
  }

  /* ---------------- 2. Recuperar contraseña ---------------- */
  function recuperar(S) {
    const body = S.recoverySent
      ? `<div class="state-center">
          <span class="big-ico green">${Icon('send')}</span>
          <h2>Revisa tu correo</h2>
          <p>Enviamos un enlace para crear una nueva contraseña a <b>${esc(C().correo)}</b>. El enlace vence en 30 minutos.</p>
        </div>
        <div class="stack">
          <button class="btn btn-primary" data-go="login">Volver a iniciar sesión</button>
          <button class="link-btn center" data-act="resend">No me llegó, reenviar</button>
        </div>`
      : `<div class="state-center left">
          <span class="big-ico orange">${Icon('lock')}</span>
          <h2>Recupera tu contraseña</h2>
          <p>Escribe el correo con el que te registraste y te enviaremos un enlace para crear una nueva.</p>
        </div>
        <div>
          <label class="field-label" for="rcMail">Correo electrónico</label>
          <div class="field">${Icon('mail')}<input id="rcMail" type="email" placeholder="tu@correo.com" value="${esc(C().correo)}"></div>
        </div>
        <button class="btn btn-primary" data-act="sendRecovery">Enviar enlace</button>`;
    return `<div class="scr">${Appbar('', { back: 'login' })}<main class="scroll pad stack-lg">${body}</main></div>`;
  }

  /* ---------------- 3. Inicio ---------------- */
  function HomeHeader(S) {
    return `<header class="home-head">
      <div class="hh-row">
        <button class="icon-btn" data-act="openDrawer" aria-label="Abrir menú">${Icon('menu')}</button>
        ${Brand(21)}
        <span class="sp"></span>
        <button class="icon-btn ${S.bellRing ? 'ringing' : ''}" data-go="notificaciones" aria-label="Notificaciones${S.notifUnread ? ', ' + S.notifUnread + ' sin leer' : ''}">${Icon('bell')}${S.notifUnread ? `<span class="badge">${S.notifUnread}</span>` : ''}</button>
      </div>
      <div class="hh-user">${Avatar(48)}<div><b>${esc(C().nombre)}</b><span>Domiciliario · ${C().id}</span></div></div>
    </header>`;
  }

  function Availability(S) {
    const on = S.online;
    return `<section class="avail ${on ? 'on' : 'off'}" aria-live="polite">
      <span class="status-dot" aria-hidden="true"></span>
      <div class="av-txt"><strong>${on ? 'Conectado' : 'Desconectado'}</strong><span>${on ? 'Estás recibiendo pedidos nuevos' : 'No recibirás nuevas asignaciones'}</span></div>
      ${Switch(on, 'toggleOnline', 'Disponibilidad: conectado')}
    </section>`;
  }

  function CashCard(S) {
    return `<section class="cash" aria-label="Dinero en efectivo">
      <span class="cash-ico">${Icon('wallet')}</span>
      <div class="cash-main"><span class="cash-lbl">Dinero disponible</span><b class="cash-amt">${fmt(S.cash.disponible)}</b></div>
      <button class="btn btn-primary btn-sm" data-act="openCash">${Icon('edit')}Actualizar</button>
      <div class="cash-meta"><span>Registrado por ti <b>${fmt(S.cash.registrado)}</b></span><span>${Icon('clock')}${esc(S.cash.actualizado)}</span></div>
    </section>`;
  }

  function OrdersBlock(S, limit) {
    if (!S.online) return `<div class="empty">
        <span class="big-ico gray">${Icon('bike')}</span><b>Estás desconectado</b>
        <p>Conéctate para empezar a recibir pedidos nuevos.</p>
        <button class="btn btn-green btn-sm" data-act="toggleOnline">Conectarme</button></div>`;
    if (S.loading) return SkeletonCard() + SkeletonCard();
    if (!S.orders.length) return `<div class="empty"><span class="big-ico orange">${Icon('package')}</span><b>Sin pedidos por ahora</b><p>Te avisaremos con sonido en cuanto llegue uno.</p></div>`;
    const list = limit ? S.orders.slice(0, limit) : S.orders;
    return list.map((o) => OrderCard(o, S)).join('');
  }

  function inicio(S) {
    const more = S.online && !S.loading && S.orders.length > 2;
    return `<div class="scr">${HomeHeader(S)}
      <main class="scroll">
        ${Availability(S)}
        ${CashCard(S)}
        <div class="sec-head">
          <h2>Pedidos nuevos ${S.online && !S.loading ? `<span class="count">${S.orders.length}</span>` : ''}</h2>
          <button class="icon-btn refresh ${S.loading ? 'spinning' : ''}" data-act="refresh" aria-label="Actualizar pedidos" ${S.online ? '' : 'disabled'}>${Icon('refresh')}</button>
        </div>
        ${OrdersBlock(S, 2)}
        ${more ? `<button class="see-all" data-go="pedidos">Ver los ${S.orders.length} pedidos nuevos ${Icon('arrowR')}</button>` : ''}
        <div class="bottom-space"></div>
      </main>${Tabbar('inicio')}</div>`;
  }

  /* ---------------- 4. Pedidos nuevos (lista completa) ---------------- */
  function pedidos(S) {
    return `<div class="scr">
      ${Appbar('Pedidos nuevos', { back: 'inicio', actions: `<button class="icon-btn refresh ${S.loading ? 'spinning' : ''}" data-act="refresh" aria-label="Actualizar pedidos" ${S.online ? '' : 'disabled'}>${Icon('refresh')}</button>` })}
      <main class="scroll">
        ${S.online ? `<div class="live-strip"><span class="live-dot" aria-hidden="true"></span>Los pedidos llegan automáticamente mientras estés conectado</div>` : ''}
        ${OrdersBlock(S)}
        <div class="bottom-space"></div>
      </main>${Tabbar('inicio')}</div>`;
  }

  /* ---------------- 5. Pedido aceptado ---------------- */
  function aceptado(S) {
    const o = S.active;
    return `<div class="scr">
      <main class="success">
        <div class="burst"><span class="rings" aria-hidden="true"><i></i><i></i></span>${CheckAnim()}</div>
        <h1>¡Pedido aceptado!</h1>
        <p class="lead">Dirígete al punto de recogida para continuar</p>
        <div class="mini-order"><span class="oid">#${o.id}</span>${RouteStops(o, { mini: true })}</div>
      </main>
      <div class="footer-cta"><button class="btn btn-primary" data-act="continue">Continuar ${Icon('arrowR')}</button></div>
    </div>`;
  }

  /* ---------------- 6. Pedido activo · Recogida ---------------- */
  function recogida(S) {
    const o = S.active;
    return `<div class="scr scr-active">
      <div class="map" style="height:272px">${MapView('recogida', 272, [96, 30])}
        <span class="stage-pill pick">${Icon('store')}Etapa 1 de 2 · Recogida</span>
        <button class="map-btn" data-act="locate" aria-label="Centrar en mi ubicación">${Icon('crosshair')}</button>
      </div>
      <section class="active-sheet pick">
        <div class="as-scroll">
          <div class="grabber" aria-hidden="true"></div>
          ${StageBar('recogida')}
          <div class="as-head"><div><span class="eyebrow">Pedido</span><h2>#${o.id}</h2></div><span class="chip chip-or">Ve a recoger</span></div>
          ${ContactCard({ kind: 'pick', label: 'Entrega el pedido', title: o.recogida.nombre, phone: o.recogida.contacto })}
          ${AddressRow('Dirección de recogida', o.recogida.direccion, o.recogida.referencia)}
          <div class="money">${MoneyPay(o.pagoRecogida)}${MoneyFee(o.domicilio)}</div>
        </div>
        <div class="as-foot">
          <button class="btn btn-outline-blue" data-go="navRecogida">${Icon('nav')}Navegar</button>
          <button class="btn btn-primary" data-act="pickedUp">${Icon('check')}Ya recogí</button>
        </div>
      </section>${Tabbar('inicio')}</div>`;
  }

  /* ---------------- 7. Pedido activo · Entrega ---------------- */
  function FeeBox(S) {
    const d = S.active.domicilio;
    if (S.editingFee || d.valor == null) {
      return `<section class="feebox edit" aria-label="Valor del domicilio">
        <div class="fb-head"><span class="lbl">${Icon('bike')}Valor del domicilio</span>${d.valor == null ? '<span class="chip chip-gray">Sin valor registrado</span>' : '<span class="chip chip-blue">Autorizado para modificar</span>'}</div>
        <label class="sr" for="feeIn">Valor del domicilio en pesos</label>
        <div class="field big"><span class="cur">$</span><input id="feeIn" inputmode="numeric" placeholder="0" value="${d.valor != null ? num(d.valor) : ''}"></div>
        <p class="fb-help">${d.valor == null ? 'La central no registró un valor. Ingrésalo para este servicio.' : 'Valor original de la central: ' + fmt(S.active.domicilioOriginal ?? d.valor)}</p>
        <div class="fb-actions">${d.valor != null ? '<button class="btn btn-outline btn-sm" data-act="cancelFee">Cancelar</button>' : ''}<button class="btn btn-green btn-sm" data-act="saveFee">${Icon('check')}Guardar valor</button></div>
      </section>`;
    }
    return `<section class="feebox" aria-label="Valor del domicilio">
      <div class="fb-head"><span class="lbl">${Icon('bike')}Valor del domicilio</span><span class="chip ${d.origen === 'central' ? 'chip-green' : 'chip-blue'}">${feeOrigin(d)}</span></div>
      <div class="fb-row"><b class="fb-amt">${fmt(d.valor)}</b>${d.editable ? `<button class="btn btn-outline btn-sm" data-act="editFee">${Icon('edit')}Modificar</button>` : `<span class="locked">${Icon('lock')}No modificable</span>`}</div>
    </section>`;
  }

  function entrega(S) {
    const o = S.active;
    return `<div class="scr scr-active">
      <div class="map" style="height:252px">${MapView('entrega', 252, [96, 30])}
        <span class="stage-pill drop">${Icon('flag')}Etapa 2 de 2 · Entrega</span>
        <button class="map-btn" data-act="locate" aria-label="Centrar en mi ubicación">${Icon('crosshair')}</button>
      </div>
      <section class="active-sheet drop">
        <div class="as-scroll">
          <div class="grabber" aria-hidden="true"></div>
          ${StageBar('entrega')}
          <div class="as-head"><div><span class="eyebrow">Pedido</span><h2>#${o.id}</h2></div><span class="chip chip-ink">Ve a entregar</span></div>
          ${ContactCard({ kind: 'drop', label: 'Recibe el pedido', title: o.entrega.nombre, phone: o.entrega.contacto })}
          ${AddressRow('Dirección de entrega', o.entrega.direccion)}
          ${FeeBox(S)}
          <div class="paid-row">${Icon('checkCircle')}<span>Pagaste en la recogida</span><b>${fmt(o.pagoRecogida || 0)}</b></div>
        </div>
        <div class="as-foot">
          <button class="btn btn-outline-blue" data-go="navEntrega">${Icon('nav')}Navegar</button>
          <button class="btn btn-ink" data-act="arrived">${Icon('flag')}Ya llegué</button>
        </div>
      </section>${Tabbar('inicio')}</div>`;
  }

  /* ---------------- 8. Navegación (recogida / entrega) ---------------- */
  function NavScreen(S, kind) {
    const o = S.active, pick = kind === 'recogida';
    const dest = pick ? o.recogida : o.entrega;
    const km = pick ? o.ruta.recogidaKm : o.ruta.entregaKm, min = pick ? o.ruta.recogidaMin : o.ruta.entregaMin;
    const pref = S.settings.mapa === 'waze' ? 'Waze' : 'Google Maps';
    return `<div class="scr navscr">
      <div class="map map-full">${MapView(kind, 758, [120, 300])}
        <div class="nav-top">
          <button class="icon-btn float" data-go="${kind}" aria-label="Volver al pedido">${Icon('chevL')}</button>
          <div class="search-wrap">
            <div class="field float-field">${Icon('search')}<label class="sr" for="mapSearch">Buscar dirección</label><input id="mapSearch" placeholder="Buscar otra dirección" autocomplete="off"></div>
            <ul class="suggest" role="listbox" aria-label="Sugerencias">
              <li role="option">${Icon('pin')}<div><b>${esc(dest.direccion)}</b><span>Punto de ${kind} · #${o.id}</span></div></li>
              <li role="option">${Icon('clock')}<div><b>Cl. 93 # 14-20</b><span>Búsqueda reciente</span></div></li>
              <li role="option">${Icon('clock')}<div><b>Cra. 11 # 98-07</b><span>Búsqueda reciente</span></div></li>
            </ul>
          </div>
        </div>
        <button class="map-btn low" data-act="locate" aria-label="Centrar en mi ubicación">${Icon('crosshair')}</button>
        <section class="nav-card ${pick ? 'pick' : 'drop'}">
          <div class="nc-top"><span class="stage-tag ${pick ? 'pick' : 'drop'}">${pick ? 'Hacia la recogida' : 'Hacia la entrega'}</span><div class="eta"><b>${min} min</b><span>${String(km).replace('.', ',')} km</span></div></div>
          <div class="nav-dest"><span class="dot ${pick ? 'pick' : 'drop'}" aria-hidden="true"></span><div><b>${esc(dest.nombre)}</b><span>${esc(dest.direccion)}</span></div></div>
          <button class="btn btn-blue" data-act="startNav">${Icon('nav')}Abrir navegación en ${pref}</button>
          <div class="app-pick">
            <button class="btn btn-outline btn-sm" data-act="openApp" data-app="Google Maps">${Icon('map')}Google Maps</button>
            <button class="btn btn-outline btn-sm" data-act="openApp" data-app="Waze">${Icon('map')}Waze</button>
          </div>
        </section>
      </div>${Tabbar('inicio')}</div>`;
  }
  const navRecogida = (S) => NavScreen(S, 'recogida');
  const navEntrega = (S) => NavScreen(S, 'entrega');

  /* ---------------- 9. Confirmación de entrega + foto ---------------- */
  function confirmar(S) {
    const o = S.active;
    let photo;
    if (S.photo === 'taken') {
      photo = `<div class="photo-prev">${PhotoScene()}<span class="ph-stamp">${Icon('clock')}${esc(S.photoTime || 'Ahora')}</span><span class="ph-ok">${Icon('check')}Foto lista</span></div>
        <div class="ph-actions"><button class="btn btn-outline btn-sm" data-act="takePhoto">${Icon('camera')}Volver a tomar</button><button class="btn btn-outline btn-sm" data-act="skipPhoto">Omitir fotografía</button></div>`;
    } else if (S.photo === 'skipped') {
      photo = `<div class="photo-skipped">${Icon('info')}<span>Confirmarás la entrega sin fotografía.</span><button class="link-btn" data-act="takePhoto">Tomar una</button></div>`;
    } else {
      photo = `<button class="photo-empty" data-act="takePhoto"><span class="pe-ico">${Icon('camera')}</span><b>Tomar fotografía</b><span>Toca para abrir la cámara</span></button>
        <button class="link-btn center" data-act="skipPhoto">Omitir fotografía</button>`;
    }
    return `<div class="scr">
      ${Appbar('Confirmar entrega', { back: 'entrega' })}
      <main class="scroll pad stack">
        <div class="arrive-card"><span class="ac-ico">${Icon('flag')}</span><div><b>Llegaste al punto de entrega</b><span>Confirma que entregaste el pedido <b>#${o.id}</b> a ${esc(o.entrega.nombre)}.</span></div></div>
        <div class="ph-title"><h2>Fotografía de evidencia</h2><span class="chip chip-gray">Opcional</span></div>
        ${photo}
        <dl class="sum-rows">
          <div><dt>Recibe</dt><dd>${esc(o.entrega.nombre)}</dd></div>
          <div><dt>Dirección</dt><dd>${esc(o.entrega.direccion)}</dd></div>
          <div><dt>Valor del domicilio</dt><dd class="green">${o.domicilio.valor != null ? fmt(o.domicilio.valor) : 'Sin registrar'}</dd></div>
        </dl>
      </main>
      <div class="footer-cta"><button class="btn btn-green" data-act="confirmDelivery">${Icon('check')}Confirmar entrega</button></div>
    </div>`;
  }

  /* ---------------- 10. Entrega finalizada ---------------- */
  function entregado(S) {
    const o = S.lastDelivered;
    return `<div class="scr done">
      <main class="success">
        <div class="burst">${Confetti()}${CheckAnim()}</div>
        <h1>¡Entrega completada!</h1>
        <p class="lead">El pedido <b>#${o.id}</b> quedó como <b>Entregado</b> y pasó a tu historial.</p>
        <dl class="done-card">
          <div><dt>Valor del domicilio</dt><dd class="green">${o.domicilio.valor != null ? fmt(o.domicilio.valor) : 'Sin registrar'}</dd></div>
          <div><dt>Hora de entrega</dt><dd>${esc(o.hora)}</dd></div>
          <div><dt>Evidencia</dt><dd>${o.foto ? 'Con fotografía' : 'Sin fotografía'}</dd></div>
        </dl>
      </main>
      <div class="footer-cta stack-sm"><button class="btn btn-primary" data-go="home">Volver al inicio</button><button class="btn btn-ghost" data-go="historial">Ver en historial</button></div>
    </div>`;
  }

  /* ---------------- 11. Historial ---------------- */
  function historial(S) {
    const groups = {};
    S.history.forEach((h) => (groups[h.grupo] = groups[h.grupo] || []).push(h));
    const html = Object.entries(groups).map(([g, items]) => `<h3 class="list-group">${g}</h3>${items.map(HistoryCard).join('')}`).join('');
    return `<div class="scr">${Appbar('Historial')}
      <main class="scroll gray">${html}<div class="bottom-space"></div></main>${Tabbar('historial')}</div>`;
  }
  function HistoryCard(h) {
    const ok = h.estado === 'entregado';
    return `<button class="hcard" data-act="openDetail" data-id="${h.id}">
      <span class="h-ico ${ok ? 'ok' : 'ko'}">${Icon(ok ? 'check' : 'x')}</span>
      <span class="h-main">
        <span class="h-top"><b>#${h.id}</b><span class="chip ${ok ? 'chip-green' : 'chip-red'}">${ok ? 'Entregado' : 'Cancelado'}</span></span>
        <span class="h-dest">${Icon('pin')}${esc(h.entrega.direccion)}</span>
        <span class="h-date">${esc(h.fecha)} · ${esc(h.hora)}</span>
      </span>
      <span class="h-val"><b>${h.domicilio != null ? fmt(h.domicilio) : '—'}</b><small>${h.domicilio != null ? 'Domicilio' : 'Sin valor'}</small></span>
    </button>`;
  }

  /* ---------------- 12. Detalle de pedido histórico ---------------- */
  function detalle(S) {
    const h = S.history.find((x) => x.id === S.detailId) || S.history[0];
    const ok = h.estado === 'entregado';
    return `<div class="scr">${Appbar('Pedido #' + h.id, { back: 'historial' })}
      <main class="scroll gray pad-b">
        <div class="status-banner ${ok ? 'ok' : 'ko'}">${Icon(ok ? 'checkCircle' : 'alert')}<div><b>${ok ? 'Entregado' : 'Cancelado'}</b><span>${ok ? esc(h.fecha) + ' a las ' + esc(h.hora) : esc(h.motivo)}</span></div></div>
        <section class="dcard"><h3>Recorrido</h3>
          <ol class="timeline">${h.linea.map(([l, t], i) => `<li class="${!ok && i === h.linea.length - 1 ? 'ko' : ''}"><span class="tl-dot"></span><b>${l}</b><span>${t}</span></li>`).join('')}</ol>
        </section>
        <section class="dcard"><h3>Puntos del servicio</h3>${RouteStops(h, { mini: true })}</section>
        <section class="dcard"><h3>Valores</h3>
          <dl class="sum-rows flat">
            <div><dt>Pagado en la recogida</dt><dd>${fmt(h.pagoRecogida || 0)}</dd></div>
            <div><dt>Valor del domicilio</dt><dd class="green">${h.domicilio != null ? fmt(h.domicilio) : 'Sin valor registrado'}</dd></div>
          </dl>
        </section>
        <section class="dcard"><h3>Evidencia de entrega</h3>
          ${h.foto ? `<div class="photo-thumb">${PhotoScene()}</div>` : `<p class="muted">${ok ? 'Se entregó sin fotografía.' : 'No aplica: el pedido fue cancelado.'}</p>`}
        </section>
      </main>${Tabbar('historial')}</div>`;
  }

  /* ---------------- 13. Notificaciones ---------------- */
  const NT = { nuevo: ['package', 'orange'], cambio: ['refresh', 'blue'], alerta: ['alert', 'red'], sistema: ['wallet', 'gray'] };
  function notificaciones(S) {
    const groups = {};
    S.notifications.forEach((n) => (groups[n.grupo] = groups[n.grupo] || []).push(n));
    const html = Object.entries(groups).map(([g, items]) => `<h3 class="list-group">${g}</h3><ul class="nlist">${items.map((n) => `
      <li class="nitem ${n.leida ? '' : 'unread'}"><span class="n-ico ${NT[n.tipo][1]}">${Icon(NT[n.tipo][0])}</span>
        <div class="n-main"><b>${esc(n.titulo)}</b><span>${esc(n.texto)}</span><small>${esc(n.hora)}</small></div>
        ${n.leida ? '' : '<span class="unread-dot" aria-label="Sin leer"></span>'}</li>`).join('')}</ul>`).join('');
    return `<div class="scr">${Appbar('Notificaciones', { back: 'home', actions: S.notifUnread ? '<button class="link-btn sm" data-act="markRead">Marcar leídas</button>' : '' })}
      <main class="scroll">
        <div class="sound-strip">${Icon('volume')}<span>Sonido ${S.settings.sonido ? 'activado' : 'desactivado'} para avisos de pedidos</span><button class="link-btn sm" data-go="configuraciones">Cambiar</button></div>
        ${html}<div class="bottom-space"></div></main>${Tabbar('inicio')}</div>`;
  }

  /* ---------------- 14. Perfil ---------------- */
  function perfil(S) {
    return `<div class="scr">${Appbar('Perfil')}
      <main class="scroll gray">
        <section class="profile-card">
          ${Avatar(96, true)}
          <h2>${esc(C().nombre)}</h2>
          <span class="role-chip">${Icon('bike')}Domiciliario</span>
          <div class="pc-status ${S.online ? 'on' : 'off'}"><span class="status-dot" aria-hidden="true"></span><b>${S.online ? 'Conectado' : 'Desconectado'}</b>${Switch(S.online, 'toggleOnline', 'Disponibilidad: conectado')}</div>
        </section>
        <h3 class="group-title">Mis datos</h3>
        <div class="group">
          <div class="row"><span class="r-ico">${Icon('mail')}</span><span class="r-main"><span>Correo</span><b>${esc(C().correo)}</b></span></div>
          <div class="row"><span class="r-ico">${Icon('phone')}</span><span class="r-main"><span>Teléfono</span><b>${esc(C().telefono)}</b></span></div>
          <div class="row"><span class="r-ico">${Icon('user')}</span><span class="r-main"><span>ID de domiciliario</span><b>${C().id}</b></span></div>
        </div>
        <h3 class="group-title">Cuenta</h3>
        <div class="group">
          <button class="row" data-go="historial"><span class="r-ico">${Icon('history')}</span><span class="r-main"><b>Historial de pedidos</b></span>${Icon('chevR', 'r-chev')}</button>
          <button class="row" data-go="configuraciones"><span class="r-ico">${Icon('sliders')}</span><span class="r-main"><b>Configuraciones</b></span>${Icon('chevR', 'r-chev')}</button>
          <button class="row danger" data-act="logout"><span class="r-ico">${Icon('logout')}</span><span class="r-main"><b>Cerrar sesión</b></span></button>
        </div>
        <div class="bottom-space"></div>
      </main>${Tabbar('perfil')}</div>`;
  }

  /* ---------------- 15. Configuraciones ---------------- */
  function configuraciones(S) {
    const st = S.settings;
    const tg = (k, ic, t, sub) => `<div class="row"><span class="r-ico">${Icon(ic)}</span><span class="r-main"><b>${t}</b><span>${sub}</span></span>${Switch(st[k], 'toggleSetting', t, `data-key="${k}"`)}</div>`;
    const radio = (v, t, sub) => `<button class="row radio" role="radio" aria-checked="${st.mapa === v}" data-act="setMap" data-v="${v}"><span class="r-ico">${Icon('map')}</span><span class="r-main"><b>${t}</b><span>${sub}</span></span><span class="radio-dot" aria-hidden="true"></span></button>`;
    return `<div class="scr">${Appbar('Configuraciones', { back: S.back === 'perfil' ? 'perfil' : 'home' })}
      <main class="scroll gray">
        <h3 class="group-title">Notificaciones</h3>
        <div class="group">
          ${tg('nuevos', 'package', 'Nuevos pedidos', 'Aviso visual en pantalla')}
          ${tg('cambios', 'refresh', 'Cambios en los pedidos', 'Dirección, valores o estado')}
          ${tg('alertas', 'alert', 'Alertas de servicio', 'Cancelaciones y avisos de la central')}
          ${tg('sonido', 'volume', 'Sonido', 'Suena al llegar un pedido nuevo')}
        </div>
        <h3 class="group-title">Mapa preferido</h3>
        <div class="group" role="radiogroup" aria-label="Mapa preferido">
          ${radio('google', 'Google Maps', 'Se abre al tocar “Abrir navegación”')}
          ${radio('waze', 'Waze', 'Se abre al tocar “Abrir navegación”')}
        </div>
        <h3 class="group-title">Aplicación</h3>
        <div class="group">
          <div class="row"><span class="r-ico">${Icon('info')}</span><span class="r-main"><b>Información de la aplicación</b><span>DOMIGO versión ${window.MOCK.app.version}</span></span></div>
          <button class="row" data-act="help"><span class="r-ico">${Icon('help')}</span><span class="r-main"><b>Ayuda y soporte</b><span>Preguntas frecuentes y contacto con la central</span></span>${Icon('chevR', 'r-chev')}</button>
        </div>
        <div class="bottom-space"></div>
      </main>${Tabbar('perfil')}</div>`;
  }

  /* ---------------- Capas superpuestas ---------------- */
  function Drawer(S) {
    return `<div class="drawer-ov ${S.drawerClosing ? 'closing' : ''}" data-act="closeDrawer"></div>
    <aside class="drawer ${S.drawerClosing ? 'closing' : ''}" aria-label="Menú lateral">
      <div class="drawer-head">
        <button class="icon-btn close" data-act="closeDrawer" aria-label="Cerrar menú">${Icon('x')}</button>
        ${Avatar(76, true)}
        <b class="dh-name">${esc(C().nombre)}</b>
        <span class="role-chip dark">${Icon('bike')}Domiciliario</span>
        <div class="drawer-status ${S.online ? 'on' : 'off'}"><span class="ds-l"><span class="status-dot" aria-hidden="true"></span>${S.online ? 'Conectado' : 'Desconectado'}</span>${Switch(S.online, 'toggleOnline', 'Disponibilidad: conectado')}</div>
      </div>
      <nav class="drawer-nav">
        <button class="menu-item" data-go="historial"><span class="mi-ico">${Icon('history')}</span>Historial de pedidos${Icon('chevR', 'mi-chev')}</button>
        <button class="menu-item" data-go="configuraciones"><span class="mi-ico">${Icon('sliders')}</span>Configuraciones${Icon('chevR', 'mi-chev')}</button>
        <span class="sp"></span>
        <button class="menu-item danger" data-act="logout"><span class="mi-ico">${Icon('logout')}</span>Cerrar sesión</button>
      </nav>
      <div class="drawer-foot">${Brand(15)}<span>v${window.MOCK.app.version}</span></div>
    </aside>`;
  }

  function CashSheet(S) {
    return `<div class="sheet-ov" data-act="closeSheet"></div>
    <section class="sheet" role="dialog" aria-modal="true" aria-labelledby="cashTitle">
      <div class="grabber" aria-hidden="true"></div>
      <h2 id="cashTitle">Actualizar efectivo</h2>
      <p class="muted">Registra con cuánto dinero en efectivo cuentas para pagar en las recogidas.</p>
      <label class="field-label" for="cashIn">Valor registrado</label>
      <div class="field big"><span class="cur">$</span><input id="cashIn" inputmode="numeric" value="${num(S.cash.registrado)}"></div>
      <dl class="calc">
        <div><dt>Pagos en recogidas hoy</dt><dd>− ${fmt(S.cash.pagosRecogidaHoy)}</dd></div>
        <div class="total"><dt>Dinero disponible</dt><dd>${fmt(S.cash.disponible)}</dd></div>
      </dl>
      <div class="sheet-actions"><button class="btn btn-outline" data-act="closeSheet">Cancelar</button><button class="btn btn-green" data-act="saveCash">${Icon('check')}Guardar</button></div>
    </section>`;
  }

  function Overlay(S) {
    if (S.overlay === 'pickup') return `<div class="confirm-ov" role="status">${CheckAnim('#FF6B1A')}<h2>Recogida confirmada</h2><p>Ahora dirígete al punto de entrega</p></div>`;
    if (S.overlay === 'flash') return `<div class="flash" aria-hidden="true"></div>`;
    if (S.overlay === 'help') return `<div class="sheet-ov" data-act="closeOverlay"></div><section class="sheet" role="dialog" aria-label="Ayuda y soporte"><div class="grabber"></div><h2>Ayuda y soporte</h2><p class="muted">Contenido por definir contigo: preguntas frecuentes, canal de contacto con la central y horarios de atención.</p><button class="btn btn-outline" data-act="closeOverlay">Cerrar</button></section>`;
    return '';
  }

  function Incoming(S) {
    const o = S.orders.find((x) => x.id === S.incoming);
    if (!o) return '';
    return `<div class="incoming" role="alert"><span class="in-ico">${Icon('bell')}</span><div><b>Nuevo pedido asignado</b><span>#${o.id} · Recoge en ${esc(o.recogida.nombre)}</span></div><button class="btn btn-primary btn-xs" data-act="viewIncoming">Ver</button></div>`;
  }

  const Toast = (S) => `<div class="toast ${S.toast.kind || ''}" role="status">${Icon(S.toast.icon || 'info')}<span>${esc(S.toast.text)}</span></div>`;

  const SCREENS = { login, recuperar, inicio, pedidos, aceptado, recogida, entrega, navRecogida, navEntrega, confirmar, entregado, historial, detalle, notificaciones, perfil, configuraciones };

  function renderPhone(S) {
    const scr = (SCREENS[S.screen] || inicio)(S);
    return `<div class="notch" aria-hidden="true"></div>${scr}${S.drawer ? Drawer(S) : ''}${S.sheet === 'cash' ? CashSheet(S) : ''}${S.incoming ? Incoming(S) : ''}${S.overlay ? Overlay(S) : ''}${S.toast ? Toast(S) : ''}`;
  }

  window.SCREENS = SCREENS;
  window.renderPhone = renderPhone;
})();
