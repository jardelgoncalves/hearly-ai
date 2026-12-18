const byId = id => document.getElementById(id);
const panel = byId('panel');
const samples = [
  {
    question: 'How do you approach a new project?',
    translation: 'Como você começa um projeto novo?',
    last: 'What kind of work do you enjoy?',
    lastReply: 'I like building interfaces that make everyday tasks easier.',
    answers: [
      ['I start by asking who will use it and what they need. Then I build a small prototype to test the idea.', 'I like to understand the problem first. Then I sketch a simple solution and get feedback early.'],
      ['I talk to users first, then test a small prototype.', 'First, I clarify the goal. Then I test the idea.'],
      ['• Understand user needs\n• Build a small prototype\n• Test the idea', '• Define the goal\n• Sketch a solution\n• Get feedback']
    ]
  },
  {
    question: 'How do you handle a disagreement?',
    translation: 'Como você lida com uma discordância?',
    last: 'Do you prefer working alone or with a team?',
    lastReply: 'I enjoy sharing ideas with a team and having time to focus on my own tasks.',
    answers: [
      ['I listen first and ask what matters most to the other person. Then we look for a solution we can both support.', 'I start with what we agree on. Then I suggest a small test to compare our ideas.'],
      ['I listen first and look for common ground.', 'I suggest testing both ideas together.'],
      ['• Listen first\n• Find common ground\n• Agree on a next step', '• Clarify the goal\n• Compare ideas\n• Test together']
    ]
  }
];
let running = true, paused = false, expanded = false, settings = false, historyOpen = false;
let version = 0, seconds = 252, drag = null;
const system = matchMedia('(prefers-color-scheme: light)');
const formatTime = value => String(value).padStart(2, '0');
function clock() {
  byId('duration').textContent = formatTime(Math.floor(seconds/60)) + ':' + formatTime(seconds%60);
  byId('clock').textContent = new Date().toLocaleTimeString('pt-BR',{hour:'2-digit',minute:'2-digit'});
}
setInterval(() => { if (running && !paused) seconds++; clock(); }, 1000);

