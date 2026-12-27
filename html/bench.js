// The gun workbench: a window over the shop. Everything it shows comes from the server, and so does every change.
const benchBox = document.getElementById('bench')
const PLACES = ['sight', 'muzzle', 'magazine', 'grip', 'light', 'barrel']
const PAINT = ['#2b2f36', '#4f7a4a', '#d4a63a', '#e58ab5', '#8a7f5c', '#2f4a7d', '#e07b2c', '#c9ced6'] // the look of the game's colours 0 to 7
let bench = null, gun = null, benchBusy = false // gun: the slot of the chosen weapon

const dollars = n => n > 0 ? '$' + num(n) : t('bench_free')

async function askBench(body = {}) {
  if (benchBusy) return
  benchBusy = true
  if (bench) drawBench()
  const res = await post('bench', body).catch(() => null)
  benchBusy = false
  if (app.hidden) return
  if (res?.data) { data = res.data; openedAt = Date.now(); render() }
  if (res?.bench) {
    bench = res.bench
    const list = guns()
    if (!list.some(w => w.slot === gun)) gun = (list.find(w => w.slot === data.weapon) || list[0])?.slot ?? null
  } else if (!body.action || res?.data) return closeBench()
  if (bench) drawBench()
}
// Empty Lua tables arrive as objects.
const rowsOf = v => Array.isArray(v) ? v : Object.values(v || {})
const guns = () => rowsOf(bench?.weapons)
function closeBench() {
  if (!bench) return
  bench = null
  benchBox.hidden = true
  benchBox.replaceChildren()
}

function partRow(w, p) {
  const send = extra => askBench({ slot: w.slot, part: p.name, ...extra })
  const off = { disabled: benchBusy }
  const button = p.on ? el('button', { ...off, textContent: t('bench_remove'), onclick: () => send({ action: 'remove' }) })
    : p.have > 0 ? el('button', { ...off, className: 'primary', textContent: t('bench_fit'), onclick: () => send({ action: 'fit' }) })
    : p.price != null ? el('button', { ...off, className: 'primary', textContent: `${t('bench_buy_fit')} · ${dollars(p.price)}`, onclick: () => send({ action: 'fit', buy: true, price: p.price }) })
    : el('span', { className: 'none', textContent: t('bench_not_here') })
  const about = [p.on ? '✓ ' + t('bench_on') : p.have > 0 ? t('bench_have', p.have) : '', p.clip ? t('bench_rounds', p.clip) : ''].filter(Boolean).join(' · ')
  return el('div', { className: 'part' + (p.on ? ' on' : '') }, el('div', { className: 'art' }, picture({ name: p.name })),
    el('div', { className: 'what' }, el('b', { textContent: items[p.name]?.label || p.name }), about && el('small', { textContent: about })), button)
}

function gunView(w) {
  const parts = rowsOf(w.parts)
  const places = [...PLACES, ...new Set(parts.map(p => p.place).filter(p => !PLACES.includes(p)))]
  const out = []
  for (const place of places) {
    const here = parts.filter(p => p.place === place)
    if (here.length) out.push(el('h4', { textContent: t(PLACES.includes(place) ? 'place_' + place : 'place_other') }), ...here.map(p => partRow(w, p)))
  }
  if (!parts.length) out.push(el('p', { className: 'none', textContent: t('bench_no_parts') }))
  const tints = rowsOf(bench.tints)
  if (w.colours && tints.length) {
    out.push(el('h4', { textContent: t('bench_colour') }), el('div', { className: 'tints' }, ...tints.map(c => {
      const on = w.tint === c.id
      return el('button', { className: on ? 'on' : '', disabled: benchBusy || on, 'aria-pressed': String(on), onclick: () => askBench({ action: 'tint', slot: w.slot, tint: c.id, price: c.price }) },
        el('i', { style: `background:${PAINT[c.id] || '#888'}` }), el('span', {}, el('b', { textContent: t('tint_' + c.id) }), el('small', { textContent: on ? '✓ ' + t('bench_now') : dollars(c.price) })))
    })))
  }
  return out
}

function drawBench() {
  const list = guns(), w = list.find(x => x.slot === gun)
  const scroll = benchBox.querySelector('.work')?.scrollTop || 0
  benchBox.replaceChildren(el('div', { className: 'box', role: 'dialog', 'aria-modal': 'true', 'aria-label': t('bench') },
    el('div', { className: 'head' }, svgIcon('craft', 18), el('h3', { textContent: t('bench') }), status && el('span', { className: 'kg', textContent: `${t('cash')}: $${num(status.cash)} · ${t('bank')}: $${num(status.bank)}` }),
      iconButton('close', t('close'), closeBench)),
    list.length ? el('div', { className: 'cols' },
      el('div', { className: 'guns' }, ...list.map(x => el('button', { className: x.slot === gun ? 'on' : '', 'aria-pressed': String(x.slot === gun), onclick: () => { gun = x.slot; drawBench(); benchBox.querySelector('.work').scrollTop = 0 } },
        el('div', { className: 'art' }, picture({ name: x.name })),
        el('span', {}, el('b', { textContent: x.label || items[x.name]?.label || x.name }), el('small', { textContent: x.filed ? t('serial_filed') : x.serial || '' }),
          x.clip ? el('small', { textContent: `${t('ammo')}: ${x.ammo || 0} / ${x.clip}` }) : null)))),
      el('div', { className: 'work' }, ...(w ? gunView(w) : []))) : el('p', { className: 'none', textContent: t('bench_no_guns') })))
  benchBox.hidden = false
  const work = benchBox.querySelector('.work')
  if (work) work.scrollTop = scroll
}
benchBox.addEventListener('mousedown', e => { if (e.target === benchBox) closeBench() })
function openBench() { closeBuy(); tip.hidden = true; gun = null; askBench() }
