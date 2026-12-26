const test = require('node:test');
const assert = require('node:assert/strict');
const { createECDH } = require('node:crypto');
const PalaceRooms = require('./rooms.js');

function profile(name) {
  const pub = createECDH('prime256v1').generateKeys('base64');
  return { name, pub, face: '🙂', hat: '👑', glasses: '🕶️', color: '#86bbed' };
}

function setup() {
  const events = [];
  const rooms = new PalaceRooms((id, data) => events.push({ id, ...data }));
  const action = (id, type, values = {}) => rooms.action(id, { type, ...values });
  const latest = id => events.findLast(e => e.id === id && e.type === 'state');
  for (const id of ['host', 'bia', 'rui']) assert.ok(rooms.join(id, profile(id)));
  return { events, action, latest, rooms };
}

const garden = { name: 'Jardim', theme: 'jardim' };
const edit = { room: 'r1', ...garden, locked: true, script: 'entrada => Olá, {nome}!' };

test('privacy, routing and immutable keys', () => {
  const { rooms, events, latest, action } = setup();
  const bia = () => latest('rui').people.find(p => p.id === 'bia');
  const pub = bia().pub;
  assert.ok(action('bia', 'profile', { ...profile('Bia2'), id: 'host' }));
  assert.equal(bia().pub, pub);
  assert.equal(bia().hat, '👑');
  assert.equal(bia().glasses, '🕶️');
  assert.equal(rooms.join('host', profile('Outro')), false);
  assert.equal(rooms.join('x', profile('BIA2')), false);
  events.length = 0;
  const text = Buffer.from('encrypted').toString('base64');
  assert.ok(action('bia', 'chat', { to: 'rui', text, from: 'host' }));
  assert.deepEqual(events.map(e => e.id), ['rui', 'bia']);
  for (const e of events) {
    assert.equal(e.text, text);
    assert.equal(e.from, 'bia');
    assert.equal(e.to, 'rui');
  }
  events.length = 0;
  assert.equal(action('bia', 'chat', { to: 'rui', text: 'a'.repeat(3001) }), false);
  assert.equal(action('bia', 'chat', { to: null, text: 'secret' }), false);
  assert.ok(action('bia', 'create', garden));
  assert.equal(action('bia', 'chat', { to: 'rui', text }), false);
  assert.equal(events.some(e => e.type === 'message'), false);
  assert.deepEqual(latest('rui').people.map(p => p.id), ['host', 'rui']);
  assert.equal(latest('host').rooms[1].count, 1);
  assert.ok(action('bia', 'chat', { text: 'Olá!' }));
  assert.deepEqual(events.filter(e => e.type === 'message').map(e => e.id), ['bia']);
});

test('lock, ownership, moderation and guest departure', () => {
  const { rooms, action, latest } = setup();
  assert.ok(action('bia', 'create', garden));
  assert.equal(action('rui', 'edit', edit), false);
  assert.ok(action('bia', 'edit', edit));
  assert.equal(latest('rui').rooms[1].script, '');
  assert.equal(latest('host').rooms[1].script, edit.script);
  assert.equal(action('rui', 'enter', { room: 'r1' }), false);
  assert.ok(action('host', 'enter', { room: 'r1' }));
  assert.equal(action('bia', 'kick', { id: 'host' }), false);
  assert.equal(action('bia', 'kick', { id: 'rui' }), false);
  assert.ok(action('host', 'edit', { ...edit, locked: false }));
  assert.ok(action('rui', 'enter', { room: 'r1' }));
  assert.ok(action('bia', 'kick', { id: 'rui' }));
  assert.equal(action('rui', 'move', { x: 32, y: 10 }), false);
  assert.ok(rooms.leave('bia'));
  assert.equal(latest('host').rooms[1].owner, 'host');
  assert.ok(rooms.join('bia', profile('Bia')));
  assert.equal(action('bia', 'edit', edit), false);
});

test('bounded rules, private bypass, welcome, reply and locked portal', () => {
  const { action, latest, events, rooms } = setup();
  const lobby = { room: 'lobby', name: 'Átrio', theme: 'noite', locked: false };
  assert.ok(action('bia', 'create', garden));
  assert.ok(action('bia', 'edit', edit));
  const script = 'resposta oi => Opa, {nome}!\nportal verde => Jardim';
  assert.ok(action('host', 'edit', { ...lobby, script }));
  for (const invalid of ['eval()', 'entrada => X\nentrada => Y', 'x'.repeat(1001),
    Array.from({ length: 17 }, (_, i) => 'resposta ' + i + ' => oi').join('\n')]) {
    assert.equal(action('host', 'edit', { ...lobby, script: invalid }), false);
  }
  assert.equal(latest('host').rooms[0].script, script);
  events.length = 0;
  assert.ok(action('rui', 'chat', { text: 'oi', to: 'host' }));
  assert.equal(events.length, 2);
  assert.ok(action('rui', 'chat', { text: 'OI' }));
  assert.equal(events.filter(e => e.text === 'Opa, rui!').length, 2);
  assert.equal(action('rui', 'chat', { text: '/verde' }), false);
  assert.equal(rooms.people.get('rui').room, 'lobby');
  assert.ok(action('bia', 'edit', { ...edit, locked: false }));
  assert.ok(action('rui', 'chat', { text: '/verde' }));
  assert.equal(latest('rui').room, 'r1');
  assert.deepEqual(events.at(-1), { id: 'rui', type: 'notice', text: 'Olá, rui!' });
});

test('recover room definitions without identity, chat or delegated rights', () => {
  let saved;
  global.localStorage = { getItem: () => saved, setItem: (_, s) => { saved = s; } };
  try {
    const { action } = setup();
    assert.ok(action('bia', 'create', garden));
    assert.ok(action('bia', 'chat', { text: 'mensagem' }));
    assert.ok(action('bia', 'edit', edit));
    assert.doesNotMatch(saved, /bia|mensagem|pub/);
    const { latest } = setup();
    const room = latest('host').rooms[1];
    assert.equal(room.owner, 'host');
    assert.equal(room.count, 0);
    assert.equal(room.script, edit.script);
    assert.equal(room.locked, true);
  } finally {
    delete global.localStorage;
  }
});

test('deleting a room moves guests back safely and frees capacity', () => {
  const { action, latest } = setup();
  assert.equal(action('host', 'delete', { room: 'lobby' }), false);
  assert.ok(action('bia', 'create', garden));
  assert.ok(action('rui', 'enter', { room: 'r1' }));
  assert.equal(action('rui', 'delete', { room: 'r1' }), false);
  assert.ok(action('bia', 'delete', { room: 'r1' }));
  for (const id of ['host', 'bia', 'rui']) {
    assert.equal(latest(id).room, 'lobby');
    assert.equal(latest(id).people.length, 3);
    assert.equal(latest(id).rooms.length, 1);
  }
  assert.ok(action('host', 'create', garden));
});
