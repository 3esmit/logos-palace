'use strict';
const $ = id => document.getElementById(id);
const node = (tag, text, cls) => {
  const el = document.createElement(tag);
  if (text != null) el.textContent = text;
  if (cls) el.className = cls;
  return el;
};
const b64 = bytes => btoa(String.fromCharCode(...new Uint8Array(bytes)));
const raw = str => Uint8Array.from(atob(str), c => c.charCodeAt(0));
const enc = new TextEncoder();
let keys, pub, net, server, state, target, timer, editing, request, profile;
let historyEpoch = 0;
const bubbles = new Map();
const person = id => state?.people.find(p => p.id === id);
const room = () => state.rooms.find(r => r.id === state.room);
const dialogs = () => document.querySelector('dialog[open]');
function show(id) {
  dialogs()?.close();
  $(id).querySelector('.error')?.replaceChildren();
  $(id).showModal();
}
function alertUser(text) {
  const dest = dialogs()?.querySelector('.error') || $('toast');
  dest.textContent = text;
  dest.hidden = false;
  if (dest === $('toast')) {
    clearTimeout(timer);
    timer = setTimeout(() => dest.hidden = true, 5000);
  }
}
function add(text, author, privateLine = false) {
  const el = node('div', null, author ? 'line' + (privateLine ? ' private' : '') : 'line gold');
  if (author) el.append(node('b', author));
  el.append(document.createTextNode(text));
  const log = $('log');
  log.append(el);
  if (log.children.length > 150) log.firstChild.remove();
  log.scrollTop = log.scrollHeight;
}
function makeFace(p) {
  const el = node('div', p.face, 'face');
  el.style.backgroundColor = p.color;
  el.append(node('i', p.hat), node('span', p.glasses));
  return el;
}
function choose(id) {
  target = id;
  $('text').disabled = false;
  $('target').hidden = !id;
  $('target').textContent = id ? '🔒 Para ' + person(id).name + '  ·  voltar à sala ×' : '';
  $('text').placeholder = id ? 'Sussurre em privado…' : 'Fale na sala…';
  $('text').value = '';
  if (!dialogs()) $('text').focus();
}
function alignMoon() {
  const sky = $('stage').getBoundingClientRect();
  if (sky.width) $('moon').setAttribute('rx', Math.min(86, 55 * 1.5 * sky.height / sky.width));
}
new ResizeObserver(alignMoon).observe($('stage'));
function render(next) {
  const changed = state?.room !== next.room;
  state = next;
  if (changed) {
    historyEpoch++;
    bubbles.clear();
    $('log').replaceChildren();
    choose(null);
    add('Você entrou em ' + room().name + '.');
  } else if (target && !person(target)) {
    $('target').textContent = 'Pessoa desconectada · voltar à sala ×';
    $('text').disabled = true;
    add('A pessoa saiu. Volte à sala antes de enviar outra mensagem.');
  } else if (target) $('target').textContent = '🔒 Para ' + person(target).name + '  ·  voltar à sala ×';
  $('status').textContent = server ? 'Anfitrião · ' + state.rooms.reduce((n,r) => n+r.count,0) + ' online' : 'Conectado';
  $('invite').hidden = !server;
  $('manage').hidden = !server && room().owner !== state.me;
  $('title').textContent = room().name;
  $('count').textContent = state.people.length + (state.people.length === 1 ? ' pessoa' : ' pessoas') + (room().locked ? ' · trancada' : '');
  $('stage').className = room().theme;
  const actors = $('actors');
  $('people').replaceChildren();
  for (const el of [...actors.children]) if (!person(el.dataset.id)) el.remove();
  for (const p of state.people) {
    const self = p.id === state.me;
    const name = p.name + (self ? ' · você' : '');
    const button = node('button', p.face + ' ' + name);
    button.onclick = () => self ? editLook() : choose(p.id);
    $('people').append(button);
    let el = [...actors.children].find(a => a.dataset.id === p.id);
    if (!el) {
      el = node('button', null, 'actor');
      el.dataset.id = p.id;
      actors.append(el);
    }
    el.onclick = button.onclick;
    el.title = self ? 'Editar avatar' : 'Sussurrar para ' + p.name;
    el.style.left = 'clamp(48px, ' + p.x + '%, 100% - 48px)';
    el.style.top = 'clamp(74px, ' + p.y + '%, 100% - 48px)';
    const speech = node('div', bubbles.get(p.id) || '', 'bubble');
    if (p.y < 34) speech.style.cssText = 'bottom:auto;top:100%';
    if (p.x < 12) speech.style.left = '0';
    if (p.x > 88) speech.style.right = '0';
    el.replaceChildren(makeFace(p), node('div', name, 'tag'), speech);
  }
  if ($('list').open) directory();
  if ($('settings').open && editing) moderate();
}
async function secret(other) {
  const publicKey = await crypto.subtle.importKey('raw', raw(other.pub), {name:'ECDH',namedCurve:'P-256'}, false, []);
  return crypto.subtle.deriveKey({name:'ECDH',public:publicKey},keys.privateKey,{name:'AES-GCM',length:256},false,['encrypt','decrypt']);
}
function additional(from,to) { return enc.encode(JSON.stringify([state.room, from, to])); }
async function receive(m) {
  if (m.type === 'state') {
    if (!state && $('connect').open) $('connect').close();
    render(m);
  } else if (m.type === 'notice') {
    if (!state || $('settings').open || $('look').open || $('list').open) alertUser(m.text);
    if (state) add(m.text);
  } else if (m.type === 'message') {
    if (m.to) {
      const epoch = historyEpoch;
      const self = m.from === state.me;
      if (!self && m.to !== state.me) return;
      const other = person(self ? m.to : m.from);
      try {
        const bytes = raw(m.text);
        const opts = {name:'AES-GCM',iv:bytes.slice(0,12),additionalData:additional(m.from,m.to)};
        const plain = await crypto.subtle.decrypt(opts,await secret(other),bytes.slice(12));
        if (epoch === historyEpoch) add(new TextDecoder().decode(plain), self ? '🔒 Para ' + other.name : '🔒 De ' + other.name,true);
      } catch { if (epoch === historyEpoch) add('Não foi possível confirmar o sussurro.'); }
      return;
    }
    add(m.text,m.name);
    const bubble = m.text.length > 100 ? m.text.slice(0,99)+'…' : m.text;
    bubbles.set(m.from,bubble);
    render(state);
    setTimeout(() => {
      if (bubbles.get(m.from) === bubble) { bubbles.delete(m.from); render(state); }
    },6500);
  }
}
const rates = new Map();
function route(id, m) {
  if (!m || typeof m !== 'object') return;
  if (!server) { receive(m); return; }
  if (id !== 'host') {
    const now = Date.now();
    let rec = rates.get(id);
    if (!rec || now - rec.start > 1000) rates.set(id,rec={start:now,n:0});
    if (++rec.n > 30) return;
  }
  if (m.type === 'join') {
    if (server.people.has(id)) return;
    if (!server.join(id,m)) {
      if (!server.people.has(id)) {
        $('progress').textContent = 'Participante não admitido. Confira se o nome já está em uso e gere outro convite.';
        setTimeout(() => net.close(id),1000);
      }
      return;
    }
    if (id !== 'host') {
      $('connect').close();
      add(server.people.get(id).name + ' se conectou ao Palace.');
    }
  } else {
    const ok = server.action(id,m);
    if (ok && m.type === 'kick') net.close(m.id);
    if (typeof m.req === 'string' && m.req.length === 36) deliver(id,{type:'ack',req:m.req,ok});
  }
}
function deliver(id,m) {
  if (id === 'host') handle(m);
  else net.send(id,m);
}
function handle(m) {
  if (m.type === 'ack') {
    if (request && m.req === request && m.ok) { dialogs()?.close(); request = null; }
  } else receive(m);
}
function act(m, close=false) {
  if (close) m.req = request = crypto.randomUUID();
  if (server) route('host',m);
  else if (!net.send('host',m)) alertUser('Sem conexão. Peça um novo convite.');
}
async function start(hosting) {
  const name = $('nick').value.trim();
  if (!name) return alertUser('Escolha um apelido para entrar.');
  try {
    if (!crypto.subtle || !window.RTCPeerConnection) throw Error('Abra o arquivo no Chrome, Edge ou Firefox atualizado.');
    keys = await crypto.subtle.generateKey({name:'ECDH',namedCurve:'P-256'}, false, ['deriveKey']);
    pub = b64(await crypto.subtle.exportKey('raw',keys.publicKey));
    profile = {name, color:'#bdabfa', face:'🙂', hat:'', glasses:'', pub};
    try {
      const look = JSON.parse(localStorage.getItem('pd.look'));
      if (look) profile = {...look,name,pub};
      localStorage.setItem('pd.name',name);
    } catch {}
    server = hosting ? new PalaceRooms(deliver) : null;
    net = new DirectTransport({
      stun:$('stun').checked,
      relayOnly:$('relayOnly').checked,
      turn: ($('turnUrl').value || $('turnUser').value || $('turnPass').value) ? {
        urls:$('turnUrl').value.trim(), username:$('turnUser').value.trim(),
        credential:$('turnPass').value
      } : null,
      onData:(id,m) => server ? route(id,m) : handle(m),
      onOpen:id => { if (!server) act({...profile,type:'join'}); },
      onClose:id => {
        rates.delete(id);
        if (server) server.leave(id);
        else if (state) show('bye');
      },
      onStatus:msg => { if ($('connect').open) $('progress').textContent = msg; else alertUser(msg); }
    });
    if (hosting) {
      if (server.join('host',profile)) $('start').close();
    } else connect(false);
  } catch (e) { alertUser(e.message); }
}
async function connect(hosting) {
  $('connTitle').textContent = hosting ? 'Convidar uma pessoa' : 'Entrar com convite';
  $('steps').textContent = hosting ? 'Envie o código pelo seu mensageiro de confiança. Cole a resposta aqui. Gere um convite por pessoa e mantenha esta janela aberta.' : 'Cole o convite de quem abriu o Palace. Depois devolva a resposta pelo mesmo mensageiro.';
  $('progress').textContent = hosting ? 'Preparando o convite…' : '';
  $('outLabel').textContent = hosting ? '1. Seu convite' : '2. Sua resposta';
  $('inLabel').textContent = hosting ? '2. Resposta da outra pessoa' : '1. Convite recebido';
  $('process').textContent = hosting ? 'Conectar' : 'Gerar resposta';
  $('input').value = $('output').value = '';
  $('inBox').hidden = hosting;
  $('outBox').hidden = true;
  $('process').disabled = false;
  show('connect');
  if (hosting) {
    try {
      $('output').value = await net.invite();
      $('outBox').hidden = $('inBox').hidden = false;
      $('progress').textContent = 'Válido por cinco minutos.';
    } catch (e) { $('progress').textContent = ''; alertUser(e.message); }
  }
}
$('process').onclick = async () => {
  $('process').disabled = true;
  $('connect').querySelector('.error').textContent = '';
  $('progress').textContent = 'Conectando…';
  try {
    if (server) await net.finish($('input').value);
    else {
      $('output').value = await net.accept($('input').value);
      $('inBox').hidden = false;
      $('outBox').hidden = false;
      $('progress').textContent = 'Envie a resposta e aguarde a conexão. Mantenha a janela aberta.';
    }
  } catch (e) { $('process').disabled = false; $('progress').textContent = ''; alertUser(e.message); }
};
$('copy').onclick = async () => {
  $('output').select();
  try { await navigator.clipboard.writeText($('output').value); $('progress').textContent = 'Código copiado.'; }
  catch { $('progress').textContent = 'Use a opção Copiar do navegador.'; }
};
$('connect').onclose = () => { if (!state) { net.destroy(); show('start'); } };
$('stage').onclick = e => {
  if (!state || e.target.closest('button')) return;
  const b = $('stage').getBoundingClientRect();
  act({type:'move',x:100*(e.clientX-b.x)/b.width,y:100*(e.clientY-b.y)/b.height});
};
$('chat').onsubmit = async e => {
  e.preventDefault();
  const text = $('text').value.trim();
  if (!text) return;
  $('text').value = '';
  if (!target) return act({type:'chat',text});
  const to = target, epoch = historyEpoch;
  try {
    const iv = crypto.getRandomValues(new Uint8Array(12));
    const opts = {name:'AES-GCM',iv,additionalData:additional(state.me,to)};
    const bytes = await crypto.subtle.encrypt(opts,await secret(person(to)),enc.encode(text));
    if (epoch === historyEpoch && person(to)) act({type:'chat',to,text:b64([...iv,...new Uint8Array(bytes)])});
    else alertUser('Sala alterada. O sussurro não foi enviado.');
  } catch { alertUser('Falha ao cifrar. A mensagem não foi enviada.'); }
};
$('target').onclick = () => choose(null);
function directory() {
  $('directory').replaceChildren();
  for (const r of state.rooms) {
    const el = node('button', (r.locked ? '🔒 ' : '') + r.name,'room');
    el.append(node('small',(r.id === state.room ? 'Aqui · ' : '') + r.count + ' online'));
    el.onclick = () => act({type:'enter',room:r.id},true);
    $('directory').append(el);
  }
}
function moderate() {
  $('moderation').replaceChildren();
  for (const p of state.people) if (p.id !== state.me && p.id !== 'host') {
    const kick = node('button','Desconectar ' + p.name,'wide mini');
    kick.onclick = () => { if (confirm('Remover ' + p.name + ' desta sessão?')) act({type:'kick',id:p.id}); };
    $('moderation').append(kick);
  }
}
function settings(edit) {
  editing = edit ? room().id : '';
  $("deleteRoom").hidden = !editing || editing === "lobby";
  $('editTitle').textContent = edit ? 'Gerenciar sala' : 'Criar sala';
  $('roomName').value = edit ? room().name : '';
  $('theme').value = edit ? room().theme : 'noite';
  $('rules').hidden = $('moderation').hidden = !edit;
  $('script').value = edit ? room().script : '';
  $('lock').checked = edit && room().locked;
  $('lock').disabled = editing === 'lobby';
  $('save').textContent = edit ? 'Salvar alterações' : 'Criar e entrar';
  if (edit) moderate();
  show('settings');
}
$('example').onclick = () => $('script').value += ($('script').value ? '\n' : '') + 'entrada => Boas-vindas, {nome}!\nresposta oi => Olá, {nome}!';
$('save').onclick = () => act({type:editing?'edit':'create',room:editing,name:$('roomName').value,theme:$('theme').value,locked:$('lock').checked,script:$('script').value},true);
for (const [id,values] of Object.entries({face:['🙂','🥳','😺','🐯','👽','🐸','🤖','👻','🐵','🦊'],hat:['','👑','🎩','🎓','🧢','🎀'],glasses:['','👓','🕶️','🥽']})) {
  for (const val of values) $(id).add(new Option(val || 'Sem acessório',val));
  $(id).onchange = preview;
}
function look() {
  return Object.fromEntries(['name','color','face','hat','glasses'].map(k => [k,$(k).value]));
}
function preview() { $('preview').replaceChildren(makeFace(look())); }
function editLook() {
  const me = person(state.me);
  for (const k of Object.keys(look())) $(k).value = me[k];
  preview();
  show('look');
}
$('color').oninput = preview;
$('wear').onclick = () => {
  const v = look();
  act({type:'profile',...v},true);
  try { localStorage.setItem('pd.look',JSON.stringify(v)); localStorage.setItem('pd.name',v.name); } catch {}
};
$('host').onclick = () => start(true);
$('guest').onclick = () => start(false);
$('invite').onclick = () => connect(true);
$('avatar').onclick = editLook;
$('rooms').onclick = () => { directory(); show('list'); };
$('manage').onclick = () => settings(true);
$('create').onclick = () => settings(false);
$('exit').onclick = () => { if (confirm(server ? 'Encerrar o Palace para todos?' : 'Sair da sessão?')) location.reload(); };
$('again').onclick = () => location.reload();
for (const b of document.querySelectorAll('.close')) b.onclick = () => b.closest('dialog').close();
for (const d of document.querySelectorAll('dialog')) d.addEventListener('close',() => request = null);
$('start').oncancel = $('bye').oncancel = e => e.preventDefault();
$('mark').append($('logo').cloneNode(true));
$('mark').firstChild.removeAttribute('id');
try { $('nick').value = localStorage.getItem('pd.name') || ''; } catch {}
show('start');
$('deleteRoom').onclick = () => {
  if (confirm('Excluir a sala e devolver todos ao átrio?')) act({type:'delete',room:editing},true);
};
