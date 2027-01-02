package io.mrkuhne.mezo.feature.lifelog;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import io.mrkuhne.mezo.feature.lifelog.context.ContextProfile;
import io.mrkuhne.mezo.feature.lifelog.context.Detail;
import io.mrkuhne.mezo.feature.lifelog.context.RenderedContext;
import io.mrkuhne.mezo.feature.lifelog.context.Window;
import io.mrkuhne.mezo.feature.lifelog.fact.FactStatus;
import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.LifeFact;
import io.mrkuhne.mezo.feature.lifelog.fact.Measure;
import io.mrkuhne.mezo.feature.lifelog.fact.StandingFact;
import io.mrkuhne.mezo.feature.lifelog.fact.StandingType;
import io.mrkuhne.mezo.feature.lifelog.port.FactReader;
import io.mrkuhne.mezo.feature.lifelog.port.LearningPausePort;
import io.mrkuhne.mezo.feature.lifelog.port.StandingReader;
import io.mrkuhne.mezo.feature.lifelog.service.LifeContext;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.time.LocalDate;
import java.time.LocalTime;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.Collection;
import java.util.Collections;
import java.util.EnumMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import org.junit.jupiter.api.Test;

/** The one assembler every AI feature reads through (mezo-r36n9.585, spec §5.2). */
class LifeContextTest {

    private static final UUID USER = UUID.randomUUID();
    private static final LocalDate DAY = LocalDate.of(2026, 6, 10);
    private static final ContextProfile WEEK = ContextProfile.of("test")
        .window(Window.TODAY, Detail.FULL).window(Window.lastDays(7), Detail.HEADLINE);

    private final Map<FactType, List<LifeFact>> logged = new EnumMap<>(FactType.class);
    private final Map<StandingType, List<StandingFact>> standing = new EnumMap<>(StandingType.class);
    private final Set<FactType> broken = new java.util.HashSet<>();
    private final Set<LocalDate> pausedDays = new java.util.HashSet<>();
    private final Set<UUID> pausedRows = new java.util.HashSet<>();

    @Test
    void everythingIsInByDefault() {
        for (FactType type : FactType.values()) {
            log(LifeFact.of(type, UUID.randomUUID(), DAY).headline("minta " + type.name()).build());
        }
        for (StandingType type : StandingType.values()) {
            standing.put(type, List.of(StandingFact.of(type, null, "állapot " + type.name())));
        }

        RenderedContext context = assemble(WEEK);

        assertThat(context.text()).contains(Arrays.stream(FactType.values()).map(t -> "minta " + t.name()).toList())
            .contains(Arrays.stream(StandingType.values()).map(t -> t.label() + ": állapot " + t.name()).toList());
        assertThat(context.included().keySet()).containsExactlyInAnyOrder(FactType.values());
        assertThat(context.omitted()).isEmpty();
    }

    @Test
    void anExclusionNeedsAReason() {
        assertThatThrownBy(() -> WEEK.exclude(FactType.MEAL, " ")).isInstanceOf(SystemRuntimeErrorException.class);
        assertThatThrownBy(() -> WEEK.exclude(StandingType.GOAL, null)).isInstanceOf(SystemRuntimeErrorException.class);
        assertThatThrownBy(() -> WEEK.withoutIntimate("")).isInstanceOf(SystemRuntimeErrorException.class);
        assertThatThrownBy(() -> WEEK.watchOnly(Set.of(FactType.MEAL), ""))
            .isInstanceOf(SystemRuntimeErrorException.class);
    }

    @Test
    void anExcludedTypeIsNeitherReadNorShownNorWatched() {
        meal("12:30", "Ebéd: rizs");
        broken.add(FactType.CALENDAR_EVENT);
        standing.put(StandingType.GOAL, List.of(StandingFact.of(StandingType.GOAL, null, "Nyári cut")));
        ContextProfile profile = WEEK.exclude(FactType.CALENDAR_EVENT, "minta ok").exclude(StandingType.GOAL, "minta ok");

        RenderedContext context = assemble(profile);

        assertThat(context.text()).contains("Ebéd: rizs").doesNotContain("Nyári cut", "Nem elérhető");
        assertThat(context.fingerprint()).isNotNull();
        assertThat(profile.excluded()).containsOnlyKeys(FactType.CALENDAR_EVENT, StandingType.GOAL);
    }

