package com.yunar.atelier;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.util.Log;

/**
 * Puts the gear key back after a cold boot — and nothing else.
 *
 * Why this exists: this TCL firmware wipes the secure settings on a cold start
 * (`accessibility_enabled=0`, `enabled_accessibility_services=null`), so the remote's gear key
 * (vendor keycode 4077) stops reaching {@link AtelierA11y}. That used to be repaired by a cron job
 * on the operator's machine over adb every 3 minutes — which meant the set was only correct while a
 * computer was watching it, and the repair silently did nothing whenever adbd had been reaped.
 *
 * The app already holds WRITE_SECURE_SETTINGS (granted once over adb, re-granted by the install
 * script), so it can do this itself, once, at the exact moment the settings were wiped. No polling,
 * no foreground service, no network, no host.
 *
 * Rules kept from the audit of the old host-side repair (do not regress these):
 *  - never write the whole service list: read it, touch only OUR component, keep every other
 *    accessibility service the owner enabled;
 *  - only repair a service this app has SEEN healthy once (a sticky flag). The boot wipe and the
 *    owner switching our service off look identical in the settings, so without that flag an
 *    auto-repair is indistinguishable from overriding a deliberate choice;
 *  - write through the settings API and read back — a silent failure must be logged, not assumed.
 */
public class BootReceiver extends BroadcastReceiver {

    private static final String TAG = "ATELIER_BOOT";
    private static final String PKG = "com.yunar.atelier";
    private static final String COMPONENT = PKG + "/" + PKG + ".AtelierA11y";
    private static final String PREFS = "atelier_boot";
    private static final String SEEN_OK = "a11y_seen_healthy";

    /** Settings already say what we want: nothing to do. */
    static final int PLAN_OK = 0;
    /** Broken, but we have never seen it work: could be the owner's opt-out. Report, don't touch. */
    static final int PLAN_LEAVE = 1;
    /** Broken and previously healthy: this is the boot wipe. Repair it. */
    static final int PLAN_REPAIR = 2;

    @Override public void onReceive(Context ctx, Intent intent) {
        String action = intent == null ? null : intent.getAction();
        if (!Intent.ACTION_BOOT_COMPLETED.equals(action)
                && !Intent.ACTION_MY_PACKAGE_REPLACED.equals(action)) {
            return;
        }
        ensure(ctx, Intent.ACTION_BOOT_COMPLETED.equals(action) ? "boot" : "update");
    }

    /**
     * The whole decision, as a pure function of three readings, so it can be tested off-device.
     *
     * @param raw     `settings get secure enabled_accessibility_services` (null / "null" / "a:b")
     * @param enabled `settings get secure accessibility_enabled` ("0" / "1" / null)
     * @param seenOk  sticky flag: has this app ever observed the service actually enabled?
     */
    static int plan(String raw, String enabled, boolean seenOk) {
        if (hasOurs(raw) && "1".equals(enabled)) { return PLAN_OK; }
        return seenOk ? PLAN_REPAIR : PLAN_LEAVE;
    }

    /** Is our component an exact list item (not a substring of someone else's package)? */
    static boolean hasOurs(String raw) {
        if (raw == null || raw.equals("null")) { return false; }
        for (String c : raw.split(":")) {
            if (c != null && norm(c.trim()).equals(norm(COMPONENT))) { return true; }
        }
        return false;
    }

    /**
     * Idempotent repair of our own accessibility entry. Returns true when the settings read back
     * correct afterwards, false when there was nothing safe to do (or the write was denied).
     */
    static boolean ensure(Context ctx, String why) {
        try {
            android.content.ContentResolver cr = ctx.getContentResolver();
            String raw = android.provider.Settings.Secure.getString(
                    cr, "enabled_accessibility_services");
            String enabled = android.provider.Settings.Secure.getString(
                    cr, "accessibility_enabled");

            android.content.SharedPreferences sp =
                    ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE);
            boolean seenOk = sp.getBoolean(SEEN_OK, false);

            int decision = plan(raw, enabled, seenOk);

            if (decision == PLAN_OK) {
                if (!seenOk) { sp.edit().putBoolean(SEEN_OK, true).apply(); }
                return true;
            }
            if (decision == PLAN_LEAVE) {
                Log.i(TAG, "not repairing (" + why + "): service never observed healthy — "
                        + "treating this as the owner's opt-out, not a fault");
                return false;
            }

            // PLAN_REPAIR: add our component to whatever else is enabled, master toggle on.
            java.util.List<String> comps = new java.util.ArrayList<String>();
            if (raw != null && !raw.equals("null") && raw.trim().length() > 0) {
                for (String c : raw.split(":")) {
                    if (c != null && c.trim().length() > 0) { comps.add(c.trim()); }
                }
            }
            if (!hasOurs(raw)) { comps.add(COMPONENT); }
            android.provider.Settings.Secure.putString(
                    cr, "enabled_accessibility_services", join(comps));
            android.provider.Settings.Secure.putString(cr, "accessibility_enabled", "1");

            String after = android.provider.Settings.Secure.getString(
                    cr, "enabled_accessibility_services");
            String afterEnabled = android.provider.Settings.Secure.getString(
                    cr, "accessibility_enabled");
            boolean ok = hasOurs(after) && "1".equals(afterEnabled);
            Log.i(TAG, (ok ? "gear key restored (" : "gear key restore FAILED (") + why
                    + "), enabled=" + afterEnabled + " list=" + after);
            return ok;
        } catch (Exception e) {
            // Missing WRITE_SECURE_SETTINGS is the normal reason: it is dropped on every reinstall
            // and re-granted by the deploy script. The gear key then just does nothing.
            Log.i(TAG, "gear key restore skipped (" + why + "): " + e);
            return false;
        }
    }

    static String norm(String comp) {
        if (comp == null) { return ""; }
        if (comp.indexOf('/') < 0) { return comp; }
        String pkg = comp.substring(0, comp.indexOf('/'));
        String cls = comp.substring(comp.indexOf('/') + 1);
        if (cls.startsWith(".")) { cls = pkg + cls; }
        return pkg + "/" + cls;
    }

    static String join(java.util.List<String> comps) {
        if (comps.isEmpty()) { return "null"; }
        StringBuilder sb = new StringBuilder();
        for (String c : comps) {
            if (sb.length() > 0) { sb.append(':'); }
            sb.append(c);
        }
        return sb.toString();
    }
}
