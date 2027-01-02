package io.mrkuhne.mezo.feature.proactive.service;

import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import io.mrkuhne.mezo.feature.lifelog.context.RenderedContext;
import io.mrkuhne.mezo.feature.lifelog.port.RewritableText;
import io.mrkuhne.mezo.feature.proactive.repository.MemoirRepository;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.credit.CreditFeature;
import java.time.LocalDate;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;

/** The memoir of a week follows what he logs, edits or deletes about it later (mezo-r36n9.585). */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(
        name = {FeaturesConfiguration.COMPANION_SWITCH, FeaturesConfiguration.PROACTIVE_SWITCH},
        havingValue = "true")
public class MemoirText implements RewritableText {

    private final MemoirRepository memoirs;
    private final MemoirGenerator generator;

    @Override
    public AiFeature feature() {
        return AiFeature.MEMOIR;
    }

    @Override
    public List<StoredText> stored(LocalDate since) {
        return memoirs.findByWeekStartGreaterThanEqual(since).stream()
                .map(memoir -> new StoredText(memoir.getCreatedBy(), memoir.getWeekStart())).toList();
    }

    @Override
    public LocalDate lastDay(LocalDate weekStart) {
        return weekStart.plusDays(6);
    }

    @Override
    public CreditFeature credit(UUID user, LocalDate weekStart) {
        return CreditFeature.BASE_AI;
    }

    @Override
    public RenderedContext context(UUID user, LocalDate weekStart) {
        return generator.facts(user, weekStart);
    }

    @Override
    public Optional<Runnable> write(UUID user, LocalDate weekStart, RenderedContext facts) {
        return generator.write(user, weekStart, facts).map(chapter -> () ->
                memoirs.findByCreatedByAndWeekStart(user, weekStart).ifPresent(memoir -> {
                    chapter.into(memoir);
                    memoirs.save(memoir);
                }));
    }
}
