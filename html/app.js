const app = document.getElementById('app')
const tip = document.getElementById('tip')
const menu = document.getElementById('menu')
const hotbar = document.getElementById('hotbar')
const feed = document.getElementById('feed')
const progress = document.getElementById('progress')
const shopBox = document.getElementById('buy')
let data, items = {}, locale = {}, meta = {}, imagePath = 'images/', hotbarSlots = 5
let status = null, selected = null, drag = null, dragged = false, ghost = null, amount = '', search = '', openedAt = 0, hotbarTimer = null
let options = null // the open settings popover
let buying = null // the shop slot the quantity window is open for
let stale = false // an update arrived during a drag and still needs drawing

const t = (k, ...a) => { let s = locale[k] || k; a.forEach(v => { s = s.replace(/%[sd]/, v) }); return s }
const post = (name, body = {}) => fetch(`https://${GetParentResourceName()}/${name}`, {
  method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(body)
}).then(r => r.json())
const act = (name, body) => post(name, body).then(r => { if (r.data) { data = r.data; openedAt = Date.now(); if (!app.hidden) render() } })

// Look settings live in this player's game only. Storage can be unavailable, so it is never relied on.
const prefs = { accent: 'teal', size: 'medium', docked: 'off', rarity: 'on' }
try { Object.assign(prefs, JSON.parse(localStorage.getItem('rsg_inventory') || '{}')) } catch {}
function applyPrefs() { for (const [k, v] of Object.entries(prefs)) document.body.dataset[k] = v }
function setPref(key, value) {
  prefs[key] = value
  try { localStorage.setItem('rsg_inventory', JSON.stringify(prefs)) } catch {}
  applyPrefs()
}
applyPrefs()

function el(tag, props = {}, ...kids) {
  const node = document.createElement(tag)
  for (const [k, v] of Object.entries(props)) {
    if (v === undefined || v === null) continue
    if (k.includes('-')) node.setAttribute(k, v)
    else node[k] = v
  }
  node.append(...kids.filter(k => k !== null && k !== undefined && k !== false && k !== ''))
  return node
}
const iconButton = (name, label, onclick, extra = '') => el('button', { className: 'icon ' + extra, title: label, 'aria-label': label, onclick }, svgIcon(name, 17))

const def = item => items[item.name] || { label: item.name, weight: 0, stack: 1 }
const label = item => item.metadata?.label || def(item).label
const now = () => (data?.now || 0) + (Date.now() - openedAt) / 1000
const otherType = () => data?.otherType
const isStore = () => otherType() === 'shop' || otherType() === 'crafting'
const num = n => Number(n || 0).toLocaleString()
const kg = grams => (grams / 1000).toFixed(grams < 1000 ? 2 : 1)

const RARITY = ['common', 'uncommon', 'rare', 'epic', 'legendary']
const rarityOf = item => Math.max(0, RARITY.indexOf(item.metadata?.rarity || def(item).rarity || 'common'))

// Picture for items without an image file, chosen from what the item is.
function categoryOf(name) {
  const d = items[name] || {}
  if (d.category) return d.category
  if (d.weapon) return 'weapon'
  if (name.startsWith('ammo')) return 'ammo'
  if (name.startsWith('at_')) return 'attachment'
  if (d.container) return 'container'
  return 'misc'
}
const noImage = new Set()
function picture(item) {
  const file = item.metadata?.image || def(item).image || item.name + '.webp'
  if (noImage.has(file)) return svgIcon(categoryOf(item.name), 48)
  const img = el('img', { src: /^https?:/.test(file) ? file : imagePath + file, alt: '', draggable: false })
  img.onerror = () => { noImage.add(file); img.replaceWith(svgIcon(categoryOf(item.name), 48)) }
  return img
}

function durability(item) {
  const m = item.metadata, d = def(item)
  if (!m) return null
  if (d.degrade && m.expires) return Math.max(0, Math.min(100, (m.expires - now()) / (d.degrade * 60) * 100))
  return typeof m.durability === 'number' ? m.durability : null
}
const unitWeight = item => typeof item.metadata?.weight === 'number' ? item.metadata.weight : def(item).weight || 0

