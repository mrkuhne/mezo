package io.mrkuhne.mezo.feature.companion.llm;

import io.mrkuhne.mezo.techcore.json.ModelJson;
import java.util.regex.Pattern;
import java.util.stream.IntStream;
import tools.jackson.core.JacksonException;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;
import tools.jackson.databind.json.JsonMapper;

/**
 * The second look at a finished text (mezo-r36n9.573): the checker names the passages its source does not support
 * and code swaps exactly those, so the rest of the text cannot change. On short daily cards the writer's own rules
 * did not stop the small invented details (a side, a cause, a meal "not eaten"); reading the text back did.
 */
final class SecondLook {

    /** The settings key of the checker's effort and timeout, and the mark on its audit row. */
    static final String FEATURE = "second_look";

    static final String PROMPT = """
        Egy magyar egészségnapló-alkalmazás rövid szövegét ellenőrzöd, mielőtt a felhasználó megkapja. Megkapod a \
        FORRÁST (minden, amit a szöveg írója tudhatott, benne az utasításaival) és a SZÖVEGET.
        Menj végig a szöveg állításain egyenként, és mindegyikhez keresd meg a forrás sorát. Hibás az állítás, ha:
        - a szám, a dátum, a napnév vagy a név eltér a forrástól;
        - olyan részletet tesz hozzá, amit a forrás nem mond ki (oldal, helyszín, időpont, napszak, korábbi közös \
        megbeszélés, érzés, szándék);
        - okot vagy következményt állít tényként, amit a forrás nem mond ki;
        - a naplóból hiányzó dolgot meg nem történtnek veszi (a be nem írt étel lehet megevett étel, a be nem írt \
        edzés lehet megvolt edzés);
        - több napot közösen jellemez, és akár egy nap kivétel;
        - a terv sorával ellentétes (például pihenőnapra edzést mond).
        Ami tanács, kérdés vagy egyértelműen bizonytalanként kimondott lehetőség, az nem hiba, és a stílust, a \
        nyelvhelyességet nem te nézed.
        Minden hibához adj egy cserét: a "regi" a SZÖVEG egy részlete betűről betűre, akkora, hogy a mondat a csere \
        után is ép legyen (szükség esetén a teljes mondat); az "uj" ugyanaz a hibás állítás nélkül, vagy azzal, amit \
        a forrás tényleg kimond, a SZÖVEG nyelvén. Ha a mondat állítás nélkül értelmét veszti, az "uj" legyen üres. \
        Új tényt, tanácsot vagy kérdést ne tegyél hozzá.
        Válaszod egyetlen JSON objektum: {"cserek":[{"miert":"…","regi":"…","uj":"…"}]}. Ha nincs hiba, a "cserek" \
        üres.""";

    private static final ObjectMapper MAPPER = JsonMapper.builder().build();

    private SecondLook() {
    }

    private static final Pattern LOOKS_LIKE_JSON = Pattern.compile("^\\s*(?:```|[{\\[])|\\{\\s*\"");

    static String question(String systemPrompt, String userMessage, String text) {
        return "FORRÁS\n" + systemPrompt + "\n---\n" + userMessage + "\n\nSZÖVEG\n" + text;
    }

    /**
     * {@code text} with every usable swap made. A swap is skipped when its passage is not in the text exactly once,
     * or when it could break the JSON the text may be. Should the swaps take away more than half, the text stays as
     * written: that is a misread, not a correction.
     */
    static String apply(String text, String answer) {
        String head = text.strip();
        JsonNode json = jsonIn(text);
        if (json == null && LOOKS_LIKE_JSON.matcher(text).find()) {
            return text;   // damaged JSON is the caller's to repair; a swap could only make it worse
        }
        String out = text;
        for (JsonNode swap : ModelJson.readTree(MAPPER, answer).path("cserek")) {
            String old = swap.path("regi").asString("");
            String fresh = swap.path("uj").asString("");
            int at = old.isBlank() ? -1 : out.indexOf(old);
            if (at < 0 || out.indexOf(old, at + 1) >= 0) {
                continue;
            }
            String next = join(out.substring(0, at), fresh, out.substring(at + old.length()));
            if (json == null || plain(old) && plain(fresh) && onlyProseChanged(json, jsonIn(next))) {
                out = next;
            }
        }
        return out.strip().length() * 2 < head.length() ? text : out;
    }

    /** One space, not two, where a passage left without a replacement. */
    private static String join(String before, String fresh, String after) {
        boolean doubled = fresh.isEmpty() && after.startsWith(" ") && (before.isEmpty() || before.endsWith(" ")
            || before.endsWith("\n") || before.endsWith("\""));
        return before + fresh + (doubled ? after.substring(1) : after);
    }

    /** The object or list in the answer, also when prose stands around it; {@code null} when the answer is plain text. */
    private static JsonNode jsonIn(String text) {
        try {
            JsonNode node = ModelJson.readTree(MAPPER, text);
            return node.isContainer() ? node : null;
        } catch (JacksonException e) {
            return null;
        }
    }

    /** Same keys, order, sizes, numbers and codes (a one-word value is a code); only a sentence may read differently. */
    private static boolean onlyProseChanged(JsonNode was, JsonNode now) {
        if (now == null || was.getNodeType() != now.getNodeType() || was.size() != now.size()) {
            return false;
        }
        if (was.isString()) {
            String before = was.asString();
            return before.equals(now.asString()) || before.strip().contains(" ") && !now.asString().isBlank();
        }
        if (!was.isContainer()) {
            return was.equals(now);
        }
        if (was.isObject()) {
            return was.propertyNames().equals(now.propertyNames())
                && was.propertyNames().stream().allMatch(key -> onlyProseChanged(was.get(key), now.get(key)));
        }
        return IntStream.range(0, was.size()).allMatch(i -> onlyProseChanged(was.get(i), now.get(i)));
    }

    /** Neither side may touch the JSON's own marks. */
    private static boolean plain(String part) {
        return part.chars().noneMatch(c -> c == '"' || c == '\\' || c < ' ');
    }
}
