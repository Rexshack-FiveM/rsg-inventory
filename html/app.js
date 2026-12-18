const app = document.getElementById('app')
const tip = document.getElementById('tip')
const menu = document.getElementById('menu')
const hotbar = document.getElementById('hotbar')
const progress = document.getElementById('progress')
let data, items = {}, locale = {}, meta = {}, imagePath = 'images/', hotbarSlots = 5
let selected = null, drag = null, dragged = false, ghost = null, amount = '', openedAt = 0, hotbarTimer = null
const t = (k, ...a) => { let s = locale[k] || k; a.forEach(v => { s = s.replace(/%[sd]/, v) }); return s }
const post = (name, body = {}) => fetch(`https://${GetParentResourceName()}/${name}`, {
  method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(body)
}).then(r => r.json())
const act = (name, body) => post(name, body).then(r => { if (r.data) { data = r.data; openedAt = Date.now(); render() } })

function el(tag, props = {}, ...kids) {
  const node = Object.assign(document.createElement(tag), props)
  node.append(...kids.filter(k => k !== null && k !== undefined && k !== false))
  return node
}
const def = item => items[item.name] || { label: item.name, weight: 0, stack: 1 }
const label = item => item.metadata?.label || def(item).label
const now = () => (data?.now || 0) + (Date.now() - openedAt) / 1000
const otherType = () => data?.otherType
const isStore = () => otherType() === 'shop' || otherType() === 'crafting'

