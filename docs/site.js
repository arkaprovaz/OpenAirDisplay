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

const move = document.querySelector('#move-note');
move.hidden = false;
move.addEventListener('click', () => {
  const home = document.querySelector('.desk').classList.toggle('on-mac');
  document.querySelector('.demo [role="status"]').textContent =
    home ? 'Notes moved to the host Mac.' : 'Notes moved to the extended display.';
});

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
      const image = viewer.querySelector('img');
      image.src = source.currentSrc;
      image.alt = source.alt;
      viewer.showModal();
    });
  }
  viewer.addEventListener('click', event => {
    if (event.target === viewer) viewer.close();
  });
}
