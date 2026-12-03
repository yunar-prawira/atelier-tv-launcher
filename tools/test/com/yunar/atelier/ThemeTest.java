package com.yunar.atelier;

/**
 * Off-device test for the seasonal theme calendar: which look AUTO picks on which date, what the
 * greeting adds, and that a hand-picked theme always wins. A wrong date here means a Christmas
 * screen in March, so every window edge is pinned.
 */
public class ThemeTest {

    private static int fails = 0;

    public static void main(String[] a) {
        // ---- AUTO picks by date, edges inclusive
        pick("30 Nov", 2026, 11, 30, Theme.ATELIER);
        pick("1 Dec", 2026, 12, 1, Theme.FESTIVE);
        pick("25 Dec", 2026, 12, 25, Theme.FESTIVE);
        pick("31 Dec", 2026, 12, 31, Theme.FESTIVE);
        pick("2 Jan", 2027, 1, 2, Theme.FESTIVE);
        pick("3 Jan", 2027, 1, 3, Theme.ATELIER);
        pick("31 Jul", 2027, 7, 31, Theme.ATELIER);
        pick("1 Aug", 2027, 8, 1, Theme.MERDEKA);
        pick("17 Aug", 2027, 8, 17, Theme.MERDEKA);
        pick("31 Aug", 2027, 8, 31, Theme.MERDEKA);
        pick("1 Sep", 2027, 9, 1, Theme.ATELIER);

        // Imlek 2027: new year 6 Feb, window 30 Jan .. 20 Feb (Cap Go Meh)
        pick("Imlek-8 (29 Jan 2027)", 2027, 1, 29, Theme.ATELIER);
        pick("Imlek-7 (30 Jan 2027)", 2027, 1, 30, Theme.IMLEK);
        pick("Imlek day (6 Feb 2027)", 2027, 2, 6, Theme.IMLEK);
        pick("Cap Go Meh (20 Feb 2027)", 2027, 2, 20, Theme.IMLEK);
        pick("after (21 Feb 2027)", 2027, 2, 21, Theme.ATELIER);
        // early Imlek 2028 (26 Jan): window opens 19 Jan, well after FESTIVE closes on 2 Jan
        pick("Imlek-7 (19 Jan 2028)", 2028, 1, 19, Theme.IMLEK);
        pick("18 Jan 2028", 2028, 1, 18, Theme.ATELIER);
        // leap year arithmetic: Imlek 2032 is 11 Feb, Cap Go Meh 25 Feb
        pick("Cap Go Meh 2032", 2032, 2, 25, Theme.IMLEK);
        pick("26 Feb 2032", 2032, 2, 26, Theme.ATELIER);
        // past the table: AUTO never guesses
        pick("Feb 2040 (no table)", 2040, 2, 12, Theme.ATELIER);

        // ---- a saved choice always wins; junk falls back to AUTO
        resolve("manual atelier in Dec", "atelier", 2026, 12, 25, Theme.ATELIER);
        resolve("manual imlek in Aug", "imlek", 2027, 8, 17, Theme.IMLEK);
        resolve("upper case id", " FESTIVE ", 2027, 5, 5, Theme.FESTIVE);
        resolve("auto", "auto", 2026, 12, 25, Theme.FESTIVE);
        resolve("null file", null, 2027, 8, 2, Theme.MERDEKA);
        resolve("garbage file", "rainbow!!", 2027, 3, 3, Theme.ATELIER);

        // ---- greeting suffix
        occ("Christmas", Theme.FESTIVE, 2026, 12, 25, "MERRY CHRISTMAS");
        occ("30 Dec", Theme.FESTIVE, 2026, 12, 30, "MERRY CHRISTMAS");
        occ("31 Dec", Theme.FESTIVE, 2026, 12, 31, "HAPPY NEW YEAR");
        occ("1 Jan", Theme.FESTIVE, 2027, 1, 1, "HAPPY NEW YEAR");
        occ("festive by hand in May", Theme.FESTIVE, 2027, 5, 1, null);
        occ("Imlek", Theme.IMLEK, 2027, 2, 6, "HAPPY LUNAR NEW YEAR");
        occ("Imlek by hand in Aug", Theme.IMLEK, 2027, 8, 17, null);
        occ("17 Aug", Theme.MERDEKA, 2027, 8, 17, "HAPPY INDEPENDENCE DAY");
        occ("atelier in Dec", Theme.ATELIER, 2026, 12, 25, null);
        occ("null theme", null, 2026, 12, 25, null);

        // ---- epoch day sanity
        eq("epoch 1970-01-01", 0L, Theme.epochDay(1970, 1, 1));
        eq("epoch 2000-03-01", 11017L, Theme.epochDay(2000, 3, 1));
        eq("2028 leap day", Theme.epochDay(2028, 3, 1) - 1, Theme.epochDay(2028, 2, 29));

        // ---- every theme is complete
        for (Theme t : Theme.ALL) {
            if (t.id == null || t.name == null || (t.ring >>> 24) != 0xFF || (t.accent >>> 24) != 0xFF) {
                fails++; System.out.println("FAIL incomplete theme " + t.id);
            }
            if (Theme.byId(t.id) != t) { fails++; System.out.println("FAIL byId round trip " + t.id); }
        }

        System.out.println(fails == 0 ? "ThemeTest: ALL PASS" : "ThemeTest: " + fails + " FAILED");
        System.exit(fails == 0 ? 0 : 1);
    }

    private static void pick(String what, int y, int m, int d, Theme want) {
        Theme got = Theme.seasonal(y, m, d);
        if (got != want) { fails++; System.out.println("FAIL " + what + ": want " + want.id + ", got " + got.id); }
    }

    private static void resolve(String what, String choice, int y, int m, int d, Theme want) {
        Theme got = Theme.resolve(choice, y, m, d);
        if (got != want) { fails++; System.out.println("FAIL " + what + ": want " + want.id + ", got " + got.id); }
    }

    private static void occ(String what, Theme t, int y, int m, int d, String want) {
        String got = Theme.occasion(t, y, m, d);
        if (want == null ? got != null : !want.equals(got)) {
            fails++; System.out.println("FAIL " + what + ": want " + want + ", got " + got);
        }
    }

    private static void eq(String what, long want, long got) {
        if (want != got) { fails++; System.out.println("FAIL " + what + ": want " + want + ", got " + got); }
    }
}
