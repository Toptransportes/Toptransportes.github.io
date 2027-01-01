package br.com.toptransportes.motorista;
import android.content.*;
import android.database.*;
import android.net.Uri;
import android.os.ParcelFileDescriptor;
import android.provider.OpenableColumns;
import java.io.*;

/** Entrega só a imagem do recibo para o app escolhido (WhatsApp etc.). */
public class Recibo extends ContentProvider {
  private File f() { return new File(getContext().getCacheDir(), "recibo-top.png"); }
  @Override public boolean onCreate() { return true; }
  @Override public String getType(Uri u) { return "image/png"; }
  @Override public ParcelFileDescriptor openFile(Uri u, String m) throws FileNotFoundException { return ParcelFileDescriptor.open(f(), ParcelFileDescriptor.MODE_READ_ONLY); }
  @Override public Cursor query(Uri u, String[] p, String s, String[] a, String o) {
    if (p == null) p = new String[]{OpenableColumns.DISPLAY_NAME, OpenableColumns.SIZE};
    MatrixCursor c = new MatrixCursor(p); Object[] r = new Object[p.length];
    for (int i = 0; i < p.length; i++) r[i] = OpenableColumns.DISPLAY_NAME.equals(p[i]) ? "recibo-top.png" : OpenableColumns.SIZE.equals(p[i]) ? (Object) f().length() : null;
    c.addRow(r); return c; }
  @Override public Uri insert(Uri u, ContentValues v) { return null; }
  @Override public int delete(Uri u, String s, String[] a) { return 0; }
  @Override public int update(Uri u, ContentValues v, String s, String[] a) { return 0; }
}
