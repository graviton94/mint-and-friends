import android.accessibilityservice.AccessibilityServiceInfo;
import android.app.UiAutomation;
import android.graphics.Rect;
import android.net.LocalServerSocket;
import android.net.LocalSocket;
import android.os.HandlerThread;
import android.os.Looper;
import android.os.SystemClock;
import android.view.InputDevice;
import android.view.KeyEvent;
import android.view.MotionEvent;
import android.view.accessibility.AccessibilityNodeInfo;
import java.io.BufferedReader;
import java.io.InputStreamReader;
import java.io.OutputStreamWriter;
import java.io.Writer;
import java.nio.charset.StandardCharsets;

/**
 * 에뮬레이터 안에서 도는 작은 눈과 손. 화면이 늘 움직여도 글자 자리를 읽고(uiautomator 는 멈출 때까지 기다리다 실패한다),
 * 손가락으로 누르는 것과 같은 터치를 넣는다. 게임은 건드리지 않는다.
 * 켜기: CLASSPATH=/data/local/tmp/eye.jar app_process / Eye  ·  소켓: localabstract:mint_eye (한 줄에 명령 하나)
 */
public class Eye {
  static UiAutomation ui;

  public static void main(String[] a) throws Exception {
    Looper.prepareMainLooper();
    HandlerThread t = new HandlerThread("eye"); t.start();
    Class<?> con = Class.forName("android.app.UiAutomationConnection");
    Class<?> face = Class.forName("android.app.IUiAutomationConnection");
    ui = UiAutomation.class.getDeclaredConstructor(Looper.class, face).newInstance(t.getLooper(), con.getDeclaredConstructor().newInstance());
    UiAutomation.class.getMethod("connect").invoke(ui);
    AccessibilityServiceInfo i = ui.getServiceInfo();
    i.flags |= AccessibilityServiceInfo.FLAG_INCLUDE_NOT_IMPORTANT_VIEWS;
    ui.setServiceInfo(i);
    LocalServerSocket ss = new LocalServerSocket("mint_eye");
    System.out.println("ready");
    while (true) {
      LocalSocket s = ss.accept();
      BufferedReader r = new BufferedReader(new InputStreamReader(s.getInputStream(), StandardCharsets.UTF_8));
      Writer w = new OutputStreamWriter(s.getOutputStream(), StandardCharsets.UTF_8);
      try {
        for (String l; (l = r.readLine()) != null; ) {
          String out;
          try { out = run(l.trim().split(" ")); } catch (Throwable e) { out = "ERR " + e.toString().replace('\n', ' '); }
          w.write(out); w.write('\n'); w.flush();
        }
      } catch (java.io.IOException e) { /* 끊기면 다음 손님 */ }
      s.close();
    }
  }

  static String run(String[] c) throws Exception {
    switch (c[0]) {
      case "ui": {
        try { UiAutomation.class.getMethod("clearCache").invoke(ui); } catch (NoSuchMethodException e) { /* 예전 기기 */ }
        AccessibilityNodeInfo root = ui.getRootInActiveWindow();
        StringBuilder b = new StringBuilder("[");
        if (root != null) walk(root, b, 0);
        return b.append("]").toString();
      }
      case "tap": drag(f(c[1]), f(c[2]), f(c[1]), f(c[2]), 70); return "ok";
      case "drag": drag(f(c[1]), f(c[2]), f(c[3]), f(c[4]), Integer.parseInt(c[5])); return "ok";
      case "key": {
        long n = SystemClock.uptimeMillis(); int k = Integer.parseInt(c[1]);
        ui.injectInputEvent(new KeyEvent(n, n, KeyEvent.ACTION_DOWN, k, 0), true);
        ui.injectInputEvent(new KeyEvent(n, n + 40, KeyEvent.ACTION_UP, k, 0), true);
        return "ok";
      }
      default: return "ERR ?";
    }
  }

  static float f(String s) { return Float.parseFloat(s); }

  static void drag(float x1, float y1, float x2, float y2, int ms) throws Exception {
    long t0 = SystemClock.uptimeMillis(), t = t0;
    touch(t0, t0, MotionEvent.ACTION_DOWN, x1, y1);
    boolean move = x1 != x2 || y1 != y2;
    while ((t = SystemClock.uptimeMillis()) < t0 + ms) {
      if (move) {
        float p = (t - t0) / (float) ms; p = p * p * (3 - 2 * p);
        touch(t0, t, MotionEvent.ACTION_MOVE, x1 + (x2 - x1) * p, y1 + (y2 - y1) * p);
      }
      Thread.sleep(16);
    }
    if (move) touch(t0, t, MotionEvent.ACTION_MOVE, x2, y2);
    touch(t0, SystemClock.uptimeMillis(), MotionEvent.ACTION_UP, x2, y2);
  }

  static void touch(long down, long now, int act, float x, float y) {
    MotionEvent e = MotionEvent.obtain(down, now, act, x, y, 0);
    e.setSource(InputDevice.SOURCE_TOUCHSCREEN);
    ui.injectInputEvent(e, false);
    e.recycle();
  }

  static void walk(AccessibilityNodeInfo n, StringBuilder b, int deep) {
    if (deep > 60) return;
    if (n.isVisibleToUser()) {
      Rect r = new Rect(); n.getBoundsInScreen(r);
      CharSequence x = n.getText(), d = n.getContentDescription();
      if (b.length() > 1) b.append(',');
      b.append("{\"x\":").append(r.left).append(",\"y\":").append(r.top).append(",\"w\":").append(r.width()).append(",\"h\":").append(r.height())
          .append(",\"b\":").append(n.isClickable()).append(",\"t\":");
      str(b, x != null && x.length() > 0 ? x : d == null ? "" : d); b.append(",\"p\":"); str(b, n.getPackageName() == null ? "" : n.getPackageName()); b.append('}');
    }
    for (int i = 0; i < n.getChildCount(); i++) { AccessibilityNodeInfo c = n.getChild(i); if (c != null) walk(c, b, deep + 1); }
  }

  static void str(StringBuilder b, CharSequence s) {
    b.append('"');
    for (int i = 0; i < s.length(); i++) {
      char c = s.charAt(i);
      if (c == '"' || c == '\\') b.append('\\').append(c); else if (c < 32) b.append(String.format("\\u%04x", (int) c)); else b.append(c);
    }
    b.append('"');
  }
}
