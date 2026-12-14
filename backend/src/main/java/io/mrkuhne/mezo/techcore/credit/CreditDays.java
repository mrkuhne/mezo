package io.mrkuhne.mezo.techcore.credit;

import java.time.LocalDate;
import java.time.ZoneId;

/** mezo-r36n9.458: the day allowances count in (spec §4.6: Europe/Budapest). */
public final class CreditDays {

    public static final ZoneId ZONE = ZoneId.of("Europe/Budapest");

    private CreditDays() {
    }

    public static LocalDate today() {
        return LocalDate.now(ZONE);
    }
}