// Empty Lua tables arrive as arrays, so read slots defensively.
const at = (c, slot) => Array.isArray(c.items) ? c.items[slot - 1] : c.items[String(slot)]
const typed = () => parseInt(amount, 10) || 0
const count = (item, shift) => shift ? Math.max(1, Math.ceil(item.count / 2)) : Math.min(item.count, Math.max(1, typed() || item.count))
const same = (a, b) => JSON.stringify(a || {}) === JSON.stringify(b || {})
const owned = name => Object.values(data.player.items).reduce((n, i) => n + (i && i.name === name ? i.count : 0), 0)

// A matching stack with space, otherwise the first empty slot.
function freeSlot(c, item) {
  let empty = null
  const stack = items[item.name]?.stack || 1
  for (let slot = 1; slot <= c.slots; slot++) {
    const it = at(c, slot)
    if (it?.name === item.name && stack > 1 && it.count < stack && same(it.metadata, item.metadata)) return slot
    if (!it) empty ??= slot
  }
  return empty
}

const price = (item, n = 1) => item.currency === 'cash' || item.currency === 'bank' ? `$${num(item.price * n)}` : `${num(item.price * n)} ${items[item.currency]?.label || item.currency}`

// Label and value pairs that describe an item. Used by the tooltip and the details panel.
function facts(side, item) {
  const rows = [], m = item.metadata || {}
  const row = (k, v, miss) => rows.push({ k, v, miss })
  if (side === 'other' && otherType() === 'shop') {
    row(t('price'), price(item))
    if (!item.unlimited) row(t('stock'), num(item.count))
  } else if (side === 'other' && otherType() === 'crafting') {
    const times = Math.max(1, typed() || 1)
    row(t('makes'), num(item.count * times))
    if (item.time) row(t('time'), `${(item.time * times / 1000).toFixed(1)} s`)
    Object.entries(item.ingredients || {}).forEach(([n, c]) => {
      const need = c * times, have = owned(n)
      row(items[n]?.label || n, `${have >= need ? '✓' : '✕'} ${num(have)} / ${num(need)}`, have < need)
    })
  } else {
    row(t('weight'), `${kg(unitWeight(item) * item.count)} kg`)
    const dur = durability(item)
    if (dur !== null) row(t('durability'), `${Math.floor(dur)}%`, dur < 25)
    if (m.ammo !== undefined) row(t('ammo'), m.ammo)
    if (m.serial) row(t('serial'), m.filed ? t('serial_filed') : m.serial)
    if (m.tint) row(t('bench_colour'), t('tint_' + m.tint))
    if (Array.isArray(m.components)) m.components.forEach(c => row(t('attachment'), items[c]?.label || c))
    Object.entries(meta).forEach(([k, l]) => { if (m[k] !== undefined && typeof m[k] !== 'object') row(l, String(m[k])) })
  }
  return rows
}
const rarityTag = item => { const r = rarityOf(item); return r > 0 && el('span', { className: `rarity r${r}`, textContent: '◆'.repeat(r) + ' ' + t('rarity_' + RARITY[r]) }) }
const factRows = rows => rows.map(r => el('div', { className: r.miss ? 'miss' : '' }, el('span', { textContent: r.k }), el('span', { textContent: r.v })))

function showTip(e, side, item) {
  const text = item.metadata?.description || def(item).description
  tip.replaceChildren(...[el('h3', { textContent: label(item) }), rarityTag(item), text && el('p', { textContent: text }), ...factRows(facts(side, item))].filter(Boolean))
  tip.hidden = false
  moveTip(e)
}
function moveTip(e) {
  tip.style.left = Math.min(e.clientX + 14, innerWidth - tip.offsetWidth - 8) + 'px'
  tip.style.top = Math.min(e.clientY + 14, innerHeight - tip.offsetHeight - 8) + 'px'
}

