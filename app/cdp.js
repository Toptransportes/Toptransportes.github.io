(async()=>{const l=await(await fetch('http://127.0.0.1:9333/json')).json();const w=new WebSocket(l.find(x=>x.type==='page').webSocketDebuggerUrl);
w.onopen=()=>w.send(JSON.stringify({id:1,method:'Runtime.evaluate',params:{expression:process.argv[2],returnByValue:true}}));
w.onmessage=m=>{const r=JSON.parse(m.data).result;console.log(r.exceptionDetails?'ERRO '+JSON.stringify(r.exceptionDetails.exception):r.result.value);process.exit()};setTimeout(()=>{console.log('sem resposta');process.exit(1)},10000)})().catch(e=>{console.log('ERRO',e.message);process.exit(1)})
