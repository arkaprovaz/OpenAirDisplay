"use strict";
const element = id => document.getElementById(id);
const code = element("code"), join = element("join"), video = element("video");
let current;
const stage = element("stage");
const isFull = () => (document.fullscreenElement || document.webkitFullscreenElement) === stage;
const ratio = () => window.devicePixelRatio || 1;
const displayKey = () => [screen.width, screen.height, ratio()].join("/");
const windowPixels = () => Math.round(innerWidth*ratio());
let deviceBox;

function measure() {
  const dpr = ratio();
  const bounds = video.getBoundingClientRect();
  const full = isFull() && bounds.width && bounds.height;
  // devicePixelContentBoxSize is already in raster pixels, including zoom.
  // In fullscreen the viewport may exclude a camera cutout or system UI.
  // Some engines expose logical dimensions here, or deliver an old box
  // during a fullscreen transition. Accept only subpixel rounding differences.
  const pixels = (css,exact) => Math.abs(exact - css*dpr) <= 2 ? exact : css*dpr;
  const width = full ? pixels(bounds.width,deviceBox?.inlineSize) : screen.width * dpr;
  const height = full ? pixels(bounds.height,deviceBox?.blockSize) : screen.height * dpr;
  return {width: Math.round(width), height: Math.round(height),
    dpr: full && screen.width ? width / screen.width : dpr};
}

function watchDecode(s, target) {
  clearTimeout(s.recovery);
  if (!target || s.reduce || target.Width * target.Height <= 1920 * 1080) return;
  s.recovery = setTimeout(() => {
    if (s !== current || (video.videoWidth === target.Width && video.videoHeight === target.Height)) return;
    // A browser can negotiate H.264 yet fail to decode a large raster.
    s.reduce = true;
    sendSize(s, s.screen);
  }, 7500);
}

async function sendSize(s, screen) {
  if (s !== current || !s.token) return;
  const sequence = ++s.sequence;
  clearTimeout(s.retry);
  clearTimeout(s.recovery);
  try {
    const res = await post("/size", {token:s.token, screen, sequence, reduce:!!s.reduce});
    if (s !== current || s.sequence !== sequence) return;
    if (res.status === 429) {
      s.retry = setTimeout(() => sendSize(s,screen), 1400);
      return;
    }
    if (!res.ok) throw Error();
    const target = await res.json();
    if (s !== current || s.sequence !== sequence) return;
    s.screen = screen;
    s.attempts = 0;
    element("hint").textContent = "";
    watchDecode(s,target);
  } catch {
    if (s !== current || s.sequence !== sequence) return;
    if (++s.attempts <= 2) s.retry = setTimeout(() => sendSize(s,screen), 1600);
    else element("hint").textContent = "Couldn’t adjust this display. Reconnect to try again.";
  }
}

// Keep the last fullscreen mode when returning to a window. In a window,
// only switching monitors should change the host desktop, never a tab resize.
function checkSize() {
  const s = current;
  if (!s?.token) return;
  const key = displayKey();
  const full = isFull();
  clearTimeout(s.debounce);
  if (!full && key === s.displayKey) {
    s.windowWidth = windowPixels();
    return;
  }
  s.debounce = setTimeout(() => {
    if (s !== current || isFull() !== full || key !== displayKey()) return;
    // A desktop browser zoom change typically alters DPR and CSS width
    // inversely without changing either screen coordinates or window pixels.
    if (!full && key.split("/").slice(0,2).join("/") === s.displayKey.split("/").slice(0,2).join("/")
        && Math.abs(windowPixels() - s.windowWidth) <= 2) {
      s.displayKey = key;
      return;
    }
    const next = measure();
    if (!full) s.windowWidth = windowPixels();
    s.displayKey = key;
    if (next.width < 320 || next.height < 320) return;
    if (Math.abs(next.width-s.screen.width) <= 1 && Math.abs(next.height-s.screen.height) <= 1) return;
    sendSize(s,next);
  }, 600);
}

const observer = new ResizeObserver(entries => {
  deviceBox = entries[0].devicePixelContentBoxSize?.[0];
  if (isFull()) checkSize();
});
try { observer.observe(video, {box:"device-pixel-content-box"}); }
catch { observer.observe(video); }
for (const name of ["fullscreenchange","webkitfullscreenchange"]) {
  document.addEventListener(name,checkSize);
}
addEventListener("resize",checkSize);
addEventListener("focus",checkSize);
screen.orientation?.addEventListener("change",checkSize);

