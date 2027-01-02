package io.mrkuhne.mezo.feature.proactive.service;

import static io.mrkuhne.mezo.feature.lifelog.fact.FactType.CALENDAR_EVENT;
import static io.mrkuhne.mezo.feature.lifelog.fact.FactType.CHECK_IN;
import static io.mrkuhne.mezo.feature.lifelog.fact.FactType.DAILY_METRIC;
import static io.mrkuhne.mezo.feature.lifelog.fact.FactType.DAYTIME_SLEEP;
import static io.mrkuhne.mezo.feature.lifelog.fact.FactType.DAY_CLOSE;
import static io.mrkuhne.mezo.feature.lifelog.fact.FactType.GYM;
import static io.mrkuhne.mezo.feature.lifelog.fact.FactType.HABIT;
import static io.mrkuhne.mezo.feature.lifelog.fact.FactType.INTAKE_MARK;
import static io.mrkuhne.mezo.feature.lifelog.fact.FactType.INTENTION;
import static io.mrkuhne.mezo.feature.lifelog.fact.FactType.MEAL;
import static io.mrkuhne.mezo.feature.lifelog.fact.FactType.NEEDS;
import static io.mrkuhne.mezo.feature.lifelog.fact.FactType.PLANNED_SESSION;
import static io.mrkuhne.mezo.feature.lifelog.fact.FactType.RITUAL;
import static io.mrkuhne.mezo.feature.lifelog.fact.FactType.RUN;
import static io.mrkuhne.mezo.feature.lifelog.fact.FactType.SKIP;
import static io.mrkuhne.mezo.feature.lifelog.fact.FactType.SLEEP;
import static io.mrkuhne.mezo.feature.lifelog.fact.FactType.SPORT;
import static io.mrkuhne.mezo.feature.lifelog.fact.FactType.SPORT_EVENT;
import static io.mrkuhne.mezo.feature.lifelog.fact.FactType.SUPPLEMENT;
import static io.mrkuhne.mezo.feature.lifelog.fact.FactType.WATCH_WORKOUT;
import static io.mrkuhne.mezo.feature.lifelog.fact.FactType.WATER;
import static io.mrkuhne.mezo.feature.lifelog.fact.FactType.WEIGHT;

import io.mrkuhne.mezo.feature.companion.tools.ToolText;
import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import io.mrkuhne.mezo.feature.lifelog.context.ContextProfile;
import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.StandingType;
import java.util.EnumSet;
import java.util.List;
import java.util.Set;

/**
 * What the advice card reads of him: only the kinds that belong to the suggestion it words. With everything in front of
 * it the model linked unrelated things into health claims (mezo-r36n9.573).
 */
final class AdviceAreas {

    /** {@code words}: folded word stems of the suggestion that open the area. */
    private record Area(List<String> words, Set<FactType> facts, Set<StandingType> standing) { }

    private static final List<Area> AREAS = List.of(
        new Area(List.of("alv", "alud", "lefek", "ebred", "faradt", "pihen", "stressz", "energia", "check"),
            EnumSet.of(SLEEP, DAYTIME_SLEEP, CHECK_IN, NEEDS), EnumSet.of(StandingType.SLEEP_GOAL)),
        new Area(List.of("feher", "kcal", "kaloria", "etkez", "etel", "viz", "hidrat", "reggeli", "ebed", "vacsora",
                "szenhidrat"),
            EnumSet.of(MEAL, INTAKE_MARK, WATER, SUPPLEMENT, SKIP),
            EnumSet.of(StandingType.TARGETS, StandingType.PROTOCOL)),
        new Area(List.of("edzes", "gym", "sport", "futas", "terheles", "mozgas", "szett", "pihenonap"),
            EnumSet.of(GYM, RUN, SPORT, WATCH_WORKOUT, SPORT_EVENT, PLANNED_SESSION, SKIP, DAILY_METRIC),
            EnumSet.of(StandingType.MESOCYCLE, StandingType.RUNNING_BLOCK, StandingType.TRAINING_TIMES)),
        new Area(List.of("cel", "suly", "fogy", "tomeg"), EnumSet.of(WEIGHT),
            EnumSet.of(StandingType.GOAL, StandingType.WEIGHT_TREND, StandingType.SEASON)),
        new Area(List.of("gyogyszer", "dozis"), EnumSet.of(FactType.MEDICATION), EnumSet.of(StandingType.MEDICATION)),
        new Area(List.of("szokas", "napzaras", "reflexio", "fokusz"),
            EnumSet.of(HABIT, RITUAL, DAY_CLOSE, INTENTION), EnumSet.of(StandingType.CREED)),
        new Area(List.of("kapacitas", "terheles", "faradt", "stressz", "megbeszel"), EnumSet.of(CALENDAR_EVENT),
            EnumSet.of(StandingType.CAPACITY)));

    /** No advice may miss that he is ill or coming back from it. */
    private static final Set<FactType> ALWAYS = EnumSet.of(FactType.RECOVERY);
    private static final Set<StandingType> ALWAYS_STANDING = EnumSet.of(StandingType.RECOVERY);

    private static final String REASON = "the advice is about something else";

    private AdviceAreas() { }

    /** The profile of the advice, narrowed to the areas {@code evidence} speaks of. */
    static ContextProfile of(String evidence) {
        String folded = ToolText.fold(evidence);
        Set<FactType> facts = EnumSet.copyOf(ALWAYS);
        Set<StandingType> standing = EnumSet.copyOf(ALWAYS_STANDING);
        AREAS.stream().filter(area -> area.words().stream().anyMatch(folded::contains)).forEach(area -> {
            facts.addAll(area.facts());
            standing.addAll(area.standing());
        });
        ContextProfile profile = AiFeature.ADVICE.profile().orElseThrow();
        for (FactType type : EnumSet.complementOf(EnumSet.copyOf(facts))) {
            profile = profile.exclude(type, REASON);
        }
        for (StandingType type : EnumSet.complementOf(EnumSet.copyOf(standing))) {
            profile = profile.exclude(type, REASON);
        }
        return profile;
    }
}
