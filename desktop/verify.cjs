'use strict';
const {createHash} = require('node:crypto');
const {createReadStream, existsSync, readdirSync, writeFileSync} = require('node:fs');
const {join} = require('node:path');

async function verify() {
  const expected = {linux: ['deb', 'AppImage'], darwin: ['dmg'], win32: ['exe']}[process.platform];
  const artifacts = readdirSync('dist');
  const hashes = [];
  for (const extension of expected) {
    const names = artifacts.filter(name => name.startsWith('Palace-Direto-') && name.endsWith('.' + extension));
    if (names.length !== 1) throw Error('Expected one .' + extension + ' installer in dist.');
    const hash = createHash('sha256');
    for await (const chunk of createReadStream(join('dist', names[0]))) hash.update(chunk);
    hashes.push(hash.digest('hex') + '  ' + names[0]);
  }
  if (!existsSync('README.md')) throw Error('Desktop usage notes missing.');
  writeFileSync(join('dist', 'SHA256SUMS'),hashes.join('\n') + '\n');
}
verify().catch(e=>{console.error(e.message);process.exitCode=1;});