function buy(slot, item, to, n) {
  const target = to ?? freeSlot(data.player, item) ?? 1 // full pockets: the server says so
  act('move', { from: 'other', a: slot, to: 'player', b: target, count: n || Math.max(1, typed() || 1) })
}
// How many of a shop item the player can buy now: stock, money, weight and free slots. Only a help for the page, the server checks again.
function mostOf(item) {
  const c = data.player, stack = items[item.name]?.stack || 1, each = unitWeight(item)
  const carried = Object.values(c.items).reduce((n, i) => n + (i ? unitWeight(i) * i.count : 0), 0)
  let fits = 0
  for (let slot = 1; slot <= c.slots; slot++) {
    const it = at(c, slot)
    if (!it) fits += stack
    else if (it.name === item.name && stack > 1 && same(it.metadata, item.metadata)) fits += Math.max(0, stack - it.count)
  }
  const money = item.currency === 'cash' || item.currency === 'bank' ? status?.[item.currency] ?? Infinity : owned(item.currency)
  return Math.max(0, Math.min(fits, item.unlimited ? Infinity : item.count,
    each > 0 ? Math.floor((c.maxWeight - carried) / each) : Infinity, item.price > 0 ? Math.floor(money / item.price) : Infinity))
}

// Minus, a number box, plus and quick amounts. onChange(n) runs on every change, onEnter on the Enter key in the box.
function amountPicker(item, start, onChange, onEnter) {
  const input = el('input', { type: 'text', inputMode: 'numeric', value: start, maxLength: 5, 'aria-label': t('amount') })
  const value = () => Math.max(1, parseInt(input.value, 10) || 1)
  const set = n => { input.value = Math.max(1, Math.min(99999, n)); onChange(value()) }
  const max = () => Math.max(1, mostOf(item))
  input.oninput = () => { input.value = input.value.replace(/\D/g, ''); onChange(value()) }
  input.onfocus = () => { post('typing', { on: true }); input.select() }
  input.onblur = () => post('typing', { on: false })
  input.onkeydown = e => { if (e.key === 'Enter') { e.preventDefault(); onEnter() } }
  return [
    el('div', { className: 'amount step' },
      el('button', { textContent: '−', title: t('less'), 'aria-label': t('less'), onclick: () => set(value() - 1) }), input,
      el('button', { textContent: '+', title: t('more'), 'aria-label': t('more'), onclick: () => set(Math.max(value(), Math.min(max(), value() + 1))) })),
    el('div', { className: 'amount quick' }, ...[1, 10, 50].map(n => el('button', { textContent: n, onclick: () => set(n) })),
      el('button', { textContent: t('max'), onclick: () => set(max()) }))]
}
const buyLabel = (item, n) => `${t('buy')} ${num(n)} · ${price(item, n)}`

// Asks how many to buy. Things that do not stack (weapons, bags) are bought one at a time, without a question.
function askBuy(slot, item, to) {
  if ((items[item.name]?.stack || 1) < 2) return buy(slot, item, to, 1)
  closeBuy()
  tip.hidden = true
  let n = selected?.side === 'other' && selected.slot === slot ? Math.max(1, typed()) : 1
  const go = () => { const now = at(data.other, slot); closeBuy(); if (now) buy(slot, now, to, n) }
  const ok = el('button', { className: 'primary', textContent: buyLabel(item, n), onclick: go })
  const picker = amountPicker(item, n, v => { n = v; ok.textContent = buyLabel(at(data.other, slot) || item, n) }, go)
  shopBox.replaceChildren(el('div', { className: 'box', role: 'dialog', 'aria-modal': 'true', 'aria-label': label(item) },
    el('div', { className: 'what' }, el('div', { className: 'art' }, picture(item)), el('div', {}, el('h3', { textContent: label(item) }), el('small', { textContent: `${t('price')}: ${price(item)}` }))),
    ...picker,
    el('div', { className: 'foot' }, el('button', { textContent: t('cancel'), onclick: closeBuy }), ok)))
  shopBox.hidden = false
  buying = { slot, name: item.name, update: () => { ok.textContent = buyLabel(at(data.other, slot), n) } }
  shopBox.querySelector('input').focus()
}
function closeBuy() {
  if (!buying) return
  buying = null
  if (shopBox.contains(document.activeElement)) document.activeElement.blur()
  shopBox.hidden = true
  shopBox.replaceChildren()
}
shopBox.addEventListener('mousedown', e => { if (e.target === shopBox) closeBuy() })

