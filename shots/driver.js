// ストア用の写真。シミュレーター版だけに入る。window.__mgShot に場面の名前が入っている。
(async () => {
  Storage.prototype.setItem = () => { };
  const wait = ms => new Promise(r => setTimeout(r, ms)), until = async f => { while (!f()) await wait(200); }, $ = s => document.querySelector(s), S = window.__mgShot, W = innerWidth, H = innerHeight, PH = document.body.classList.contains('ph');
  try {
  await until(() => window.__ready); $('#start').click(); await until(() => window.__rest && __g.manReady()); await wait(1500);
  const g = __g, G = g.G; g.manual(true); G.time = 12; G.lv = 8; G.total = 330000; G.money = 184600; G.day = 27; G.step = 7; G.catmet = 1; G.catfood = 24; G.days = [{ d: 27, y: 14800, n: 21 }]; G.p = 0;
    window.put = (id, x, z, ry = 0, y) => { const P = g.PARTS.find(p => p.id === id); if (!P) { console.log(id); throw Error(id); } const q = { id, k: 'p', p: [x, y ?? (P.look ? g.height(x, z) : 0), z], ry }; if (P.vendor) { const L = (P.vk && P.vk !== 'book' ? g.GOODS : g.ITEMS).filter(o => !P.vk || P.vk === 'book' || o.vk === P.vk); q.slots = Array.from({ length: P.slots }, (_, k) => { const o = L[(k * 7) % L.length]; return { id: o.id, n: 5, price: o.price || 800 }; }); q.cash = 1200; } G.pieces.push(q); g.addPiece(q); return q; };
    put('v_veg', -9.4, .2, .25); put('drinks', -7.4, -.5, .1); put('v_noodle', -5.6, -.7); put('v_gyoza', 5.4, -.9, -.1); put('v_cloth', 7.4, -1.6, -.2); put('barrel', 4.3, -.3); put('cat_bench', -3.6, -.9 + 1.1, .05); put('cat_pipe', -11.6, -1.8, .5); put('cat_house', 2.6, .2, -.25); put('cat_kota', 1.0, 1.6, .3); put('cat_dish', -.4, 2.3); g.refresh(); document.querySelector('#toast').hidden = true; g.drops.forEach(d => { d.o.visible = false; }); g.drops.length = 0;
    ['mike', 'chatora', 'kuro', 'hachiware', 'shiro', 'sabi'].forEach((c, i) => { const k = g.cats.stray(-2 + i * .9, 2 + (i % 2) * .5, c); Object.assign(k.d, { home: 1, name: ['みけ', 'とら', 'すみ', 'ハチ', 'しろ', 'さび'][i], since: 9 + i, love: 9 }); }); for (let i = 0; i < 1500; i++) g.cats.update(.05);
    window.view = (x, z, tx, ty, tz, n = 6) => { g.pl.x = x; g.pl.z = z; g.pl.y = Math.max(0, g.height(x, z)); g.look(Math.atan2(x - tx, z - tz), Math.atan2(ty - g.pl.y - 1.62, Math.hypot(tx - x, tz - z))); g.step(n); }; 
  const hud = v => { $('#hud').style.visibility = v ? '' : 'hidden'; }, tapAt = (x, y) => { const c = __g.renderer.domElement; for (const t of ['pointerdown', 'pointerup']) c.dispatchEvent(new PointerEvent(t, { clientX: x, clientY: y, pointerId: 7, pointerType: 'touch', isPrimary: true, bubbles: true })); };
  const lk = (k, y) => { for (let i = 0; i < 3; i++) { const o = g.cam.position; g.look(Math.atan2(o.x - k.x, o.z - k.z), Math.atan2(y - o.y, Math.hypot(o.x - k.x, o.z - k.z))); g.step(8); } };
  await ({
    async hero() { G.time = 18.2; view(-.6, PH ? 4.9 : 6.4, -.9, 1.5, -2); hud(0); },
    async vend() { G.time = 16; view(-4.6, 3.4, -5.6, 1.2, -.7); g.openVendor(G.pieces.find(q => q.id === 'v_noodle')); await wait(2500); },
    async build() { G.time = 11; $('[data-m=build]').click(); g.step(30); $('#tray [data-c=vend]')?.click(); await wait(600); g.step(4); tapAt(W * .62, H * .3); g.step(4); },
    async cats() { G.time = 15.2; view(.4, 5.2, 1.1, .5, 1.2); },
    async guest() { G.time = 20.5; g.pl.x = 9; g.pl.z = 6; g.spawn(); let n; for (let i = 0; i < 6000; i++) { G.time = 20.5; g.sim(1); n = g.npcs.find(n => n.st === 'choose' && /v_noodle|drinks/.test(n.q.id)); if (n) break; if (!g.npcs.length) g.spawn(); } const a = n.q.ry; view(n.x + Math.sin(a) * 1.9 + Math.cos(a) * 1.7, n.z + Math.cos(a) * 1.9 - Math.sin(a) * 1.7, n.x - Math.sin(a) * .4, 1.25, n.z - Math.cos(a) * .4, 1); },
    async shop() { g.closePanel(); g.enterShop('new'); for (let i = 0; i < 8; i++) { g.step(5); await wait(300); } tapAt(W * .4, H * .3); g.step(6); await wait(800); g.step(3); },
    async tree() { put('lk_ni', 12.4, -4.6, Math.atan2(-12.4, 2.6)); put('lk_pipe', -13, -4.4, .9); g.refresh(); G.time = 16.2; view(6.2, 6.6, 11, 4.4, -4.6); }
  })[S](); console.log('shadow ' + JSON.stringify(window.__shadow)); window.webkit?.messageHandlers.mg.postMessage({ op: 'log', text: 'shadow ' + JSON.stringify(window.__shadow) + ' rs ' + g.renderer.getPixelRatio() }).catch(() => { }); $('#toast').hidden = true; $('#arrow').style.opacity = 0; g.step(1); await wait(1500); document.title = 'ok';
  } catch (e) { document.title = 'ng ' + e.message; }
  requestAnimationFrame(() => requestAnimationFrame(() => { window.SHOTOK = 1; }));
})();
