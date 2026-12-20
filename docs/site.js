const menu = document.querySelector('.menu');
menu.hidden = false;
menu.addEventListener('click', () => {
  menu.setAttribute('aria-expanded', menu.getAttribute('aria-expanded') !== 'true');
});
document.addEventListener('click', event => {
  if (!menu.contains(event.target)) menu.setAttribute('aria-expanded', 'false');
});
document.addEventListener('keydown', event => {
  if (event.key === 'Escape' && menu.getAttribute('aria-expanded') === 'true') {
    menu.setAttribute('aria-expanded', 'false');
    menu.focus();
  }
});

function startDemo() {
  const demo = document.querySelector('.demo');
  const desk = demo.querySelector('.desk');
  const display = desk.querySelector('.display .plane');
  const host = display.cloneNode(true);
  desk.querySelector('.host .desktop').append(host);
  const label = demo.querySelector('.device-label');
  const pairing = desk.querySelector('.pairing');
  const dots = pairing.querySelectorAll('.digits i');
  const wifi = desk.querySelector('.signal svg');
  const playback = demo.querySelector('#playback');
  const reduced = matchMedia('(prefers-reduced-motion: reduce)');
  let visible = false;
  let paused = false;
  let elapsed = 0;
  let lastTime, frame, timer;

  function move(position) {
    // Both clips use one clock and a shallow arc across the logical desktop.
    const x = position * position * (3 - 2 * position);
    const transform = `translate(${14 + 86 * x}%, ${-4 * Math.sin(Math.PI * x)}%)`;
    host.style.transform = display.style.transform = transform;
  }

  function show(stage) {
    if (demo.dataset.stage === stage) return;
    demo.dataset.stage = stage;
    label.textContent = stage === 'nearby' ? 'Nearby device' :
      stage === 'connecting' ? 'Connecting…' : 'Extended display';
    if (stage === 'connecting') dots.forEach(dot => dot.classList.add('filled'));
    if (stage === 'paired') pairing.querySelector('b').textContent = 'Connected';
    if (stage !== 'connecting') wifi.style.transform = '';
  }

  // Pair once. Return the time until the next change so rests need no frames.
  const firstMove = 4550;
  const travel = 1550;
  const leg = travel + 3350;
  function paint() {
    if (elapsed < 1650) {
      show('nearby');
      move(0);
      const count = Math.max(0, Math.floor((elapsed - 500) / 130) + 1);
      dots.forEach((dot, index) => dot.classList.toggle('filled', index < count));
      return Math.min(1650, 500 + count * 130) - elapsed;
    }
    if (elapsed < 2800) {
      show('connecting');
      const pulse = Math.sin((elapsed - 1650) / 1150 * Math.PI);
      wifi.style.transform = `scale(${1 + .18 * pulse})`;
      return 0;
    }
    if (elapsed < 3900) {
      show('paired');
      pairing.style.opacity = Math.min(1, (3900 - elapsed) / 450);
      return Math.max(0, 3450 - elapsed);
    }

    show('extended');
    if (elapsed < firstMove) return firstMove - elapsed;
    const time = elapsed - firstMove;
    const offset = time % leg;
    const progress = Math.min(1, offset / travel);
    move(Math.floor(time / leg) % 2 ? 1 - progress : progress);
    return progress === 1 ? leg - offset : 0;
  }

  function tick() {
    const now = performance.now();
    elapsed += now - lastTime;
    lastTime = now;
    const rest = paint();
    if (rest) timer = setTimeout(() => { frame = requestAnimationFrame(tick); }, rest);
    else frame = requestAnimationFrame(tick);
  }

  function sync() {
    clearTimeout(timer);
    cancelAnimationFrame(frame);
    playback.hidden = reduced.matches;
    if (reduced.matches) {
      elapsed = firstMove + travel;
      paint();
      return;
    }
    if (paused || !visible || document.hidden) return;
    lastTime = performance.now();
    tick();
  }

  playback.addEventListener('click', () => {
    paused = !paused;
    playback.classList.toggle('paused', paused);
    playback.title = paused ? 'Resume demo' : 'Pause demo';
    playback.setAttribute('aria-label', playback.title);
    sync();
  });
  reduced.addEventListener('change', sync);
  document.addEventListener('visibilitychange', sync);
  new IntersectionObserver(([entry]) => {
    visible = entry.intersectionRatio >= .3;
    sync();
  }, {threshold: .3}).observe(desk);
  paint();
  sync();
}
startDemo();

// Keep every instruction and caption in the HTML for readers without scripts.
const guide = document.querySelector('.steps');
const steps = [...guide.children];
const routes = document.querySelector('.choice');
const choices = [...routes.querySelectorAll('button')];

function chooseReceiver(target) {
  for (const button of choices) {
    const id = button.getAttribute('aria-controls');
    button.setAttribute('aria-pressed', id === target);
    document.getElementById(id).hidden = id !== target;
  }
}
for (const button of choices) {
  button.addEventListener('click', () => chooseReceiver(button.getAttribute('aria-controls')));
}
chooseReceiver('native');
routes.hidden = false;

function showStep(current) {
  for (const step of steps) {
    const active = step === current;
    const button = step.querySelector('h3 button');
    button.setAttribute('aria-expanded', active);
    button.setAttribute('aria-disabled', active);
    step.querySelector('.instructions').hidden = !active;
  }
}
for (const step of steps) {
  const title = step.querySelector('h3');
  const button = document.createElement('button');
  button.type = 'button';
  button.textContent = title.textContent;
  const body = step.querySelector('.instructions');
  body.id = step.id + '-body';
  button.setAttribute('aria-controls', body.id);
  button.addEventListener('click', () => {
    if (button.getAttribute('aria-expanded') === 'true') return;
    showStep(step);
    const narrow = window.matchMedia('(max-width: 51.99em)').matches;
    (narrow ? step : guide).scrollIntoView({block: 'start'});
  });
  title.replaceChildren(button);
}
guide.classList.add('guided');
showStep(steps[0]);

// Resolve deep links before the browser tries to scroll to a closed answer.
function reveal(hash) {
  const target = document.getElementById(hash.slice(1));
  if (!target) return;
  if (target.matches('details')) target.open = true;
  const step = target.closest('.steps li');
  if (step) showStep(step);
  if (target.id === 'web' || target.id === 'native') chooseReceiver(target.id);
}
document.querySelectorAll('a[href^="#"]').forEach(link => {
  link.addEventListener('click', () => reveal(link.hash));
});
window.addEventListener('hashchange', () => reveal(location.hash));
reveal(location.hash);

// Keep captions in the normal reading order and let the dialog handle focus.
const viewer = document.querySelector('dialog');
if (typeof viewer.showModal === 'function') {
  for (const picture of guide.querySelectorAll('picture')) {
    const source = picture.querySelector('img');
    const enlarge = document.createElement('button');
    enlarge.type = 'button';
    enlarge.className = 'enlarge';
    enlarge.title = 'Enlarge image';
    enlarge.setAttribute('aria-label', 'Enlarge image. ' + source.alt);
    enlarge.setAttribute('aria-haspopup', 'dialog');
    picture.before(enlarge);
    enlarge.append(picture);
    enlarge.insertAdjacentHTML('beforeend', '<svg class="icon" aria-hidden="true"><use href="#zoom"/></svg>');
    enlarge.addEventListener('click', () => {
      const preview = picture.cloneNode(true);
      preview.querySelector('img').loading = 'eager';
      viewer.querySelector('.preview').replaceChildren(preview);
      viewer.showModal();
    });
  }
  viewer.addEventListener('click', event => {
    if (event.target === viewer) viewer.close();
  });
}
