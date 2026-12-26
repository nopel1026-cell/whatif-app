// Checks CORS and TLS in Chrome without sending any user inputs.
import {createServer} from 'node:http';
import {spawn} from 'node:child_process';
import {existsSync} from 'node:fs';
import {resolve} from 'node:path';

const chrome = ['C:/Program Files/Google/Chrome/Application/chrome.exe', 'C:/Program Files (x86)/Google/Chrome/Application/chrome.exe'].find(existsSync);
if (!chrome) throw new Error('Google Chrome not found');
const body = `<!doctype html><html><body>WAIT<script>
fetch('https://open.er-api.com/v6/latest/USD').then(r=>r.json()).then(x=>{
 const codes=['RUB','UYU','MNT','AUD','USD','GBP','ZAR','PLN','NZD','CAD','CNY'];
 document.body.textContent=x.result==='success'&&codes.every(c=>typeof x.rates[c]==='number'&&x.rates[c]>0)?'RATE_CHECK_OK':'RATE_CHECK_INCOMPLETE';
}).catch(()=>document.body.textContent='RATE_CHECK_FAILED');</script></body></html>`;
const server = createServer((_, response) => {response.writeHead(200, {'Content-Type': 'text/html'}); response.end(body);});
await new Promise(done => server.listen(0, '127.0.0.1', done));
const port = server.address().port;
const browser = spawn(chrome, ['--headless=new', '--disable-gpu', '--no-first-run', '--disable-extensions', '--virtual-time-budget=12000', `--user-data-dir=${resolve('.tools/chrome-rate-verify')}`, '--dump-dom', `http://127.0.0.1:${port}/`], {stdio: ['ignore', 'pipe', 'ignore']});
let output = '';
browser.stdout.setEncoding('utf8');
browser.stdout.on('data', chunk => output += chunk);
const code = await new Promise(done => browser.on('close', done));
server.close();
if (code !== 0 || !/<body>\s*RATE_CHECK_OK\s*<\/body>/i.test(output)) {
  console.error('Chrome could not confirm an HTTPS/CORS response containing all 11 currencies.');
  process.exitCode = 1;
} else {
  console.log('Chrome fetched the provider response over HTTPS with CORS and all 11 currencies.');
}
