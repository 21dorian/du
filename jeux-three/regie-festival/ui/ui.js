/* Régie Festival : l'interface de jeu. Un dock d'autocollants en bas, une barre de construction à miniatures, un panneau à la fois
   à droite, les alertes à gauche. Les réglages eux-mêmes restent dans U.PREP, U.LIVE, le Siège et le mode directeur. */
(function () {
  "use strict";
  var RF = window.RF, D = RF.D, Sim = RF.Sim, W = RF.W, A = RF.A, U = RF.U, UIA = window.RFUI, mk = U.mk, nb = U.nb, money = U.money, kmoney = U.kmoney, hm = U.hm, clamp = U.clamp;
  var $ = function (i) { return document.getElementById(i); }, app = $("app");
  function el(p, tag, cls, id) { var e = mk(p, tag, cls); if (id) e.id = id; return e; }
  function ic(n) { return '<svg class="ic" viewBox="0 0 32 32" aria-hidden="true">' + (UIA.icons[n] || UIA.icons.star) + "</svg>"; }
  function line(n) { return '<svg class="ln" viewBox="0 0 24 24" aria-hidden="true">' + n + "</svg>"; }
  function click(b, f) { b.addEventListener("click", function (e) { if (A) { A.start(); try { A.sfx("tap"); } catch (x) {} } f(e); }); return b; }
  function set(e, t) { if (e.textContent !== t) e.textContent = t; }
  U.icon = ic;
  // miniature d'un élément à poser (planche d'images fabriquée avec les vrais modèles 3D du jeu)
  function thumb(p, k) { var i = UIA.mini.k[k], s = mk(p, "span", "mini3d"); if (i == null) { s.innerHTML = ic("package"); return s; } s.style.backgroundPosition = (i % UIA.mini.c) / (UIA.mini.c - 1) * 100 + "% " + Math.floor(i / UIA.mini.c) / (UIA.mini.r - 1) * 100 + "%"; return s; }
  U.thumb = thumb;

  // le mode en cours est lisible par la feuille de style
  var mode = U.mode; Object.defineProperty(U, "mode", { get: function () { return mode; }, set: function (v) { mode = v; document.body.dataset.mode = v; } }); U.mode = mode;

  // ================================================================ emplacements fixes
  var ptop = el(app, "div", "topbar inPrep", "ptop"), hqBar = el(app, "div", "topbar inHq", "hqBar"), dirBar = el(app, "div", "topbar inDir", "dirBar");
  var gauche = el(app, "div", null, "gauche"), tray = el(app, "div", "inPrep", "tray"), phint = el(app, "div", "inPrep", "phint"); phint.hidden = true;
  var pdock = el(app, "div", "dock inPrep", "pdock"), hqDock = el(app, "div", "dock inHq", "hqDock"), dirDock = el(app, "div", "dock inDir", "dirDock");
  var alerts = el(null, "div", "inLive", "alerts"), plain = el(null, "div", "inLive", "plaintes");
  pdock.appendChild($("pTabs")); pdock.appendChild($("pFoot")); hqDock.appendChild($("hqTabs")); dirDock.appendChild($("dTabs"));
  ["cdec", "call", "mission"].forEach(function (i) { if ($(i)) gauche.appendChild($(i)); }); gauche.appendChild(alerts); gauche.appendChild(plain); gauche.appendChild($("radio"));
  app.appendChild($("hqTop")); app.appendChild($("dTop")); $("hqTop").classList.add("inHq"); $("dTop").classList.add("inDir");
  [["pTabs"], ["hqTabs"], ["dTabs"], ["team"]].forEach(function (x) { $(x[0]).className = "dks"; }); $("panel").appendChild($("ctx")); $("panel").insertBefore($("ctx"), $("team"));
  function menuBtn(p, label, fn) { var b = mk(p, "button", "tbtn"); b.innerHTML = line('<path d="M15 5l-7 7 7 7"/>'); b.setAttribute("aria-label", label); b.title = label; click(b, fn); return b; }
  // le guide (autre module) prend la première place de la colonne dès qu'il existe
  function adopt() { ["guide", "cdec"].forEach(function (i) { var g = $(i); if (g && g.parentNode !== gauche) gauche.insertBefore(g, gauche.firstChild); }); }

  // titres du Siège et du mode directeur dans la barre du haut, et panneau que l'on peut fermer
  function sideHead(id, bar, title, menu, label) {
    var side = $(id), head = side.querySelector(".sh-head"), m = $(menu), old = m.onclick; menuBtn(bar, label, function () { ($(menu).onclick || old).call(m); }); bar.appendChild($(title)); m.hidden = true;
    var h = document.createElement("h2"); h.innerHTML = '<span class="stk"></span><b></b>'; head.insertBefore(h, head.firstChild); var x = mk(head, "button", "x", "✕"); x.setAttribute("aria-label", "Fermer le panneau"); click(x, function () { U.sideShut = true; navState(); }); }
  sideHead("hq", hqBar, "hqT", "hqMenu", "Retour au menu"); sideHead("dir", dirBar, "dT", "dMenu", "Retour au menu");
  ["pSize", "shClose"].forEach(function (i) { $(i).textContent = "✕"; $(i).setAttribute("aria-label", "Fermer le panneau"); });
  ["pT", "shT"].forEach(function (i) { var s = mk(null, "span", "stk"); $(i).parentNode.insertBefore(s, $(i)); });
  function navState() { ["hq", "dir"].forEach(function (i) { $(i).classList.toggle("shut", !!U.sideShut); }); [hqDock, dirDock].forEach(function (d) { Array.prototype.forEach.call(d.querySelectorAll(".dk"), function (b) { b.setAttribute("aria-pressed", String(b.dataset.on === "1" && !U.sideShut)); }); }); U.layoutCam(); }

  // ================================================================ le dock : un gros autocollant par métier
  var NAV = { hq: { bur: ["office-building", "blue"], evt: ["microphone", "pink"], arg: ["money-bag", "gold"], ter: ["national-park", "green"], vil: ["cityscape", "teal"], com: ["envelope", "orange"], equ: ["construction-worker-medium-light", "violet"], tro: ["trophy", "red"] }, dir: { cal: ["spiral-calendar", "blue"], off: ["handshake", "pink"], lieu: ["stadium", "green"], gest: ["gear", "violet"], bil: ["money-bag", "gold"] } };
  function dk(p, icon, name, col, n) { var b = mk(p, "button", "dk c-" + col); b.innerHTML = '<span class="stk">' + ic(icon) + '</span><b></b><i class="bdg" hidden></i>'; b.children[1].textContent = name; b.title = name + (n ? " (touche " + n + ")" : ""); return b; }
  function badge(b, n, cls) { var i = b.lastChild; i.hidden = !n; if (n) { set(i, String(n)); i.className = "bdg " + (cls || ""); } }
  U.navBtn = function (p, kind, k, name, n, on, fn) { var q = NAV[kind][k] || ["star", "blue"], b = dk(p, q[0], name, q[1], p.children.length + 1); badge(b, n); b.dataset.on = on ? "1" : "0"; b.setAttribute("aria-pressed", String(on && !U.sideShut));
    if (on) { var s = $(kind); s.className = "side c-" + q[1] + (U.sideShut ? " shut" : ""); var h = s.querySelector(".sh-head h2"); h.firstChild.innerHTML = ic(q[0]); h.lastChild.textContent = name; }
    click(b, function () { if (on && !U.sideShut) { U.sideShut = true; navState(); return; } U.sideShut = false; if (on) navState(); else fn(); setTimeout(U.layoutCam, 0); }); return b; };
  ["mHq", "mDir"].forEach(function (i) { var o = $(i).onclick; $(i).onclick = function (e) { U.sideShut = false; o.call(this, e); }; });

  // ================================================================ préparation
  var PG = [["Construire", "hammer-and-wrench", "orange", ["site"]], ["Artistes", "microphone", "pink", ["prog", "rig"]], ["Billets", "admission-tickets", "gold", ["billets"]], ["Accès", "oncoming-bus", "blue", ["portes", "transport"]], ["Bars", "beer-mug", "violet", ["stock", "services"]], ["Équipe", "construction-worker-medium-light", "green", ["equipe", "montage"]], ["Sécurité", "police-car-light", "red", ["evac", "catas"]], ["Argent", "money-bag", "teal", ["budget", "prod"]]];
  var CATI = { "Scènes": "circus-tent", "Bars & food": "hamburger", "Décoration": "ferris-wheel", "Parvis": "fountain", "Services": "restroom", "Accès": "door", "Sécurité": "ambulance", "Logistique": "package" };
  // ce qu'il faut poser pour régler chaque vérification
  var FIX = [[/une scène/, "stageL"], [/entrée public/, "entry"], [/régie générale/, "regie"], [/zone logistique/, "stock"], [/poste de secours/, "medic"], [/moins un bar/, "bar"], [/^Issues de secours/, "exit"], [/^Toilettes/, "wc"], [/PC sécurité/, "secpc"], [/sans camping/, "camping"], [/douches/, "showers"], [/vestiaire/, "vest"], [/prévois des points d'eau/, "water"], [/accueil camping/, "campGate"], [/porte campeurs/, "entryCamp"], [/backstage/, "backstage"], [/électrogène/, "generator"], [/citernes/, "tank"], [/bennes/, "skip"], [/recharge/, "cashless"], [/parking PMR/, "parking"], [/plateforme PMR/, "pmr"], [/rassemblement/, "assembly"], [/navettes/, "shuttle"], [/scènes accueillent/, "stageM"], [/^Programmation/, null, "prog"]];
  function avail(e) { var rigN = Sim.salleOf(e) ? "La salle" : Sim.chOf(e) ? "Le stade" : "Montage"; var o = {}; U.PTABS.forEach(function (t) { if (t[0] === "portes" && !Sim.hosted(e) || t[0] === "rig" && (!Sim.hosted(e) || e.match) || e.dir && !U.DIRTABS[t[0]]) return; o[t[0]] = t[0] === "rig" ? rigN : t[1]; }); return o; }
  function groups(av) { var seen = {}, g = PG.map(function (x) { return [x[0], x[1], x[2], x[3].filter(function (k) { seen[k] = 1; return av[k]; })]; }); Object.keys(av).forEach(function (k) { if (!seen[k]) g[7][3].push(k); }); return g.filter(function (x) { return x[3].length; }); }
  function clearEdit() { U.edit.place = null; U.edit.moving = null; U.sel = null; W.ghost(null); W.select(null); }
  U.goTab = function (k) { clearEdit(); U.siteOpt = null; U.trayOff = false; U.prepTab = k; U.drawPrep(); $("pBody").scrollTop = 0; };
  U.paintPrep = function () {
    var e = U.ev, av = avail(e), gs = groups(av), body = $("pBody"), side = $("prep"), keep = body.scrollTop; if (U.mode !== "prep") return; adopt();
    if (!av[U.prepTab]) U.prepTab = av.site ? "site" : "portes"; var tab = U.prepTab, gi = 0; gs.forEach(function (g, i) { if (g[3].indexOf(tab) >= 0) gi = i; }); var G = gs[gi]; U.PU = [];
    // haut de l'écran
    if (ptop._e !== e) { ptop._e = e; ptop.textContent = ""; menuBtn(ptop, e.dir ? "Retour au calendrier" : e.hq ? "Retour au Siège" : "Quitter la préparation", function () { if (U.ev.dir) { U.dirShow(); return; } if (U.ev.hq) { U.hq.show(); return; } U.confirm("Quitter la préparation ?", "Ton plan sera perdu.", "Quitter", U.showMenu); }); var h = mk(ptop, "h2"); h.innerHTML = "<b></b><small></small>"; ptop._h = h; var pl = mk(ptop, "div", "plq stats"); ptop._k = [["coin", "Trésorerie"], ["chart-increasing", "Résultat prévu"], ["busts-in-silhouette", "Jauge autorisée"]].map(function (x) { var d = mk(pl, "div", "st"); d.innerHTML = "<i>" + ic(x[0]) + "</i><b></b><span>" + x[1] + "</span>"; return d; }); if (e.dir) ptop._k[1].lastChild.textContent = "Recette prévue"; }
    set(ptop._h.firstChild, e.name); set(ptop._h.lastChild, (e.custom ? "Lieu dessiné par toi" : D.VENUES[e.venue].n) + ", " + D.MONTHS[e.month].toLowerCase() + ", " + e.days + " jour" + (e.days > 1 ? "s" : "") + ", " + e.open + "h à " + e.close % 24 + "h");
    // panneau de droite : jamais plus d'un, et rien quand on construit
    var sb = U.sel && U.sel.type === "bld" ? Sim.find(e, U.sel.id) : null, show = tab !== "site" || !!sb || !!U.siteOpt; side.hidden = !show; side.className = "side c-" + G[2] + (sb ? " selB" : "");
    side.querySelector(".sh-head .stk").innerHTML = ""; if (tab === "site" && sb) { thumb(side.querySelector(".sh-head .stk"), sb.k); $("pT").firstChild.nodeValue = U.bName(sb); set($("pSub"), sb.own ? "fourni par le lieu" : money(D.BT[sb.k].cost)); } else { side.querySelector(".sh-head .stk").innerHTML = ic(G[1]); $("pT").firstChild.nodeValue = tab === "site" ? (U.siteOpt === "verifs" ? "À vérifier" : "Plan du site") : G[0]; set($("pSub"), ""); }
    var sub = $("pSubs") || (function () { var s = el(null, "div", "subs", "pSubs"); side.insertBefore(s, body); return s; })(); sub.textContent = ""; sub.hidden = G[3].length < 2; if (!sub.hidden) G[3].forEach(function (k) { var b = mk(sub, "button", null, av[k]); b.setAttribute("role", "tab"); b.setAttribute("aria-selected", String(k === tab)); click(b, function () { U.goTab(k); }); });
    body.textContent = ""; if (show) (U.PREP[tab] || U.PREP.site)(body);
    // dock
    var tb = $("pTabs"); tb.textContent = ""; gs.forEach(function (g, i) { var b = dk(tb, g[1], g[0], g[2], i + 1), on = i === gi; b.setAttribute("aria-pressed", String(on)); click(b, function () { if (on && tab === "site" && !sb && !U.siteOpt) { U.trayOff = !U.trayOff; clearEdit(); U.drawPrep(); } else U.goTab(on && g[3].indexOf("site") < 0 ? "site" : g[3][0]); }); if (g[3][0] === "prog") U.PU.push(function () { badge(b, !e.match && !e.lineup.length ? "!" : 0, "warn"); }); });
    paintTray(e, tab === "site" && !show); paintHint(e); paintGo(e, av);
    U.PU.push(function () { var b = Sim.budget(e, U.profile), k = ptop._k, r = e.dir ? U.dirPlan(e) : b.total, up = Math.min(e.cap, Sim.exitUP(e) * 100); set(k[0].children[1], kmoney(U.profile.cash).replace("+", "")); set(k[1].children[1], kmoney(r)); k[1].className = "st " + (r >= 0 ? "ok" : "bad"); set(k[2].children[1], nb(up) + " / " + nb(e.cap)); k[2].className = "st " + (up < e.cap ? "warn" : ""); });
    U.PU.forEach(function (f) { f(); }); body.scrollTop = keep;
    var sig = [show, tray.hidden, window.innerWidth, window.innerHeight].join(); if (U.paintPrep._s !== sig) { U.paintPrep._s = sig; U.layoutCam(); }
  };
  $("pSize").onclick = function () { if (U.sel) clearEdit(); U.siteOpt = null; U.prepTab = "site"; U.drawPrep(); };
  function canPlace(e, k) { var T = D.BT[k]; return !(T.hidden || !D.pvOk(T, e) || !D.decoOk(T, Sim.hosted(e)) || k === "vip" && !e.price); }
  U.pickTool = function (k) { var ed = U.edit; ed.place = ed.place === k ? null : k; ed.moving = null; U.sel = null; U.siteOpt = null; U.trayOff = false; W.select(null); if (!ed.place) W.ghost(null); else U.trayCat = D.BT[k].cat; U.prepTab = "site"; U.drawPrep(); };
  function paintTray(e, on) {
    tray.hidden = !on || !!U.trayOff; if (!on || U.trayOff) return; var cats = D.CATS.filter(function (c) { return (c !== "Parvis" || e.pz) && Object.keys(D.BT).some(function (k) { return D.BT[k].cat === c && canPlace(e, k); }); }); if (cats.indexOf(U.trayCat) < 0) U.trayCat = cats[0];
    var key = [e.name, e.venue, e.type, U.trayCat, !!e.price, cats.length].join("|"); if (tray._k !== key) { tray._k = key; tray.textContent = ""; var c = mk(tray, "div", "tcat"), row = mk(tray, "div", "titems"); tray._t = [];
      cats.forEach(function (n) { var b = mk(c, "button"); b.innerHTML = ic(CATI[n] || "package") + "<b></b>"; b.lastChild.textContent = n === "Bars & food" ? "Boire et manger" : n; b.setAttribute("aria-pressed", String(n === U.trayCat)); click(b, function () { U.trayCat = n; U.edit.place = null; W.ghost(null); U.drawPrep(); }); });
      var o = mk(c, "button", "topt"); o.innerHTML = ic("world-map") + "<b>Plan et sol</b>"; click(o, function () { clearEdit(); U.siteOpt = U.siteOpt === "plan" ? null : "plan"; U.drawPrep(); });
      Object.keys(D.BT).forEach(function (k) { var T = D.BT[k]; if (T.cat !== U.trayCat || !canPlace(e, k)) return; var b = mk(row, "button", "tile"); thumb(b, k); mk(b, "b", null, T.short || T.n); mk(b, "span"); var n = mk(b, "i", "cnt"); b.title = T.n + ". " + T.desc; click(b, function () { U.pickTool(k); }); tray._t.push([k, b, n]); });
      row.addEventListener("wheel", function (v) { if (Math.abs(v.deltaY) > Math.abs(v.deltaX)) { row.scrollLeft += v.deltaY; v.preventDefault(); } }, { passive: false }); }
    function upd() { var N = {}; e.layout.forEach(function (x) { N[x.k] = (N[x.k] || 0) + 1; }); tray._t.forEach(function (t) { var T = D.BT[t[0]], n = N[t[0]] || 0; set(t[1].children[2], T.cost ? money(T.cost) : "gratuit"); t[2].hidden = !n; set(t[2], "×" + n); t[1].setAttribute("aria-pressed", String(U.edit.place === t[0])); }); } U.PU.push(upd);
  }
  function paintHint(e) { var k = U.edit.place, mv = U.edit.moving && !U.edit.drag; phint.hidden = !k && !mv; if (phint.hidden) return; phint.textContent = ""; var b = mv ? Sim.find(e, U.edit.moving) : null, T = D.BT[k || b && b.k]; if (!T) { phint.hidden = true; return; } thumb(phint, k || b.k); var t = mk(phint, "div"); mk(t, "b", null, T.n); mk(t, "span", null, (mv ? "Clique sur sa nouvelle place. " : "Clique sur le terrain pour poser. ") + T.desc);
    if (k) click(mk(phint, "button", "sbtn", "Pivoter (R)"), function () { U.edit.rot = (U.edit.rot + 1) % 4; }); click(mk(phint, "button", "sbtn", "Terminer (Échap)"), function () { clearEdit(); U.drawPrep(); }); }
  function checks() { clearEdit(); U.prepTab = "site"; U.siteOpt = "verifs"; U.drawPrep(); }
  function paintGo(e, av) { var f = $("pFoot"); f.textContent = ""; if (!e.dir) { var au = mk(f, "button", "auto"); au.innerHTML = ic("magic-wand") + "<b>Tout préparer</b>"; au.title = "La régie pose ce qui manque et règle l'équipe, les navettes et les stocks"; click(au, function () { U.autoRegie(); }); }
    var go = mk(f, "button", "go big2"); go.innerHTML = "<b></b><span></span>"; click(go, function () { if (U.isPlacing()) { U.toast("Le montage n'est pas fini, encore quelques secondes"); return; } var err = Sim.issues(e).filter(function (i) { return i[0]; }); if (err.length) { if (av.site) checks(); else U.toast(err[0][1]); return; }
      var V0 = Sim.venue(e), up0 = Sim.exitUP(e), need0 = Sim.needUP(e); if (V0.fence && up0 < need0) { U.confirm("Ouvrir quand même ?", "Les issues de secours ne suffisent pas : " + up0 + " UP pour " + need0 + " exigées (il manque " + Math.round((1 - up0 / need0) * 100) + " %). Si tu dois évacuer, les sorties seront saturées : évacuation plus lente, bousculades et blessés.", "Ouvrir quand même", U.launch, "Corriger", checks); return; } U.launch(); });
    var tip = av.site ? mk(f, "button", "txt") : null; if (tip) click(tip, checks);
    U.PU.push(function () { var is = Sim.issues(e), n = is.filter(function (i) { return i[0]; }).length, c = is.length - n; go.classList.toggle("blocked", n > 0); set(go.firstChild, n ? "Il manque " + n + (n > 1 ? " éléments" : " élément") : e.dir ? "Ouvrir le lieu" : e.match || Sim.hosted(e) ? "Lancer la soirée" : "Ouvrir le festival"); set(go.lastChild, n ? "Voir la liste" : "C'est prêt"); if (tip) { tip.hidden = !c; set(tip, c + " conseil" + (c > 1 ? "s" : "") + " pour faire mieux"); } }); }
  U.paintChecks = function (body) { var e = U.ev, is = Sim.issues(e); if (!is.length) { var ok = mk(body, "div", "empty"); ok.innerHTML = ic("check-mark-button"); mk(ok, "b", null, "Tout est en place"); mk(ok, "span", null, "Tu peux ouvrir quand tu veux."); return; }
    [[1, "Obligatoire pour ouvrir"], [0, "Conseils"]].forEach(function (q) { var l = is.filter(function (i) { return !!i[0] === !!q[0]; }); if (!l.length) return; mk(body, "h3", null, q[1]); l.forEach(function (i) { var r = mk(body, "div", "chk" + (q[0] ? " bad" : "")), fx = FIX.filter(function (f) { return f[0].test(i[1]); })[0]; if (fx && fx[1]) thumb(r, fx[1]); mk(r, "p", null, i[1] + "."); if (fx && fx[1] && canPlace(e, fx[1])) click(mk(r, "button", "sbtn", "Poser"), function () { U.edit.place = null; U.pickTool(fx[1]); }); else if (fx && fx[2]) click(mk(r, "button", "sbtn", "Régler"), function () { U.goTab(fx[2]); }); }); }); };

  // ================================================================ création d'événement : des étapes en images
  var DEFI = { gen: "game-die", rescue: "money-with-wings", heat: "sun", nye: "party-popper", storm: "cloud-with-lightning-and-rain", city: "cityscape" };
  var wizDefi = false;
  $("mDefi").onclick = function () { A.start(); wizDefi = true; U.wizard(); };
  $("mNew").onclick = function () { A.start(); wizDefi = false; U.wizard(); };
  U.paintWiz = function (w, api) {
    var c = $("wizCard"); c.className = "card wz"; c.textContent = ""; U.WU = []; if (w._t !== w.type) { w._t = w.type; w._n = api.name(w); } if (wizDefi && w.sc === "free") w.pg = "defi"; else if (!w.pg || w.pg === "defi" && !wizDefi) w.pg = wizDefi ? "date" : "type";
    var L = U.WU, free = !wizDefi, sc = D.SCENARIOS.filter(function (x) { return x.k === w.sc; })[0], P = [free ? ["type", "Événement", D.TYPES[w.type].n] : ["defi", "Défi", w.sc === "free" ? "à choisir" : sc.n], ["lieu", "Lieu", w.custom ? "Dessiné par toi" : D.VENUES[w.venue].n], ["date", "Date et public", ""], ["regles", "Règles", ""]], pi = 0; P.forEach(function (p, i) { if (p[0] === w.pg) pi = i; }); if (w.sc !== "free" || free) w._max = Math.max(w._max || 0, pi, free ? 0 : 3); else w._max = 0;
    // le billet : il se remplit au fil des choix et sert à revenir en arrière
    var tk = mk(c, "div", "ticket"), sb = P.map(function (p, i) { var b = mk(tk, "button"); mk(b, "span", null, p[1]); mk(b, "b"); b.disabled = i > w._max; b.setAttribute("aria-current", String(i === pi)); click(b, function () { w.step = 0; w.pg = p[0]; api.draw(); }); return b; });
    L.push(function () { P.forEach(function (p, i) { var t = i > w._max ? "…" : p[2] || (p[0] === "date" ? D.MONTHS[w.month] + ", " + nb(w.cap) + " places" : ({ easy: "Découverte", normal: "Normal", hard: "Expert" })[w.diff]); set(sb[i].lastChild, t); }); });
    var m = mk(c, "div", "wbody"), f = mk(c, "div", "wfoot aff"); m.id = "wizMain";
    function next(k) { w.pg = k; api.draw(); }
    if (w.step === 1) { mk(m, "h1", null, "Dessine ton terrain"); m.classList.add("narrow"); api.editor(m); L.forEach(function (x) { x(); }); return; }
    if (w.pg === "defi") { mk(m, "h1", null, "Quel défi relèves-tu ?"); var g0 = mk(m, "div", "defis"); D.SCENARIOS.forEach(function (s) { if (s.k === "free") return; var b = mk(g0, "button", "defi"); b.innerHTML = '<span class="stk c-violet">' + ic(DEFI[s.k] || "bullseye") + "</span>"; var t = mk(b, "div"); mk(t, "b", null, s.k === "gen" ? s.n.replace(/^Surprise : /, "Surprise : ") : s.n); mk(t, "span", null, s.d); b.setAttribute("aria-pressed", String(w.sc === s.k)); click(b, function () { api.scen(s.k); next("date"); }); }); }
    if (w.pg === "type") { mk(m, "h1", null, "Qu'est-ce que tu organises ?"); var g1 = mk(m, "div", "posters"); Object.keys(D.TYPES).forEach(function (k) { var T = D.TYPES[k], b = mk(g1, "button", "poster p-" + k); b.innerHTML = '<svg viewBox="0 0 400 400" preserveAspectRatio="xMidYMax slice" aria-hidden="true">' + U.affSvg(k) + "</svg>"; mk(b, "b", null, T.n); mk(b, "span", null, T.d); b.setAttribute("aria-pressed", String(w.type === k)); click(b, function () { if (w.type !== k) api.type(k); next("lieu"); }); }); }
    if (w.pg === "lieu") { mk(m, "h1", null, "Où ça se passe ?"); var g2 = mk(m, "div", "lieux"), best = D.TYPES[w.type].venue; Object.keys(D.VENUES).sort(function (a, b) { return (b === best) - (a === best); }).forEach(function (k) { var V = D.VENUES[k], b = mk(g2, "button", "lieu"); var i = mk(b, "span", "pic"); i.style.backgroundImage = "url(" + UIA.lieux[k] + ")"; if (k === best) mk(i, "em", null, "Conseillé"); mk(b, "b", null, V.n); mk(b, "span", null, V.d); mk(b, "u", null, money(V.rent) + " par jour"); b.setAttribute("aria-pressed", String(!w.custom && w.venue === k)); click(b, function () { w.venue = k; w.custom = null; if (V.capMax) w.cap = Math.min(w.cap, V.capMax); next("date"); }); });
      var cb = mk(g2, "button", "lieu"); var ci = mk(cb, "span", "pic draw"); ci.innerHTML = ic("artist-palette"); mk(cb, "b", null, "Dessiner mon terrain"); mk(cb, "span", null, w.custom ? "Terrain de " + w.custom.W * 2 + " × " + w.custom.D * 2 + " m, " + w.custom.obst.length + " obstacle(s)." : "Choisis la taille, la clôture, ajoute des immeubles, de l'eau, des bois."); cb.setAttribute("aria-pressed", String(!!w.custom)); click(cb, function () { if (!w.custom) w.custom = { W: 150, D: 100, fence: true, trees: true, obst: [] }; w.venue = "parc"; w.step = 1; api.draw(); }); }
    if (w.pg === "date") { m.classList.add("narrow"); mk(m, "h1", null, "Quand, et pour combien de monde ?");
      var nf = mk(m, "div", "field"), lb = mk(nf, "label", null, "Nom de l'événement"), inp = mk(nf, "input"); lb.htmlFor = inp.id = "wzName"; inp.type = "text"; inp.maxLength = 40; inp.placeholder = w._n; inp.value = w.name; inp.oninput = function () { w.name = inp.value; };
      mk(m, "h3", null, "Mois"); var C = D.CLIMATE, mo = mk(m, "div", "mois"), fix = sc.month != null; D.MONTHS.forEach(function (n, i) { var b = mk(mo, "button"); b.innerHTML = ic(C.t[i] < 6 ? "snowflake" : C.storm[i] > 0.1 ? "cloud-with-lightning-and-rain" : C.t[i] >= 17 ? "sun" : C.t[i] < 11 ? "cloud-with-rain" : "sun-behind-cloud"); mk(b, "b", null, ["Janv.", "Févr.", "Mars", "Avril", "Mai", "Juin", "Juil.", "Août", "Sept.", "Oct.", "Nov.", "Déc."][i]); mk(b, "span", null, C.t[i] + " °C"); b.setAttribute("aria-pressed", String(w.month === i)); b.disabled = fix && w.month !== i; click(b, function () { w.month = i; api.draw(); }); });
      mk(m, "p", "note", "Environ " + Math.round(C.rain[w.month] * 100) + " % de risque de pluie chaque heure" + (C.storm[w.month] > 0.05 ? ", orages possibles" : "") + ". Il fait nuit à " + hm(C.set[w.month] * 60) + ".");
      var mx = (!w.custom && D.VENUES[w.venue].capMax) || 80000; mk(m, "h3", null, "Public"); var cr = mk(m, "div", "jauge"), rg = mk(cr, "input"), out = mk(cr, "output"); rg.type = "range"; rg.min = 2000; rg.max = Math.floor(mx / 200) * 200; rg.step = mx < 20000 ? 200 : 1000; rg.value = w.cap; rg.setAttribute("aria-label", "Nombre de personnes en même temps"); function sh() { out.innerHTML = "<b>" + nb(w.cap) + "</b> personnes en même temps"; rg.style.setProperty("--v", (w.cap - 2000) / (mx - 2000) * 100 + "%"); } rg.oninput = function () { w.cap = Math.min(mx, +rg.value); sh(); U.after(); }; sh();
      var g = mk(m, "div", "trio"); function row(l, get, setv, show, mn, mxx) { var d = mk(g, "div"); mk(d, "span", null, l); U.stepper(d, get, setv, show, function () { return get() > mn(); }, function () { return get() < mxx(); }, L); }
      row("Jours", function () { return w.days; }, function (d) { w.days = clamp(w.days + d, 1, 4); }, function (v) { return v + (v > 1 ? " jours" : " jour"); }, function () { return 1; }, function () { return 4; });
      row("Ouverture", function () { return w.open; }, function (d) { w.open = clamp(w.open + d, 8, 23); if (w.close - w.open < 4) w.close = w.open + 4; }, function (v) { return v + " h"; }, function () { return 8; }, function () { return 23; });
      row("Fermeture", function () { return w.close; }, function (d) { w.close = clamp(w.close + d, w.open + 4, w.open + 16); }, function (v) { return v % 24 + " h"; }, function () { return w.open + 4; }, function () { return w.open + 16; }); }
    if (w.pg === "regles") { m.classList.add("narrow"); mk(m, "h1", null, "Comment veux-tu jouer ?");
      mk(m, "h3", null, "Difficulté"); U.seg(m, [["easy", "Découverte", "l'équipe gère presque tout"], ["normal", "Normal", "l'équipe a besoin de toi"], ["hard", "Expert", "tout repose sur toi"]], function () { return w.diff; }, function (v) { w.diff = v; }, L);
      mk(m, "h3", null, "Durée d'une journée de jeu"); U.seg(m, [[15, "15 min"], [30, "30 min"], [45, "45 min"], [60, "1 heure"]], function () { return w.realMin; }, function (v) { w.realMin = v; }, L); (U.wizExtra || []).forEach(function (x) { x(m, w, L); }); }
    var bk = click(mk(f, "button", "go ghost", pi ? "Retour" : "Accueil"), function () { if (!pi) { U.showMenu(); return; } if (!free && pi === 1) w.sc = "free"; next(P[pi - 1][0]); }); bk.className = "go ghost";
    if (w.pg !== "defi" || w.sc !== "free") { var last = pi === 3, nx = mk(f, "button", "go", last ? "Construire le site" : "Continuer"); if (last && !w.custom && D.VENUES[w.venue].stad) nx.textContent = "Préparer le concert"; click(nx, function () { if (last) { if (!w.name.trim()) w.name = w._n; api.create(); } else next(P[pi + 1][0]); }); }
    L.forEach(function (x) { x(); });
  };
  var as0 = U.affSimple; U.affSimple = function () { $("wizCard").className = "card duo"; return as0.apply(U, arguments); };

  // ================================================================ direct
  var LG = [["Public", "busts-in-silhouette", "blue", ["publics", "causes", "persos", "presse", "accueil", "loges"]], ["Entrées", "admission-tickets", "gold", ["entrees", "flux", "transport", "parking", "circulation"]], ["Concerts", "microphone", "pink", ["concert", "scenes", "ecrans", "tech", "batiment", "sol"]], ["Bars", "beer-mug", "violet", ["bars", "food", "services", "logistique"]], ["Équipe", "construction-worker-medium-light", "green", ["equipe", "moral", "radio", "cameras"]], ["Sécurité", "police-car-light", "red", ["urgences", "securite", "police", "evac"]], ["Argent", "money-bag", "teal", ["synthese", "finances"]], ["Chaos", "comet", "orange", ["catas"]]];
  var rest = [], known = {}; LG.forEach(function (g) { g[3].forEach(function (k) { known[k] = 1; }); }); U.GROUPS.forEach(function (g) { g[1].forEach(function (k) { if (!known[k]) rest.push(k); }); }); LG[0][3] = LG[0][3].concat(rest);
  U.GROUPS = LG.map(function (g) { return [g[0], g[3]]; }); U.TABN.bars = "Bars"; U.TABN.accueil = "Accueil"; U.TABN.food = "Restauration"; U.TABN.circulation = "Circulation"; U.TABN.flux = "Barrières"; U.TABN.synthese = "Vue d'ensemble"; U.TABN.causes = "Ce qui joue sur l'ambiance"; U.TABN.persos = "Personnages"; U.TABN.catas = "Catastrophes";
  function ok(k, S) { return !(k === "loges" && !S.st || k === "batiment" && !S.bld || k === "concert" && S.ev.match) && U.LIVE[k]; }
  var TK = {}; (U.TASKS || []).forEach(function (t) { TK[t[0]] = t[2]; });
  function stat(k, S) { if (!TK[k] || !ok(k, S)) return ["", ""]; try { return TK[k](S); } catch (e) { return ["", ""]; } }
  var live = null;
  U.paintDock = function () {
    var S = Sim.get(), t = $("team"); if (!S) return; adopt();
    if (!live || live.S !== S) { live = { S: S, b: [] }; t.textContent = ""; LG.forEach(function (g, i) { var b = dk(t, g[1], g[0], g[2], i + 1); click(b, function () { if (U.sheetOpen && g[3].indexOf(U.sheetTab) >= 0) U.closeSheet(); else { var a = g[3].filter(function (k) { return ok(k, S); }), w = a.filter(function (k) { return stat(k, S)[1] === "bad"; })[0] || a.filter(function (k) { return stat(k, S)[1] === "warn"; })[0]; U.openSheet(w || a[0]); $("shBody").scrollTop = 0; } }); live.b.push(b); }); setTimeout(U.layoutCam, 0); }
    LG.forEach(function (g, i) { var n = 0, w = 0, u = 0, tip = []; g[3].forEach(function (k) { var r = stat(k, S); if (r[1] === "bad") n++; if (r[1] === "warn") w++; if (r[1]) tip.push(U.TABN[k] + " : " + r[0]); if (r[2]) u = r[2]; }); badge(live.b[i], u || (n || w ? "!" : 0), n || u ? "" : "warn"); live.b[i].title = g[0] + " (touche " + (i + 1) + ")" + (tip.length ? "\n" + tip.join("\n") : ""); live.b[i].setAttribute("aria-pressed", String(U.sheetOpen && g[3].indexOf(U.sheetTab) >= 0)); });
    paintAlerts(S); paintPlaintes(S);
  };
  U.sheetNav = function (tabs, S, redraw) {
    var g = LG.filter(function (x) { return x[3].indexOf(U.sheetTab) >= 0; })[0] || LG[6]; tabs.textContent = ""; tabs.className = "subs"; $("sheet").className = "side c-" + g[2]; $("sheet").querySelector(".sh-head .stk").innerHTML = ic(g[1]);
    var l = g[3].filter(function (k) { return ok(k, S); }); tabs.hidden = l.length < 2; l.forEach(function (k) { var b = mk(tabs, "button", null, U.TABN[k]), dot = mk(b, "i"); b.setAttribute("role", "tab"); b.setAttribute("aria-selected", String(U.sheetTab === k)); U.SU.push(function () { var r = stat(k, S)[1]; dot.className = r; dot.hidden = !r; }); click(b, function () { U.sheetTab = k; redraw(); $("shBody").scrollTop = 0; }); });
  };
  U.ctxPic = function (box, k) { thumb(box, k); };
  // une alerte par incident : on voit ce que c'est, le temps qui reste, et on envoie quelqu'un d'un clic
  var INCI = { med: "adhesive-bandage", fight: "boxing-glove", intrus: "running-shoe", fire: "fire", colis: "luggage", power: "high-voltage", lost: "child", theft: "purse", harass: "raised-hand", insp: "clipboard", heras: "construction" }, AL = {};
  function paintAlerts(S) {
    var l = S.phase === "live" ? S.inc.filter(function (i) { return i.det <= S.t; }).sort(function (a, b) { return (a.job != null) - (b.job != null) || a.until - b.until; }) : [], seen = {}, max;
    // autant d'alertes que la colonne peut en montrer en entier
    var used = 0; Array.prototype.forEach.call(gauche.children, function (c) { if (c !== alerts && c.id !== "radio" && c.offsetHeight) used += c.offsetHeight + 10; }); max = clamp(Math.floor((window.innerHeight - 84 - 140 - 40 - used) / 74), 1, 4);
    l.slice(0, max).forEach(function (i) { seen[i.id] = 1; var a = AL[i.id]; if (!a) { a = AL[i.id] = mk(null, "div", "alerte"); a.innerHTML = '<button type="button" class="av"><span class="stk c-red">' + ic(INCI[i.type] || "warning") + '</span><span class="at"><b></b><small></small></span></button><button type="button" class="sbtn send"></button><u><i></i></u>'; a.querySelector("b").textContent = Sim.INC_N[i.type]; a._0 = Math.max(1, i.until - S.t); click(a.children[0], function () { W.focus(i.x, i.z, 34, 0.65); U.sel = { type: "inc", id: i.id }; U.refresh(true); }); click(a.children[1], function () { if (i.type === "power") { if (i.gen) Sim.order("gen", i.gen); } else Sim.order(i.type, i.id); U.refresh(true); }); }
      var busy = i.job != null || i.picked || i.big || i.secured, can = i.type !== "insp" && !(i.type === "power" && !i.gen); set(a.querySelector("small"), U.incState(i)); a.classList.toggle("ok", !!busy); a.children[1].hidden = busy || !can; set(a.children[1], i.type === "power" ? "Réparer" : "Envoyer"); a.children[2].hidden = busy || i.type === "power"; a.children[2].firstChild.style.width = clamp((i.until - S.t) / a._0 * 100, 0, 100) + "%"; if (a.parentNode !== alerts) alerts.insertBefore(a, alerts.lastChild); });
    Object.keys(AL).forEach(function (k) { if (!seen[k]) { AL[k].remove(); delete AL[k]; } });
    var mo = alerts._m || (alerts._m = click(mk(alerts, "button", "txt"), function () { U.openSheet("urgences"); })); mo.hidden = l.length <= max; set(mo, "Voir les " + l.length + " alertes");
  }
  // ce dont le public se plaint, avec un accès direct au bon panneau
  var FT = { bar: ["bars", "beer-mug", "Bars trop lents"], food: ["food", "hamburger", "On a faim"], entry: ["entrees", "hourglass-not-done", "Trop d'attente"], access: ["transport", "oncoming-bus", "Dur de venir"], price: ["bars", "coin", "C'est cher"], safety: ["securite", "shield", "Pas rassurés"], music: ["concert", "headphone", "Musique moyenne"], comfort: ["services", "restroom", "Pas confortable"], clean: ["logistique", "wastebasket", "C'est sale"] };
  function paintPlaintes(S) { var l = S.pop.inside > 200 && !S.evac ? Object.keys(FT).filter(function (k) { return S.fac[k] != null && S.fac[k] < 55; }).sort(function (a, b) { return S.fac[a] - S.fac[b]; }).slice(0, 2) : [], key = l.join(); if (plain._k === key) return; plain._k = key; plain.textContent = ""; l.forEach(function (k) { var f = FT[k], b = mk(plain, "button", "bulle"); b.innerHTML = ic(f[1]) + "<span></span>"; b.lastChild.textContent = "« " + f[2] + " »"; b.title = Sim.FAC_N[k] + " : " + Math.round(S.fac[k]) + " sur 100"; click(b, function () { U.openSheet(S.ev.match && f[0] === "concert" ? "scenes" : f[0]); }); }); }
  var face = "", IST = { sStar: "star", sPub: "busts-in-silhouette", sRes: "coin" }; Object.keys(IST).forEach(function (k) { $(k).firstChild.innerHTML = ic(IST[k]); });
  U.hudExtra = function (S) {
    var ev = U.ev, s = S.sat, f = s >= 80 ? "smiling-face-with-sunglasses" : s >= 60 ? "slightly-smiling-face" : s >= 45 ? "neutral-face" : "angry-face"; if (f !== face) { face = f; $("sSat").firstChild.innerHTML = ic(f); }
    var w = S.wx_now || Sim.weatherAt(S, S.t), wi = w.storm ? "cloud-with-lightning-and-rain" : w.snow ? "snowflake" : w.rain > 0.12 ? "cloud-with-rain" : Sim.daylight(ev, S.t) > 0.5 ? "sun" : "crescent-moon"; if ($("sWx")._i !== wi) { $("sWx")._i = wi; $("sWx").firstChild.innerHTML = ic(wi); }
    var l = Sim.currentSets(), t, d, i = "microphone", nx; if (S.evac) { t = "Tout est arrêté"; d = U.evacPhase(S.evac); i = "warning"; } else if (ev.match) { t = Sim.scoreTxt(S); d = l.length ? Sim.artist(ev, l[0].art).n : S.mt && S.mt.end ? "Terminé" : S.sets.s0d0 && S.sets.s0d0.st === "done" ? "Mi-temps" : "Coup d'envoi à " + hm(ev.lineup[0].start + S.sets.s0d0.delay); i = "soccer-ball"; } else if (l.length) { t = l.map(function (x) { return Sim.artist(ev, x.art).n; }).slice(0, 2).join(" et "); d = S.stormStop ? "Scènes arrêtées, orage" : "En concert" + (l.length > 2 ? ", et " + (l.length - 2) + " autre" + (l.length > 3 ? "s" : "") : ""); } else { nx = ev.lineup.filter(function (x) { return x.day === S.day && S.sets[x.id] && S.sets[x.id].st === "wait"; }).sort(function (a, b) { return a.start - b.start; })[0]; t = nx ? Sim.artist(ev, nx.art).n : ev.name; d = nx ? "Prochain concert à " + hm(nx.start + S.sets[nx.id].delay) : "Plus de concert prévu"; }
    set($("oaT"), t); set($("oaS"), d); if ($("oaI")._i !== i) { $("oaI")._i = i; $("oaI").innerHTML = ic(i); } $("onair").classList.toggle("on", !!l.length && !S.evac);
  };
  click($("onair"), function () { var S = Sim.get(), l = S ? Sim.currentSets() : [], b = l[0] && Sim.find(U.ev, l[0].stage); if (b) W.focus(b.x, b.z, 60, 0.5); }); $("onair").title = "Voir la scène";
  $("sndBtn").innerHTML = line('<path d="M4 9v6h4l5 4V5L8 9z"/><path class="w" d="M16.5 8.5a5 5 0 0 1 0 7M19 6a9 9 0 0 1 0 12"/><path class="m" d="M17 9.5l5 5M22 9.5l-5 5"/>'); $("menuBtn").innerHTML = line('<path d="M4 7h16M4 12h16M4 17h16"/>');
  Array.prototype.forEach.call($("camctl").children, function (b) { b.title = b.getAttribute("aria-label"); });
  var cam = mk($("camctl"), "button"); cam.innerHTML = line('<rect x="3" y="7" width="12" height="10" rx="2"/><path d="M15 11l6-3v8l-6-3"/>'); cam.id = "camV"; cam.title = "Caméras"; cam.setAttribute("aria-label", "Caméras"); click(cam, function () { U.openSheet("cameras"); });

  // ================================================================ place laissée à la 3D
  U.camLayout = function () {
    var side = { prep: "prep", dir: "dir", hq: "hq", live: "sheet" }[U.mode], s = side && $(side), r = s && !s.hidden && s.offsetWidth ? s.offsetWidth + 16 : 0; document.documentElement.style.setProperty("--side", r + "px"); document.body.classList.toggle("sideOn", r > 0);
    $("camctl").style.right = $("camctl").style.top = $("camctl").style.bottom = ""; document.documentElement.style.setProperty("--ph", (U.mode === "prep" && !tray.hidden ? 300 : 120) + "px");
    if (U.mode === "prep") W.setInsets(64, tray.hidden ? 110 : 285, r); else if (U.mode === "dir" || U.mode === "live") W.setInsets(64, 110, r); else W.setInsets(0, 0, 0);
  };

  // le bouton de confirmation n'est rouge que si l'action abîme quelque chose
  var cf0 = U.confirm; U.confirm = function (t, p, yes) { var r = cf0.apply(U, arguments); $("cfYes").className = /quitter|recommencer|effacer|supprimer|quand même|évacu|annuler|arrêter|rompre|vendre|licencier/i.test(yes || "") ? "yes2" : "yes2 ok2"; return r; };

  // ================================================================ accueil
  Array.prototype.forEach.call(document.querySelectorAll(".mb"), function (b) { var s = mk(null, "span", "stk"); s.innerHTML = ic(b.dataset.ic); b.insertBefore(s, b.firstChild); });
  [["circus-tent", "Choisis", "un événement, un lieu, une date et une jauge."], ["hammer-and-wrench", "Construis", "avec la barre du bas : une miniature, un clic sur le terrain, c'est posé. R fait pivoter, Suppr enlève."], ["microphone", "Prépare", "les artistes, les billets, les bars et l'équipe avec les gros boutons. « Tout préparer » s'en charge si tu es pressé."], ["busts-in-silhouette", "Ouvre", "et tiens la soirée : les alertes arrivent à gauche, un point rouge montre le bouton qui a besoin de toi."], ["video-camera", "Regarde", "ton festival : glisse pour te déplacer, clic droit pour tourner, molette pour zoomer, Espace pour la pause."]].forEach(function (x) { var l = mk($("howL"), "li"); l.innerHTML = '<span class="stk c-orange">' + ic(x[0]) + "</span><p><b></b> <span></span></p>"; l.querySelector("b").textContent = x[1]; l.querySelector("p span").textContent = x[2]; });
  click($("mHow"), function () { $("how").hidden = false; }); click($("howX"), function () { $("how").hidden = true; });
  click($("mFull"), function () { if (document.fullscreenElement) document.exitFullscreen(); else document.documentElement.requestFullscreen().catch(function () { U.toast("Appuie sur F11 pour le plein écran"); }); });

  // ================================================================ clavier : 1 à 8 ouvrent le dock, Échap ferme
  document.addEventListener("keydown", function (e) {
    if (/INPUT|TEXTAREA|SELECT/.test((e.target || {}).tagName || "") || e.ctrlKey || e.metaKey || e.altKey) return; if (["decision", "confirm", "dayend", "how"].some(function (i) { return !$(i).hidden; })) { if (e.key === "Escape") $("how").hidden = true; return; }
    var n = /^(?:Digit|Numpad)([1-8])$/.exec(e.code || ""), d = { prep: "pTabs", live: "team", hq: "hqTabs", dir: "dTabs" }[U.mode]; if (n && d) { var b = $(d).children[+n[1] - 1]; if (b) b.click(); return; }
    if (e.key === "Escape") { if (U.mode === "live" && U.sheetOpen) U.closeSheet(); else if ((U.mode === "hq" || U.mode === "dir") && !U.sideShut) { U.sideShut = true; navState(); } else if (U.mode === "prep") { U.siteOpt = null; if (U.prepTab !== "site") U.goTab("site"); else U.drawPrep(); } }
  });
})();
