// The fishing panel, the line tension, the picture of the catch and the page of the tackle shop.
const $ = id => document.getElementById(id)
const panel = $('panel'), charge = $('charge'), fight = $('fight'), card = $('card'), page = $('page')
let labels = {}, busy = false, view = null, tab = 'shop', gauge = null, cardTimer = 0, countdown = 0

const t = (key, ...args) => { let s = labels[key] ?? key; for (const a of args) s = s.replace('%s', () => a); return s }
const money = n => '$' + Number(n || 0).toLocaleString('en-US')
const arr = v => Array.isArray(v) ? v : Object.values(v || {}) // empty Lua tables can arrive as objects
const post = (name, data = {}) => fetch('https://' + GetParentResourceName() + '/' + name, { method: 'POST', body: JSON.stringify(data) }).catch(() => {})

function h(tag, props, ...kids) {
  const el = document.createElement(tag)
  for (const [k, v] of Object.entries(props || {})) {
    if (v === undefined || v === null) continue
    if (k.startsWith('on')) el.addEventListener(k.slice(2), v)
    else if (k.includes('-')) el.setAttribute(k, v)
    else el[k] = v
  }
  el.append(...kids.flat().filter(k => k !== null && k !== undefined && k !== false))
  return el
}
const picture = name => h('img', { src: 'images/' + name + '.webp', alt: '', draggable: false, onerror: e => { e.target.style.visibility = 'hidden' } })

function drawPanel(d) {
  if (d.labels) labels = d.labels
  const line = (key, text, cls) => h('div', { className: 'line' }, h('span', { className: 'mut', textContent: t(key) }), h('b', { className: cls || '', textContent: text }))
  const keys = d.stage === 'ready' ? [['LMB', 'key_cast'], ['Q', 'key_bait'], ['X', 'key_stop']] : d.stage === 'wait' ? [['X', 'key_reel_in']]
    : d.stage === 'bite' ? [['LMB', 'key_strike']] : d.stage === 'fight' ? [['LMB', 'key_reel']] : []
  panel.className = d.position === 'left' ? 'left' : 'right'
  panel.replaceChildren(...[ // replaceChildren writes a null as the word "null", so the empty lines are taken out
    h('div', { className: 'status' + (d.stage === 'bite' ? ' alert' : '') , textContent: (d.stage === 'bite' ? '! ' : '') + t('stage_' + (['wait', 'bite', 'fight', 'choose'].includes(d.stage) ? d.stage : d.stage === 'ready' ? 'ready' : 'busy')) }),
    d.place ? line('hud_place', t('place_' + d.place)) : null,
    d.empty ? h('div', { className: 'warn small', textContent: '! ' + t('hud_empty') }) : null,
    line('hud_bait', d.bait ? t('item_' + d.bait) + ' ×' + d.baits : '✕ ' + t('hud_no_bait'), d.bait ? '' : 'warn'),
    d.hold ? line('hud_hold', d.hold.kg + ' / ' + d.hold.max + ' kg') : null,
    h('div', { className: 'small ' + (d.licence ? 'good' : 'warn'), textContent: (d.licence ? '✓ ' : '✕ ') + t(d.licence ? 'hud_licence' : 'hud_no_licence') }),
    h('div', { className: 'keys' }, keys.map(([k, text]) => h('div', {}, h('kbd', { textContent: k }), t(text))))].filter(Boolean))
  panel.hidden = false
}

function drawCharge(value) {
  charge.hidden = value === undefined || value === null
  if (charge.hidden) return
  charge.firstElementChild.textContent = t('hud_cast')
  charge.querySelector('i').style.width = value * 100 + '%'
}

// The tension. The middle part is good; both ends say in words what is wrong.
function drawFight(d) {
  fight.hidden = d.tension === undefined
  if (fight.hidden) return
  if (!gauge) {
    gauge = { say: h('b'), dist: h('span', { className: 'mut' }), pin: h('i') }
    fight.replaceChildren(h('div', { className: 'line' }, gauge.say, gauge.dist),
      h('div', { className: 'tension' }, h('div', { className: 'low' }), h('div', { className: 'ok' }), h('div', { className: 'high' }), gauge.pin),
      h('div', { className: 'line small mut' }, h('span', { textContent: t('fight_loose') }), h('span', { textContent: t('fight_tight') })))
  }
  const bad = d.tension > 0.8 ? 'fight_snap' : d.tension < 0.12 ? 'fight_slack' : d.running ? 'fight_run' : null
  gauge.say.textContent = bad ? '! ' + t(bad) : t('fight_reel')
  gauge.say.className = bad ? 'warn' : 'good'
  gauge.dist.textContent = d.dist + ' m'
  gauge.pin.style.left = d.tension * 100 + '%'
}