// Item picture, falling back to the label if the file is missing.
function icon(item) {
  const file = item.metadata?.image || def(item).image || item.name + '.webp'
  const img = el('img', { src: /^https?:/.test(file) ? file : imagePath + file, alt: label(item), draggable: false })
  img.onerror = () => img.replaceWith(el('span', { textContent: label(item) }))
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

function money(item) {
  const cur = item.currency
  if (cur === 'cash' || cur === 'bank') return `$${item.price}`
  return `${item.price} ${items[cur]?.label || cur}`
}

function showTip(e, side, item) {
  const d = def(item), rows = []
  const row = (k, v) => rows.push(el('div', {}, el('span', { textContent: k }), el('span', { textContent: v })))
  const m = item.metadata || {}
  if (side === 'other' && otherType() === 'shop') {
    row(t('price'), money(item))
    if (!item.unlimited) row(t('stock'), item.count)
  } else if (side === 'other' && otherType() === 'crafting') {
    row(t('makes'), item.count)
    Object.entries(item.ingredients || {}).forEach(([n, c]) => row(items[n]?.label || n, `x${c}`))
  } else {
    row(t('weight'), `${(unitWeight(item) * item.count / 1000).toFixed(2)} kg`)
    const dur = durability(item)
    if (dur !== null) row(t('durability'), `${Math.floor(dur)}%`)
    if (m.ammo !== undefined) row(t('ammo'), m.ammo)
    if (m.serial) row(t('serial'), m.serial)
    if (Array.isArray(m.components)) m.components.forEach(c => row(t('attachment'), items[c]?.label || c))
    Object.entries(meta).forEach(([k, l]) => { if (m[k] !== undefined && typeof m[k] !== 'object') row(l, String(m[k])) })
  }
  tip.replaceChildren(el('h3', { textContent: label(item) }), (m.description || d.description) && el('p', { textContent: m.description || d.description }), ...rows)
  tip.hidden = false
  moveTip(e)
}
function moveTip(e) {
  tip.style.left = Math.min(e.clientX + 14, innerWidth - tip.offsetWidth - 8) + 'px'
  tip.style.top = Math.min(e.clientY + 14, innerHeight - tip.offsetHeight - 8) + 'px'
}

function buy(slot, item, to) {
  const target = to ?? freeSlot(data.player, item)
  if (target) act('move', { from: 'other', a: slot, to: 'player', b: target, count: Math.max(1, typed() || 1) })
}
const craft = slot => post('craft', { index: slot, count: Math.max(1, typed() || 1) })

function quickMove(side, slot, item, shift) {
  if (side === 'other' && otherType() === 'shop') return buy(slot, item)
  if (side === 'other' && otherType() === 'crafting') return craft(slot)
  const target = side === 'player' ? 'other' : 'player'
  if (!data[target] || (target === 'other' && isStore())) return
  const free = freeSlot(data[target], item)
  if (free) act('move', { from: side, a: slot, to: target, b: free, count: count(item, shift) })
}

function openMenu(e, side, slot, item) {
  const opts = []
  const add = (text, fn) => opts.push(el('div', { textContent: text, onclick: () => { menu.hidden = true; fn() } }))
  if (side === 'player') {
    const d = def(item)
    if (d.usable) add(t('use'), () => act('use', { slot }))
    add(t('give'), () => act('give', { slot, count: count(item) }))
    add(t('drop'), () => act('drop', { slot, count: count(item) }))
    if (data.other && !isStore()) add(t('move'), () => quickMove(side, slot, item))
    if (Array.isArray(item.metadata?.components) && item.metadata.components.length) add(t('detach'), () => act('detach', { slot }))
    ;(d.buttons || []).forEach((b, i) => add(b, () => post('button', { slot, index: i + 1 })))
  } else if (otherType() === 'shop') add(t('buy'), () => buy(slot, item))
  else if (otherType() === 'crafting') add(t('craft'), () => craft(slot))
  else add(t('take'), () => quickMove(side, slot, item))
  menu.replaceChildren(...opts)
  menu.hidden = false
  menu.style.left = Math.min(e.clientX, innerWidth - menu.offsetWidth - 8) + 'px'
  menu.style.top = Math.min(e.clientY, innerHeight - menu.offsetHeight - 8) + 'px'
}

function cell(side, slot, item, small) {
  const kind = side === 'other' ? otherType() : 'player'
  const active = selected === slot && side === 'player'
  const dur = item && kind !== 'shop' && kind !== 'crafting' ? durability(item) : null
  const node = el('div', { className: 'slot' + (active ? ' sel' : '') + (side === 'player' && data?.weapon === slot ? ' eq' : '') },
    side === 'player' && slot <= hotbarSlots && el('i', { textContent: slot }),
    item && icon(item),
    item && kind === 'shop' && el('em', { textContent: money(item) }),
    item && (kind !== 'shop' || !item.unlimited) && el('b', { textContent: kind === 'crafting' ? `x${item.count}` : item.count }),
    dur !== null && el('div', { className: 'dur' }, el('u', { className: dur < 25 ? 'low' : '', style: `width:${dur}%` })))
  if (small) return node
  node.onmouseenter = e => { if (item) showTip(e, side, item) }
  node.onmousemove = e => { if (!tip.hidden) moveTip(e) }
  node.onmouseleave = () => { tip.hidden = true }
  node.dataset.side = side
  node.dataset.slot = slot
  node.onmousedown = e => { if (e.button === 0 && item && kind !== 'crafting') drag = { side, slot, item, x: e.clientX, y: e.clientY, moving: false } }
  node.onclick = e => {
    if (dragged) { dragged = false; return }
    if (!item) { selected = null; return render() }
    if (e.ctrlKey) return quickMove(side, slot, item, e.shiftKey)
    if (side === 'other' && otherType() === 'crafting') return craft(slot)
    selected = side === 'player' ? slot : null
    render()
  }
  node.ondblclick = () => { if (side === 'player' && item) act('use', { slot }) }
  node.oncontextmenu = e => { e.preventDefault(); if (item) openMenu(e, side, slot, item) }
  return node
}

function grid(side, title) {
  const c = data[side]
  const kind = side === 'other' ? otherType() : 'player'
  const weight = Object.values(c.items).reduce((n, i) => n + (i ? unitWeight(i) * i.count : 0), 0)
  const cells = el('div', { className: 'grid' })
  for (let slot = 1; slot <= c.slots; slot++) cells.append(cell(side, slot, at(c, slot)))
  const store = kind === 'shop' || kind === 'crafting'
  return el('div', { className: 'box' },
    el('h2', { textContent: title }, !store && el('small', { textContent: `${(weight / 1000).toFixed(1)} / ${c.maxWeight / 1000} kg` })),
    !store && el('div', { className: 'wbar' }, el('i', { style: `width:${Math.min(100, weight / c.maxWeight * 100)}%` })),
    cells)
}

function render() {
  tip.hidden = true
  menu.hidden = true
  const item = selected && at(data.player, selected)
  if (!item) selected = null
  const input = el('input', { type: 'number', min: 1, placeholder: t('amount'), value: amount, oninput: e => amount = e.target.value })
  const button = (text, fn) => el('button', { textContent: text, onclick: () => { if (selected) fn() } })
  const dropZone = el('button', { textContent: t('drop'),
    onclick: () => { if (selected) act('drop', { slot: selected, count: count(item) }) },
    id: 'dropzone' })
  const otherTitle = data.other && (data.other.label || t(otherType()))
  app.replaceChildren(
    el('div', { className: 'grids' }, grid('player', t('inventory')), data.other && grid('other', otherTitle)),
    el('div', { className: 'bar' }, input,
      button(t('use'), () => act('use', { slot: selected })),
      button(t('give'), () => act('give', { slot: selected, count: count(item) })),
      dropZone),
    el('div', { className: 'hint', textContent: t('ui_hint') }))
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
    ghost = el('div', { className: 'ghost' }, icon(drag.item))
    document.body.append(ghost)
  }
  ghost.style.left = e.clientX - 40 + 'px'
  ghost.style.top = e.clientY - 40 + 'px'
})
document.addEventListener('mouseup', e => {
  const d = drag
  drag = null
  if (!d || !d.moving) return
  ghost?.remove()
  ghost = null
  dragged = true
  setTimeout(() => { dragged = false }, 0)
  const under = document.elementFromPoint(e.clientX, e.clientY)
  if (under?.closest('#dropzone')) {
    if (d.side === 'player') act('drop', { slot: d.slot, count: count(d.item, e.shiftKey) })
    return
  }
  const target = under?.closest('.slot[data-side]')
  if (!target || app.hidden) return
  const side = target.dataset.side, slot = parseInt(target.dataset.slot, 10)
  if (side === 'other' && isStore()) return
  if (d.side === 'other' && otherType() === 'shop') return side === 'player' && buy(d.slot, d.item, slot)
  act('move', { from: d.side, a: d.slot, to: side, b: slot, count: count(d.item, e.shiftKey) })
})

function hide() { drag = null; ghost?.remove(); ghost = null; app.hidden = true; tip.hidden = true; menu.hidden = true; selected = null; amount = '' }
function close() { hide(); post('close') }
document.addEventListener('click', e => { if (!menu.contains(e.target)) menu.hidden = true })
document.addEventListener('contextmenu', e => e.preventDefault())
// keydown, so releasing the TAB that opened the inventory cannot close it again.
document.addEventListener('keydown', e => {
  if (app.hidden || (e.key !== 'Escape' && e.key !== 'Tab')) return
  e.preventDefault()
  close()
})
window.addEventListener('message', ({ data: m }) => {
  if (m.action === 'init') { items = m.items; locale = m.locale; meta = m.meta || {}; imagePath = m.imagePath || 'images/'; hotbarSlots = m.hotbar || 5 }
  if (m.action === 'open') { data = m.data; openedAt = Date.now(); app.hidden = false; hotbar.hidden = true; render() }
  if (m.action === 'update' && !app.hidden) { data = m.data; openedAt = Date.now(); render() }
  if (m.action === 'close') hide()
  if (m.action === 'hotbar') showHotbar(m.items)
  if (m.action === 'progress') showProgress(m)
})
post('ready')