    @Test
    void aFullDaySaysTheTimeTheDetailAndTheNote() {
        log(LifeFact.of(FactType.MEAL, UUID.randomUUID(), DAY).at(LocalTime.of(12, 30)).headline("Ebéd: rizs, 640 kcal")
            .detail("rizs 200 g").note("finom\nvolt").measure(Measure.KCAL, 640).measure(Measure.MEAL_SCORE, 78).build());
        log(LifeFact.of(FactType.SPORT, UUID.randomUUID(), DAY.minusDays(1)).at(LocalTime.of(18, 0))
            .headline("Séta, 40 perc").detail("laza").note("esett").build());

        String text = assemble(WEEK).text();

        assertThat(text).contains("2026-06-10, szerda:\n- 12:30 Ebéd: rizs, 640 kcal; rizs 200 g; az app pontszáma: 78; saját szavaival: „finom volt”",
            "2026-06-09, kedd:\n- 18:00 Séta, 40 perc; saját szavaival: „esett”").doesNotContain("laza");
    }

    /** Texts kept writing "in the evening" for an entry without an hour: the one text that knows says so. */
    @Test
    void anEntryWithoutAnHourSaysThatItsTimeIsNotKnown() {
        String said = "Ahol nem áll óra, ott nem tudni, mikor történt: napszakot és sorrendet ne írj hozzá.";
        meal("12:30", "Ebéd");
        assertThat(assemble(WEEK).text()).doesNotContain(said);

        log(LifeFact.of(FactType.JOURNAL, UUID.randomUUID(), DAY).headline("Napló").note("jó nap").build());
        assertThat(assemble(WEEK).text()).contains(said);
    }

    @Test
    void ownerWordsOfAnOlderDayAreCutNotDropped() {
        log(LifeFact.of(FactType.JOURNAL, UUID.randomUUID(), DAY).headline("Napló").note("a".repeat(1_200)).build());
        log(LifeFact.of(FactType.JOURNAL, UUID.randomUUID(), DAY.minusDays(1)).headline("Napló").note("b".repeat(1_200))
            .build());

        assertThat(assemble(WEEK).text()).contains("„" + "a".repeat(1_000) + "…”", "„" + "b".repeat(120) + "…”");
    }

    /** Half an emoji is not a character: the provider would get a broken one with every prompt. */
    @Test
    void aCutNoteNeverEndsInHalfAnEmoji() {
        log(LifeFact.of(FactType.JOURNAL, UUID.randomUUID(), DAY).headline("Napló").note("a".repeat(999) + "🙂🙂").build());
        log(LifeFact.of(FactType.JOURNAL, UUID.randomUUID(), DAY.minusDays(1)).headline("Napló")
            .note("b".repeat(119) + "🙂🙂").build());

        assertThat(assemble(WEEK).text()).contains("„" + "a".repeat(999) + "…”", "„" + "b".repeat(119) + "…”");
    }

    @Test
    void aWorkedOutNumberIsShownAsTheAppsOwn() {
        log(LifeFact.of(FactType.SPORT, UUID.randomUUID(), DAY).headline("Séta, 40 perc")
            .measure(Measure.KCAL_ESTIMATE, 151.6).build());
        log(LifeFact.of(FactType.MEAL, UUID.randomUUID(), DAY).headline("Ebéd: rizs").measure(Measure.MEAL_SCORE, 78)
            .build());

        assertThat(assemble(WEEK).text()).contains("Séta, 40 perc; becsült 152 kcal", "Ebéd: rizs; az app pontszáma: 78");
    }

