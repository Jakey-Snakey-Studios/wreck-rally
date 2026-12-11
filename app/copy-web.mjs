// Copies the web game into www/ for the iPhone and iPad build. Run: npm run sync
// Everything the game loads goes in (index.html, dr/, tex/, vx/, sounds, icons).
// Left out: the app folder itself, build tools, notes, and the studio developer tools,
// which are replaced by an empty file so the App Store build has no hidden test menu.
import {cpSync,rmSync,mkdirSync,writeFileSync,readdirSync,statSync} from 'node:fs';
import {join} from 'node:path';
const SRC=process.argv[2]||'..';
const SKIP=new Set(['app','tools','store','.git','.github','.nojekyll','node_modules','codemagic.yaml','jss-dev.js','sw.js']);
rmSync('www',{recursive:true,force:true});mkdirSync('www');
cpSync(SRC,'www',{recursive:true,filter:s=>{const n=s.replace(/\\/g,'/').split('/').pop();return !SKIP.has(n)&&!n.endsWith('.md')}});
writeFileSync('www/jss-dev.js','/* developer tools are left out of the App Store build */\n');
const size=d=>readdirSync(d).reduce((a,f)=>{const p=join(d,f),s=statSync(p);return a+(s.isDirectory()?size(p):s.size)},0);
console.log('Copied',SRC,'to www:',(size('www')/1048576).toFixed(1),'MB');