function showStats(s,item) {
  const prev = s.lastStats;
  s.lastStats = item;
  const delta = key => item[key] - prev?.[key];
  const frames = delta("framesDecoded"), elapsed = delta("timestamp");
  const fps = elapsed > 0 && frames >= 0 ? 1000*frames/elapsed : item.framesPerSecond;
  const dimensions = (item.frameWidth || video.videoWidth) + " × " + (item.frameHeight || video.videoHeight);
  element("rate").textContent = dimensions + (Number.isFinite(fps) ? " · " + Math.round(fps) + " fps" : "");
  const ms = (name,key,count) => {
    const time = delta(key);
    if (count > 0 && time >= 0) return name + " " + (1000*time/count).toFixed(1) + " ms";
  };
  element("timing").textContent = [ms("Decode","totalDecodeTime",frames),
    ms("Jitter buffer","jitterBufferDelay",delta("jitterBufferEmittedCount"))].filter(Boolean).join(" · ");
}


code.addEventListener("input", () => {
  code.value = code.value.replace(/[\s-]/g, "");
  code.removeAttribute("aria-invalid");
  element("message").textContent = "";
});

const post = (path, data, keepalive = false) => fetch(path, {
  method: "POST", headers: { "Content-Type": "application/json" },
  body: JSON.stringify(data), cache: "no-store", keepalive,
  signal: AbortSignal.timeout(8000)
});

function showApproval(number) {
  element("form").hidden = element("intro").hidden = !!number;
  element("approval").hidden = !number;
  element("match").textContent = number || "";
  if (number) element("cancel").focus();
}
element("cancel").onclick = () => current && finish(current,"Request canceled. Use a fresh code to try again.");

function finish(session, message) {
  if (current !== session) return;
  current = null;
  showApproval("");
  if (session.request) post("/cancel",{request:session.request},true).catch(()=>{});
  clearTimeout(session.timeout);
  clearInterval(session.timer);
  for (const timer of [session.retry,session.recovery,session.debounce]) clearTimeout(timer);
  if (session.token) post("/leave", {token: session.token}, true).catch(() => {});
  session.pc?.close();
  video.onplaying = null;
  video.srcObject = null;
  if (document.fullscreenElement) document.exitFullscreen().catch(() => {});
  element("viewer").hidden = true;
  element("pair").hidden = false;
  element("message").textContent = message;
  code.readOnly = false;
  code.value = "";
  code.focus();
  join.textContent = "Connect";
  join.removeAttribute("aria-busy");
  join.removeAttribute("aria-disabled");
}

const errors = {
  400: "This screen size isn’t supported. Try resetting browser zoom and reconnecting.",
  403: "That code didn’t match. Check the current code on the Mac.",
  409: "All displays are in use. Disconnect one on the Mac first.",
  423: "Another request is pending. Wait, then use the new code.",
  401: "The host declined this request. Check with the host before trying again.",
  410: "The request expired or the host disconnected. Use a fresh code.",
  422: "Couldn’t set up H.264 video. Try a current version of Chrome or Edge and use the new code.",
  429: "Too many tries. Wait 30 seconds, then use the new code."
};

