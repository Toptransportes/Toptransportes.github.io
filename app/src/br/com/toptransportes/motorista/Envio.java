package br.com.toptransportes.motorista;
import android.content.*;
import org.json.*;
import java.io.*;
import java.net.*;
import java.nio.charset.StandardCharsets;
import java.nio.file.*;

/** Fila de corridas e recibos, enviada ao script do Google. Guarda e reenvia quando houver internet. */
final class Envio {
  static final String TOKEN = "20f114b652d7fe2122f1";
  private static volatile boolean rodando;
  private static SharedPreferences sp(Context c) { return c.getSharedPreferences("top", Context.MODE_PRIVATE); }
  static String url(Context c) { return sp(c).getString("url", ""); }
  static void setUrl(Context c, String u) { sp(c).edit().putString("url", u).apply(); flush(c); }
  private static File arq(Context c) { return new File(c.getFilesDir(), "fila.json"); }
  private static synchronized JSONArray ler(Context c) {
    try { if (arq(c).exists()) return new JSONArray(new String(Files.readAllBytes(arq(c).toPath()), StandardCharsets.UTF_8)); } catch (Exception e) { }
    return new JSONArray();
  }
  private static synchronized void salvar(Context c, JSONArray a) {
    try { Files.write(arq(c).toPath(), a.toString().getBytes(StandardCharsets.UTF_8)); } catch (IOException e) { }
  }
  static synchronized int pendentes(Context c) { return ler(c).length(); }
  static synchronized void add(Context c, JSONObject o) { JSONArray a = ler(c); a.put(o); salvar(c, a); flush(c); }
  static void flush(final Context c) {
    if (rodando) return; final String u = url(c); if (u == null || u.isEmpty()) return;
    rodando = true;
    new Thread(() -> { try {
      while (true) {
        JSONObject item;
        synchronized (Envio.class) { JSONArray a = ler(c); if (a.length() == 0) break; item = a.getJSONObject(0); }
        if (!post(u, item)) break;
        synchronized (Envio.class) { JSONArray a = ler(c); if (a.length() > 0) { a.remove(0); salvar(c, a); } }
      }
    } catch (Exception e) { } finally { rodando = false; } }).start();
  }
  private static boolean post(String u, JSONObject o) {
    HttpURLConnection con = null;
    try {
      o.put("token", TOKEN);
      con = (HttpURLConnection) new URL(u).openConnection();
      con.setRequestMethod("POST"); con.setDoOutput(true); con.setConnectTimeout(15000); con.setReadTimeout(45000);
      con.setInstanceFollowRedirects(true); con.setRequestProperty("Content-Type", "application/json; charset=utf-8");
      try (OutputStream os = con.getOutputStream()) { os.write(o.toString().getBytes(StandardCharsets.UTF_8)); }
      int code = con.getResponseCode();
      return code >= 200 && code < 400;
    } catch (Exception e) { return false; } finally { if (con != null) con.disconnect(); }
  }
}
