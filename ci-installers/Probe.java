import java.io.File;
import java.lang.reflect.*;
import java.util.function.Function;
// Runs the REAL classes of the installed app: CheckoutHelperLocator.find() and ProcessCheckoutHost.open(), with the app's own defaults
// (launcher, reader, fallback). Prints what the locator found and what the host did. The browser seam prints instead of opening a browser.
public class Probe {
  public static void main(String[] a) throws Exception {
    Class<?> loc = Class.forName("com.stilldock.mac.data.CheckoutHelperLocator");
    Object L = loc.getField("INSTANCE").get(null);
    Method find = loc.getMethod("find", kotlin.jvm.functions.Function1.class, kotlin.jvm.functions.Function1.class, String.class);
    File f = (File) find.invoke(L, (kotlin.jvm.functions.Function1<String,String>) System::getProperty, (kotlin.jvm.functions.Function1<String,String>) System::getenv, System.getProperty("os.name"));
    System.out.println("PROBE locator resources.dir=" + System.getProperty("compose.application.resources.dir"));
    System.out.println("PROBE locator found=" + f + " exists=" + (f != null && f.isFile()));
    Class<?> host = Class.forName("com.stilldock.mac.data.ProcessCheckoutHost");
    Constructor<?> k = null;
    for (Constructor<?> c : host.getDeclaredConstructors()) { Class<?>[] t = c.getParameterTypes(); if (t.length > 3 && t[t.length - 1].getName().endsWith("DefaultConstructorMarker")) k = c; }
    int n = k.getParameterCount() - 2; // real params
    Object[] args = new Object[n + 2];
    Class<?>[] t = k.getParameterTypes();
    for (int i = 0; i < n; i++) args[i] = t[i] == long.class ? (Object) 0L : t[i] == int.class ? (Object) 0 : t[i] == boolean.class ? (Object) false : null;
    args[1] = (kotlin.jvm.functions.Function1<String, kotlin.Unit>) u -> { System.out.println("PROBE browser_opened (fallback) url=" + u.replaceAll("install=[^&]*", "install=X")); return kotlin.Unit.INSTANCE; };
    args[8] = (kotlin.jvm.functions.Function1<String, kotlin.Unit>) r -> { System.out.println("PROBE onFallback reason=" + r); return kotlin.Unit.INSTANCE; };
    args[9] = (kotlin.jvm.functions.Function2<String, java.util.Map<String,String>, kotlin.Unit>) (nm, pr) -> { System.out.println("PROBE event " + nm + " " + pr); return kotlin.Unit.INSTANCE; };
    args[n] = ((1 << n) - 1) & ~2 & ~(1 << 8) & ~(1 << 9);
    args[n + 1] = null;
    k.setAccessible(true);
    Object h = k.newInstance(args);
    String url = a.length > 0 ? a[0] : "https://stilldock.com/checkout?plan=annual_now&currency=usd&install=probe0000";
    Method open = host.getMethod("open", String.class, String.class, kotlin.jvm.functions.Function0.class);
    open.invoke(h, url, "probe", (kotlin.jvm.functions.Function0<kotlin.Unit>) () -> { System.out.println("PROBE purchased"); return kotlin.Unit.INSTANCE; });
    System.out.println("PROBE open() returned, waiting " + (a.length > 1 ? a[1] : "25") + "s");
    Thread.sleep(Long.parseLong(a.length > 1 ? a[1] : "25") * 1000);
    System.out.println("PROBE done");
    System.exit(0);
  }
}
