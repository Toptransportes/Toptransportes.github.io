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
  long ini, fix; double base, km, min, mc, mult, m, mp, acc; int gaps;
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
  synchronized void add(double lat, double lng, double ac, long now, Double vel) {
    if (ac > ACC) return;
    double[] q = {lat, lng}; acc = ac;
    if (a == null) { a = b = p = q; fix = now; va = vel; ponto(q, false); return; }
    long quieto = now - fix; if (quieto <= 0) return;
    double s = quieto / 1000.0, salto = dist(p, q); if (salto / Math.max(s, 1) > 60) return;
    boolean gap = quieto > BURACO && salto > 50, parado = vel != null && vel < .7; double min = Math.max(PASSO, ac * .6);
    double db = dist(b, q); if (gap || (db >= min && !(parado && db < 50))) { mp += db; b = q; }
    if (vel != null && quieto <= 3000) { double v0 = va == null ? vel : va; if (!parado || (va != null && va >= .7)) m += (vel + v0) / 2 * s; a = q; }
    else if (vel != null) { if (salto >= min) m += salto; a = q; }
    else { double d = dist(a, q); if (gap || d >= min) { m += d; a = q; } }
    p = q; fix = now; va = vel;
    if (gap) { gaps++; ponto(q, true); } else if (ult == null || dist(ult, q) >= 20) ponto(q, false);
  }
  synchronized String pontos() { return pts.toString(); }
  synchronized String json(boolean tudo) {
    try {
      JSONObject o = new JSONObject().put("ativa", true).put("ini", ini).put("m", m).put("mp", mp).put("mult", mult).put("gaps", gaps).put("n", pts.length()).put("valor", valor());
      if (p != null) o.put("lat", p[0]).put("lng", p[1]).put("acc", acc).put("idade", System.currentTimeMillis() - fix);
      if (tudo) {
        o.put("fix", fix).put("base", base).put("km", km).put("min", min).put("mc", mc);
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
      Conta c = nova(o); c.ini = o.getLong("ini"); c.m = o.getDouble("m"); c.mp = o.optDouble("mp", 0); c.gaps = o.getInt("gaps"); c.fix = o.getLong("fix"); c.pts = o.getJSONArray("pts"); c.acc = o.optDouble("acc", 99);
      if (o.has("a")) { JSONArray a = o.getJSONArray("a"); c.a = new double[]{a.getDouble(0), a.getDouble(1)}; c.p = new double[]{o.getDouble("lat"), o.getDouble("lng")}; c.ult = c.b = c.a; }
      return atual = c;
    } catch (Exception e) { return null; }
  }
}
