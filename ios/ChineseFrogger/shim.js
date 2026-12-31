// Stands in for the browser's speech features inside the iPhone app. See Bridge.swift.
{
const post = m => webkit.messageHandlers.frog.postMessage(m), live = {};
let next = 1;
window.FrogNative = {emit(id, name, detail) { live[id]?.native(name, detail) }};
class Recognition {
  constructor() { this.L = {}; this.lang = 'zh-HK'; this.hints = [] }
  addEventListener(n, f) { (this.L[n] ??= []).push(f) }
  fire(n, e = {}) { for (const f of this.L[n] || []) f(e); this['on' + n]?.(e) }
  start() {
    if (this.id) throw new DOMException('already started', 'InvalidStateError');
    this.id = next++; live[this.id] = this;
    post({cmd: 'listen', id: this.id, lang: this.lang, hints: this.hints});
  }
  abort() { if (this.id) post({cmd: 'abort', id: this.id}) }
  stop() { this.abort() }
  native(n, d) {
    if (n === 'result') return this.fire('result', {resultIndex: 0, results: [Object.assign(d.texts.map(transcript => ({transcript})), {isFinal: d.final})]});
    if (n === 'end') { delete live[this.id]; this.id = 0 }
    this.fire(n, d);
  }
}
window.SpeechRecognition = window.webkitSpeechRecognition = Recognition;
window.SpeechSynthesisUtterance = class { constructor(text) { this.text = text; this.rate = 1 } };
Object.defineProperty(window, 'speechSynthesis', {configurable: true, value: {
  getVoices: () => window.FROG_VOICES, addEventListener() {}, cancel() { post({cmd: 'hush'}) },
  speak(u) {
    if (u.volume === 0) return;
    const id = next++;
    live[id] = {native() { delete live[id]; u.onend?.({}) }};
    post({cmd: 'speak', id, text: u.text, voice: u.voice?.id || '', rate: u.rate});
  }}});
}
