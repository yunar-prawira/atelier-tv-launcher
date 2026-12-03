package com.yunar.atelier;

import android.content.Context;
import android.util.Log;

import java.io.File;
import java.io.FileWriter;
import java.io.PrintWriter;
import java.io.StringWriter;
import java.text.SimpleDateFormat;
import java.util.Date;
import java.util.Locale;

/**
 * Evidence files in the app's external files dir (arc.log, crash.log), bounded.
 *
 * arc.log used to be appended forever: the ARC check writes a line every time HOME comes back, which
 * on a 2 GB set that is never rebooted adds up to real storage over months.
 * Each file now rolls to `<name>.1` once it passes {@link #MAX_BYTES}, so at most two copies exist.
 */
final class Logs {

    static final long MAX_BYTES = 256 * 1024;

    private Logs() { }

    static synchronized void append(Context ctx, String name, String msg) {
        try {
            File dir = ctx.getExternalFilesDir(null);
            if (dir == null) { return; }
            File f = new File(dir, name);
            if (f.length() > MAX_BYTES) {
                File old = new File(dir, name + ".1");
                if (old.exists() && !old.delete()) { Log.w("ATELIER_LOG", "cannot drop " + old); }
                if (!f.renameTo(old)) { Log.w("ATELIER_LOG", "cannot roll " + f); }
            }
            FileWriter w = new FileWriter(f, true);
            try {
                w.write(new SimpleDateFormat("yyyy-MM-dd HH:mm:ss", Locale.US).format(new Date()));
                w.write(' ');
                w.write(msg);
                w.write('\n');
            } finally {
                w.close();
            }
        } catch (Exception ignored) { }
    }

    private static boolean crashHandlerInstalled;

    /**
     * Writes every uncaught exception to crash.log before the process dies, then hands it to the
     * previous handler so Android still restarts HOME as usual. logcat rotates within minutes on
     * this set; a file in the app dir is something the agent can pull a day later.
     */
    static synchronized void installCrashLog(Context ctx) {
        if (crashHandlerInstalled) { return; }
        crashHandlerInstalled = true;
        final Context app = ctx.getApplicationContext();
        final Thread.UncaughtExceptionHandler previous = Thread.getDefaultUncaughtExceptionHandler();
        Thread.setDefaultUncaughtExceptionHandler(new Thread.UncaughtExceptionHandler() {
            @Override public void uncaughtException(Thread t, Throwable e) {
                try {
                    StringWriter sw = new StringWriter();
                    e.printStackTrace(new PrintWriter(sw));
                    String ver = "";
                    try { ver = app.getPackageManager().getPackageInfo(app.getPackageName(), 0).versionName; }
                    catch (Exception ignored) { }
                    append(app, "crash.log", "v" + ver + " thread=" + t.getName() + "\n" + sw);
                } catch (Throwable ignored) { }
                if (previous != null) { previous.uncaughtException(t, e); }
            }
        });
    }
}
