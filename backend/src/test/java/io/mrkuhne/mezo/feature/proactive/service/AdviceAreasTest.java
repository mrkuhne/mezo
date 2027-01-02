package io.mrkuhne.mezo.feature.proactive.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.lifelog.context.ContextProfile;
import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.StandingType;
import java.util.Arrays;
import java.util.EnumSet;
import java.util.Set;
import java.util.stream.Collectors;
import org.junit.jupiter.api.Test;

class AdviceAreasTest {

    /** Every word that opens an area, so the profile shows all an advice can ever read. */
    private static final String EVERY_AREA = "alvás, étkezés, edzés, súly, gyógyszer, szokás, megbeszélés";

    /** What he wrote or noted for himself, and the marks of a day: no suggestion is about them. */
    private static final Set<FactType> NEVER = EnumSet.of(FactType.JOURNAL, FactType.GRATITUDE, FactType.DECISION,
        FactType.MENTION, FactType.EXPERIMENT_DAY, FactType.DAY_MARKER, FactType.DAY_ADJUSTMENT);
    private static final Set<StandingType> NEVER_STANDING = EnumSet.of(StandingType.PROFILE, StandingType.LIFE_GOALS);

    @Test
    void of_shouldShowOnlyTheAreaOfTheSuggestion() {
        ContextProfile sleep = AdviceAreas.of("TÉNYEK:\n- rövid alvás\n");

        assertThat(shown(sleep)).containsExactlyInAnyOrder(FactType.SLEEP, FactType.DAYTIME_SLEEP, FactType.CHECK_IN, FactType.NEEDS,
            FactType.RECOVERY);
        assertThat(standing(sleep)).containsExactlyInAnyOrder(StandingType.SLEEP_GOAL, StandingType.RECOVERY);
    }

    @Test
    void of_shouldKeepTheRecovery_whenTheSuggestionNamesNoArea() {
        ContextProfile none = AdviceAreas.of("");

        assertThat(shown(none)).containsExactly(FactType.RECOVERY);
        assertThat(standing(none)).containsExactly(StandingType.RECOVERY);
    }

    /** A new kind fails here until somebody decides which advice is about it, or that none is. */
    @Test
    void everyKind_shouldBelongToAnAreaOrBeLeftOutOnPurpose() {
        ContextProfile all = AdviceAreas.of(EVERY_AREA);

        assertThat(shown(all)).isEqualTo(EnumSet.complementOf(EnumSet.copyOf(NEVER)));
        assertThat(standing(all)).isEqualTo(EnumSet.complementOf(EnumSet.copyOf(NEVER_STANDING)));
    }

    private static Set<FactType> shown(ContextProfile profile) {
        return Arrays.stream(FactType.values()).filter(profile::shows).collect(Collectors.toSet());
    }

    private static Set<StandingType> standing(ContextProfile profile) {
        return Arrays.stream(StandingType.values()).filter(profile::shows).collect(Collectors.toSet());
    }
}
