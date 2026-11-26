package com.yunar.atelier;

/**
 * Off-device test for the gear-key boot repair decision.
 *
 * The device is unreachable most of the time (adbd is reaped on sleep), so the part of the
 * receiver that must not be wrong — "is this the boot wipe, or did the owner turn my service off?"
 * — is proven here as a pure function, on the JVM, against the real compiled class.
 */
public class BootPlanTest {

    private static int fails = 0;

    public static void main(String[] a) {
        // healthy: listed + master on
        expect("healthy", BootReceiver.PLAN_OK,
                BootReceiver.plan("com.yunar.atelier/com.yunar.atelier.AtelierA11y", "1", false));

        // the cold-boot wipe: master off, list null — and we have seen it work before
        expect("boot wipe (null list)", BootReceiver.PLAN_REPAIR,
                BootReceiver.plan(null, "0", true));
        expect("boot wipe (literal null)", BootReceiver.PLAN_REPAIR,
                BootReceiver.plan("null", "0", true));
        expect("boot wipe (empty string)", BootReceiver.PLAN_REPAIR,
                BootReceiver.plan("", "1", true));

        // master on but our entry lost, other services kept
        expect("list lost, others kept", BootReceiver.PLAN_REPAIR,
                BootReceiver.plan("com.other.svc/com.other.svc.X", "1", true));

        // never seen healthy: could be the owner's opt-out — never touch it
        expect("opt-out, never healthy", BootReceiver.PLAN_LEAVE,
                BootReceiver.plan(null, "0", false));
        expect("opt-out, others enabled", BootReceiver.PLAN_LEAVE,
                BootReceiver.plan("com.other.svc/com.other.svc.X", "1", false));

        // listed but master toggle off (owner switched accessibility off globally)
        expect("listed, master off", BootReceiver.PLAN_REPAIR,
                BootReceiver.plan("com.yunar.atelier/com.yunar.atelier.AtelierA11y", "0", true));

        // substring traps: a different package whose name contains ours must not count
        expect("substring is not ours", false,
                BootReceiver.hasOurs("com.yunar.atelier.fake/com.yunar.atelier.fake.X"));
        expect("substring does not satisfy plan", BootReceiver.PLAN_LEAVE,
                BootReceiver.plan("com.yunar.atelier.fake/com.yunar.atelier.fake.X", "1", false));

        // short component form (pkg/.Class) must be recognised as the same component
        expect("short form recognised", true,
                BootReceiver.hasOurs("com.yunar.atelier/.AtelierA11y"));

        // mixed list: ours is one item among several
        expect("mixed list, ours present", true,
                BootReceiver.hasOurs("com.a/a.B:com.yunar.atelier/com.yunar.atelier.AtelierA11y"));

        // norm() folds pkg/.Cls and pkg/pkg.Cls to one string
        expect("norm short", "com.yunar.atelier/com.yunar.atelier.AtelierA11y",
                BootReceiver.norm("com.yunar.atelier/.AtelierA11y"));
        expect("norm long", "com.yunar.atelier/com.yunar.atelier.AtelierA11y",
                BootReceiver.norm("com.yunar.atelier/com.yunar.atelier.AtelierA11y"));

        System.out.println(fails == 0 ? "ALL PASS" : (fails + " FAILED"));
        if (fails != 0) { System.exit(1); }
    }

    private static void expect(String name, int want, int got) {
        if (want != got) {
            fails++;
            System.out.println("FAIL " + name + ": want " + want + " got " + got);
        } else {
            System.out.println("ok   " + name);
        }
    }

    private static void expect(String name, boolean want, boolean got) {
        if (want != got) {
            fails++;
            System.out.println("FAIL " + name + ": want " + want + " got " + got);
        } else {
            System.out.println("ok   " + name);
        }
    }

    private static void expect(String name, String want, String got) {
        if (!want.equals(got)) {
            fails++;
            System.out.println("FAIL " + name + ": want " + want + " got " + got);
        } else {
            System.out.println("ok   " + name);
        }
    }
}