const craft = slot => post('craft', { index: slot, count: Math.max(1, typed() || 1) })

function quickMove(side, slot, item, shift) {
  if (side === 'other' && otherType() === 'shop') return askBuy(slot, item)
  if (side === 'other' && otherType() === 'crafting') return craft(slot)
  const target = side === 'player' ? 'other' : 'player'
  if (!data[target] || (target === 'other' && isStore())) return
  const free = freeSlot(data[target], item)
  if (free) act('move', { from: side, a: slot, to: target, b: free, count: count(item, shift) })
}

// What can be done with an item: [icon, text, action].
function actionsFor(side, slot, item) {
  const list = []
  if (side === 'player') {
    const d = def(item)
    if (d.usable) list.push(['use', t('use'), () => act('use', { slot })])
    list.push(['give', t('give'), () => act('give', { slot, count: count(item) })])
    list.push(['drop', t('drop'), () => act('drop', { slot, count: count(item) })])
    if (data.other && !isStore()) list.push(['give', t('move'), () => quickMove(side, slot, item)])
    if (Array.isArray(item.metadata?.components) && item.metadata.components.length) list.push(['attachment', t('detach'), () => act('detach', { slot })])
    ;(d.buttons || []).forEach((b, i) => list.push(['misc', b, () => post('button', { slot, index: i + 1 })]))
  } else if (otherType() === 'shop') list.push(['cart', t('buy'), () => askBuy(slot, item)])
  else if (otherType() === 'crafting') list.push(['craft', t('craft'), () => craft(slot)])
  else list.push(['drop', t('take'), () => quickMove(side, slot, item)])
  return list
}

function openMenu(e, side, slot, item) {
  tip.hidden = true
  menu.replaceChildren(...actionsFor(side, slot, item).map(([ic, text, fn]) => el('button', { onclick: () => { menu.hidden = true; fn() } }, svgIcon(ic, 15), text)))
  menu.hidden = false
  menu.style.left = Math.min(e.clientX, innerWidth - menu.offsetWidth - 8) + 'px'
  menu.style.top = Math.min(e.clientY, innerHeight - menu.offsetHeight - 8) + 'px'
}

const plain = s => String(s).normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLowerCase()
function matches(item) {
  if (!search) return true
  return !!item && plain(label(item) + ' ' + item.name).includes(plain(search))
}

function cell(side, slot, item, small) {
  const kind = side === 'other' ? otherType() : 'player'
  const store = kind === 'shop' || kind === 'crafting'
  const dur = item && !store ? durability(item) : null
  const hot = side === 'player' && slot <= hotbarSlots
  const rarity = item ? rarityOf(item) : 0
  const chosen = selected && selected.side === side && selected.slot === slot
  const equipped = side === 'player' && data?.weapon === slot
  const classes = ['slot', item && 'full', hot && 'hot', chosen && !small && 'sel', rarity && 'r' + rarity, side === 'player' && !small && !matches(item) && 'dim', side === 'other' && !matches(item) && 'dim']
  const node = el('div', { className: classes.filter(Boolean).join(' ') },
    item && el('div', { className: 'art' }, picture(item)),
    hot && el('span', { className: 'key', textContent: slot }),
    equipped && el('span', { className: 'eq', textContent: 'E', title: t('equipped') }),
    item && kind === 'shop' && el('span', { className: 'price', textContent: price(item) }),
    item && el('span', { className: 'qty' },
      el('b', { textContent: kind === 'crafting' ? `x${num(item.count)}` : kind === 'shop' ? (item.unlimited ? '' : num(item.count)) : num(item.count) }),
      !store && unitWeight(item) > 0 && el('small', { textContent: `${kg(unitWeight(item) * item.count)} kg` })),
    item && el('span', { className: 'name', textContent: label(item) }),
    rarity > 0 && el('span', { className: 'pips', textContent: '◆'.repeat(rarity) }),
    dur !== null && el('div', { className: 'dur' }, el('u', { className: dur < 25 ? 'low' : '', style: `width:${dur}%` })))
  if (small) return node
  node.onmouseenter = e => { if (item && !drag?.moving && menu.hidden) showTip(e, side, item) }
  node.onmousemove = e => { if (!tip.hidden) moveTip(e) }
  node.onmouseleave = () => { tip.hidden = true }
  node.dataset.side = side
  node.dataset.slot = slot
  node.onmousedown = e => { if (e.button === 0 && item && kind !== 'crafting') drag = { side, slot, item, x: e.clientX, y: e.clientY, moving: false } }
  node.onclick = e => {
    if (dragged) { dragged = false; return }
    if (!item) { selected = null; return render() }
    if (e.ctrlKey) return quickMove(side, slot, item, e.shiftKey)
    if (isStore() && !chosen) amount = '' // an amount meant for one item is never used for the next
    selected = { side, slot }
    render()
  }
  node.ondblclick = () => {
    if (!item) return
    if (side === 'player') act('use', { slot })
    else if (kind === 'crafting') craft(slot)
    else if (kind === 'shop') askBuy(slot, item)
  }
  node.oncontextmenu = e => { e.preventDefault(); if (item) openMenu(e, side, slot, item) }
  return node
}

