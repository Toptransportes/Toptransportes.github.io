package br.com.toptransportes.motorista;
import android.content.Context;
import org.json.*;
import java.io.*;
import java.nio.charset.StandardCharsets;
import java.nio.file.*;

/** Estado e conta da corrida. Mesma regra da página (fare/addFix). */
final class Conta {
  static volatile Conta atual;
  static final double ACC = 40, PASSO = 10; static final long BURACO = 15000;
  long ini, fix; double base, km, min, mc, mult, m, mp, md, D, acc; long at, mq; int nf, nv; boolean bad; int gaps;
  double[] a, b, p, ult; Double va; JSONArray pts = new JSONArray();

  static double r5(double v) { return Math.round(v * 1e5) / 1e5; }
  synchronized double valor() {
    double v = (base + m / 1000 * km + (System.currentTimeMillis() - ini) / 60000.0 * min) * mult;
    return Math.round(Math.max(v, mc) * 100 + 1e-6) / 100.0;
  }
  static double dist(double[] a, double[] b) {
    double r = Math.PI / 180, x = Math.sin((b[0] - a[0]) * r / 2), y = Math.sin((b[1] - a[1]) * r / 2);
    return 12742000 * Math.asin(Math.sqrt(x * x + Math.cos(a[0] * r) * Math.cos(b[0] * r) * y * y));
  }
  private void ponto(double[] q, boolean gap) {
    try { JSONArray j = new JSONArray().put(r5(q[0])).put(r5(q[1])); if (gap) j.put(1); pts.put(j); ult = q; } catch (JSONException e) { }
  }
  /** Mesma regra de trecho() na página: só entra o que velocidade e posição confirmam. */
  synchronized void trecho(double ac, boolean fim) {
    if (a == null) return; double S = dist(a, p), s = (fix - at) / 1000.0, min = Math.max(PASSO, ac * .6);
    if (!fim && (s < 5 || S < min)) return;
    m += bad ? (S >= min && S / Math.max(s, 1) >= .5 ? S : 0) : Math.min(D, S * 1.3 + 5); a = p; at = fix; D = 0; bad = false;
  }
  synchronized void add(double lat, double lng, double ac, long now, Double vel) {
    if (ac > ACC) return;
    double[] q = {lat, lng}; acc = ac; if (vel != null && vel < .5) vel = 0.0;
    if (a == null) { a = b = p = q; at = fix = now; va = vel; nf = 1; ponto(q, false); return; }
    long quieto = now - fix; if (quieto <= 0) return;
    double s = quieto / 1000.0, salto = dist(p, q); if (salto / Math.max(s, 1) > 60) return;
    boolean gap = quieto > BURACO && salto > 50; nf++; mq = Math.max(mq, quieto); if (vel == null) nv++;
    double db = dist(b, q); if (gap || (db >= Math.max(PASSO, ac * .6) && !(vel != null && vel == 0 && db < 50))) { mp += db; b = q; }
    if (gap) { trecho(ac, true); m += salto; a = q; at = now; D = 0; bad = false; }
    else if (vel == null) bad = true; else { double d = (vel + (va == null ? vel : va)) / 2 * s; D += d; md += d; }
    p = q; fix = now; va = vel; trecho(ac, false);
    if (gap) { gaps++; ponto(q, true); } else if (ult == null || dist(ult, q) >= 20) ponto(q, false);
  }
  synchronized String pontos() { return pts.toString(); }
  synchronized String json(boolean tudo) {
    try {
      JSONObject o = new JSONObject().put("ativa", true).put("ini", ini).put("m", m).put("mp", mp).put("md", md).put("nf", nf).put("nv", nv).put("mq", mq).put("mult", mult).put("gaps", gaps).put("n", pts.length()).put("valor", valor());
      if (p != null) o.put("lat", p[0]).put("lng", p[1]).put("acc", acc).put("idade", System.currentTimeMillis() - fix);
      if (tudo) {
        o.put("fix", fix).put("at", at).put("D", D).put("bad", bad).put("base", base).put("km", km).put("min", min).put("mc", mc);
        if (a != null) o.put("a", new JSONArray().put(a[0]).put(a[1]));
        o.put("pts", pts);
      }
      return o.toString();
    } catch (JSONException e) { return "{\"ativa\":false}"; }
  }
  private static File arq(Context c) { return new File(c.getFilesDir(), "corrida.json"); }
  synchronized void salvar(Context c) {
    try { File t = new File(c.getFilesDir(), "corrida.tmp");
      Files.write(t.toPath(), json(true).getBytes(StandardCharsets.UTF_8));
      Files.move(t.toPath(), arq(c).toPath(), StandardCopyOption.REPLACE_EXISTING, StandardCopyOption.ATOMIC_MOVE);
    } catch (IOException e) { }
  }
  static void apagar(Context c) { atual = null; arq(c).delete(); }
  static Conta nova(JSONObject t) throws JSONException {
    Conta c = new Conta(); c.ini = c.fix = System.currentTimeMillis();
    c.base = t.getDouble("base"); c.km = t.getDouble("km"); c.min = t.getDouble("min"); c.mc = t.getDouble("mc"); c.mult = t.getDouble("mult"); return c;
  }
  static synchronized Conta recuperar(Context x) {
    if (atual != null) return atual;
    try { if (!arq(x).exists()) return null;
      JSONObject o = new JSONObject(new String(Files.readAllBytes(arq(x).toPath()), StandardCharsets.UTF_8));
      Conta c = nova(o); c.ini = o.getLong("ini"); c.m = o.getDouble("m"); c.mp = o.optDouble("mp", 0); c.md = o.optDouble("md", 0); c.nf = o.optInt("nf"); c.nv = o.optInt("nv"); c.mq = o.optLong("mq"); c.gaps = o.getInt("gaps"); c.fix = o.getLong("fix"); c.pts = o.getJSONArray("pts"); c.acc = o.optDouble("acc", 99);
      if (o.has("a")) { JSONArray a = o.getJSONArray("a"); c.a = new double[]{a.getDouble(0), a.getDouble(1)}; c.p = new double[]{o.getDouble("lat"), o.getDouble("lng")}; c.ult = c.b = c.p; c.at = o.optLong("at", c.fix); c.D = o.optDouble("D", 0); c.bad = o.optBoolean("bad"); }
      return atual = c;
    } catch (Exception e) { return null; }
  }
}
