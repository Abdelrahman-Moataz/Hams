'use strict';
const data = JSON.parse(document.getElementById('hams-data').textContent);
const voice = document.getElementById('voice');
const sample = document.getElementById('sample');
const status = document.getElementById('status');
const link = document.getElementById('link');
const sound = new Audio();
sound.preload = 'none';
const params = new URLSearchParams(location.search);
const verifiedVoice = id => Object.prototype.hasOwnProperty.call(data.urls, id);
if (verifiedVoice(params.get('voice'))) voice.value = params.get('voice');
function shared() { const u = new URL(location.pathname, location.origin); u.searchParams.set('voice',voice.value); return u; }
function refreshLink() {
  document.getElementById('full').href = '/Hams/#/story/' + encodeURIComponent(data.id) + '?voice=' + encodeURIComponent(voice.value);
  if (!link.hidden) link.value = shared().href;
}
function stopAtThirty() {
  if (sound.currentTime >= 30) { sound.pause(); status.textContent = data.labels.done; }
}
let stopWatch;
sound.addEventListener('timeupdate',stopAtThirty);
sound.addEventListener('play', () => { sample.textContent = data.labels.pause; clearInterval(stopWatch); stopWatch=setInterval(stopAtThirty,60); });
sound.addEventListener('pause', () => { sample.textContent = data.labels.play; clearInterval(stopWatch); });
sound.addEventListener('error', () => { status.textContent = data.labels.failed; });
voice.addEventListener('change', () => { sound.pause(); status.textContent=''; refreshLink(); });
sample.addEventListener('click', () => {
  if (!sound.paused) { sound.pause(); return; }
  if (!sound.canPlayType('audio/ogg; codecs="opus"')) { status.textContent = data.labels.unsupported; return; }
  status.textContent='';
  const src=data.urls[voice.value];
  if (sound.src !== src) sound.src=src;
  else if (sound.ended || sound.currentTime >= 30) sound.currentTime=0;
  sound.play().catch(() => { status.textContent=data.labels.failed; });
});
document.getElementById('share').addEventListener('click', async () => {
  link.hidden=false; link.value=shared().href;
  try { await navigator.clipboard.writeText(link.value); status.textContent=data.labels.copied; }
  catch (_) { link.focus(); link.select(); status.textContent=data.labels.manual; }
});
refreshLink();
