'use strict';
const field = document.getElementById('invite');
const error = document.getElementById('error');
const button = document.querySelector('button');
field.addEventListener('input', () => { error.textContent = ''; });
document.querySelector('form').addEventListener('submit', event => {
  event.preventDefault();
  const url = PalaceInvite.parse(field.value);
  if (!url) {
    error.textContent = 'Use o link completo do Palace Direto, incluindo o trecho depois de #.';
    field.select();
    return;
  }
  button.textContent = 'Abrindo a sala…';
  button.disabled = true;
  location.replace(url);
});
