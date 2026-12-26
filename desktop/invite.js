'use strict';

// The shared HTTPS invitation is the only remote entry point. The access
// fragment is supplied by a person at runtime, never baked into the bundle.
const PalaceInvite = (() => {
  const origin = 'https://palace-direto.adoredknoll5.chatgpt.site';
  function parse(input) {
    if (typeof input !== 'string') return null;
    const value = input.trim();
    if (!value.startsWith(origin + '/#')) return null;
    const key = value.slice(origin.length + 2);
    return /^[a-f0-9]{64}$/.test(key) ? value : null;
  }
  return Object.freeze({origin, parse});
})();
if (typeof module !== 'undefined') module.exports = PalaceInvite;