function appearance() {
  const theme = byId('theme').value;
  byId('quickMenu').dataset.theme = panel.dataset.theme = theme === 'system' ? (system.matches ? 'light' : 'dark') : theme;
  panel.style.setProperty('--font',byId('font').value + 'px');
  byId('points').textContent = byId('font').value + ' pt';
  byId('translation').hidden = !byId('translate').checked;
}
function icon(id, name) {
  byId(id).querySelector('use').setAttribute('href','#' + name);
}
function label(id, text) {
  byId(id).setAttribute('aria-label',text);
  byId(id).title = text;
}
function answer() {
  const sample = samples[byId('profile').selectedIndex];
  byId('answer').textContent = sample.answers[byId('mode').selectedIndex][version];
}
function position(x,y) {
  const maxX = innerWidth - panel.offsetWidth - 12;
  const maxY = innerHeight - panel.offsetHeight - 12;
  panel.style.left = Math.max(12, Math.min(maxX,x)) + 'px';
  panel.style.top = Math.max(42, Math.min(maxY,y)) + 'px';
}
const content = byId('content');
function updateScroll(){
  byId('more').hidden = content.scrollHeight - content.scrollTop <= content.clientHeight + 2;
}
content.onscroll = updateScroll;
const layoutObserver = new ResizeObserver(updateScroll);
for(const section of [content,byId('current'),byId('previous')]) layoutObserver.observe(section);
byId('more').onclick = () => content.scrollBy({top:Math.max(48,content.clientHeight * .7)});
function fit(){
  if (!panel.hidden && panel.style.left) position(panel.offsetLeft,panel.offsetTop);
}
function render() {
  const state = !running ? 'Inativo' : paused ? 'Em pausa' : 'Ouvindo';
  const showLive = running && !settings;
  const oldRight = panel.offsetLeft + panel.offsetWidth;
  panel.classList.toggle('expanded',expanded && showLive);
  if (!panel.hidden && panel.style.left) position(oldRight - panel.offsetWidth,panel.offsetTop);
  byId('tray').setAttribute('aria-expanded',String(!panel.hidden));
  label('tray','Hearly · ' + state + (panel.hidden ? ' · Mostrar' : ' · Recolher'));
  byId('dot').hidden = !running;
  byId('dot').classList.toggle('paused',paused);
  byId('size').hidden = !showLive;
  icon('size',expanded ? 'shrink' : 'expand');
  label('size',expanded ? 'Modo compacto' : 'Expandir');
  byId('settings').setAttribute('aria-pressed',String(settings));
  byId('preferences').hidden = !settings;
  byId('home').hidden = settings || running;
  byId('live').hidden = !showLive;
  byId('status').classList.toggle('paused',paused);
  byId('status').querySelector('span').textContent = state;
  byId('retry').disabled = byId('mode').disabled = paused;
  icon('status',paused ? 'pause' : 'mark');
  icon('toggle',paused ? 'play' : 'pause');
  byId('toggle').querySelector('span').textContent = paused ? 'Retomar' : 'Pausar';
  byId('previous').hidden = !historyOpen;
  byId('current').hidden = historyOpen;
  byId('past').querySelector('span').textContent = historyOpen ? 'Voltar à sugestão' : 'Conversa';
  clock();
}
function setup(){
  const sample = samples[byId('profile').selectedIndex];
  byId('profileName').textContent = byId('profile').selectedOptions[0].textContent + ' · Simulação';
  for (const field of ['question','translation','last','lastReply']) byId(field).textContent = sample[field];
  version = 0;
  answer();
  appearance();
  render();
  byId('content').scrollTop = 0;
}
function togglePanel(){
  panel.hidden = !panel.hidden;
  render();
  fit();
  if(panel.hidden) byId('tray').focus();
}
const menu = byId('quickMenu');
byId('tray').oncontextmenu = event => {
  event.preventDefault();
  menu.hidden = false;
  byId('menuShow').textContent = panel.hidden ? 'Mostrar Hearly' : 'Recolher Hearly';
  byId('menuPause').textContent = !running ? 'Preparar sessão…' : paused ? 'Retomar sessão' : 'Pausar sessão';
  byId('menuEnd').hidden = !running;
  byId('menuShow').focus();
};
document.addEventListener('pointerdown',event => {
  if (!menu.contains(event.target)) menu.hidden = true;
});
menu.onfocusout = event => { if (!menu.contains(event.relatedTarget)) menu.hidden = true; };
menu.onclick = event => {
  if (!event.target.closest('button')) return;
  menu.hidden = true;
  switch(event.target.id){
    case 'menuShow': togglePanel(); break;
    case 'menuPause':
      if (running) { paused = !paused; render(); }
      else { settings = panel.hidden = false; render(); fit(); }
      break;
    case 'menuEnd': settings = false; byId('end').click(); break;
    case 'menuSettings': settings = true; panel.hidden = false; render(); fit(); break;
  }
  byId('tray').focus();
};
byId('tray').onclick = byId('hidePanel').onclick = togglePanel;
byId('settings').onclick = byId('done').onclick = () => { settings = !settings; render(); };
byId('size').onclick = () => { expanded = !expanded; historyOpen = false; render(); byId('content').scrollTop = 0; };
byId('past').onclick = () => { historyOpen = !historyOpen; render(); byId('content').scrollTop = 0; };
byId('mode').onchange = () => { version = 0; answer(); };
byId('retry').onclick = () => { version = 1-version; answer(); };
byId('toggle').onclick = () => { paused = !paused; render(); };
byId('end').onclick = () => { running = paused = historyOpen = false; seconds = 0; render(); };
byId('start').onclick = () => { running = true; setup(); };
byId('theme').onchange = byId('translate').onchange = byId('font').oninput = appearance;
system.addEventListener('change',appearance);
window.addEventListener('resize',fit);
const handle = byId('handle');
handle.onpointerdown = event => {
  if (event.button !== 0 || event.target.closest('button')) return;
  drag = {x:event.clientX-panel.offsetLeft,y:event.clientY-panel.offsetTop};
  handle.setPointerCapture(event.pointerId);
};
handle.onpointermove = event => { if(drag) position(event.clientX-drag.x,event.clientY-drag.y); };
handle.onlostpointercapture = () => { drag = null; };
document.addEventListener('keydown',event => {
  if (event.key !== 'Escape') return;
  if (!menu.hidden) { menu.hidden = true; byId('tray').focus(); return; }
  if (panel.hidden) return;
  if (settings) { settings=false; render(); }
  else if (historyOpen) { historyOpen=false; render(); }
  else togglePanel();
});
setup();