    @Test
    void theDayInQuestionComesFirstThenWhatIsAheadThenThePast() {
        for (int offset : new int[] {-2, 1, 0, -1, 2}) {
            log(LifeFact.of(FactType.PLANNED_SESSION, UUID.randomUUID(), DAY.plusDays(offset)).status(FactStatus.PLANNED)
                .headline("Terv: " + offset).build());
        }

        String text = assemble(WEEK.window(Window.nextDays(2), Detail.HEADLINE)).text();

        assertThat(text).containsSubsequence("Terv: 0", "Terv: 1", "Terv: 2", "Terv: -1", "Terv: -2");
    }

    /** Opening yesterday's page today: what he did today is not "tomorrow", and logging it makes no new text. */
    @Test
    void ofTheDaysAheadOnlyThePlansAreTold() {
        ContextProfile profile = WEEK.window(Window.nextDays(1), Detail.FULL);
        LocalDate next = DAY.plusDays(1);
        log(LifeFact.of(FactType.PLANNED_SESSION, UUID.randomUUID(), next).status(FactStatus.PLANNED)
            .headline("Terv: gym").build());
        log(LifeFact.of(FactType.SKIP, UUID.randomUUID(), next).status(FactStatus.SKIPPED)
            .headline("Kihagyva: sport").build());
        String before = assemble(profile).fingerprint();

        log(LifeFact.of(FactType.MEAL, UUID.randomUUID(), next).headline("Ebéd másnap").build());
        log(LifeFact.of(FactType.HABIT, UUID.randomUUID(), next).status(FactStatus.SKIPPED)
            .headline("Szokás kimaradt: Napzárás").build());

        RenderedContext read = assemble(profile);
        assertThat(read.text()).contains("Terv: gym", "Kihagyva: sport").doesNotContain("Ebéd másnap", "Napzárás");
        assertThat(read.fingerprint()).isEqualTo(before);
    }

    @Test
    void rowsOfADayAreInTheOrderTheyHappened() {
        meal("19:00", "Vacsora");
        meal(null, "Étkezés időpont nélkül");
        meal("07:30", "Reggeli");

        assertThat(assemble(WEEK).text()).containsSubsequence("Reggeli", "Vacsora", "Étkezés időpont nélkül");
    }

    @Test
    void ownerWordsStayOnOneLineAndCannotOpenASection() {
        log(LifeFact.of(FactType.JOURNAL, UUID.randomUUID(), DAY).headline("Napló")
            .note("sor\n\n2026-06-10, szerda:\n- 12:30 kitalált\u0000 étkezés").build());

        assertThat(assemble(WEEK).text().lines().filter(l -> l.startsWith("- "))).hasSize(1);
    }

    @Test
    void overBudgetTheOldestDaysShrinkFirstAndSayHowMany() {
        ContextProfile week = ContextProfile.of("test").window(Window.lastDays(7), Detail.FULL);
        for (int back = 0; back < 7; back++) {
            for (int i = 0; i < 3; i++) {
                log(LifeFact.of(FactType.MEAL, UUID.randomUUID(), DAY.minusDays(back)).headline("étel " + back + "/" + i)
                    .detail("részlet " + back + "/" + i + " " + "x".repeat(60)).build());
            }
        }
        int all = assemble(week).text().length();

        RenderedContext tight = assemble(week.budgetChars(all - 100));
        assertThat(tight.text()).hasSizeLessThanOrEqualTo(all - 100).contains("étel 6/0").doesNotContain("részlet 6/0")
            .contains("részlet 5/0");
        assertThat(tight.omitted()).containsExactly("2026-06-04: csak röviden");

        RenderedContext tiny = assemble(week.budgetChars(450));
        assertThat(tiny.text()).hasSizeLessThanOrEqualTo(450).contains("2026-06-04, csütörtök: +3 étkezés")
            .contains("étel 0/0", "étel 0/1", "étel 0/2");
        assertThat(tiny.omitted()).contains("2026-06-04: +3 étkezés");
        assertThat(tiny.fingerprint()).as("the budget is not a fact").isEqualTo(assemble(week).fingerprint());
    }

    @Test
    void theDayInQuestionIsNeverReducedToACount() {
        meal("12:30", "Ebéd: rizs");

        assertThat(assemble(WEEK.budgetChars(1)).text()).contains("Ebéd: rizs");
    }