function panel(side, title) {
  const c = data[side]
  const kind = side === 'other' ? otherType() : 'player'
  const store = kind === 'shop' || kind === 'crafting'
  const weight = Object.values(c.items).reduce((n, i) => n + (i ? unitWeight(i) * i.count : 0), 0)
  const full = !store && c.maxWeight > 0 ? Math.min(100, weight / c.maxWeight * 100) : 0
  const cells = el('div', { className: 'grid', 'data-grid': side })
  for (let slot = 1; slot <= c.slots; slot++) cells.append(cell(side, slot, at(c, slot)))

  let tools = null
  if (side === 'player') {
    const input = el('input', { type: 'text', value: search, placeholder: t('search'), maxLength: 30, 'aria-label': t('search') })
    input.oninput = () => { search = input.value; dimSlots() }
    // while typing, the game must not react to the keys (X would raise your hands, L would lock a car)
    input.onfocus = () => post('typing', { on: true })
    input.onblur = () => post('typing', { on: false })
    tools = el('div', { className: 'search' }, el('label', {}, svgIcon('search', 15), input),
      iconButton('sort', t('sort'), () => act('sort', {})))
  }
  return el('section', { className: 'panel' },
    el('div', { className: 'head' }, el('h2', { textContent: title }),
      !store && el('span', { className: 'kg' + (full >= 90 ? ' low' : '') }, svgIcon('weight', 14), el('b', { textContent: kg(weight) }), `/ ${kg(c.maxWeight)} kg`)),
    !store && el('div', { className: 'meter' + (full >= 90 ? ' low' : '') }, el('i', { style: `width:${full}%` })),
    side === 'other' && c.bench && el('button', { onclick: openBench }, svgIcon('craft', 15), t('bench')),
    tools, cells)
}

// Search only fades slots in and out, so the input keeps its focus.
function dimSlots() {
  app.querySelectorAll('.slot[data-side]').forEach(node => {
    const c = data[node.dataset.side]
    node.classList.toggle('dim', !matches(at(c, Number(node.dataset.slot))))
  })
}

