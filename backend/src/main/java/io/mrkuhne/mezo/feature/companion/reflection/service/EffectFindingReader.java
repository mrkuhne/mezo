package io.mrkuhne.mezo.feature.companion.reflection.service;

import io.mrkuhne.mezo.feature.companion.reflection.entity.EffectLinkEntity;
import io.mrkuhne.mezo.feature.lifelog.fact.Certainty;
import io.mrkuhne.mezo.feature.lifelog.fact.FindingType;
import io.mrkuhne.mezo.feature.lifelog.fact.LifeFinding;
import io.mrkuhne.mezo.feature.lifelog.port.FindingReader;
import io.mrkuhne.mezo.feature.lifelog.service.OwnerClock;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * What goes together with a person or with a kind of day (mezo-r36n9.585, spec §5.3). The service drops what he muted
 * or had forgotten, and who is not in his life any more.
 */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = {FeaturesConfiguration.COMPANION_SWITCH, FeaturesConfiguration.REFLECTION_SWITCH},
    havingValue = "true")
public class EffectFindingReader implements FindingReader {

    /** The table holds one window, the one that ends now: a text about last week may still use it. */
    private static final int STILL_TRUE_DAYS = 7;

    private final EffectLinkService effects;
    private final OwnerClock ownerClock;

    @Override
    public FindingType type() {
        return FindingType.EFFECT;
    }

    @Override
    @Transactional(readOnly = true)
    public List<LifeFinding> read(UUID user, LocalDate from, LocalDate to) {
        LocalDate today = ownerClock.today();
        if (to.isBefore(today.minusDays(STILL_TRUE_DAYS))) {
            return List.of();
        }
        return effects.gatedEffects(user).stream().map(effect -> {
            boolean person = EffectLinkEntity.SUBJECT_PERSON.equals(effect.subjectKind());
            LifeFinding finding = LifeFinding.of(FindingType.EFFECT, null,
                effect.subjectLabel() + (person ? " napjai: " : ": ") + (effect.higher() ? "magasabb " : "alacsonyabb ")
                    + effect.metricLabel() + " (" + effect.subjectDays() + " nap)", "nem ok-okozat",
                today.minusDays(EffectLinkService.WINDOW_DAYS), today.minusDays(1), Certainty.COMPUTED);
            return person ? finding.aboutSomebody() : finding;
        }).toList();
    }
}