    @Test
    void theSameFactsGiveTheSameFingerprintInAnyOrder() {
        meal("07:30", "Reggeli");
        meal("12:30", "Ebéd");
        meal("19:00", "Vacsora");
        String before = assemble(WEEK).fingerprint();

        Collections.reverse(logged.get(FactType.MEAL));

        assertThat(before).matches("[0-9a-f]{64}");
        assertThat(assemble(WEEK).fingerprint()).isEqualTo(before);
        assertThat(context().fingerprint(USER, WEEK, DAY)).isEqualTo(before);
    }

    @Test
    void everyPartOfAFactMovesTheFingerprint() {
        UUID id = UUID.randomUUID();
        List<LifeFact> variants = List.of(
            LifeFact.of(FactType.MEAL, id, DAY).headline("Ebéd").build(),
            LifeFact.of(FactType.MEAL, id, DAY).headline("Vacsora").build(),
            LifeFact.of(FactType.MEAL, id, DAY.minusDays(1)).headline("Ebéd").build(),
            LifeFact.of(FactType.MEAL, id, DAY).at(LocalTime.NOON).headline("Ebéd").build(),
            LifeFact.of(FactType.MEAL, id, DAY).status(FactStatus.PLANNED).headline("Ebéd").build(),
            LifeFact.of(FactType.MEAL, id, DAY).headline("Ebéd").detail("rizs").build(),
            LifeFact.of(FactType.MEAL, id, DAY).headline("Ebéd").note("rizs").build(),
            LifeFact.of(FactType.MEAL, id, DAY).headline("Ebéd").measure(Measure.KCAL, 640).build(),
            LifeFact.of(FactType.MEAL, UUID.randomUUID(), DAY).headline("Ebéd").build());

        Set<String> prints = variants.stream().map(f -> {
            logged.put(FactType.MEAL, new ArrayList<>(List.of(f)));
            return assemble(WEEK).fingerprint();
        }).collect(Collectors.toSet());

        assertThat(prints).hasSize(variants.size());
    }

    @Test
    void whatTheAppWorkedOutItselfDoesNotMoveTheFingerprint() {
        UUID id = UUID.randomUUID();
        log(LifeFact.of(FactType.MEAL, id, DAY).headline("Ebéd").measure(Measure.KCAL, 640).build());
        String before = assemble(WEEK).fingerprint();

        logged.put(FactType.MEAL, new ArrayList<>(List.of(LifeFact.of(FactType.MEAL, id, DAY).headline("Ebéd")
            .measure(Measure.KCAL, 640).measure(Measure.MEAL_SCORE, 78).build())));
        standing.put(StandingType.GOAL, List.of(StandingFact.of(StandingType.GOAL, null, "Nyári cut")));

        assertThat(assemble(WEEK).fingerprint()).isEqualTo(before);
    }

    @Test
    void anUnwatchedFactIsShownButDoesNotMoveTheFingerprint() {
        meal("12:30", "Ebéd");
        ContextProfile profile = WEEK.watchOnly(Set.of(FactType.MEAL), "minta ok");
        String before = assemble(profile).fingerprint();

        log(LifeFact.of(FactType.WATER, UUID.randomUUID(), DAY).headline("Víz: 1 500 ml").build());

        assertThat(assemble(profile).text()).contains("Víz: 1 500 ml");
        assertThat(assemble(profile).fingerprint()).isEqualTo(before);
        broken.add(FactType.WATER);
        assertThat(context().fingerprint(USER, profile, DAY)).as("the unwatched reader is not even asked")
            .isEqualTo(before);
    }

    @Test
    void aDeletedFactLeavesTheTextAndTheFingerprint() {
        String empty = assemble(WEEK).fingerprint();
        meal("12:30", "Ebéd");
        assertThat(assemble(WEEK).fingerprint()).isNotEqualTo(empty);

        logged.clear();

        assertThat(assemble(WEEK).text()).doesNotContain("Ebéd");
        assertThat(assemble(WEEK).fingerprint()).isEqualTo(empty);
    }

