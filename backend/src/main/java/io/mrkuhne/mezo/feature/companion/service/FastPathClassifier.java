package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.feature.companion.llm.AnswerMode;
import io.mrkuhne.mezo.feature.companion.CompanionLlm;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContext;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContextHolder;
import java.util.Locale;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;

/**
 * Sends simple chat requests down the cheap path (mezo-r36n9.453). Measured in mezo-r36n9.451: every
 * question — "ettem két tojást" as much as "miért fáradok el délután?" — paid the smart-tier planner
 * (~21k input tokens) plus the smart-tier answer, about 6.5 c. A simple request runs as
 * {@link AnswerMode#FAST} instead: the cheap model, low reasoning, one look-up round.
 *
 * <p>The user's explicit choice always wins, and every doubt — a DEEP answer, anything unparsable, a blank
 * message, a provider error — keeps today's ADAPTIVE turn: a too-cheap answer to a real question costs the
 * user more than a few cents cost us.
 */
@Slf4j
@Component
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class FastPathClassifier {

    /** Unaccented on purpose, like {@code GearClassifier.PROMPT}: fewer tokens, the same understanding. */
    public static final String PROMPT = """
        GYORSUT-BESOROLAS. Egy felhasznaloi uzenetet kapsz egy egeszseg- es edzesnaplo alkalmazas chatjebol.
        - SIMPLE: rogzites (etel, ital, suly, alvas, edzes, hangulat), egy terv- vagy edzeselem letrehozasa vagy
          modositasa, rovid kerdes egy sajat naplozott ertekrol (pl. mennyi feherjet ettem ma), koszones, koszonet.
        - DEEP: miert/hogyan kerdes, tanacs, tobb nap ertelmezese, erzesek, barmi ketertelmu.
        Valaszolj KIZAROLAG egyetlen szoval: SIMPLE vagy DEEP.""";

    private final GearClassifier.CheapCompletion completion;
    private final FastPathProperties properties;
    private final LlmCallContextHolder llmCallContextHolder;

    public FastPathClassifier(GearClassifier.CheapCompletion completion, FastPathProperties properties,
                              LlmCallContextHolder llmCallContextHolder) {
        this.completion = completion;
        this.properties = properties;
        this.llmCallContextHolder = llmCallContextHolder;
    }

    @Autowired
    public FastPathClassifier(CompanionLlm llm, FastPathProperties properties, LlmCallContextHolder llmCallContextHolder) {
        this(llm::complete, properties, llmCallContextHolder);
    }

    public AnswerMode effectiveMode(String userMessage, AnswerMode requested) {
        if (requested != AnswerMode.ADAPTIVE || !properties.enabled() || userMessage == null || userMessage.isBlank()) {
            return requested;
        }
        try {
            String answer = llmCallContextHolder.runWith(new LlmCallContext("chat_fast_path", "classify", null, null),
                () -> completion.complete(PROMPT, userMessage));
            boolean simple = answer != null && answer.trim().toUpperCase(Locale.ROOT).equals("SIMPLE");
            log.debug("fast path: {} (answer {})", simple ? "FAST" : "ADAPTIVE", answer);
            return simple ? AnswerMode.FAST : AnswerMode.ADAPTIVE;
        } catch (RuntimeException e) {
            log.debug("fast path classifier failed, staying adaptive: {}", e.toString());
            return AnswerMode.ADAPTIVE;
        }
    }
}
