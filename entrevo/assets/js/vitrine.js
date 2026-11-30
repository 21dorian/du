/* Entrevo 4.7 — site vitrine : en-tête, menus, onglets, simulateur de tarifs, apparitions douces. */
(function () {
  'use strict';
  var head = document.querySelector('[data-vt-head]');
  var onScroll = function () { if (head) head.classList.toggle('scrolled', window.scrollY > 8); };
  window.addEventListener('scroll', onScroll, { passive: true }); onScroll();

  // menu mobile
  var burger = document.querySelector('[data-vt-burger]'), nav = document.getElementById('vt-nav');
  if (burger && nav) burger.addEventListener('click', function () { var o = nav.classList.toggle('open'); burger.setAttribute('aria-expanded', o ? 'true' : 'false'); });

  // menus déroulants (clic, clavier, survol sur ordinateur)
  var dds = Array.prototype.slice.call(document.querySelectorAll('[data-vt-dd]'));
  var close = function (except) { dds.forEach(function (d) { if (d !== except) { d.classList.remove('open'); d.querySelector('button').setAttribute('aria-expanded', 'false'); } }); };
  var hover = window.matchMedia('(hover: hover) and (min-width: 1021px)');
  dds.forEach(function (d) {
    var b = d.querySelector('button'), t;
    b.addEventListener('click', function (e) { e.stopPropagation(); var o = !d.classList.contains('open'); close(d); d.classList.toggle('open', o); b.setAttribute('aria-expanded', o ? 'true' : 'false'); });
    d.addEventListener('mouseenter', function () { if (!hover.matches) return; clearTimeout(t); close(d); d.classList.add('open'); b.setAttribute('aria-expanded', 'true'); });
    d.addEventListener('mouseleave', function () { if (!hover.matches) return; t = setTimeout(function () { d.classList.remove('open'); b.setAttribute('aria-expanded', 'false'); }, 150); });
  });
  document.addEventListener('click', function (e) { if (!e.target.closest('[data-vt-dd]')) close(); });
  document.addEventListener('keydown', function (e) { if (e.key === 'Escape') { var o = document.querySelector('[data-vt-dd].open'); close(); if (o) o.querySelector('button').focus(); } });

  // onglets du parcours (flèches gauche/droite)
  document.querySelectorAll('[data-vt-tabs]').forEach(function (w) {
    var tabs = Array.prototype.slice.call(w.querySelectorAll('[role=tab]'));
    var sel = function (i, focus) {
      tabs.forEach(function (t, j) { var on = i === j; t.setAttribute('aria-selected', on ? 'true' : 'false'); t.tabIndex = on ? 0 : -1; document.getElementById(t.getAttribute('aria-controls')).hidden = !on; });
      if (focus) tabs[i].focus();
    };
    tabs.forEach(function (t, i) {
      t.addEventListener('click', function () { sel(i); });
      t.addEventListener('keydown', function (e) {
        if (e.key === 'ArrowRight') { e.preventDefault(); sel((i + 1) % tabs.length, true); }
        if (e.key === 'ArrowLeft') { e.preventDefault(); sel((i - 1 + tabs.length) % tabs.length, true); }
      });
    });
  });

  // simulateur de tarifs
  var sim = document.querySelector('[data-vt-sim]');
  if (sim) {
    var plans = []; try { plans = JSON.parse(sim.dataset.plans || '[]'); } catch (e) {}
    var eur = function (c) { return (c / 100).toLocaleString('fr-FR', { style: 'currency', currency: 'EUR' }); };
    var up = function () {
      var p = plans[parseInt(sim.querySelector('#sim-plan').value, 10) || 0] || { pct: 0, fixed: 0, cap: 0, month: 0 };
      var price = Math.round((parseFloat(String(sim.querySelector('#sim-price').value).replace(',', '.')) || 0) * 100);
      var qty = Math.max(0, parseInt(sim.querySelector('#sim-qty').value, 10) || 0);
      var buyer = (sim.querySelector('input[name=who]:checked') || {}).value !== 'me';
      var fee = price > 0 ? Math.round(price * p.pct / 100) + p.fixed : 0; if (p.cap && fee > p.cap) fee = p.cap;
      sim.querySelector('[data-o=fee]').textContent = eur(fee);
      sim.querySelector('[data-o=pay]').textContent = eur(buyer ? price + fee : price);
      sim.querySelector('[data-o=net]').textContent = eur(Math.max(0, (buyer ? price : price - fee) * qty - p.month));
    };
    sim.addEventListener('input', up); sim.addEventListener('change', up); up();
  }

  // apparitions douces (seulement si le navigateur le permet, et sans mouvement réduit)
  if ('IntersectionObserver' in window && !window.matchMedia('(prefers-reduced-motion: reduce)').matches) {
    document.documentElement.classList.add('js');
    var io = new IntersectionObserver(function (es) { es.forEach(function (x) { if (x.isIntersecting) { x.target.classList.add('in'); io.unobserve(x.target); } }); }, { rootMargin: '0px 0px -8% 0px' });
    document.querySelectorAll('.vt-sec .vt-shot, .vt-sec .vt-phones, .vt-card, .vt-plan, .vt-pain').forEach(function (el) { el.classList.add('vt-reveal'); io.observe(el); });
  }
})();
