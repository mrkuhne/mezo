package io.mrkuhne.mezo.feature.boop.service;

import io.mrkuhne.mezo.feature.companion.CompanionLlm;
import io.mrkuhne.mezo.feature.companion.service.ContextSnapshotAssembler;
import io.mrkuhne.mezo.feature.companion.service.SensitivityGate;
import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContext;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContextHolder;
import io.mrkuhne.mezo.techcore.json.ModelJson;
import io.mrkuhne.mezo.techcore.logging.AnswerLog;
import io.mrkuhne.mezo.techcore.text.DigitGuard;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.stereotype.Service;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;

/**
 * The words of a night's evaluation (mezo-r36n9.595, owner: „nagyon rövid és béna az alvásról írt értékelése"): one
 * smart-tier call over {@link NightFacts#text()}. It interprets, the page shows the numbers. An answer with a number the
 * facts do not hold, or with missing or stub paragraphs, is asked for once more; then the rule words stay.
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class NightReviewWriter {

    static final String MARKER = "BOOP_NIGHT_V1";
    private static final int TRIES = 2;
    private static final int MIN_PARAGRAPHS = 2;
    private static final int MAX_PARAGRAPHS = 4;
    /** Shorter than this is the stub he complained about. */
    private static final int MIN_PARAGRAPH_CHARS = 60;
    private static final int MAX_HEADLINE_CHARS = 90;
    private static final int MIN_BEFORE_CHARS = 40;
    private static final int MAX_BEFORE_CHARS = 600;

    static final String SYSTEM_PROMPT = MARKER + """
        : Te vagy Atlas, a felhasználó társa egy egészség-alkalmazásban. A felhasználó megnyitotta az alvása oldalát.
        A számokat, a szakaszokat és a grafikonokat ott már látja, ezért ne sorold fel őket újra: azt mondd el, mit
        jelentenek, mi a figyelemre méltó ezen az éjszakán, és mit kezdjen vele. Úgy írj, ahogy egy figyelmes, hozzáértő
        ismerős beszél: tegezve, magyarul, egyszerű, egész mondatokkal.

        Válaszolj KIZÁRÓLAG egyetlen JSON objektummal, pontosan ebben a formában:
        {"headline":"...","paragraphs":["...","...","..."],"tonight":"...","before":"..."}

        headline: egy rövid mondat, legfeljebb 8 szó, szám nélkül: milyen éjszaka volt ez.
        paragraphs: pontosan 3 bekezdés, mindegyik 2–4 egész mondat, összesen 110–170 szó.
          1. Milyen volt ez az éjszaka az alvásigényéhez és az elmúlt napokhoz mérve.
          2. Hogyan telt: a szakaszok, az ébredések és a pulzus közül az egy-két legbeszédesebb dolog, és hogy ez mit
             jelent a pihenésére nézve. Ha a szakaszokról nincs adat, mondd ki egyszerűen, és ne találgass.
          3. Mi lehet mögötte, és mire számítson ma (erő, figyelem, éhség, a mai edzés, ha még hátravan). Ami ma már
             megvolt vagy elmúlt, arról ne beszélj úgy, mintha még jönne. Okot csak a megadott tényekből mondj
             (például késői lefekvés, esti edzés vagy étkezés), és csak lehetőségként. Ha a tényekben nincs ilyen, ne
             keress okot, és ezt ne is említsd.
        tonight: egy vagy két mondat: az az egy dolog, amit ma este tehet, a lefekvési célja idejével, ha van.
        A „Ma este” felirat ott áll fölötte, ezért ne ezzel kezdd.
        before: 2–4 egész mondat arról, ami a lefekvés előtt történt, a [Lefekvés előtt] sor alapján. Ez egy külön
        kártyán áll, ahol az események listája az időpontokkal ott van alatta, ezért ne sorold fel őket. A „közrejátszhatott”
        jelű dolgokból a legfontosabb egyet vagy kettőt kösd össze azzal, ami az éjszakán tényleg látszik, és csak
        lehetőségként: együtt járhat, közrejátszhatott. Ha egyik mellett sincs ilyen jel, mondd ki, hogy nem látsz
        feltűnőt. Ha nappali vagy esti alvás is szerepel a sorban, azt mindenképpen említsd meg. Ami nincs beírva, arról
        ne állíts semmit. A bekezdésekben ne ismételd meg ugyanezt a gondolatot.

        Szabályok:
        - Csak olyan számot írj le, ami a tények között szerepel, ugyanabban a formában. Ne számolj, ne kerekíts.
        - Ne használj nyilat, zárójelet, jelet, felsorolást, emojit és szakszót. A REM neve: álmodós szakasz. A pontszámot
          ne említsd.
        - Ne dicsérj és ne vigasztalj üres mondattal, ne ijesztgess, ne adj orvosi véleményt.
        - Ha valamihez még nincs elég korábbi éjszaka, ne hasonlítsd hozzá.
        - Hozzá beszélsz, nem erről a feladatról: a „tények”, a sorok és a jelek szó szerint ne szerepeljenek a szövegben.""";

    /** Between the picture of his days and the facts of this night, which come last. */
    private static final String THIS_NIGHT = """


        A fenti kép a tegnapi és a mai napja, ahogy beírta és ahogy az óra mérte; a mai napnak az ébredés utáni része már
        nem hathatott erre az éjszakára. Az edzéseknél és mozgásoknál ott a kezdés ideje áll. Az éjszakáról az alábbi
        sorok szólnak.

        """;

    private final ObjectProvider<CompanionLlm> companionLlm;
    private final ObjectProvider<ContextSnapshotAssembler> snapshots;
    private final SensitivityGate gate;
    private final LlmCallContextHolder llmCallContextHolder;
    private final ObjectMapper objectMapper;

    /** False without a model: the rule words are then the final ones. */
    boolean available() {
        return companionLlm.getIfAvailable() != null;
    }

    /** The model's evaluation, or the rule words when it gave nothing usable. Never throws. */
    NightReview write(UUID owner, LocalDate day, NightFacts facts) {
        CompanionLlm llm = companionLlm.getIfAvailable();
        NightReview fallback = facts.ruleReview();
        if (llm == null) {
            return fallback;
        }
        String userMessage = null;
        String refused = null;
        for (int i = 0; i < TRIES; i++) {
            try {
                userMessage = userMessage == null ? lived(owner, day) + facts.text() : userMessage;
                String ask = refused == null ? userMessage
                    : userMessage + "\n\nAz előző válaszod nem volt használható: " + refused + " Írd meg újra.";
                String raw = llmCallContextHolder.runWith(LlmCallContext.of(AiFeature.NIGHT_REVIEW, "night"),
                    () -> llm.completeSmart(SYSTEM_PROMPT, ask));
                NightReview r = parse(raw);
                refused = r == null ? "nem a kért JSON volt." : problem(r, userMessage, facts.hasEvening());
                if (refused == null) {
                    return r;
                }
                log.warn("Night evaluation refused: {}", refused);
            } catch (RuntimeException e) {
                log.warn("Night evaluation call failed, using the rule words: {}", e.getMessage());
                return fallback;
            }
        }
        return fallback;
    }

    /** The day before the night and the morning after it, from the common source: nothing here picks what is told. */
    private String lived(UUID owner, LocalDate day) {
        ContextSnapshotAssembler source = snapshots.getIfAvailable();
        return source == null ? ""
            : source.facts(AiFeature.NIGHT_REVIEW, owner, day, gate.proactive()).text().strip() + THIS_NIGHT;
    }

    /** What is wrong with an answer, in words the model can act on; null = usable. */
    static String problem(NightReview r, String facts, boolean evening) {
        if (r.headline() == null || r.headline().isBlank() || r.headline().length() > MAX_HEADLINE_CHARS) {
            return "a headline hiányzik vagy túl hosszú.";
        }
        if (r.paragraphs().size() < MIN_PARAGRAPHS || r.paragraphs().size() > MAX_PARAGRAPHS
            || r.paragraphs().stream().anyMatch(p -> p.length() < MIN_PARAGRAPH_CHARS)) {
            return "nem 3 teljes bekezdés volt.";
        }
        if (evening && (r.before() == null || r.before().length() < MIN_BEFORE_CHARS || r.before().length() > MAX_BEFORE_CHARS)) {
            return "a before hiányzik, vagy nem 2–4 mondat.";
        }
        String all = r.headline() + " " + String.join(" ", r.paragraphs()) + " " + (r.tonight() == null ? "" : r.tonight())
            + " " + (r.before() == null ? "" : r.before());
        return DigitGuard.onlyKnownDigits(all, facts) ? null : "olyan szám volt benne, ami nincs a tények között.";
    }

    private NightReview parse(String raw) {
        int start = raw == null ? -1 : raw.indexOf('{');
        int end = raw == null ? -1 : raw.lastIndexOf('}');
        if (start < 0 || end <= start) {
            return null;
        }
        try {
            JsonNode n = ModelJson.readTree(objectMapper, raw.substring(start, end + 1));
            if (n == null || !n.isObject()) {
                return null;
            }
            List<String> paragraphs = new ArrayList<>();
            if (n.get("paragraphs") != null && n.get("paragraphs").isArray()) {
                n.get("paragraphs").forEach(p -> {
                    if (p.isString() && !p.asString().isBlank()) {
                        paragraphs.add(p.asString().strip());
                    }
                });
            }
            return new NightReview(str(n.get("headline")), paragraphs, str(n.get("tonight")),
                str(n.get("before")), true);
        } catch (Exception e) {
            log.warn("Night evaluation unparseable: {}", AnswerLog.failure(e));
            return null;
        }
    }

    private static String str(JsonNode n) {
        return n == null || !n.isString() || n.asString().isBlank() ? null : n.asString().strip();
    }
}