function details() {
  const item = selected && data[selected.side] && at(data[selected.side], selected.slot)
  if (!item) {
    selected = null
    return el('section', { className: 'panel details' }, el('div', { className: 'empty' }, svgIcon('misc', 40), el('div', { textContent: t('empty_hint') })))
  }
  const { side, slot } = selected
  const kind = side === 'other' ? otherType() : 'player'
  const text = item.metadata?.description || def(item).description
  const stats = el('div', { className: 'stats' }, ...factRows(facts(side, item)))
  const total = kind === 'shop' ? el('div', {}, el('span', { textContent: t('total') }), el('span', { textContent: price(item, Math.max(1, typed() || 1)) })) : null
  if (total) stats.append(total)

  if (kind === 'shop') {
    const n = Math.max(1, typed())
    const go = () => buy(slot, item)
    const button = el('button', { className: 'primary wide', onclick: go }, svgIcon('cart', 15), el('span', { textContent: buyLabel(item, n) }))
    const picker = amountPicker(item, n, v => {
      amount = String(v)
      total.lastChild.textContent = price(item, v)
      button.lastChild.textContent = buyLabel(item, v)
    }, go)
    return el('section', { className: 'panel details' },
      el('div', { className: 'art' }, picture(item)),
      el('div', {}, el('h3', { textContent: label(item) }), rarityTag(item)),
      text && el('p', { textContent: text }),
      stats, el('div', { className: 'spacer' }), ...picker,
      el('div', { className: 'actions' }, button))
  }

  const input = el('input', { type: 'text', inputMode: 'numeric', value: amount, placeholder: t('amount'), maxLength: 7, 'aria-label': t('amount') })
  const refresh = () => {
    if (kind === 'crafting') stats.replaceChildren(...factRows(facts(side, item)))
  }
  input.oninput = () => { input.value = input.value.replace(/\D/g, ''); amount = input.value; refresh() }
  input.onfocus = () => post('typing', { on: true })
  input.onblur = () => post('typing', { on: false })
  const set = v => { amount = v ? String(v) : ''; input.value = amount; refresh() }
  const quick = kind === 'crafting'
    ? [el('button', { textContent: '1', onclick: () => set(1) }), el('button', { textContent: '5', onclick: () => set(5) }), el('button', { textContent: '10', onclick: () => set(10) })]
    : [el('button', { textContent: '1', onclick: () => set(1) }), el('button', { textContent: t('half'), onclick: () => set(Math.max(1, Math.ceil(item.count / 2))) }), el('button', { textContent: t('all'), onclick: () => set('') })]

  const list = actionsFor(side, slot, item)
  return el('section', { className: 'panel details' },
    el('div', { className: 'art' }, picture(item)),
    el('div', {}, el('h3', { textContent: label(item) }), rarityTag(item)),
    text && el('p', { textContent: text }),
    stats,
    el('div', { className: 'spacer' }),
    el('div', { className: 'amount' }, input, ...quick),
    el('div', { className: 'actions' }, ...list.map(([ic, name, fn], i) =>
      el('button', { className: (i === 0 ? 'primary ' : '') + (i === 0 || (list.length % 2 === 0 && i === list.length - 1) ? 'wide' : ''), onclick: fn }, svgIcon(ic, 15), name))))
}

function vital(icon, name, value, low) {
  const v = Math.max(0, Math.min(100, Math.round(value || 0)))
  return el('div', { className: 'vital' + (low ? ' low' : ''), title: name }, svgIcon(icon, 18),
    el('div', {}, el('span', {}, name, el('b', { textContent: `${low ? '! ' : ''}${v}%` })), el('div', { className: 'meter' }, el('i', { style: `width:${v}%` }))))
}

function statusBar() {
  const s = status || {}
  const money = (icon, name, value) => el('div', { className: 'money' }, svgIcon(icon, 18), el('div', {}, el('small', { textContent: name }), el('b', { textContent: '$' + num(value) })))
  return el('div', { className: 'status' },
    status && el('div', { className: 'who' }, el('b', { textContent: s.name }), el('small', { textContent: `ID ${s.id}${s.job ? ' · ' + s.job : ''}` })),
    status && vital('health', t('health'), s.health, s.health <= 25),
    status && s.armour > 0 && vital('armour', t('armour'), s.armour, false),
    status && vital('hunger', t('hunger'), s.hunger, s.hunger <= 20),
    status && vital('thirst', t('thirst'), s.thirst, s.thirst <= 20),
    status && money('cash', t('cash'), s.cash),
    status && money('bank', t('bank'), s.bank),
    el('div', { className: 'tools' },
      iconButton('settings', t('settings'), e => { e.stopPropagation(); toggleOptions(e.currentTarget) }),
      iconButton('close', t('close'), close)))
}

