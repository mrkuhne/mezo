package io.mrkuhne.mezo.feature.lifelog.port;

import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import io.mrkuhne.mezo.feature.lifelog.context.RenderedContext;
import io.mrkuhne.mezo.techcore.credit.CreditFeature;
import java.time.LocalDate;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

/**
 * A stored text that is written again in the background when a fact it tells about changed later (mezo-r36n9.585).
 * The feature that owns the text implements it; {@code FreshnessGate} says when. A rewrite touches the text and
 * nothing else: no notification, nothing learned again, the owner's own marks on the period stay. The feature reports
 * every text it writes on its own way to {@code AiOutputStates}.
 */
public interface RewritableText {

    /** Its policy says how many days after the period the text still follows its facts. */
    AiFeature feature();

    /** The stored texts whose period starts on {@code since} or later, of every owner. */
    List<StoredText> stored(LocalDate since);

    /** The last day of the period, the one its facts are read for. */
    LocalDate lastDay(LocalDate periodStart);

    /** What the owner's plan must allow for this text; a rewrite never spends bought credits. */
    CreditFeature credit(UUID user, LocalDate periodStart);

    /** The facts the text is written from, exactly as its first writing reads them. */
    RenderedContext context(UUID user, LocalDate periodStart);

    /** Calls the model. The returned step saves the text; empty when there was no usable answer. */
    Optional<Runnable> write(UUID user, LocalDate periodStart, RenderedContext facts);

    record StoredText(UUID user, LocalDate periodStart) { }
}