function drawCard(d) {
  clearTimeout(cardTimer)
  clearInterval(countdown)
  card.hidden = !d.name
  if (!d.name) return
  let left = d.choose
  const clock = h('span', { className: 'mut', textContent: left ? left + ' s' : '' })
  card.className = d.choose || d.protected ? 'protected' : ''
  card.replaceChildren(picture(d.name), h('div', {}, h('h2', { textContent: t('item_' + d.name) }), h('div', { className: 'kg', textContent: d.kg + ' kg' }),
    d.record ? h('div', { className: 'good', textContent: '★ ' + t('card_record') }) : null,
    d.choose ? h('div', {}, h('div', { className: 'warn', textContent: '! ' + t('card_protected') }),
      h('div', { className: 'keys' }, h('div', {}, h('kbd', { textContent: 'E' }), t('card_release')), h('div', {}, h('kbd', { textContent: 'G' }), t('card_keep')), clock)) : null))
  if (d.choose) countdown = setInterval(() => { left--; clock.textContent = Math.max(0, left) + ' s' }, 1000)
  else cardTimer = setTimeout(() => { card.hidden = true }, 6000)
}

// How many packs of a shop line to buy. Only things sold in packs have it.
const packs = {}
function stepper(i, s, cash) {
  const n = packs[i], name = t('item_' + s.item)
  const step = (key, text, by, off) => h('button', { textContent: text, title: t(key), 'aria-label': t(key) + ': ' + name, 'data-key': key + i, disabled: busy || off, onclick: () => { packs[i] += by; drawPage() } })
  return h('div', { className: 'step' }, step('ui_less', '−', -1, n < 2), h('b', { textContent: n }), step('ui_more', '+', 1, n >= s.max || cash < s.price * (n + 1)))
}
// The number that is chosen now, never more than there is money for.
const chosen = (i, s, cash) => packs[i] = Math.max(1, Math.min(packs[i] || 1, s.max || 1, Math.floor(cash / Math.max(1, s.price))))

function send(name, data) {
  if (busy) return
  busy = true
  drawPage()
  post(name, data)
}

const button = (key, text, fn, off, main) => h('button', { textContent: text, onclick: fn, disabled: busy || off, className: main ? 'pri' : '', 'data-key': key })
const row = (img, title, sub, side, ...more) => h('div', { className: 'row' }, picture(img), h('div', { className: 'nm' }, h('div', { textContent: title }), sub ? h('div', { className: 'mut', textContent: sub }) : null), side ? h('b', { textContent: side }) : null, ...more)

function shopTab(d) {
  const has = d.licence > 0
  return [h('section', { className: 'wide sum' }, h('div', {}, h('h2', { textContent: t('ui_licence') }),
    h('div', { className: has ? 'good' : 'warn', textContent: (has ? '✓ ' : '✕ ') + (has ? t('ui_licence_days', Math.ceil(d.licence / 86400)) : t('ui_licence_none')) })),
  button('licence', t(has ? 'ui_renew' : 'ui_get', d.days, money(d.licencePrice)), () => send('licence'), d.cash < d.licencePrice, !has)),
  h('section', { className: 'wide' }, h('h2', { textContent: t('ui_shop') }), arr(d.shop).map((s, i) => {
    const n = chosen(i, s, d.cash)
    return row(s.item, t('item_' + s.item) + (s.count > 1 ? ' ×' + s.count * n : ''), t('about_' + s.item), null, s.max > 1 ? stepper(i, s, d.cash) : null, h('b', { textContent: money(s.price * n) }),
      button('buy' + i, t('ui_buy'), () => send('buy', { index: i + 1, count: n }), d.cash < s.price * n))
  })),
  h('section', { className: 'wide mut', textContent: t('ui_help') })]
}

function boatTab(d) {
  const r = d.rental
  return [r ? h('section', { className: 'wide sum' }, h('div', {}, h('h2', { textContent: t('ui_your_boat', t('boat_' + r.model)) }), h('div', { className: 'mut', textContent: t('ui_time_left', Math.ceil(r.left / 60)) })),
    button('giveBack', t('ui_give_back'), () => send('giveBack'))) : null,
  h('section', { className: 'wide' }, h('h2', { textContent: t('ui_boats', d.minutes) }), arr(d.boats).map((b, i) =>
    h('div', { className: 'row' }, h('div', { className: 'nm' }, h('div', { textContent: t('boat_' + b.model) }), h('div', { className: 'mut', textContent: t('about_boat_' + b.model) })), h('b', { textContent: money(b.price) }),
      button('rent' + i, t('ui_rent'), () => send('rent', { index: i + 1 }), !!r || d.cash < b.price)))),
  h('section', { className: 'wide mut', textContent: t('ui_boat_help') })]
}

