const $ = id => document.getElementById(id);
const app = $('app');
let defs = {}, T = {}, hotbar = 5, state = {}, selected = null, drag = null;

const post = (name, body) => fetch(`https://${GetParentResourceName()}/${name}`, {
    method: 'POST', body: JSON.stringify(body || {})
});

function amountFor(item) {
    const n = Math.floor(Number($('amount').value));
    return n > 0 ? Math.min(n, item.amount) : item.amount;
}

function el(tag, cls, text) {
    const node = document.createElement(tag);
    node.className = cls;
    if (text !== undefined) node.textContent = text;
    return node;
}

function render(side) {
    const box = $(side), data = state[side];
    const grid = box.querySelector('.grid');
    // with nothing on the ground, show an empty panel to drop into
    const slots = data ? data.slots : 30;
    const items = data && Array.isArray(data.items) ? data.items : [];
    box.querySelector('h2').textContent = data ? data.title : T.ground;
    const weight = items.reduce((sum, i) => sum + (defs[i.name] ? defs[i.name].weight : 0) * i.amount, 0);
    box.querySelector('span').textContent = data ? `${(weight / 1000).toFixed(1)} / ${(data.maxWeight / 1000).toFixed(1)} kg` : '';
    const scroll = grid.scrollTop;
    grid.replaceChildren();
    for (let slot = 1; slot <= slots; slot++) {
        const cell = el('div', 'slot');
        cell.dataset.side = side;
        cell.dataset.slot = slot;
        if (side === 'player' && slot <= hotbar) cell.append(el('span', 'key', slot));
        const item = items.find(i => i.slot === slot);
        if (item) {
            const def = defs[item.name] || { label: item.name };
            const img = el('img', '');
            img.src = `images/${def.image}`;
            img.onerror = () => img.remove();
            cell.append(img, el('span', 'count', item.amount), el('span', 'name', def.label));
            cell.onmousedown = e => {
                if (e.button !== 0) return;
                drag = { side, slot, item };
                if (side === 'player') selected = slot;
                $('detail').textContent = def.description || def.label;
                document.querySelectorAll('.selected').forEach(n => n.classList.remove('selected'));
                cell.classList.add('selected');
            };
            cell.oncontextmenu = () => { if (side === 'player') post('use', { slot }); return false; };
        }
        if (side === 'player' && selected === slot) cell.classList.add('selected');
        grid.append(cell);
    }
    grid.scrollTop = scroll;
}

document.addEventListener('mouseup', e => {
    const cell = e.target.closest('.slot');
    if (drag && cell) {
        const to = cell.dataset.side, toSlot = Number(cell.dataset.slot);
        if (to !== drag.side || toSlot !== drag.slot) {
            post('move', { from: drag.side, to, fromSlot: drag.slot, toSlot, amount: amountFor(drag.item) });
        }
    }
    drag = null;
});

function selectedItem() {
    const items = state.player && Array.isArray(state.player.items) ? state.player.items : [];
    return items.find(i => i.slot === selected);
}

$('use').onclick = () => { if (selectedItem()) post('use', { slot: selected }); };
$('give').onclick = () => {
    const item = selectedItem();
    if (item) post('give', { slot: selected, amount: amountFor(item) });
};
$('close').onclick = () => post('close');
document.addEventListener('keydown', e => { if (e.key === 'Escape' || e.key === 'Tab') { e.preventDefault(); post('close'); } });

window.addEventListener('message', e => {
    const m = e.data;
    if (m.action === 'open') {
        defs = m.items; T = m.strings; hotbar = m.hotbar; selected = null; state = {};
        $('use').textContent = T.use;
        $('give').textContent = T.give;
        $('close').textContent = T.close;
        $('amountLabel').textContent = T.amount;
        $('detail').textContent = '';
        app.classList.remove('hidden');
    } else if (m.action === 'update') {
        state = { player: m.player, other: m.other };
        render('player');
        render('other');
    } else if (m.action === 'close') {
        app.classList.add('hidden');
    }
});
