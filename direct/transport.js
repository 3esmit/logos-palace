// A single-use, out-of-band SDP exchange. The operator keeps a distinct
// reliable data channel for each guest. No signaling server or media tracks.
(() => {
  "use strict";
  const limit = 64 * 1024;
  const encoder = new TextEncoder();
  const label = "palace-direct-v1";

  function encode(type, token, sdp) {
    const bytes = encoder.encode(sdp);
    if (bytes.length > 32768) throw new Error("Código muito longo. Gere outro convite.");
    return "PD1-" + type + "-" + token + "-" + btoa(String.fromCharCode(...bytes));
  }

  function decode(text, type) {
    const error = new Error(type === "C" ? "Cole o convite completo." : "Cole a resposta completa.");
    if (typeof text !== "string" || text.length > limit) throw error;
    const match = /^PD1-([CR])-([a-f0-9]{32})-([A-Za-z0-9+/]+=*)$/.exec(text.replace(/\s/g, ""));
    if (!match || match[1] !== type) throw error;
    let sdp;
    try {
      sdp = new TextDecoder("utf-8", { fatal: true }).decode(
        Uint8Array.from(atob(match[3]), c => c.charCodeAt(0)));
    } catch { throw error; }
    // Only allow a data-only offer or answer, without audio or video.
    if (sdp.length > 32768 || (sdp.match(/^m=/gm) || []).length !== 1 ||
        !/^m=application .*webrtc-datachannel/m.test(sdp) || !/^a=candidate:/m.test(sdp)) throw error;
    return { token: match[2], description: { type: type === "C" ? "offer" : "answer", sdp } };
  }

  class DirectTransport {
    constructor({ onOpen, onClose, onData, onStatus, stun = false, turn = null, relayOnly = false } = {}) {
      this.onOpen = onOpen || (() => {});
      this.onClose = onClose || (() => {});
      this.onData = onData || (() => {});
      this.onStatus = onStatus || (() => {});
      this.iceServers = [];
      if (relayOnly && !turn) throw Error("Informe o servidor TURN para usar somente retransmissão.");
      if (stun && !relayOnly) this.iceServers.push({ urls: "stun:stun.l.google.com:19302" });
      if (turn) {
        const {urls,username,credential} = turn;
        if (!/^turns?:(?:[a-z0-9.-]+|\[[0-9a-f:]+\])(?::[0-9]{1,5})?(?:\?transport=(?:udp|tcp))?$/i.test(urls)
            || !username || !credential)
          throw Error("Confira endereço, usuário e senha temporária do TURN.");
        this.iceServers.push({urls,username,credential});
      }
      this.relayOnly = relayOnly;
      this.links = new Map();
      this.pending = null;
      this.destroyed = false;
    }

    _create(id, token) {
      if (this.destroyed) throw new Error("Sessão encerrada.");
      if (typeof RTCPeerConnection !== "function") throw new Error("Este navegador não oferece WebRTC.");
      const pc = new RTCPeerConnection({
        iceServers: this.iceServers, iceTransportPolicy: this.relayOnly ? "relay" : "all"
      });
      const link = { id, token, pc, opened: false };
      this.links.set(id, link);
      const fail = message => {
        if (this.links.get(id) !== link) return;
        this.close(id);
        this.onStatus(message);
      };
      link.timer = setTimeout(() => fail("Tempo esgotado. Troque um novo convite."), 300000);
      pc.onconnectionstatechange = () => {
        clearTimeout(link.reconnect);
        if (pc.connectionState === "disconnected") {
          link.reconnect = setTimeout(() => fail("Conexão interrompida."), 15000);
        } else if (["failed", "closed"].includes(pc.connectionState)) {
          fail("Conexão indisponível. Confira a rede ou configure TURN e gere outro convite.");
        }
      };
      const bind = channel => {
        if (link.channel || channel.label !== label || this.links.get(id) !== link) {
          channel.close();
          return;
        }
        link.channel = channel;
        channel.onopen = () => {
          if (this.links.get(id) !== link || link.opened) return;
          link.opened = true;
          clearTimeout(link.timer);
          if (this.pending === link) this.pending = null;
          this.onOpen(id);
        };
        channel.onclose = () => fail("Conexão encerrada.");
        channel.onerror = () => fail("Falha no canal de dados. Troque um novo convite.");
        channel.onmessage = ({ data }) => {
          if (this.links.get(id) !== link) return;
          let value;
          try {
            if (typeof data !== "string" || data.length > limit || encoder.encode(data).length > limit)
              throw new Error();
            value = JSON.parse(data);
            if (!value || typeof value !== "object" || Array.isArray(value)) throw new Error();
          } catch {
            fail("Conexão encerrada por mensagem inválida.");
            return;
          }
          this.onData(id, value);
        };
      };
      pc.ondatachannel = event => bind(event.channel);
      if (id !== "host") bind(pc.createDataChannel(label));
      return link;
    }

    async _code(link, type) {
      const { pc, id, token } = link;
      try {
        await pc.setLocalDescription(type === "C" ? await pc.createOffer() : await pc.createAnswer());
        if (pc.iceGatheringState !== "complete") {
          await new Promise(resolve => {
            const done = () => {
              clearTimeout(timer);
              pc.onicegatheringstatechange = null;
              link.cancel = null;
              resolve();
            };
            const timer = setTimeout(done, 9000);
            link.cancel = done;
            pc.onicegatheringstatechange = () => {
              if (pc.iceGatheringState === "complete") done();
            };
          });
        }
        if (this.links.get(id) !== link) throw new Error("Convite cancelado.");
        if (!/^a=candidate:/m.test(pc.localDescription.sdp))
          throw new Error(this.relayOnly ? "O TURN não respondeu. Confira o endereço, as credenciais e a rede." : "Nenhum endereço disponível. Confira a rede e as permissões do navegador.");
        if (this.relayOnly && !/ typ relay /m.test(pc.localDescription.sdp))
          throw new Error("Não foi possível obter um endereço de retransmissão.");
        return encode(type, token, pc.localDescription.sdp);
      } catch (error) {
        if (this.links.get(id) === link) this.close(id);
        if (error instanceof DOMException) throw new Error("Não foi possível criar o código WebRTC.");
        throw error;
      }
    }

    async invite() {
      if (this.links.has("host")) throw new Error("Apenas o operador pode convidar.");
      if (this.pending) this.close(this.pending.id);
      if (this.links.size >= 16) throw new Error("Limite de 16 convidados atingido.");
      const token = Array.from(crypto.getRandomValues(new Uint8Array(16)),
        n => n.toString(16).padStart(2, "0")).join("");
      const link = this._create("p" + token, token);
      this.pending = link;
      return this._code(link, "C");
    }

    async accept(offer) {
      const { token, description } = decode(offer, "C");
      if (this.links.size && !this.links.has("host")) throw new Error("Saia do palácio atual antes de entrar.");
      this.close("host");
      const link = this._create("host", token);
      try {
        await link.pc.setRemoteDescription(description);
      } catch {
        if (this.links.get("host") === link) this.close("host");
        throw new Error("Convite inválido. Peça outro ao operador.");
      }
      return this._code(link, "R");
    }

    async finish(reply) {
      const link = this.pending;
      if (!link) throw new Error("Não há convite pendente. Gere outro convite.");
      const { token, description } = decode(reply, "R");
      if (token !== link.token) throw new Error("A resposta pertence a outro convite.");
      if (link.finishing) throw new Error("Conexão em andamento.");
      link.finishing = true;
      try {
        await link.pc.setRemoteDescription(description);
      } catch {
        link.finishing = false;
        throw new Error("Resposta inválida. Confira o código recebido.");
      }
      if (this.pending === link) this.pending = null;
    }

    send(id, object) {
      const channel = this.links.get(id)?.channel;
      if (channel?.readyState !== "open" || !object || typeof object !== "object" || Array.isArray(object))
        return false;
      try {
        const text = JSON.stringify(object);
        if (!text || text.length > limit || encoder.encode(text).length > limit) return false;
        if (channel.bufferedAmount > 16 * limit) {
          this.close(id);
          this.onStatus("Conexão lenta demais. Troque um novo convite.");
          return false;
        }
        channel.send(text);
        return true;
      } catch { return false; }
    }

    close(id) {
      const link = this.links.get(id);
      if (!link) return;
      this.links.delete(id);
      if (this.pending === link) this.pending = null;
      clearTimeout(link.timer);
      clearTimeout(link.reconnect);
      link.cancel?.();
      link.channel?.close();
      link.pc.close();
      if (link.opened) this.onClose(id);
    }

    destroy() {
      this.destroyed = true;
      for (const id of [...this.links.keys()]) this.close(id);
    }
  }

  globalThis.DirectTransport = DirectTransport;
})();
