package com.yunar.atelier;

/**
 * Seasonal looks for the home screen. Pure Java on purpose: no Android types, so the calendar
 * logic (which theme is active on which date, and what the greeting says) is tested on the JVM by
 * tools/test/run.sh without a device.
 *
 * Rules the owner chose (2026-12 interview):
 *  - ATELIER is the everyday look, used whenever no holiday window is open.
 *  - AUTO follows the calendar; a theme picked by hand always wins over AUTO.
 *  - Everything is static: tint + ornaments drawn once, nothing animates, nothing runs while idle.
 *  - The greeting keeps the time of day and adds the occasion in English:
 *    "GOOD AFTERNOON · MERRY CHRISTMAS". The occasion only shows inside its real date window and
 *    only while the matching theme is on screen, so a hand-picked Imlek look in August stays quiet.
 *
 * Windows (inclusive):
 *  - FESTIVE  1 Dec – 2 Jan. MERRY CHRISTMAS 1–30 Dec, HAPPY NEW YEAR 31 Dec – 2 Jan.
 *  - IMLEK    7 days before Lunar New Year through Cap Go Meh (day 15 = new year + 14).
 *  - MERDEKA  1–31 Aug, HAPPY INDEPENDENCE DAY.
 */
final class Theme {

    static final String AUTO = "auto";

    static final int ORN_NONE = 0;
    static final int ORN_SNOW = 1;
    static final int ORN_LANTERN = 2;
    static final int ORN_BUNTING = 3;

    final String id;
    /** Menu label (English UI copy, by request). */
    final String name;
    final String subtitle;
    final int ink;
    /** Headings, chips, focus fills: what used to be the GOLD constant. */
    final int accent;
    /** Focus ring and dock underline. */
    final int ring;
    final int label;
    /** Hairline under the clock. */
    final int rule;
    /** Radial glow from the top-left corner, 0 for none. */
    final int glow;
    /** Flat wash over the whole backdrop, 0 for none. */
    final int wash;
    final int ornament;

    private Theme(String id, String name, String subtitle, int ink, int accent, int ring, int label,
                  int rule, int glow, int wash, int ornament) {
        this.id = id;
        this.name = name;
        this.subtitle = subtitle;
        this.ink = ink;
        this.accent = accent;
        this.ring = ring;
        this.label = label;
        this.rule = rule;
        this.glow = glow;
        this.wash = wash;
        this.ornament = ornament;
    }

    static final Theme ATELIER = new Theme("atelier", "ATELIER", "Everyday · champagne gold",
            0xFFF6F3EE, 0xFFC8A96A, 0xFFE0B93F, 0xFFC6C1B9, 0x99C9A227, 0, 0, ORN_NONE);

    static final Theme FESTIVE = new Theme("festive", "FESTIVE", "Christmas & New Year",
            0xFFF7F4EF, 0xFFD9B45A, 0xFFF0C75E, 0xFFD3CDC2, 0xCCC8303C,
            0x59A0182A, 0x1A0E3B24, ORN_SNOW);

    static final Theme IMLEK = new Theme("imlek", "IMLEK", "Lunar New Year",
            0xFFFBF3E4, 0xFFF2C14E, 0xFFFFCC4D, 0xFFE8D9C0, 0xCCD9302C,
            0x66C8102E, 0x1F5A0A0A, ORN_LANTERN);

    static final Theme MERDEKA = new Theme("merdeka", "17 AGUSTUS", "Independence Day",
            0xFFFAFAFA, 0xFFEDE7E3, 0xFFE53935, 0xFFE6E1DD, 0xCCE53935,
            0x4DB71C1C, 0x14000000, ORN_BUNTING);

    static final Theme[] ALL = { ATELIER, FESTIVE, IMLEK, MERDEKA };

    /** Unknown or null ids give null, so a hand-edited theme.txt can never break HOME. */
    static Theme byId(String id) {
        if (id == null) { return null; }
        String k = id.trim().toLowerCase(java.util.Locale.US);
        for (Theme t : ALL) { if (t.id.equals(k)) { return t; } }
        return null;
    }

    /** What the screen shows for a saved choice on a given date (month 1–12). */
    static Theme resolve(String choice, int y, int m, int d) {
        Theme picked = byId(choice);
        return picked != null ? picked : seasonal(y, m, d);
    }

    /** The calendar's pick: a holiday theme inside its window, ATELIER otherwise. */
    static Theme seasonal(int y, int m, int d) {
        if (m == 12 || (m == 1 && d <= 2)) { return FESTIVE; }
        if (m == 8) { return MERDEKA; }
        if (inImlek(y, m, d)) { return IMLEK; }
        return ATELIER;
    }

    /**
     * Greeting suffix for this theme on this date, or null. Only the date's own occasion, and only
     * when the theme on screen is that occasion's theme.
     */
    static String occasion(Theme t, int y, int m, int d) {
        if (t == null) { return null; }
        if (t == FESTIVE) {
            if (m == 12 && d == 31) { return "HAPPY NEW YEAR"; }
            if (m == 1 && d <= 2) { return "HAPPY NEW YEAR"; }
            if (m == 12) { return "MERRY CHRISTMAS"; }
            return null;
        }
        if (t == IMLEK) { return inImlek(y, m, d) ? "HAPPY LUNAR NEW YEAR" : null; }
        if (t == MERDEKA) { return m == 8 ? "HAPPY INDEPENDENCE DAY" : null; }
        return null;
    }

    /**
     * Lunar New Year (Gregorian month, day). Checked 2026-12 against several published calendars
     * (2030 is 3 Feb). Past 2036 AUTO simply stops picking IMLEK; picking it by hand still works.
     * Extend the table, don't compute it: the lunisolar rules are not worth the risk on a TV.
     */
    private static final int[][] LUNAR_NEW_YEAR = {
            {2026, 2, 17}, {2027, 2, 6}, {2028, 1, 26}, {2029, 2, 13}, {2030, 2, 3},
            {2031, 1, 23}, {2032, 2, 11}, {2033, 1, 31}, {2034, 2, 19}, {2035, 2, 8},
            {2036, 1, 28},
    };

    static int[] lunarNewYear(int y) {
        for (int[] e : LUNAR_NEW_YEAR) { if (e[0] == y) { return new int[]{e[1], e[2]}; } }
        return null;
    }

    static boolean inImlek(int y, int m, int d) {
        int[] ny = lunarNewYear(y);
        if (ny == null) { return false; }
        long day = epochDay(y, m, d);
        long start = epochDay(y, ny[0], ny[1]) - 7;
        long end = epochDay(y, ny[0], ny[1]) + 14;     // Cap Go Meh, the 15th day
        return day >= start && day <= end;
    }

    /** Days since 1970-01-01 for a proleptic Gregorian date (H. Hinnant's days_from_civil). */
    static long epochDay(int y, int m, int d) {
        int yy = m <= 2 ? y - 1 : y;
        long era = (yy >= 0 ? yy : yy - 399) / 400;
        long yoe = yy - era * 400;
        long doy = (153L * (m + (m > 2 ? -3 : 9)) + 2) / 5 + d - 1;
        long doe = yoe * 365 + yoe / 4 - yoe / 100 + doy;
        return era * 146097 + doe - 719468;
    }
}
