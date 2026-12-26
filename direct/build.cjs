const fs = require('node:fs');
const path = require('node:path');
const read = name => fs.readFileSync(path.join(__dirname,name),'utf8');
const result = read('index.html').replace(/\/\*(APP|TRANSPORT|ROOMS)\*\//g, (_,file) => read(file.toLowerCase()+'.js'));
fs.writeFileSync(process.argv[2] || 'Palace-Direto.html',result);
