package io.mrkuhne.mezo.feature.atlas.discovery;

import java.util.Locale;
import java.util.Map;

/**
 * The owner-visible sentences of the discovery capability, Hungarian and English. Associative wording only: "goes with" /
 * "együtt jár", never a cause. Never "Mezo", never an emoji.
 */
public final class DiscoveryTexts {

    private static final Map<String, String[]> ALTERNATIVES = Map.of(
        "reverse_direction", new String[] {
            "Lehet, hogy fordítva igaz: nem az első változik a második előtt, hanem a második hat az elsőre, vagy mindkettő egyszerre mozog.",
            "It may run the other way round: the second thing may shape the first, or both may simply move at the same time."},
        "shared_cause_workload", new String[] {
            "Egy harmadik dolog, például a hét terhelése vagy általános üteme mindkettőt mozgathatja, anélkül hogy a kettő közt közvetlen kapcsolat lenne.",
            "A third thing, such as how heavy or busy the week is, may move both without the two being linked directly."},
        "weekday_effect", new String[] {
            "A hétköznapok és a hétvége eltérő ritmusa magyarázhatja az együttjárást.",
            "The different rhythm of weekdays and weekends may explain the association."},
        "self_report_bias", new String[] {
            "Legalább az egyik érték saját megítélésen alapul, ezért a hangulatod színezheti mindkettőt.",
            "At least one of the values is self-reported, so your mood may colour both."},
        "measurement_gap", new String[] {
            "Sok napról hiányzik az adat, ezért a kép torzulhat.",
            "Many days have no data, so the picture may be skewed."},
        "small_sample", new String[] {
            "Kevés nap áll a becslés mögött, véletlenül is kijöhet ilyen összefüggés.",
            "Few days stand behind the estimate; an association like this can appear by chance."},
        "recent_change", new String[] {
            "Az időszak két felében az összefüggés mást mutat, lehet, hogy mostanában változott valami.",
            "The association looks different in the two halves of the period; something may have changed lately."});

    private DiscoveryTexts() {
    }

    public static String alternative(String code, String lang) {
        String[] pair = ALTERNATIVES.get(code);
        return pair == null ? code : "en".equals(lang) ? pair[1] : pair[0];
    }

    /** Strength words for a magnitude: hu gyenge/közepes/erős, en weak/moderate/strong. */
    public static String strengthWord(String magnitude, String lang) {
        boolean en = "en".equals(lang);
        return switch (magnitude) {
            case "negligible" -> en ? "negligible" : "elhanyagolható";
            case "small" -> en ? "weak" : "gyenge";
            case "medium" -> en ? "moderate" : "közepes";
            default -> en ? "strong" : "erős";
        };
    }

    /**
     * The template statement: names both variables, the direction and the strength, in associative words, with the
     * numbers the fact sheet holds (r or delta, days). {@code lag} is how many days after x the y value is read.
     */
    public static String statement(String xLabel, String yLabel, String direction, String magnitude, int lag, String measure,
                                   double value, int n, String lang) {
        boolean en = "en".equals(lang);
        Locale locale = en ? Locale.ENGLISH : Locale.forLanguageTag("hu");
        String strength = strengthWord(magnitude, lang);
        String number = String.format(locale, "%.2f", value);
        String stat = "cliffs_delta".equals(measure) ? "delta = " + number : "r = " + number;
        boolean positive = "positive".equals(direction);
        if (en) {
            String when = lag == 0 ? "" : lag == 1 ? " the next day" : " " + lag + " days later";
            String trend = positive ? "higher" : "lower";
            return "A " + strength + " association: when " + xLabel + " is higher, " + yLabel + " tends to be " + trend
                + when + " (" + stat + ", " + n + " days). The two go together; this alone does not show that one drives the other.";
        }
        String when = lag == 0 ? "" : lag == 1 ? " másnap" : " " + lag + " nappal később";
        String trend = positive ? "magasabb" : "alacsonyabb";
        return "Ez egy " + strength + " együttjárás: amikor a(z) " + xLabel + " magasabb, a(z) " + yLabel + " hajlamos "
            + trend + " lenni" + when + " (" + stat + ", " + n + " nap). Együtt járnak, de ez önmagában nem mutatja, hogy az egyik hat a másikra.";
    }

    public static String uncertaintyNote(boolean survives, boolean confounded, int n, String lang) {
        boolean en = "en".equals(lang);
        if (!survives) {
            return en ? "Exploratory: with this many pairs tested at once, an association like this can easily be chance."
                : "Feltáró jel: ennyi egyszerre vizsgált pár mellett könnyen lehet véletlen.";
        }
        if (confounded) {
            return en ? "A third factor weakens this association; read it with care."
                : "Egy harmadik tényező gyengíti az összefüggést, óvatosan értelmezd.";
        }
        if (n < 21) {
            return en ? "Based on few days; treat it as a hint." : "Kevés napra épül, vedd jelzésnek.";
        }
        return en ? "An observed association over your own days, not a cause." : "A saját napjaidon megfigyelt együttjárás, nem ok-okozat.";
    }

    public static String confounderNote(String label, boolean weakens, double partial, double raw, String lang) {
        boolean en = "en".equals(lang);
        Locale locale = en ? Locale.ENGLISH : Locale.forLanguageTag("hu");
        String p = String.format(locale, "%.2f", partial);
        String r = String.format(locale, "%.2f", raw);
        if (en) {
            return weakens ? "Holding " + label + " constant the association drops from " + r + " to " + p + "."
                : "Holding " + label + " constant the association stays about the same (" + p + ").";
        }
        return weakens ? "Ha a(z) " + label + " állandó, az összefüggés " + r + "-ről " + p + "-re csökken."
            : "Ha a(z) " + label + " állandó, az összefüggés nagyjából marad (" + p + ").";
    }

    public static String marker(String token, String lang) {
        boolean en = "en".equals(lang);
        return switch (token) {
            case "recovery_days" -> en ? "recovery-period days" : "kímélő napok";
            case "alcohol_days" -> en ? "days with alcohol" : "alkoholos napok";
            case "caffeine_days" -> en ? "days with caffeine" : "koffeines napok";
            default -> token;
        };
    }
}
