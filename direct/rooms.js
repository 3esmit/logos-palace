// One instance on the operator's device. Only the transport supplies sender IDs.
class PalaceRooms {
  static storageKey = 'palace.direct.rooms.v1';

  constructor(send) {
    this.send = send;
    this.people = new Map();
    this.rooms = new Map();
    this.rooms.set('lobby', {
      id: 'lobby', owner: 'host', name: 'Átrio', theme: 'noite', locked: false, script: ''
    });
    try {
      const saved = JSON.parse(localStorage.getItem(PalaceRooms.storageKey));
      if (!Array.isArray(saved)) return;
      for (const row of saved.slice(0, 16)) {
        if (!row || typeof row.id !== 'string' || !/^(lobby|r\d{1,3})$/.test(row.id)) continue;
        const room = this.definition(row.id, 'host', row);
        if (room) this.rooms.set(row.id, room);
      }
    } catch {
      // File URLs and private browsing may have no persistent storage.
    }
  }

  save() {
    try {
      const rooms = Array.from(this.rooms.values(), ({ id, name, theme, locked, script }) =>
        ({ id, name, theme, locked, script }));
      localStorage.setItem(PalaceRooms.storageKey, JSON.stringify(rooms));
    } catch {
      this.notice('host', 'Sem armazenamento local. As salas vão durar só até fechar esta janela.');
    }
  }

  clean(value, limit) {
    if (typeof value !== 'string' || value.length > limit * 2 ||
        /[\u0000-\u001f\u007f-\u009f\u202a-\u202e\u2066-\u2069\ud800-\udfff]/u.test(value)) return '';
    const text = value.trim().normalize('NFC');
    return [...text].length <= limit ? text : '';
  }

  key(value) {
    return value.toLocaleLowerCase('pt-BR').normalize('NFC');
  }

  profile(id, data) {
    const name = this.clean(data?.name, 32);
    if (!name || [...this.people.values()].some(p =>
      p.id !== id && this.key(p.name) === this.key(name))) return null;
    const color = typeof data.color === 'string' && /^#[a-f\d]{6}$/i.test(data.color)
      ? data.color : '#8775ee';
    return { name, color, face: this.clean(data.face, 8) || '🙂',
      hat: this.clean(data.hat, 8), glasses: this.clean(data.glasses, 8) };
  }

  // This is a closed grammar. No expressions, recursion or access to browser APIs.
  rules(source) {
    // Leave space for all 16 scripts and 17 profiles in a 64 KiB state update.
    if (typeof source !== 'string' || source.length > 1000 ||
        new TextEncoder().encode(JSON.stringify(source)).length > 2400) return null;
    const rules = new Map();
    for (const line of source.split('\n')) {
      if (!line.trim()) continue;
      const split = line.indexOf('=>');
      if (split < 0 || rules.size >= 16) return null;
      const command = this.key(this.clean(line.slice(0, split), 80));
      const text = this.clean(line.slice(split + 2), command.startsWith('portal ') ? 40 : 240);
      if (!text || rules.has(command) ||
          !/^(entrada|resposta \S.*|portal [\p{L}\p{N}_-]+)$/u.test(command)) return null;
      rules.set(command, text);
    }
    return rules;
  }

  definition(id, owner, data) {
    const name = this.clean(data.name, 40);
    if (!name || [...this.rooms.values()].some(r =>
      r.id !== id && this.key(r.name) === this.key(name))) return null;
    if (!['noite', 'praia', 'jardim'].includes(data.theme) ||
        typeof data.locked !== 'boolean' || (id === 'lobby' && data.locked) ||
        !this.rules(data.script)) return null;
    return { id, owner, name, theme: data.theme, locked: data.locked, script: data.script };
  }

  notice(id, text) {
    this.send(id, { type: 'notice', text });
    return false;
  }

  broadcast(onlyRoom) {
    const groups = new Map([...this.rooms.keys()].map(id => [id, []]));
    for (const { room, ...person } of this.people.values()) groups.get(room).push(person);
    for (const { id, room } of this.people.values()) {
      if (onlyRoom && onlyRoom !== room) continue;
      const rooms = Array.from(this.rooms.values(), r => ({
        ...r, count: groups.get(r.id).length,
        script: id === 'host' || r.owner === id ? r.script : ''
      }));
      this.send(id, { type: 'state', me: id, room, rooms, people: groups.get(room) });
    }
  }

  join(id, data) {
    if (typeof id !== 'string' || !id || id.length > 80 || this.people.has(id)) return false;
    const profile = this.profile(id, data);
    if (!profile) return this.notice(id, 'Escolha um nome disponível de até 32 caracteres.');
    if (typeof data.pub !== 'string' || !/^B[A-P][A-Za-z0-9+/]{85}=$/.test(data.pub))
      return this.notice(id, 'Chave de conversa privada inválida.');
    const person = { id, ...profile, pub: data.pub, room: '' };
    this.people.set(id, person);
    return this.enter(person, 'lobby');
  }

  leave(id) {
    if (!this.people.delete(id)) return false;
    for (const room of this.rooms.values()) {
      if (room.owner === id) room.owner = 'host';
    }
    this.broadcast();
    return true;
  }