element("form").addEventListener("submit", async event => {
  event.preventDefault();
  if (current) return;
  if (!/^[0-9]{8}$/.test(code.value)) {
    element("message").textContent = "Enter all eight digits from the Mac.";
    code.setAttribute("aria-invalid", "true");
    code.focus();
    return;
  }
  const s = current = {screen:measure(), windowWidth:windowPixels(), displayKey:displayKey(), sequence:0, attempts:0};
  const end = text => finish(s, text);
  const noRoute = "Paired, but the video connection failed. Check local network access and direct UDP on the selected network. Rejoin using the new code.";
  s.timeout = setTimeout(() => end(s.token && s.pc?.connectionState !== "connected" ? noRoute :
    "No video arrived. Check the host app and allow local network access, then use the current code."), 20000);
  join.setAttribute("aria-busy", "true");
  join.setAttribute("aria-disabled", "true");
  join.textContent = "Connecting…";
  code.readOnly = true;
  element("message").textContent = "Checking the code with the Mac…";
  if (!window.RTCPeerConnection) return end("WebRTC is unavailable. Open this address in Chrome or Edge.");
  try {
    const pc = s.pc = new RTCPeerConnection({ iceServers: [] });
    pc.addTransceiver("video", {direction: "recvonly"});
    pc.ontrack = event => {
      if (s !== current) return;
      try {
        if ("jitterBufferTarget" in event.receiver) event.receiver.jitterBufferTarget = 0;
      } catch { /* Browser chooses its own minimum delay. */ }
      video.srcObject = new MediaStream([event.track]);
      video.play().catch(() => end("Allow video playback in this browser and reconnect."));
    };
    pc.onconnectionstatechange = () => {
      if (["disconnected", "failed", "closed"].includes(pc.connectionState)) {
        end(s.token && !s.playing ? noRoute :
          "The display disconnected. Open the address now shown on the Mac and use the new code.");
      }
    };
    // The host uses ICE Lite. Only the browser initiates connectivity checks.
    const offer = await pc.createOffer();
    await pc.setLocalDescription(offer);
    const response = await post("/request", {client:"Browser",code:code.value,offer:offer.sdp,screen:s.screen});
    if (response.status !== 202) return end(errors[response.status] || "Couldn’t connect. Check the address on the Mac.");
    const challenge = await response.json();
    if (s !== current) {
      post("/cancel",{request:challenge.request},true).catch(()=>{});
      return;
    }
    code.value = "";
    s.request = challenge.request;
    clearTimeout(s.timeout);
    s.timeout = setTimeout(()=>end(errors[410]),46000);
    if (challenge.match) showApproval(challenge.match);
    let poll;
    do {
      if (challenge.match || poll) await new Promise(resolve=>setTimeout(resolve,450));
      if (s !== current) return;
      poll = await post("/approval",{request:s.request});
    } while (poll.status === 202);
    if (poll.status !== 200) return end(errors[poll.status] || errors[410]);
    const result = await poll.json();
    if (s !== current) {
      post("/leave",{token:result.token},true).catch(()=>{});
      return;
    }
    s.request = null;
    showApproval("");
    clearTimeout(s.timeout);
    s.timeout = setTimeout(()=>end(noRoute),20000);
    s.token = result.token;
    watchDecode(s,result.size);
    element("timing").textContent = "";
    element("message").textContent = "Paired. Waiting for the extended desktop…";
    element("name").textContent = "Open Air " + result.slot;
    element("hint").textContent = "";
    element("rate").textContent = "Connected";
    video.onplaying = () => {
      if (current !== s || s.playing) return;
      s.playing = true;
      clearTimeout(s.timeout);
      element("pair").hidden = true;
      element("viewer").hidden = false;
      element("full").focus();
    };
    await pc.setRemoteDescription({type: "answer", sdp: result.answer});
    if (s !== current) return;
    s.timer = setInterval(async () => {
      try {
        const res = await post("/check", {token: s.token});
        if (!res.ok) return end("The host ended this display. Check the Mac before reconnecting.");
        s.missed = 0;
      } catch {
        s.missed = (s.missed || 0) + 1;
        if (s.missed >= 2) end("The Mac is unreachable. Check your connection and open the current address on the Mac.");
      }
      if (s !== current || !s.playing) return;
      if (s.displayKey !== displayKey()) checkSize();
      const stats = await pc.getStats().catch(() => null);
      stats?.forEach(item => {
        if (item.type !== "inbound-rtp" || item.kind !== "video" || s !== current) return;
        showStats(s,item);
      });
    }, 2000);
  } catch {
    end("Couldn’t reach the display. Check your connection and the address shown on the Mac.");
  }
});

async function fullScreen() {
  try {
    if (stage.requestFullscreen) await stage.requestFullscreen();
    else if (stage.webkitRequestFullscreen) stage.webkitRequestFullscreen();
    else throw new Error();
  } catch {
    element("hint").textContent = "Full screen is unavailable. Check the browser’s site settings.";
  }
}
element("full").onclick = fullScreen;
video.ondblclick = fullScreen;
element("leave").onclick = () => current && finish(current, "Disconnected. Use the new code to join again.");
addEventListener("pagehide", () => current && finish(current, ""));
