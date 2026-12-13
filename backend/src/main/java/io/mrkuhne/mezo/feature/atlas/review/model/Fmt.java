package io.mrkuhne.mezo.feature.atlas.review.model;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.LocalDate;
import java.util.Locale;

/**
 * Language-aware formatting and the small bilingual vocabulary of the review texts. Everything the owner reads is
 * written in both languages; {@code hu} is the default.
 */
public final class Fmt {

    private static final String[] MONTHS_HU = {"jan.", "febr.", "márc.", "ápr.", "máj.", "jún.", "júl.", "aug.", "szept.", "okt.", "nov.", "dec."};
    private static final String[] MONTHS_EN = {"Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"};
    private static final String[] MONTH_NAMES_HU = {"január", "február", "március", "április", "május", "június", "július", "augusztus", "szeptember", "október", "november", "december"};
    private static final String[] MONTH_NAMES_EN = {"January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"};

    private final boolean en;

    public Fmt(String language) {
        this.en = "en".equals(language);
    }

    public boolean en() {
        return en;
    }

    public String language() {
        return en ? "en" : "hu";
    }

    /** {@code hu} when Hungarian, {@code enText} when English. */
    public String t(String hu, String enText) {
        return en ? enText : hu;
    }

    /** A number with the given decimals, decimal comma in Hungarian, decimal point in English; a whole value drops the decimals. */
    public String num(double value, int decimals) {
        BigDecimal v = BigDecimal.valueOf(value).setScale(Math.max(0, decimals), RoundingMode.HALF_UP);
        String text = v.toPlainString();
        if (decimals > 0 && text.contains(".")) {
            text = text.replaceAll("0+$", "").replaceAll("\\.$", "");
        }
        return en ? text : text.replace('.', ',');
    }

    /** A signed number: a plus for growth, a minus for a drop. */
    public String signed(double value, int decimals) {
        String n = num(Math.abs(value), decimals);
        if (value > 0 && !n.equals("0")) {
            return "+" + n;
        }
        if (value < 0 && !n.equals("0")) {
            return "-" + n;
        }
        return n;
    }

    public String withUnit(double value, int decimals, String unit) {
        return num(value, decimals) + (unit == null || unit.isEmpty() ? "" : " " + unit);
    }

    /** {@code dec. 7.} / {@code Dec 7}. */
    public String day(LocalDate d) {
        return en ? MONTHS_EN[d.getMonthValue() - 1] + " " + d.getDayOfMonth() : MONTHS_HU[d.getMonthValue() - 1] + " " + d.getDayOfMonth() + ".";
    }

    /** {@code dec. 7. – dec. 13.}; the year is added when the range does not lie in {@code refYear}. */
    public String range(LocalDate from, LocalDate to, int refYear) {
        if (from.equals(to)) {
            return day(from) + (from.getYear() == refYear ? "" : (en ? ", " + from.getYear() : " (" + from.getYear() + ")"));
        }
        String span = day(from) + " – " + day(to);
        if (from.getYear() == refYear && to.getYear() == refYear) {
            return span;
        }
        return en ? span + ", " + to.getYear() : to.getYear() + ". " + span;
    }

    public String monthName(LocalDate d) {
        return en ? MONTH_NAMES_EN[d.getMonthValue() - 1] + " " + d.getYear() : d.getYear() + ". " + MONTH_NAMES_HU[d.getMonthValue() - 1];
    }

    public Locale locale() {
        return en ? Locale.ENGLISH : Locale.forLanguageTag("hu");
    }
}
