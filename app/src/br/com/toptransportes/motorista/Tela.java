package br.com.toptransportes.motorista;
import android.Manifest;
import android.app.*;
import android.content.*;
import android.content.pm.*;
import android.net.Uri;
import android.os.*;
import android.provider.Settings;
import android.util.Base64;
import android.webkit.*;
import org.json.*;
import java.io.*;
import java.nio.file.Files;

/** Tela do app: a mesma página do site, guardada dentro do app. */
public class Tela extends Activity {
  static volatile boolean visivel;
  static final String HOST = "toptransportesexecutivo.com.br", INI = "https://" + HOST + "/teste-motorista/";
  private WebView w; private GeolocationPermissions.Callback geo; private String geoO;

  private boolean temGps() { return checkSelfPermission(Manifest.permission.ACCESS_FINE_LOCATION) == PackageManager.PERMISSION_GRANTED; }
  private void pedir() {
    requestPermissions(Build.VERSION.SDK_INT >= 33 ? new String[]{Manifest.permission.ACCESS_FINE_LOCATION, Manifest.permission.ACCESS_COARSE_LOCATION, Manifest.permission.POST_NOTIFICATIONS}
      : new String[]{Manifest.permission.ACCESS_FINE_LOCATION, Manifest.permission.ACCESS_COARSE_LOCATION}, 1);
  }
  @Override protected void onCreate(Bundle b) {
    super.onCreate(b); getWindow().setStatusBarColor(0xFF0A0A0A); getWindow().setNavigationBarColor(0xFF0A0A0A);
    if ((getApplicationInfo().flags & ApplicationInfo.FLAG_DEBUGGABLE) != 0) WebView.setWebContentsDebuggingEnabled(true);
    w = new WebView(this); w.setBackgroundColor(0xFF0A0A0A); setContentView(w);
    WebSettings s = w.getSettings(); s.setJavaScriptEnabled(true); s.setDomStorageEnabled(true); s.setGeolocationEnabled(true); s.setAllowFileAccess(false); s.setAllowContentAccess(false); s.setTextZoom(100);
    s.setUserAgentString(s.getUserAgentString() + " TopMotorista/1.0 (contato@toptransportesexecutivo.com.br)");
    w.addJavascriptInterface(new Ponte(), "Nativo");
    w.setWebChromeClient(new WebChromeClient() {
      @Override public void onGeolocationPermissionsShowPrompt(String o, GeolocationPermissions.Callback c) { if (temGps()) c.invoke(o, true, false); else { geo = c; geoO = o; pedir(); } } });
    w.setWebViewClient(new WebViewClient() {
      @Override public boolean shouldOverrideUrlLoading(WebView v, WebResourceRequest r) { if (r.getUrl().toString().startsWith(INI)) return false; externo(r.getUrl().toString()); return true; }
      @Override public WebResourceResponse shouldInterceptRequest(WebView v, WebResourceRequest r) {
        Uri u = r.getUrl(); if (!HOST.equals(u.getHost())) return null;
        String n = u.getLastPathSegment(); if (n == null || u.getPath().endsWith("/")) n = "index.html";
        String t = n.endsWith(".html") ? "text/html" : n.endsWith(".js") ? "text/javascript" : n.endsWith(".css") ? "text/css" : n.endsWith(".png") ? "image/png" : n.endsWith(".jpg") ? "image/jpeg" : "application/json";
        try { return new WebResourceResponse(t, t.startsWith("text") ? "utf-8" : null, getAssets().open(n)); }
        catch (IOException e) { return new WebResourceResponse("text/plain", "utf-8", 404, "Nao encontrado", null, new ByteArrayInputStream(new byte[0])); } } });
    w.loadUrl(INI);
  }
  @Override public void onRequestPermissionsResult(int c, String[] p, int[] r) { if (geo != null) { geo.invoke(geoO, temGps(), false); geo = null; } }
  private void servico() { startForegroundService(new Intent(this, Corrida.class)); }
  @Override protected void onResume() { super.onResume(); visivel = true; w.onResume(); Envio.flush(this); if (!Corrida.rodando && temGps() && Conta.recuperar(this) != null) servico(); }
  @Override protected void onPause() { visivel = false; w.onPause(); super.onPause(); }
  @Override protected void onDestroy() { w.destroy(); super.onDestroy(); }
  @Override public void onBackPressed() { moveTaskToBack(true); }
  private void externo(String u) { if (!u.startsWith("https://")) return; try { startActivity(new Intent(Intent.ACTION_VIEW, Uri.parse(u))); } catch (ActivityNotFoundException e) { } }

