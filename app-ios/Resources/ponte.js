// Ponte Nativo para iOS: mesma interface do @JavascriptInterface do Android,
// porém WKWebView não devolve valor síncrono. Então o nativo empurra o estado
// para um cache (window.__top) e os métodos de leitura devolvem o cache na hora.
(function () {
  if (window.Nativo) return;
  var c = window.__top = {
    estado: '{"ativa":false}', pontos: '[]', versao: '__VERSAO__',
    envio: '', fila: 0, gpsok: false
  };
  function send(m, a) {
    try { window.webkit.messageHandlers.top.postMessage({ m: m, a: a == null ? '' : a }); } catch (e) {}
  }
  window.Nativo = {
    estado: function () { return c.estado; },
    pontos: function () { return c.pontos; },
    versao: function () { return c.versao; },
    envio: function () { return c.envio; },
    statusFila: function () { return c.fila; },
    temJanela: function () { return true; },          // iOS não tem janelinha; some o aviso
    iniciar: function (t) { send('iniciar', t); return !!c.gpsok; },
    finalizar: function () { send('finalizar'); return c.estado; },
    dinamica: function (m) { send('dinamica', String(m)); },
    limpar: function () { send('limpar'); c.estado = '{"ativa":false}'; },
    setEnvio: function (u) { c.envio = u || ''; send('setEnvio', u || ''); },
    enviarCorrida: function (j) { send('enviarCorrida', j); },
    enviarRecibo: function (email, j, png) { send('enviarRecibo', JSON.stringify({ email: email, json: j, png: png })); },
    pedirJanela: function () {},
    pedirBateria: function () {}
  };
  // iOS não permite janela flutuante sobre outros apps: esconde esse bloco de config.
  var add = function () {
    var s = document.getElementById('top-ios-css');
    if (s) return;
    s = document.createElement('style'); s.id = 'top-ios-css';
    s.textContent = '#bolha{display:none!important}';
    (document.head || document.documentElement).appendChild(s);
  };
  if (document.head) add(); else document.addEventListener('DOMContentLoaded', add);
})();
