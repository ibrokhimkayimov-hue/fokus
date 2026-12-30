const DAY = 86_400_000;
const PAGE = 50;
const $ = (id) => document.getElementById(id);
const PROVIDERS = { 'google.com': 'Google', 'apple.com': 'Apple', password: 'Email' };
let users = [];
let shown = PAGE;

const make = (tag, text = '', cls = '') => Object.assign(document.createElement(tag), { textContent: text, className: cls });
const pad = (n) => String(n).padStart(2, '0');
const date = (ms) => {
  if (!ms) return 'Yo‘q';
  const d = new Date(ms);
  return `${pad(d.getDate())}.${pad(d.getMonth() + 1)}.${d.getFullYear()}`;
};
/** Gifts of a hundred years are shown as lasting for good. */
const giftText = (ms) => (ms > Date.now() + 36500 * DAY / 2 ? 'PRO sovg‘a, doimiy' : `PRO sovg‘a, ${date(ms)} gacha`);
const midnight = () => new Date().setHours(0, 0, 0, 0);

async function api(name, body) {
  const response = await fetch(`/admin/api/${name}`, body && {
    method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify(body),
  });
  if (response.status === 401 && name !== 'login') showSignIn();
  if (!response.ok) throw Object.assign(new Error(name), { status: response.status });
  return response.json();
}

function showSignIn() {
  users = [];
  $('rows').replaceChildren();
  $('panel').hidden = true;
  $('signin').hidden = false;
}

async function load() {
  $('refresh').disabled = true;
  $('status').textContent = 'Yuklanmoqda…';
  try {
    users = (await api('users')).sort((a, b) => b.created - a.created);
    $('signin').hidden = true;
    $('panel').hidden = false;
    drawNumbers();
    drawDays();
    drawRows();
  } catch (e) {
    if (e.status === 401) return;
    $('signin').hidden = true;
    $('panel').hidden = false;
    $('status').textContent = 'Ma’lumot kelmadi. Internetni tekshirib, “Yangilash” ni bosing.';
  } finally {
    $('refresh').disabled = false;
  }
}

function drawNumbers() {
  const week = Date.now() - 7 * DAY;
  const count = (test) => users.filter(test).length;
  const numbers = [
    ['Jami hisoblar', users.length],
    ['Bugun qo‘shilgan', count((u) => u.created >= midnight())],
    ['7 kunda qo‘shilgan', count((u) => u.created >= week)],
    ['7 kunda faol', count((u) => u.seen >= week)],
    ['PRO sovg‘a qilingan', count((u) => u.pro > Date.now())],
    ['Bloklangan', count((u) => u.blocked)],
  ];
  $('numbers').replaceChildren(...numbers.map(([label, n]) => {
    const box = make('div');
    box.append(make('dt', label), make('dd', String(n)));
    return box;
  }));
}

function drawDays() {
  const days = Array.from({ length: 30 }, (_, i) => {
    const d = new Date(midnight());
    d.setDate(d.getDate() - 29 + i);
    const next = new Date(d);
    next.setDate(next.getDate() + 1);
    return { from: +d, n: users.filter((u) => u.created >= +d && u.created < +next).length };
  });
  const top = Math.max(1, ...days.map((d) => d.n));
  $('firstDay').textContent = date(days[0].from);
  $('days').setAttribute('role', 'img');
  $('days').setAttribute('aria-label', `30 kunda ${days.reduce((sum, d) => sum + d.n, 0)} ta hisob ochilgan, eng ko‘pi kuniga ${Math.max(...days.map((d) => d.n))} ta`);
  $('days').replaceChildren(...days.map((d) => {
    const bar = make('i');
    bar.style.height = `${(d.n / top) * 100}%`;
    const slot = make('span');
    slot.title = `${date(d.from)}: ${d.n} ta`;
    slot.append(bar);
    return slot;
  }));
}

function found() {
  const text = $('search').value.trim().toLowerCase();
  const week = Date.now() - 7 * DAY;
  const test = {
    all: () => true, active: (u) => u.seen >= week, new: (u) => u.created >= week, blocked: (u) => u.blocked,
    pro: (u) => u.pro > Date.now(),
  }[$('filter').value];
  return users.filter((u) => test(u) && `${u.email} ${u.name} ${u.id}`.toLowerCase().includes(text));
}

function drawRows() {
  const list = found();
  $('status').textContent = list.length ? `${list.length} ta hisob` : users.length ? 'Hech kim topilmadi.' : 'Hali hech kim hisob ochmagan.';
  $('rows').replaceChildren(...list.slice(0, shown).map(row));
  $('more').hidden = list.length <= shown;
}

