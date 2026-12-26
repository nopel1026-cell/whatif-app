// Local Android emulator development only. Forward the public rate feed over adb reverse.
import {createServer} from 'node:http';
const server=createServer(async(req,res)=>{
 if(req.method!=='GET'||req.url!=='/rates'){res.writeHead(404).end();return;}
 try{
  const r=await fetch('https://open.er-api.com/v6/latest/USD',{signal:AbortSignal.timeout(8000)});
  if(!r.ok)throw Error('upstream');
  res.writeHead(200,{'Content-Type':'application/json','Cache-Control':'no-store'});
  res.end(await r.text());
 }catch{res.writeHead(503).end();}
});
server.listen(18743,'127.0.0.1');
