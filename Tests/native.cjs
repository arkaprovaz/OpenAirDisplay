const {spawn} = require("node:child_process");
const {createInterface} = require("node:readline");
const {once} = require("node:events");
const assert = require("node:assert/strict");
const path = require("node:path");
process.env.PLAYWRIGHT_BROWSERS_PATH = path.resolve(".build/browsers");
const {chromium} = require(process.env.PLAYWRIGHT_PATH || "../.build/playwright/index.js");
const delay = ms => new Promise(resolve => setTimeout(resolve,ms));

async function run() {
  const host = spawn(".build/test-synthetic", [], {stdio:["pipe","ignore","inherit","pipe"]});
  const pipe = createInterface({input:host.stdio[3]});
  const status = async () => {
    const line = once(pipe,"line");
    host.stdin.write("s");
    const [data] = await Promise.race([line,delay(3000).then(()=>{throw Error("No response from test host")})]);
    return JSON.parse(data);
  };
  let browser;
  try {
    const {URL:url} = await status();
    async function pending(kind) {
      for (let i=0;i<100;i++){
        const state=await status();
        if(state.Pending) {
          assert(!state.Code && state.Pending.Match.length===4 && !state.Pending.Decided);
          assert(state.Pending.Kind.includes(kind));
          return state.Pending;
        }
        await delay(60);
      }
      throw Error("Waiting request missing");
    }
    host.stdin.write("m");
    async function receiver(deny,declined=false) {
      const code=(await status()).Code;
      const rx=spawn(".build/test-native",[],{stdio:["pipe","inherit","inherit"]});
      const finish=once(rx,"exit");
      rx.stdin.end(JSON.stringify({url,code:deny?(code[0]==="0"?"1":"0")+code.slice(1):code,deny,declined})+"\n");
      const [exit]=await finish;
      assert.equal(exit,0,"native receiver test failed");
    }
    await receiver(true);
    assert((await status()).Slots.every(s=>!s.ID),"slot release");
    console.log("Incorrect code rejected without a slot");
    assert(!(await status()).Pending);
    const denied=receiver(false,true);
    await pending("Mac app");
    await delay(680);
    assert((await status()).Slots.every(s=>!s.ID && !s.Sent));
    host.stdin.write("d");
    await denied;
    console.log("PASS native host denial, no preapproval slot or frames");
    browser = await chromium.launch({headless:true,channel:"chromium",args:["--disable-backgrounding-occluded-windows","--disable-renderer-backgrounding"]});
    async function newPage() {
      const p=await browser.newPage({screen:{width:1920,height:1080},viewport:{width:1280,height:720}});
      await p.addInitScript(()=>{
        const PC=window.RTCPeerConnection;
        window.RTCPeerConnection=class extends PC {
          constructor(...args) { super(...args); window.testPeer=this; }
        };
      });
      await p.goto(url);
      return p;
    }
    async function join(p,slot,decision="a") {
      const reply=p.waitForResponse(r=>r.url()===url+"/request",{timeout:8000});
      await p.locator("#code").fill((await status()).Code);
      await p.locator("#code").press("Enter");
      const response=await reply;
      if(!slot) {
        assert.equal(response.status(),409);
        await p.getByText("All displays are in use",{exact:false}).waitFor({timeout:3000});
        return;
      }
      assert.equal(response.status(),202);
      const prompt=await pending("Chrome");
      await p.locator("#approval").waitFor({timeout:3000});
      assert((await p.locator("#match").textContent())===prompt.Match);
      assert(!await p.evaluate(()=>document.querySelector("#video").srcObject));
      assert(!(await status()).Slots[slot-1].ID);
      if(decision==="c") {
        await p.locator("#cancel").click();await delay(320);
        assert(!(await status()).Pending);
        return;
      }
      if(decision==="d") {
        await delay(650);
        assert((await status()).Slots.every(s=>!s.ID && !s.Sent));
        host.stdin.write("d");
        await p.getByText("declined",{exact:false}).waitFor({timeout:3000});
        return;
      }
      const result=p.waitForResponse(r=>r.url()===url+"/approval" && r.status()===200,{timeout:8000});
      host.stdin.write("a");
      assert.equal((await (await result).json()).slot,slot);
      await p.waitForFunction(()=>document.getElementById("video").videoWidth===1920 && document.getElementById("video").videoHeight===1080,null,{timeout:9000});
    }
    const pages=await Promise.all([newPage(),newPage(),newPage()]);
    await join(pages[0],1,"d");
    await join(pages[0],1,"c");
    console.log("PASS browser matched number, blocked video, denial, cancellation and retry");
    await join(pages[0],1);
    await join(pages[1],2);
    const rx=receiver(false);
    rx.catch(()=>{});
    await pending("Mac app");
    await delay(560);
    assert(!(await status()).Slots[2].ID);
    host.stdin.write("a");
    let state;
    for(let i=0;i<60;i++){
      await delay(120);
      state=await status();
      if(state.Slots[2].Sent>10)break;
    }
    assert.equal(state.Slots.length,3);
    assert(state.Slots.every(s=>s.Connected && s.Sent>0 && s.Width===1920 && s.Height===1080));
    assert.equal(new Set(state.Slots.map(s=>s.IP)).size,1);
    assert.equal(new Set(state.Slots.map(s=>s.ID)).size,3);
    await join(pages[2],0);
    console.log("PASS three same-IP sessions, native in slot 3 and fourth rejected");
    const sample=async()=>Promise.all(pages.slice(0,2).map(p=>p.evaluate(async()=>{
      const stats=await window.testPeer.getStats();
      const video=document.getElementById("video");
      const cv=document.createElement("canvas");cv.width=cv.height=1;
      const ctx=cv.getContext("2d");ctx.drawImage(video,0,0,1,1);
      const inbound=[...stats.values()].find(s=>s.type==="inbound-rtp" && s.kind==="video");
      return [inbound.framesDecoded,inbound.timestamp,...ctx.getImageData(0,0,1,1).data];
    })));
    const before=await sample();
    const start=performance.now();
    const sent=(await status()).Slots;
    await delay(4800);
    const after=await sample();
    const end=(await status()).Slots;
    const elapsed=(performance.now()-start)/1000;
    console.log("Three simultaneous 1080p host rates",end.map((s,i)=>((s.Sent-sent[i].Sent)/elapsed).toFixed(1)));
    for(let i=0;i<2;i++){
      const delta=after[i][0]-before[i][0];
      assert(delta>60);
      assert(i===0 ? after[i][2]>after[i][4] : after[i][4]>after[i][2]);
      console.log("Browser",i+1,"1920x1080 decoded fps",(1000*delta/(after[i][1]-before[i][1])).toFixed(1));
    }
    let previous=end;
    for (const action of ["p","r","p","e","p","n","p"]) {
      host.stdin.write(action);
      await delay(420);
      const live=(await status()).Slots;
      assert(live.every((row,i)=>row.ID===previous[i].ID && row.Connected && row.Sent>previous[i].Sent));
      previous=live;
    }
    console.log("PASS all three streams advanced during the prompt and after Return, Escape and No");
    host.stdin.write("y");
    await delay(400);
    const sparse=(await status()).Slots;
    assert(!sparse[0].ID && sparse[1].Connected && sparse[2].Connected);
    await join(pages[2],1);
    const again=(await status()).Slots;
    assert(again[0].ID!==end[0].ID && again[0].ID!==0);
    for(let i=1;i<=2;i++)assert(again[i].ID===end[i].ID && again[i].Sent>end[i].Sent);
    console.log("PASS host disconnected slot 1, released and reused while slots 2 and 3 continued");
    await rx;
    await delay(500);
    const final=(await status()).Slots;
    assert(!final[2].ID && final[1].Connected && final[0].Connected);
    await Promise.all(pages.slice(1).map(p=>p.locator("#leave").click()));
    await delay(500);
    await browser.close();
    assert((await status()).Slots.every(s=>!s.ID),"slot release");
    console.log("PASS native playback, resize and independent leave");
    for (const mode of ["manual","automatic"]) {
      if(mode==="automatic") host.stdin.write("u");
      const flow=spawn(".build/test-client-flow",[],{stdio:["pipe","inherit","inherit"]});
      const finish=once(flow,"exit");
      flow.stdin.end(JSON.stringify({url,mode,code:(await status()).Code})+"\n");
      if(mode==="manual") {
        await pending("Mac app");
        await delay(800);
        host.stdin.write("a");
      }
      const [exit]=await finish;
      assert.equal(exit,0,"Swift receive flow failed");
      await delay(750);
      assert((await status()).Slots.every(s=>!s.ID),"model did not release slot");
      console.log("PASS native",mode,"pairing and cleanup");
    }
  } finally {
    host.stdin.end("q");await browser?.close();
  }
}
run().catch(e=>{ console.error(e.name,e.message.split("\n")[0]);process.exitCode=1; });