    @Test
    void daysWithoutALogAreSaidOnceAndAPlanIsNotALog() {
        meal("12:30", "Ebéd");
        log(LifeFact.of(FactType.PLANNED_SESSION, UUID.randomUUID(), DAY.minusDays(1)).status(FactStatus.PLANNED)
            .headline("Terv: röplabda").build());
        ContextProfile threeDays = ContextProfile.of("test").window(Window.lastDays(3), Detail.FULL)
            .window(Window.nextDays(1), Detail.FULL);

        assertThat(assemble(threeDays).text()).contains("Terv: röplabda")
            .contains("Nincs bejegyzés ezeken a napokon: 2026-06-09, 2026-06-08.")
            .doesNotContain("2026-06-11");
        logged.clear();
        assertThat(assemble(ContextProfile.of("test").window(Window.TODAY, Detail.FULL)).text())
            .isEqualTo("Nincs bejegyzés erre a napra: 2026-06-10.");
    }

    @Test
    void aFailingReaderIsSaidAndBlocksTheFingerprint() {
        meal("12:30", "Ebéd");
        broken.add(FactType.SLEEP);

        RenderedContext context = assemble(WEEK);

        assertThat(context.text()).contains("Ebéd", "Nem elérhető most: alvás.")
            .as("an unread day must not be called empty").doesNotContain("Nincs bejegyzés");
        assertThat(context.fingerprint()).isNull();
        assertThat(context.omitted()).containsExactly("alvás: nem elérhető");
        assertThat(context().fingerprint(USER, WEEK, DAY)).isNull();
    }

    /** His words about a person stand in the conversation itself; told again as a fact, one request says them twice. */
    @Test
    void aKindCanBeToldWithoutItsWords() {
        log(LifeFact.of(FactType.MENTION, UUID.randomUUID(), DAY).headline("Említés: Anna").note("Anna ma költözik.").build());
        ContextProfile profile = WEEK.withoutWords(FactType.MENTION, "a beszélgetés mondja");

        assertThat(assemble(WEEK).text()).contains("Említés: Anna", "Anna ma költözik.");
        assertThat(assemble(profile).text()).contains("Említés: Anna").doesNotContain("Anna ma költözik.");
        assertThatThrownBy(() -> WEEK.withoutWords(FactType.MENTION, " ")).isInstanceOf(SystemRuntimeErrorException.class);
    }

    @Test
    void planningHelpersGetNeitherIntimateFactsNorIntimateNotes() {
        log(LifeFact.of(FactType.JOURNAL, UUID.randomUUID(), DAY).headline("Napló: nehéz nap").build());
        log(LifeFact.of(FactType.CHECK_IN, UUID.randomUUID(), DAY).headline("Bejelentkezés: energia 4/10")
            .note("rossz hír").build());
        log(LifeFact.of(FactType.MEAL, UUID.randomUUID(), DAY).headline("Ebéd").note("sós volt").build());

        String text = assemble(WEEK.withoutIntimate("csak a tárgyhoz tartozó adat kell")).text();

        assertThat(text).contains("energia 4/10", "sós volt").doesNotContain("nehéz nap", "rossz hír");
    }

    @Test
    void pausedDaysAndRowsAreSkippedOnlyForWhatLearns() {
        meal("12:30", "Ebéd");
        UUID taintedNote = UUID.randomUUID();
        log(LifeFact.of(FactType.JOURNAL, taintedNote, DAY).headline("szünet alatt írt napló").build());
        log(LifeFact.of(FactType.MEAL, UUID.randomUUID(), DAY.minusDays(1)).headline("szüneti étkezés").build());
        pausedDays.add(DAY.minusDays(1));
        pausedRows.add(taintedNote);

        assertThat(assemble(WEEK).text()).contains("szünet alatt írt napló", "szüneti étkezés");
        RenderedContext learning = assemble(WEEK.learns());

        assertThat(learning.text()).contains("Ebéd").doesNotContain("szünet alatt írt napló", "szüneti étkezés")
            .as("a paused day is not an empty one").doesNotContain("2026-06-09");
        assertThat(learning.included()).containsOnly(Map.entry(FactType.MEAL, 1));
        assertThat(learning.fingerprint()).isEqualTo(context().fingerprint(USER, WEEK.learns(), DAY));
        assertThat(learning.fingerprint()).isNotEqualTo(assemble(WEEK).fingerprint());
    }