  class Ponte {
    @JavascriptInterface public String estado() { Conta c = Conta.recuperar(Tela.this); return c == null ? "{\"ativa\":false}" : c.json(false); }
    @JavascriptInterface public String versao() { try { return getPackageManager().getPackageInfo(getPackageName(), 0).versionName; } catch (PackageManager.NameNotFoundException e) { return ""; } }
    @JavascriptInterface public String pontos() { Conta c = Conta.atual; return c == null ? "[]" : c.pontos(); }
    @JavascriptInterface public boolean iniciar(String t) {
      if (!temGps()) { runOnUiThread(Tela.this::pedir); return false; }
      if (Conta.atual != null) return true;
      try { Conta c = Conta.nova(new JSONObject(t)); c.salvar(Tela.this); Conta.atual = c; } catch (JSONException e) { return false; }
      runOnUiThread(Tela.this::servico); return true; }
    @JavascriptInterface public void dinamica(double m) { Conta c = Conta.atual; if (c != null && (m == 1 || m == 1.1 || m == 1.2)) { synchronized (c) { c.mult = m; } c.salvar(Tela.this); } }
    /** Para de contar e devolve tudo; o arquivo só some em limpar(), depois que a página salvou. */
    @JavascriptInterface public String finalizar() { Conta c = Conta.atual; stopService(new Intent(Tela.this, Corrida.class)); if (c == null) return "{}"; c.trecho(0, true); return c.json(true); }
    @JavascriptInterface public void limpar() { Conta.apagar(Tela.this); }
    @JavascriptInterface public String envio() { return Envio.url(Tela.this); }
    @JavascriptInterface public void setEnvio(String u) { Envio.setUrl(Tela.this, u == null ? "" : u.trim()); }
    @JavascriptInterface public void enviarCorrida(String json) { try { Envio.add(Tela.this, new JSONObject(json)); } catch (JSONException e) { } }
    @JavascriptInterface public void enviarRecibo(String email, String json, String png) { try { JSONObject o = new JSONObject(json); o.put("tipo", "recibo"); o.put("email", email); o.put("png", png); Envio.add(Tela.this, o); } catch (JSONException e) { } }
    @JavascriptInterface public int statusFila() { return Envio.pendentes(Tela.this); }
    @JavascriptInterface public boolean temJanela() { return Settings.canDrawOverlays(Tela.this); }
    @JavascriptInterface public void pedirJanela() { runOnUiThread(() -> startActivity(new Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, Uri.parse("package:" + getPackageName())))); }
    @JavascriptInterface public void pedirBateria() { runOnUiThread(() -> { try { startActivity(new Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS, Uri.parse("package:" + getPackageName()))); } catch (ActivityNotFoundException e) { startActivity(new Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)); } }); }
    @JavascriptInterface public void abrir(String u) { runOnUiThread(() -> externo(u)); }
    @JavascriptInterface public void compartilhar(String b64) {
      try { Files.write(new File(getCacheDir(), "recibo-top.png").toPath(), Base64.decode(b64, Base64.DEFAULT)); } catch (IOException e) { return; }
      Uri u = Uri.parse("content://" + getPackageName() + ".recibo/recibo-top.png");
      Intent i = new Intent(Intent.ACTION_SEND).setType("image/png").putExtra(Intent.EXTRA_STREAM, u).addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION); i.setClipData(ClipData.newRawUri("Recibo", u));
      runOnUiThread(() -> startActivity(Intent.createChooser(i, "Enviar recibo"))); }
  }
}