function sellTab(d) {
  const list = arr(d.catch), can = d.fence || d.licence > 0
  return [h('section', { className: 'wide' }, h('h2', { textContent: t(d.fence ? 'ui_fence_catch' : 'ui_catch') }),
    list.length ? list.map(c => row(c.name, t('item_' + c.name) + ' ×' + c.count, c.kg + ' kg · ' + t(c.boat ? 'ui_in_hold' : 'ui_in_pocket'), money(c.worth))) : h('div', { className: 'mut', textContent: t('ui_empty') }),
    list.length ? h('button', { className: 'pri sell', 'data-key': 'sell', textContent: t('ui_sell', money(d.total)), disabled: busy || !can || d.left === 0, onclick: () => send(d.fence ? 'sellFence' : 'sell') }) : null,
    can ? null : h('div', { className: 'warn', textContent: '✕ ' + t('err_licence') }),
    d.left === undefined ? null : h('div', { className: 'mut limit', textContent: t('ui_limit', money(d.left)) })),
  h('section', { className: 'wide mut', textContent: t(d.fence ? 'ui_fence_help' : 'ui_sell_help') })]
}

function recordTab(d) {
  return ['sea', 'fresh', 'deep'].map(where => h('section', { className: 'wide' }, h('h2', { textContent: t('place_' + where) }), h('div', { className: 'grid' }, arr(d.records).filter(r => r.where === where).map(r =>
    row(r.name, t('item_' + r.name), (r.protected ? '! ' + t('ui_protected') + ' · ' : '') + t('ui_likes', t('item_' + r.bait)), null,
      h('div', { className: 'rec' }, h('b', { textContent: r.kg ? r.kg + ' kg' : '–' }), h('div', { className: 'mut', textContent: r.kg ? r.by || t('ui_unknown') : t('ui_no_record') })))))))
}

function drawPage() {
  if (!view) return
  const d = view, focused = document.activeElement?.dataset?.key, scroll = page.querySelector('main')?.scrollTop || 0
  const tabs = d.fence ? null : h('nav', { role: 'tablist' }, ['shop', 'boats', 'sell', 'records'].map(k =>
    h('button', { textContent: t('tab_' + k), role: 'tab', 'aria-selected': String(tab === k), 'data-key': 'tab' + k, onclick: () => { tab = k; drawPage() } })))
  const body = d.fence ? sellTab(d) : { shop: shopTab, boats: boatTab, sell: sellTab, records: recordTab }[tab](d)
  const title = t(d.fence ? 'ui_fence' : d.dock)
  page.replaceChildren(h('div', { className: 'box', role: 'dialog', 'aria-label': title },
    h('header', {}, h('h1', { textContent: title }), h('span', { textContent: t('ui_cash', money(d.cash)) }),
      h('button', { className: 'x', textContent: '×', title: t('ui_close'), 'aria-label': t('ui_close'), 'data-key': 'close', onclick: () => post('close') })),
    ...(tabs ? [tabs] : []), h('main', {}, ...body.filter(Boolean)),
    ...(d.fence ? [] : [h('footer', { textContent: t('ui_stats', d.caught, d.released, money(d.earned)) })])))
  page.hidden = false
  page.querySelector('main').scrollTop = scroll
  if (focused) page.querySelector('[data-key="' + focused + '"]')?.focus()
}

window.addEventListener('message', ({ data }) => {
  if (data.action === 'panel') drawPanel(data)
  else if (data.action === 'hide') { panel.hidden = charge.hidden = fight.hidden = true; drawCard({}) }
  else if (data.action === 'charge') drawCharge(data.value)
  else if (data.action === 'fight') drawFight(data)
  else if (data.action === 'card') drawCard(data)
  else if (data.action === 'page') { labels = data.labels || labels; if (!view) tab = 'shop'; view = data.data; busy = false; drawPage() }
  else if (data.action === 'idle') { busy = false; if (!page.hidden) drawPage() }
  else if (data.action === 'close') { view = null; busy = false; page.hidden = true; page.replaceChildren() }
})
window.addEventListener('keydown', e => { if (e.key === 'Escape' && !page.hidden) post('close') })