    /** Atlas 4.2: a conversation may keep his words closed; what is watched for freshness must not depend on that. */
    @Test
    void theFactsGoThroughTheFilterButTheFingerprintStays() {
        log(LifeFact.of(FactType.CHECK_IN, UUID.randomUUID(), DAY).headline("Bejelentkezés: energia 4/10")
            .note("titkos hír").build());

        RenderedContext filtered = context().assemble(USER, WEEK, DAY,
            facts -> facts.stream().map(f -> f.withWords(f.headline(), "(zárt)")).toList());

        assertThat(filtered.text()).contains("energia 4/10", "(zárt)").doesNotContain("titkos hír");
        assertThat(filtered.fingerprint()).isEqualTo(assemble(WEEK).fingerprint());
    }

    @Test
    void theFactsOfAWindowComeInTheOrderTheyHappened() {
        LifeFact later = LifeFact.of(FactType.MEAL, UUID.randomUUID(), DAY).at(LocalTime.of(18, 0))
            .headline("Vacsora").build();
        LifeFact earlier = LifeFact.of(FactType.SLEEP, UUID.randomUUID(), DAY).at(LocalTime.of(7, 0))
            .headline("Alvás").build();
        log(later);
        log(earlier);
        log(LifeFact.of(FactType.WATER, UUID.randomUUID(), DAY).headline("Víz").build());

        assertThat(context().facts(USER, Set.of(FactType.MEAL, FactType.SLEEP), DAY, DAY))
            .containsExactly(earlier, later);
    }

    /** A number worked out from half of the facts would be wrong without a word: the caller hears of it. */
    @Test
    void aFailingReaderFailsThePlainQuery() {
        broken.add(FactType.MEAL);

        assertThatThrownBy(() -> context().facts(USER, Set.of(FactType.MEAL), DAY, DAY))
            .isInstanceOf(RuntimeException.class);
    }

    private void meal(String at, String headline) {
        log(LifeFact.of(FactType.MEAL, UUID.randomUUID(), DAY).at(at == null ? null : LocalTime.parse(at))
            .headline(headline).build());
    }

    private void log(LifeFact fact) {
        logged.computeIfAbsent(fact.type(), t -> new ArrayList<>()).add(fact);
    }

    private RenderedContext assemble(ContextProfile profile) {
        return context().assemble(USER, profile, DAY);
    }

    private LifeContext context() {
        return new LifeContext(Arrays.stream(FactType.values()).map(this::reader).toList(),
            Arrays.stream(StandingType.values()).map(this::standingReader).toList(), new LearningPausePort() {
                @Override
                public Set<LocalDate> pausedDays(UUID user, LocalDate from, LocalDate to) {
                    return pausedDays;
                }

                @Override
                public Set<UUID> pausedRows(UUID user, Collection<LifeFact> facts) {
                    return pausedRows;
                }
            });
    }

    private FactReader reader(FactType type) {
        return new FactReader() {
            @Override
            public FactType type() {
                return type;
            }

            @Override
            public List<LifeFact> read(UUID user, LocalDate from, LocalDate to) {
                if (broken.contains(type)) {
                    throw new org.springframework.dao.QueryTimeoutException("broken");
                }
                return logged.getOrDefault(type, List.of()).stream()
                    .filter(f -> !f.day().isBefore(from) && !f.day().isAfter(to)).toList();
            }
        };
    }

    private StandingReader standingReader(StandingType type) {
        return new StandingReader() {
            @Override
            public StandingType type() {
                return type;
            }

            @Override
            public List<StandingFact> read(UUID user, LocalDate asOf) {
                return standing.getOrDefault(type, List.of());
            }
        };
    }
}
