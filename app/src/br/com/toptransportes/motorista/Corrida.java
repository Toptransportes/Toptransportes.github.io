package br.com.toptransportes.motorista;
import android.app.*;
import android.content.*;
import android.content.pm.ServiceInfo;
import android.graphics.*;
import android.graphics.drawable.GradientDrawable;
import android.location.*;
import android.os.*;
import android.provider.Settings;
import android.view.*;
import android.widget.*;
import java.util.Locale;

/** Conta a corrida com a tela apagada ou outro app aberto, e mostra a janelinha. */
public class Corrida extends Service implements LocationListener {
  static volatile boolean rodando;
  private final Handler h = new Handler(Looper.getMainLooper());
  private LocationManager lm; private PowerManager.WakeLock wl; private WindowManager wm;
  private LinearLayout bolha; private TextView tValor, tInfo; private WindowManager.LayoutParams lp; private int seg;
  private static final Locale BR = new Locale("pt", "BR");

  @Override public IBinder onBind(Intent i) { return null; }
  @Override public int onStartCommand(Intent i, int f, int id) {
    Conta c = Conta.recuperar(this);
    try {
      getSystemService(NotificationManager.class).createNotificationChannel(new NotificationChannel("corrida", "Corrida em andamento", NotificationManager.IMPORTANCE_LOW));
      Notification n = aviso(c);
      if (Build.VERSION.SDK_INT >= 29) startForeground(1, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_LOCATION); else startForeground(1, n);
      if (c == null) { stopSelf(); return START_NOT_STICKY; }
      if (!rodando) {
        lm = getSystemService(LocationManager.class); 
        if (Build.VERSION.SDK_INT >= 31) lm.requestLocationUpdates(LocationManager.GPS_PROVIDER, new LocationRequest.Builder(1000).setQuality(LocationRequest.QUALITY_HIGH_ACCURACY).setMinUpdateIntervalMillis(500).setMaxUpdateDelayMillis(0).build(), getMainExecutor(), this);
        else lm.requestLocationUpdates(LocationManager.GPS_PROVIDER, 1000, 0, this, Looper.getMainLooper());
        wl = getSystemService(PowerManager.class).newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "top:corrida"); wl.acquire(12 * 3600 * 1000L);
        wm = getSystemService(WindowManager.class); rodando = true; h.post(passo);
      }
    } catch (Exception e) { android.util.Log.e("TopMotorista", "servico", e); stopSelf(); return START_NOT_STICKY; } // volta a contar quando o app for aberto
    return START_STICKY;
  }
  private final Runnable passo = new Runnable() { public void run() {
    Conta c = Conta.atual; if (c == null || !rodando) return;
    janela(c);
    if (seg % 5 == 0) { c.salvar(Corrida.this); getSystemService(NotificationManager.class).notify(1, aviso(c)); }
    if (seg % 30 == 0) Envio.flush(Corrida.this); seg++; h.postDelayed(this, 1000);
  } };
  private static String tempo(Conta c) { long s = (System.currentTimeMillis() - c.ini) / 1000; return s >= 3600 ? String.format(BR, "%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60) : String.format(BR, "%02d:%02d", s / 60, s % 60); }
  private static String info(Conta c) { return String.format(BR, "%.2f km  %s", c.m / 1000, tempo(c)); }
  private PendingIntent abrir() { return PendingIntent.getActivity(this, 0, new Intent(this, Tela.class).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK), PendingIntent.FLAG_IMMUTABLE); }
  private Notification aviso(Conta c) {
    return new Notification.Builder(this, "corrida").setSmallIcon(android.R.drawable.ic_menu_mylocation).setOngoing(true).setOnlyAlertOnce(true).setContentIntent(abrir())
      .setContentTitle(c == null ? "Top Motorista" : String.format(BR, "R$ %,.2f", c.valor())).setContentText(c == null ? "" : info(c)).build();
  }
  private int dp(float v) { return Math.round(v * getResources().getDisplayMetrics().density); }
  private void janela(Conta c) {
    if (Tela.visivel || !Settings.canDrawOverlays(this)) { tirar(); return; }
    if (bolha == null) criar();
    if (bolha == null) return;
    tValor.setText(String.format(BR, "R$ %,.2f", c.valor()));
    boolean semGps = System.currentTimeMillis() - c.fix > Conta.BURACO;
    tInfo.setText(semGps ? "Sem GPS  " + tempo(c) : info(c)); tInfo.setTextColor(semGps ? 0xFFFFB19F : 0xFFF5F2EC);
  }
  private void tirar() { if (bolha != null) { try { wm.removeView(bolha); } catch (Exception e) { } bolha = null; } }
  private void criar() {
    bolha = new LinearLayout(this); bolha.setOrientation(LinearLayout.VERTICAL); bolha.setPadding(dp(16), dp(9), dp(16), dp(10));
    GradientDrawable g = new GradientDrawable(); g.setColor(0xF20A0A0A); g.setCornerRadius(dp(14)); g.setStroke(dp(2), 0xFFE8C97A); bolha.setBackground(g);
    tValor = new TextView(this); tValor.setTextSize(24); tValor.setTextColor(0xFFE8C97A); tValor.setTypeface(Typeface.DEFAULT_BOLD); tValor.setFontFeatureSettings("tnum");
    tInfo = new TextView(this); tInfo.setTextSize(15); tInfo.setFontFeatureSettings("tnum"); bolha.addView(tValor); bolha.addView(tInfo);
    bolha.setContentDescription("Corrida em andamento. Toque para abrir o Top Motorista.");
    if (lp == null) { lp = new WindowManager.LayoutParams(-2, -2, WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY, WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE, PixelFormat.TRANSLUCENT); lp.gravity = Gravity.TOP | Gravity.START; lp.x = dp(12); lp.y = dp(150); }
    bolha.setOnTouchListener(new View.OnTouchListener() { float x, y; int ox, oy; boolean moveu;
      public boolean onTouch(View v, MotionEvent e) {
        switch (e.getAction()) {
          case MotionEvent.ACTION_DOWN: x = e.getRawX(); y = e.getRawY(); ox = lp.x; oy = lp.y; moveu = false; return true;
          case MotionEvent.ACTION_MOVE: float dx = e.getRawX() - x, dy = e.getRawY() - y; if (Math.hypot(dx, dy) > dp(8)) moveu = true;
            if (moveu && bolha != null) { lp.x = Math.max(0, ox + (int) dx); lp.y = Math.max(0, oy + (int) dy); wm.updateViewLayout(bolha, lp); } return true;
          case MotionEvent.ACTION_UP: if (!moveu) { v.performClick(); startActivity(new Intent(Corrida.this, Tela.class).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)); } return true;
        } return false; } });
    try { wm.addView(bolha, lp); } catch (Exception e) { bolha = null; }
  }
  @Override public void onLocationChanged(Location l) { Conta c = Conta.atual; if (c != null) c.add(l.getLatitude(), l.getLongitude(), l.hasAccuracy() ? l.getAccuracy() : 30, System.currentTimeMillis() - (SystemClock.elapsedRealtimeNanos() - l.getElapsedRealtimeNanos()) / 1000000, l.hasSpeed() ? (double) l.getSpeed() : null); }
  @Override public void onProviderEnabled(String p) { }
  @Override public void onProviderDisabled(String p) { }
  @Override public void onStatusChanged(String p, int s, Bundle b) { }
  @Override public void onDestroy() { rodando = false; h.removeCallbacksAndMessages(null); tirar(); if (lm != null) lm.removeUpdates(this); if (wl != null && wl.isHeld()) wl.release(); super.onDestroy(); }
}
