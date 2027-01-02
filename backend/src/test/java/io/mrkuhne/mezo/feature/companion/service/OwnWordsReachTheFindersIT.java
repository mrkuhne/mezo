package io.mrkuhne.mezo.feature.companion.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.graph.service.LifeEventExtractionService;
import io.mrkuhne.mezo.feature.lifelog.FactSamples;
import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.service.LifeContext;
import io.mrkuhne.mezo.feature.train.repository.RunSessionLogRepository;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.RecordingCompanionLlm;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import java.util.function.BiConsumer;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import java.util.stream.Stream;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.EnumSource;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.annotation.Import;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.annotation.Transactional;

/**
 * The finders of people and of life events read what he wrote through the common source (mezo-r36n9.585): a new kind of
 * fact that carries his words reaches both without a line in either.
 */
@Transactional
@ActiveProfiles("companion-fake")
@Import({FactSamples.class, RecordingCompanionLlm.class})
class OwnWordsReachTheFindersIT extends AbstractIntegrationTest {

    enum Finder { PEOPLE, LIFE_EVENTS }

    @Autowired private FactSamples samples;
    @Autowired private LifeContext lifeContext;
    @Autowired private RecordingCompanionLlm recorder;
    @Autowired private PersonExtractionService people;
    @Autowired private LifeEventExtractionService lifeEvents;
    @Autowired private RunSessionLogRepository runs;

    @ParameterizedTest
    @EnumSource(Finder.class)
    void whateverHeWroteThatDayReachesTheFinder(Finder finder) {
        LocalDate today = LocalDate.now(FactSamples.ZONE);
        List<String> missing = new ArrayList<>();
        int checked = 0;
        for (FactType type : FactType.values()) {
            if (type == FactType.MENTION) {
                continue;   // a person he named: the words are there in the text it stands in
            }
            UUID user = samples.owner();
            samples.facts(today).get(type).accept(user);
            List<String> words = lifeContext.facts(user, Set.of(type), today, today).stream()
                .flatMap(f -> type == FactType.DECISION || type == FactType.INTENTION
                    ? Stream.of(f.headline(), f.note()) : Stream.of(f.note()))
                .filter(w -> !w.isBlank()).toList();
            if (words.isEmpty()) {
                continue;
            }
            checked++;
            String prompt = asked(finder, user, today);
            words.stream().filter(w -> !prompt.contains(w)).forEach(w -> missing.add(type + ": " + w));
        }
        assertThat(missing).isEmpty();
        assertThat(checked).as("kinds of fact whose sample carries his words").isGreaterThanOrEqualTo(4);
    }

    /** Neither finder had it on its own list of tables. */
    @ParameterizedTest
    @EnumSource(Finder.class)
    void aRunNoteIsReadToo(Finder finder) {
        LocalDate today = LocalDate.now(FactSamples.ZONE);
        UUID user = samples.owner();
        samples.facts(today).get(FactType.RUN).accept(user);
        runs.findAll().stream().filter(r -> r.getCreatedBy().equals(user)).forEach(r -> {
            r.setNotes("Zsófival futottam a gáton");
            runs.saveAndFlush(r);
        });

        assertThat(asked(finder, user, today)).contains("Zsófival futottam a gáton");
    }

    @Test
    void aDayWithoutAWordOfHisAsksNobody() {
        LocalDate today = LocalDate.now(FactSamples.ZONE);
        UUID user = samples.owner();
        samples.facts(today).get(FactType.WATER).accept(user);

        assertThat(Stream.of(Finder.values()).map(f -> asked(f, user, today))).containsOnly("");
    }

    /**
     * The model writes back what it is shown. Asked for a statement „that reads as a question”, it wrote questions and
     * the second person, which the card refuses: 8 of 17 real events were lost (quality round ad1).
     */
    @Test
    void theSampleOfALifeEventIsASentenceTheCardAccepts() {
        LocalDate today = LocalDate.now(FactSamples.ZONE);
        UUID user = samples.owner();
        samples.facts(today).get(FactType.JOURNAL).accept(user);

        String prompt = asked(Finder.LIFE_EVENTS, user, today);

        Matcher sample = Pattern.compile("\"sentence\": \"([^\"]+)\"").matcher(prompt);
        assertThat(sample.find()).isTrue();
        assertThat(FactCardWording.answerable(sample.group(1))).as(sample.group(1)).isTrue();
        assertThat(prompt).doesNotContain("kérdésként");
    }

    private String asked(Finder finder, UUID user, LocalDate day) {
        recorder.forget();
        BiConsumer<UUID, LocalDate> run = finder == Finder.PEOPLE ? people::extractFor : lifeEvents::extractFor;
        run.accept(user, day);
        return recorder.calls().stream().map(RecordingCompanionLlm.Call::prompt).reduce("", String::concat);
    }
}