  place(person, roomId) {
    const occupants = [...this.people.values()].filter(p => p.room === roomId);
    for (let i = 0; i < 20; i++) {
      const x = 14 + (i % 5) * 18;
      const y = 25 + Math.floor(i / 5) * 19;
      if (!occupants.some(p => Math.abs(x - p.x) < 9 && Math.abs(y - p.y) < 9)) {
        Object.assign(person, { room: roomId, x, y });
        return;
      }
    }
    Object.assign(person, { room: roomId, x: 50, y: 50 });
  }

  enter(person, roomId) {
    const room = this.rooms.get(roomId);
    if (!room) return this.notice(person.id, 'Sala indisponível.');
    if (person.room === roomId) return true;
    if (room.locked && person.id !== 'host' && person.id !== room.owner)
      return this.notice(person.id, 'A sala está trancada.');
    this.place(person, roomId);
    this.broadcast();
    const welcome = this.rules(room.script).get('entrada');
    if (welcome) this.notice(person.id, welcome.replaceAll('{nome}', () => person.name));
    return true;
  }

  chat(person, data) {
    const { id, room, name } = person;
    const message = { type: 'message', from: id, name, text: data.text };
    if (data.to !== undefined && data.to !== '') {
      const recipient = this.people.get(data.to);
      if (!recipient || recipient.room !== room || recipient === person)
        return this.notice(id, 'O destinatário não está disponível nesta sala.');
      // Treat the encrypted envelope as opaque. Never pass it to room scripts.
      if (typeof data.text !== 'string' || data.text.length > 3000 ||
          !/^[A-Za-z0-9+/]+={0,2}$/.test(data.text)) return false;
      message.to = recipient.id;
      this.send(recipient.id, message);
      this.send(id, message);
      return true;
    }
    message.text = this.clean(data.text, 500);
    if (!message.text) return this.notice(id, 'Escreva uma mensagem de até 500 caracteres.');
    const rules = this.rules(this.rooms.get(room).script);
    const key = this.key(message.text);
    if (key.startsWith('/') && rules.has('portal ' + key.slice(1))) {
      const destination = this.key(rules.get('portal ' + key.slice(1)));
      const target = [...this.rooms.values()].find(r => this.key(r.name) === destination);
      return this.enter(person, target?.id);
    }
    const response = rules.get('resposta ' + key);
    for (const peer of this.people.values()) {
      if (peer.room !== room) continue;
      this.send(peer.id, message);
      if (response) this.notice(peer.id, response.replaceAll('{nome}', () => name));
    }
    return true;
  }

  action(id, data) {
    const person = this.people.get(id);
    if (!person || !data || typeof data !== 'object') return false;
    switch (data.type) {
      case 'move':
        if (![data.x, data.y].every(Number.isFinite)) return false;
        person.x = Math.min(96, Math.max(4, data.x));
        person.y = Math.min(92, Math.max(8, data.y));
        this.broadcast(person.room);
        return true;
      case 'profile': {
        const profile = this.profile(id, data);
        if (!profile) return this.notice(id, 'Escolha um nome disponível de até 32 caracteres.');
        Object.assign(person, profile);
        this.broadcast(person.room);
        return true;
      }
      case 'chat': return this.chat(person, data);
      case 'enter': return this.enter(person, data.room);
      case 'create': {
        if (this.rooms.size >= 16) return this.notice(id, 'Limite de 16 salas atingido.');
        let index = 1;
        while (this.rooms.has('r' + index)) index++;
        const room = this.definition('r' + index, id, {
          name: data.name, theme: data.theme, locked: false, script: ''
        });
        if (!room) return this.notice(id, 'Escolha um tema e um nome disponível de até 40 caracteres.');
        this.rooms.set(room.id, room);
        this.save();
        return this.enter(person, room.id);
      }
      case 'edit': {
        const room = this.rooms.get(data.room);
        if (!room || (id !== 'host' && id !== room.owner))
          return this.notice(id, 'Somente o criador ou o anfitrião pode editar esta sala.');
        const next = this.definition(room.id, room.owner, data);
        if (!next) return this.notice(id, 'Confira o nome, o tema e as regras. O átrio deve ficar aberto.');
        this.rooms.set(room.id, next);
        this.save();
        this.broadcast();
        return true;
      }
      case 'delete': {
        const room = this.rooms.get(data.room);
        if (!room || room.id === 'lobby' || (id !== 'host' && id !== room.owner))
          return this.notice(id, 'Você não pode excluir esta sala.');
        const displaced = [...this.people.values()].filter(p => p.room === room.id);
        for (const peer of displaced) this.place(peer, 'lobby');
        this.rooms.delete(room.id);
        this.save();
        this.broadcast();
        for (const peer of displaced)
          this.notice(peer.id, 'A sala foi excluída. Você voltou à sala de entrada.');
        return true;
      }
      case 'kick': {
        const target = this.people.get(data.id);
        if (!target || target === person || target.id === 'host' ||
            (id !== 'host' && this.rooms.get(target.room).owner !== id))
          return this.notice(id, 'Você não pode remover esse participante.');
        this.notice(target.id, 'Você foi removido da sessão.');
        return this.leave(target.id);
      }
      default: return false;
    }
  }
}

if (typeof module !== 'undefined' && module.exports) module.exports = PalaceRooms;