function closeOptions() { options?.remove(); options = null }
function toggleOptions(button) {
  if (options) return closeOptions()
  const COLOURS = { teal: '#2dd4bf', blue: '#60a5fa', violet: '#a78bfa', amber: '#fbbf24' }
  const seg = (key, choices) => el('div', { className: 'seg' }, ...choices.map(([value, text, colour]) =>
    el('button', { className: prefs[key] === value ? 'on' : '', title: colour ? t('colour_' + value) : undefined, 'aria-label': colour ? t('colour_' + value) : undefined, 'aria-pressed': prefs[key] === value,
      onclick: e => { e.stopPropagation(); setPref(key, value); const b = app.querySelector('.tools button'); closeOptions(); toggleOptions(b) } },
    colour ? el('span', { className: 'dot', style: `--c:${colour}` }) : text, colour && prefs[key] === value ? '✓' : '')))
  const row = (name, control) => el('div', { className: 'row' }, el('span', { textContent: name }), control)
  options = el('div', { className: 'options', onclick: e => e.stopPropagation() },
    row(t('accent'), seg('accent', Object.entries(COLOURS).map(([k, c]) => [k, '', c]))),
    row(t('slot_size'), seg('size', [['small', 'S'], ['medium', 'M'], ['large', 'L']])),
    row(t('layout'), seg('docked', [['off', t('layout_center')], ['on', t('layout_side')]])),
    row(t('show_rarity'), seg('rarity', [['on', t('on')], ['off', t('off')]])))
  document.body.append(options)
  const r = button.getBoundingClientRect()
  options.style.left = Math.max(8, Math.min(r.right - options.offsetWidth, innerWidth - options.offsetWidth - 8)) + 'px'
  options.style.top = r.bottom + 10 + 'px'
}

function render() {
  tip.hidden = true
  menu.hidden = true
  // redrawing replaces the grids: keep their scroll, and the cursor in a text box
  const scroll = {}
  app.querySelectorAll('[data-grid]').forEach(g => { scroll[g.dataset.grid] = g.scrollTop })
  const typingIn = document.activeElement?.closest?.('.search') ? '.search input' : document.activeElement?.closest?.('.amount') ? '.amount input' : null
  const otherTitle = data.other && (data.other.label || t(otherType()))
  app.replaceChildren(
    statusBar(),
    el('div', { className: 'layout' + (data.other ? ' two' : '') }, panel('player', t('inventory')), details(), data.other && panel('other', otherTitle)),
    el('div', { className: 'hint', textContent: t('ui_hint') }))
  app.querySelectorAll('[data-grid]').forEach(g => { g.scrollTop = scroll[g.dataset.grid] || 0 })
  if (typingIn) app.querySelector(typingIn)?.focus()
  // the price or stock may have changed while the quantity window is open
  if (buying) { if (otherType() === 'shop' && at(data.other, buying.slot)?.name === buying.name) buying.update(); else closeBuy() }
}

function showHotbar(list) {
  const c = { items: list || {} }
  const cells = []
  for (let slot = 1; slot <= hotbarSlots; slot++) cells.push(cell('player', slot, at(c, slot), true))
  hotbar.replaceChildren(...cells)
  hotbar.hidden = false
  clearTimeout(hotbarTimer)
  hotbarTimer = setTimeout(() => { hotbar.hidden = true }, 3000)
}

// "+2 Water" / "-1 Bandage" while the inventory is closed.
function showChanges(changes) {
  for (const c of changes) {
    const item = { name: c.name, count: 1 }
    const node = el('div', { className: 'toast' + (c.diff < 0 ? ' minus' : '') }, el('div', { className: 'art' }, picture(item)),
      el('b', { textContent: (c.diff > 0 ? '+' : '−') + num(Math.abs(c.diff)) }), el('span', { textContent: label(item) }))
    feed.append(node)
    while (feed.children.length > 5) feed.firstChild.remove()
    setTimeout(() => node.remove(), 3500)
  }
}