function row(u) {
  const tr = make('tr');
  const who = make('td');
  who.append(make('strong', u.email || 'Emailsiz'), make('small', u.name || u.id));
  if (u.blocked) who.append(make('span', 'Bloklangan', 'tag bad'));
  else if (u.email && !u.verified) who.append(make('span', 'Email tasdiqlanmagan', 'tag'));
  if (u.pro > Date.now()) who.append(make('span', giftText(u.pro), 'tag good'));
  const actions = make('td', '', 'actions');
  const button = (text, run, cls) => {
    const b = make('button', text, cls);
    b.setAttribute('aria-label', `${text}: ${u.email || u.id}`);
    b.onclick = run;
    actions.append(b);
  };
  button('PRO sovg‘a', () => ask({
    title: 'PRO sovg‘a qilinsinmi?', length: true, yes: 'Saqlash', done: 'Saqlandi. Ilova qayta ochilganda kuchga kiradi.',
    text: `${u.email || u.id}: PRO bugundan boshlab tanlangan muddatga ochiladi. Avvalgi sovg‘a o‘rniga yoziladi.`,
    run: () => api('gift', { id: u.id, months: Number($('months').value) }),
  }));
  if (u.email && u.providers.includes('password')) button('Parolni tiklash', () => ask({
    title: 'Parolni tiklash xati yuborilsinmi?', text: `Xat ${u.email} manziliga boradi.`, yes: 'Yuborish',
    done: 'Xat yuborildi.', run: () => api('reset', { email: u.email }),
  }));
  button(u.blocked ? 'Blokdan chiqarish' : 'Bloklash', () => ask(u.blocked
    ? { title: 'Blokdan chiqarilsinmi?', text: `${u.email || u.id} yana hisobiga kira oladi.`, yes: 'Blokdan chiqarish',
        done: 'Blokdan chiqarildi.', run: () => api('unblock', { id: u.id }) }
    : { title: 'Hisob bloklansinmi?', text: `${u.email || u.id} hisobiga kira olmaydi. Ochiq turgan ilovada bu bir soatgacha kechikishi mumkin. Ma’lumotlari saqlanadi.`,
        yes: 'Bloklash', done: 'Hisob bloklandi.', run: () => api('block', { id: u.id }) }));
  button('O‘chirish', () => ask({
    title: 'Hisob butunlay o‘chirilsinmi?', danger: true, yes: 'Butunlay o‘chirish',
    text: `${u.email || u.id} hisobi va undagi hamma ma’lumot o‘chadi. Buni qaytarib bo‘lmaydi. Do‘kondagi obuna o‘zi bekor bo‘lmaydi.`,
    done: 'Hisob o‘chirildi.', run: () => api('delete', { id: u.id }),
  }), 'danger');
  tr.append(who, make('td', u.providers.map((p) => PROVIDERS[p] ?? p).join(', ')), make('td', date(u.created)), make('td', date(u.seen)), actions);
  return tr;
}

function ask({ title, text, yes, danger, length, done, run }) {
  $('askTitle').textContent = title;
  $('askText').textContent = text;
  $('askLength').hidden = !length;
  $('months').value = '1';
  $('askYes').textContent = yes;
  $('askYes').className = danger ? 'danger' : 'main';
  $('askYes').disabled = false;
  $('askYes').onclick = async () => {
    $('askYes').disabled = true;
    try {
      await run();
      $('ask').close();
      await load();
      $('status').textContent = done;
    } catch (e) {
      $('ask').close();
      if (e.status !== 401) $('status').textContent = 'Bajarilmadi. Birozdan keyin qayta urinib ko‘ring.';
    }
  };
  $('ask').showModal();
}

function exportCsv() {
  // A leading quote keeps a spreadsheet from running a name such as =HYPERLINK(…) as a formula.
  const cell = (v) => `"${String(v).replace(/^[=+\-@\t\r]/, "'$&").replaceAll('"', '""')}"`;
  const lines = [['Email', 'Ism', 'Kirish usuli', 'Ochilgan', 'Oxirgi faollik', 'PRO sovg‘a', 'Bloklangan', 'ID'],
    ...found().map((u) => [u.email, u.name, u.providers.map((p) => PROVIDERS[p] ?? p).join(' '), date(u.created), date(u.seen), u.pro > Date.now() ? giftText(u.pro) : '', u.blocked ? 'ha' : 'yo‘q', u.id])];
  const link = make('a');
  link.href = URL.createObjectURL(new Blob(['\uFEFF' + lines.map((l) => l.map(cell).join(',')).join('\r\n')], { type: 'text/csv' }));
  link.download = 'fokus-foydalanuvchilar.csv';
  link.click();
  URL.revokeObjectURL(link.href);
}

$('signinForm').onsubmit = async (event) => {
  event.preventDefault();
  const form = event.target;
  const button = form.querySelector('button');
  button.disabled = true;
  $('signinError').textContent = '';
  try {
    await api('login', { login: form.login.value.trim(), password: form.password.value });
    form.reset();
    await load();
  } catch (e) {
    $('signinError').textContent = e.status === 401 ? 'Login yoki parol noto‘g‘ri.'
      : e.status === 429 ? 'Urinishlar ko‘payib ketdi. 15 daqiqadan keyin qayta kiring.'
        : 'Server javob bermadi. Qayta urinib ko‘ring.';
  } finally {
    button.disabled = false;
  }
};
const restart = () => { shown = PAGE; drawRows(); };
$('search').oninput = restart;
$('filter').onchange = restart;
$('more').onclick = () => { shown += PAGE; drawRows(); };
$('refresh').onclick = load;
$('export').onclick = exportCsv;
$('askNo').onclick = () => $('ask').close();
$('signout').onclick = async () => {
  try { await api('logout', {}); showSignIn(); } catch { $('status').textContent = 'Chiqib bo‘lmadi. Qayta urinib ko‘ring.'; }
};

// Shows the sign-in form when there is no session yet.
load();
