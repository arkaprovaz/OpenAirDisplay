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
    const [data] = await Promise.race([line,delay(2000).then(()=>{throw Error("No response from test host")})]);
    return JSON.parse(data);
  };
  let browser;
  try {
    const {URL:url,Code:first} = await status();
    browser = await chromium.launch({headless:true,channel:"chromium",args:["--disable-backgrounding-occluded-windows","--disable-renderer-backgrounding"]});
    const page = async (colorScheme,width,height) => {
      const mac=colorScheme==="light";
      const spec=mac ? {width:1280,height:832} : {width:1536,height:864};
      const p = await browser.newPage({colorScheme,viewport:{width,height},screen:spec,
        deviceScaleFactor:mac?2:1.25,reducedMotion:"reduce"});
      // Emulate an OS screen independent of the window, even when the
      // automation driver resets screen dimensions on viewport changes.
      await p.addInitScript(spec=>{
        window.panel = spec;
        for (const key of ["width","height"]) Object.defineProperty(screen,key,{get:()=>window.panel[key]});
      },spec);
      p.setDefaultTimeout(5500);
      p.on("pageerror",e=>console.log("JS error",e.name));
      p.on("response",res=>{if (res.url().endsWith("/request") || res.url().endsWith("/size")) console.log(new URL(res.url()).pathname,"HTTP",res.status());});
      await p.addInitScript(() => {
        const NativePeer = window.RTCPeerConnection;
        window.RTCPeerConnection = class extends NativePeer {
          constructor(...args) { super(...args); window.testPeer=this; }
        };
      });
      await p.goto(url);
      assert.equal(await p.title(),"OpenAirDisplay");
      return p;
    };
    const a=await page("light",1024,720), b=await page("dark",375,720);
    for (const [p,name] of [[a,"light"],[b,"dark"]]) {
      await p.screenshot({path:".build/"+name+".png"});
      for (const [width,height] of [[320,570],[375,660],[667,375],[768,768],[1024,768],[1440,900]]) {
        await p.setViewportSize({width,height});
        for(const scale of [100,200]) {
          const passed = await p.evaluate(scale=>{
            document.documentElement.style.fontSize=scale+"%";
            return document.documentElement.scrollWidth<=innerWidth &&
              ["join","code"].every(id=>document.getElementById(id).getBoundingClientRect().height>=44);
          },scale);
          assert(passed, name+" "+width+" at "+scale+"%");
        }
      }
      await p.evaluate(()=>document.documentElement.style.removeProperty("font-size"));
      await p.setViewportSize({width:1024,height:720});
    }
    for (const p of [a,b]) {
      await p.emulateMedia({contrast:"more",reducedMotion:"reduce"});
      await p.locator("#code").focus();
      await p.keyboard.press("Tab");
      assert(await p.locator("#join").evaluate(el => document.activeElement === el &&
        getComputedStyle(el).outlineStyle !== "none"));
      const contrast = await p.evaluate(()=>{
        const lum = value => {
          const rgb=value.match(/[0-9.]+/g).slice(0,3).map(Number).map(n=>n/255)
            .map(n=>n<=.04045 ? n/12.92 : ((n+.055)/1.055)**2.4);
          return rgb[0]*.2126+rgb[1]*.7152+rgb[2]*.0722;
        };
        const ratio=(a,b)=>(Math.max(a,b)+.05)/(Math.min(a,b)+.05);
        const bg=lum(getComputedStyle(document.documentElement).backgroundColor);
        return ["label",".intro",".note","#join","#code"].map(s=>{
          const style=getComputedStyle(document.querySelector(s));
          return ratio(lum(style.color),s[0]==="#"?lum(style.backgroundColor):bg);
        });
      });
      assert(Math.min(...contrast)>=4.5);
      await p.emulateMedia({contrast:"no-preference"});
    }
    console.log("Light/dark size checks, increased contrast and keyboard focus passed");
    async function pair(p,value) {
      await p.locator("#code").fill(value);
      await p.locator("#code").press("Enter");
    }
    await pair(a,"123");
    await a.getByText("Enter all eight",{exact:false}).waitFor();
    await pair(a,first==="00000000"?"11111111":"00000000");
    await a.getByText("didn’t match",{exact:false}).waitFor();
    await a.screenshot({path:".build/error.png"});
    assert((await status()).Slots.every(s=>!s.ID));
    await pair(a,first.slice(0,4)+" "+first.slice(4));
    async function connected(p) {
      try { await p.locator("#viewer").waitFor({timeout:12000}); }
      catch {
        console.log(await p.locator("#message").textContent(),(await status()).Slots.map(({Connected,Sent})=>({Connected,Sent})));
        throw Error("No video");
      }
    }
    await connected(a);
    const second=(await status()).Code;
    assert(second!==first);
    await pair(b,first);
    await b.getByText("didn’t match",{exact:false}).waitFor();
    await pair(b,second);
    await connected(b);
    const expectVideo = async (p,width,height) => {
      try {
        await p.waitForFunction(([w,h])=>{
          const v=document.getElementById("video");
          return v.videoWidth===w && v.videoHeight===h;
        },[width,height],{timeout:8500});
      } catch {
        console.log("Expected",width,height,"observed",await p.evaluate(()=>{
          const v=document.getElementById("video");
          return [v.videoWidth,v.videoHeight,innerWidth,innerHeight,devicePixelRatio];
        }),(await status()).Slots.map(({Width,Height,Sent})=>({Width,Height,Sent})));
        throw Error("Decoded dimensions mismatch");
      }
      console.log("Decoded",width,height);
    };
    await expectVideo(a,2560,1664);
    await expectVideo(b,1920,1080);
    const mediaPorts = new Set();
    for (const p of [a,b]) {
      const port = await p.evaluate(async () => {
        const stats = await window.testPeer.getStats();
        const transport = [...stats.values()].find(s => s.type === "transport" && s.selectedCandidatePairId);
        const pair = stats.get(transport.selectedCandidatePairId);
        const remote = stats.get(pair.remoteCandidateId);
        return pair.state === "succeeded" && remote.protocol === "udp" &&
          remote.candidateType === "host" && remote.address === location.hostname ? remote.port : 0;
      });
      assert(port > 0, "Video must arrive from the same IPv4 address as pairing");
      mediaPorts.add(port);
    }
    assert(mediaPorts.size === 2);
    console.log("Both selected ICE routes match the pairing address with separate UDP ports");
    const slots=(await status()).Slots;
    assert(slots[0].Scale===2 && slots[1].Scale===1);
    await a.setViewportSize({width:1280,height:800});
    await b.setViewportSize({width:1536,height:864});
    for(const p of [a,b]){
      await p.locator("#full").click();
      await p.waitForFunction(()=>document.fullscreenElement===document.getElementById("stage"));
    }
    await expectVideo(a,2560,1600);
    await expectVideo(b,1920,1080);
    for(const p of [a,b])assert(await p.evaluate(()=>{
      const v=document.getElementById("video"), rect=v.getBoundingClientRect();
      return rect.width===innerWidth && rect.height===innerHeight &&
        v.videoWidth*rect.height===v.videoHeight*rect.width && getComputedStyle(v).objectFit==="contain";
    }));
    await b.screenshot({path:".build/stream.png"});
    const sample = p => p.evaluate(async ()=>{
      const stats=await window.testPeer.getStats();
      const inbound=[...stats.values()].find(s=>s.type==="inbound-rtp" && s.kind==="video");
      const video=document.getElementById("video");
      const cv=document.createElement("canvas");
      const ctx=cv.getContext("2d");
      cv.width=1;cv.height=1;
      ctx.drawImage(video,0,0,1,1);
      return [video.videoWidth,video.videoHeight,inbound.framesDecoded,
              ...ctx.getImageData(0,0,1,1).data.slice(0,3),performance.now(),
              inbound.totalDecodeTime,inbound.jitterBufferDelay,inbound.jitterBufferEmittedCount];
    });
    const read = () => Promise.all([a,b].map(sample));
    await delay(1300);
    const before=await read();
    const sentBefore=(await status()).Slots;
    await delay(6000);
    const after=await read();
    const sentAfter=(await status()).Slots;
    after.forEach(([width,height,count,r,g,blue,time],i)=>{
      const seconds=(time-before[i][6])/1000;
      console.log("Display",i+1,width,height,"RGB",r,g,blue,"fps sent",((sentAfter[i].Sent-sentBefore[i].Sent)/seconds).toFixed(1),"decoded fps",((count-before[i][2])/seconds).toFixed(1));
      const timing=(index,n)=>((after[i][index]-before[i][index])*1000/(after[i][n]-before[i][n])).toFixed(2);
      console.log("Decode",timing(7,2),"ms, jitter buffer",timing(8,9),"ms");
      assert(width===(i===0?2560:1920) && height===(i===0?1600:1080) && count>before[i][2]+60);
      assert(i===0 ? r>blue : r<blue);
    });
    for (const p of [a,b]) {
      await p.evaluate(()=>document.exitFullscreen());
      await p.screenshot({path:".build/metrics-"+(p===a?"mac":"win")+".png"});
      assert((await p.locator("#timing").textContent()).includes("Decode"));
    }
    await a.setViewportSize({width:940,height:612});
    await delay(1850);
    await expectVideo(a,2560,1600);
    // A second physical monitor with different point dimensions.
    await a.evaluate(()=>{window.panel={width:1512,height:982};dispatchEvent(new Event("resize"));});
    await expectVideo(a,3024,1964);
    await expectVideo(b,1920,1080);
    await a.setViewportSize({width:1512,height:945});
    await a.locator("#full").click();
    await expectVideo(a,3024,1890);
    await a.evaluate(()=>document.exitFullscreen());
    await a.evaluate(()=>{window.panel={width:2560,height:1440};dispatchEvent(new Event("resize"));});
    await expectVideo(a,3840,2160);
    assert((await status()).Slots.every((slot,i)=>slot.ID===slots[i].ID));
    await a.locator("#leave").click();
    await delay(500);
    const remaining=(await status()).Slots;
    assert(!remaining[0].ID && remaining[1].Connected);
    await b.close();
    await delay(1200);
    assert((await status()).Slots.every(s=>!s.ID));
    await pair(a,(await status()).Code);
    await connected(a);
    await a.evaluate(()=>window.testPeer.close());
    await delay(2200);
    assert(!(await status()).Slots[0].ID);
    const activeCode=(await status()).Code;
    for(let i=0;i<5;i++){
      await pair(a,activeCode==="00000000"?"11111111":"00000000");
      await a.getByText(i===4?"Too many tries":"didn’t match",{exact:false}).waitFor();
    }
    const locked=await status();
    assert(locked.Wait>0 && locked.Code!==activeCode && locked.Slots.every(s=>!s.ID));
    host.stdin.end("q");
    await once(host,"exit");
    await pair(a,"12345678");
    await a.getByText("Couldn’t reach",{exact:false}).waitFor();
    console.log("PASS pairing, rotation, simultaneous distinct streams, fullscreen, rejoin, lockout, offline handling and cleanup");
  } finally {
    if (!host.stdin.writableEnded) host.stdin.end("q");
    await browser?.close();
  }
}
run().catch(err=>{console.error(err.message.split("\n")[0]);process.exitCode=1;});