function showProgress(m) {
  const bar = progress.querySelector('i')
  if (!m.time) { progress.hidden = true; bar.style.transition = 'none'; bar.style.width = '0'; return }
  progress.querySelector('span').textContent = m.label || ''
  bar.style.transition = 'none'
  bar.style.width = '0'
  progress.hidden = false
  void bar.offsetWidth
  bar.style.transition = `width ${m.time}ms linear`
  bar.style.width = '100%'
}

// Mouse-based drag: HTML drag and drop does not work in game while the game also receives input.
document.addEventListener('mousemove', e => {
  if (!drag) return
  if (!drag.moving) {
    if (Math.abs(e.clientX - drag.x) + Math.abs(e.clientY - drag.y) < 5) return
    drag.moving = true
    tip.hidden = true
    ghost = el('div', { className: 'ghost' }, picture(drag.item))
    document.body.append(ghost)
  }
  ghost.style.left = e.clientX - 40 + 'px'
  ghost.style.top = e.clientY - 40 + 'px'
})
document.addEventListener('mouseup', e => {
  const d = drag
  drag = null
  if (stale) { stale = false; setTimeout(() => { if (!app.hidden) render() }, 0) }
  if (!d || !d.moving) return
  ghost?.remove()
  ghost = null
  dragged = true
  setTimeout(() => { dragged = false }, 0)
  if (app.hidden) return
  const under = document.elementFromPoint(e.clientX, e.clientY)
  // let go outside every panel: put it on the ground
  const box = app.querySelector('.layout')?.getBoundingClientRect()
  const outside = box && (e.clientX < box.left - 20 || e.clientX > box.right + 20 || e.clientY < box.top - 20 || e.clientY > box.bottom + 20)
  if (under === app && outside) {
    if (d.side === 'player') act('drop', { slot: d.slot, count: count(d.item, e.shiftKey) })
    return
  }
  const target = under?.closest('.slot[data-side]')
  if (!target) return
  const side = target.dataset.side, slot = parseInt(target.dataset.slot, 10)
  if (side === 'other' && isStore()) return
  if (d.side === 'other' && otherType() === 'shop') return side === 'player' && askBuy(d.slot, d.item, slot)
  act('move', { from: d.side, a: d.slot, to: side, b: slot, count: count(d.item, e.shiftKey) })
})

function hide() {
  closeBuy()
  closeBench()
  drag = null; stale = false; ghost?.remove(); ghost = null; closeOptions()
  app.hidden = true; tip.hidden = true; menu.hidden = true; selected = null; amount = ''; search = ''
  document.activeElement?.blur?.()
  app.replaceChildren()
}
function close() { hide(); post('close') }
document.addEventListener('click', e => { if (!menu.contains(e.target)) menu.hidden = true; closeOptions() })
document.addEventListener('contextmenu', e => e.preventDefault())
// keydown, so releasing the TAB that opened the inventory cannot close it again.
document.addEventListener('keydown', e => {
  if (app.hidden || (e.key !== 'Escape' && e.key !== 'Tab')) return
  e.preventDefault()
  if (buying) closeBuy() // the first press only closes the quantity window
  else if (bench) closeBench()
  else close()
})
window.addEventListener('message', ({ data: m }) => {
  if (m.action === 'init') { items = m.items; locale = m.locale; meta = m.meta || {}; imagePath = m.imagePath || 'images/'; hotbarSlots = m.hotbar || 5 }
  if (m.action === 'open') { data = m.data; status = m.status || null; openedAt = Date.now(); selected = null; app.hidden = false; hotbar.hidden = true; feed.replaceChildren(); render() }
  if (m.action === 'update' && !app.hidden) { data = m.data; openedAt = Date.now(); if (drag?.moving) stale = true; else render() }
  if (m.action === 'status' && !app.hidden) { status = m.status; app.querySelector('.status')?.replaceWith(statusBar()) }
  if (m.action === 'close') hide()
  if (m.action === 'hotbar') showHotbar(m.items)
  if (m.action === 'changes') showChanges(m.changes)
  if (m.action === 'progress') showProgress(m)
})
post('ready')
