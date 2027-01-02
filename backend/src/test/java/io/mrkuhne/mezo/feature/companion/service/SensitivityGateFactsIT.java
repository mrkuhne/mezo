package io.mrkuhne.mezo.feature.companion.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.memory.entity.MemoryItemEntity;
import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.LifeFact;
import io.mrkuhne.mezo.feature.people.entity.MentionEntity;
import io.mrkuhne.mezo.feature.people.entity.PersonEntity;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.MemoryItemPopulator;
import io.mrkuhne.mezo.support.populator.MentionPopulator;
import io.mrkuhne.mezo.support.populator.PersonPopulator;
import java.time.LocalDate;
import java.time.ZoneOffset;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.transaction.annotation.Transactional;

/**
 * The owner's own words in the facts of the common source (mezo-r36n9.585, Task 15) are closed by the label their
 * memory carries too, not by their words alone: „Megint nem hívott vissza." shows nothing by itself.
 */
@Transactional
class SensitivityGateFactsIT extends AbstractIntegrationTest {

    private static final LocalDate DAY = LocalDate.parse("2026-11-10");
    private static final String HIDDEN = "Megint nem hívott vissza.";

    @Autowired private SensitivityGate gate;
    @Autowired private DatabasePopulator users;
    @Autowired private MemoryItemPopulator items;
    @Autowired private PersonPopulator persons;
    @Autowired private MentionPopulator mentions;
    @Autowired private JdbcTemplate jdbc;

    private UUID user;

    @BeforeEach
    void seed() {
        user = users.populateUser("gate-facts-" + UUID.randomUUID() + "@example.com");
    }

    @Test
    void aStoredLabelClosesWordsThatShowNothing() {
        LifeFact entry = fact(FactType.JOURNAL).headline("Naplóbejegyzés").note(HIDDEN).build();
        label(entry, "journal_entry", "relationship");

        LifeFact chat = one(OpenAreas.PROACTIVE, SensitivityGate.CLOSED_PART, entry);
        LifeFact message = one(OpenAreas.PROACTIVE, "", entry);

        assertThat(chat.headline()).isEqualTo("Naplóbejegyzés");
        assertThat(chat.note()).isEqualTo(SensitivityGate.CLOSED_PART);
        assertThat(message.note()).isEmpty();
        assertThat(one(OpenAreas.ALL, "", entry)).isEqualTo(entry);
    }

    /** What nobody labelled yet is decided by its words, and only the closed sentence goes. */
    @Test
    void withoutALabelTheWordsDecideSentenceBySentence() {
        LifeFact entry = fact(FactType.JOURNAL).headline("Naplóbejegyzés")
            .note("Jó volt a reggeli séta. Összevesztem a párommal.").build();

        assertThat(one(OpenAreas.PROACTIVE, "", entry).note()).isEqualTo("Jó volt a reggeli séta.");
        assertThat(one(OpenAreas.PROACTIVE, SensitivityGate.CLOSED_PART, entry).note())
            .isEqualTo("Jó volt a reggeli séta. " + SensitivityGate.CLOSED_PART);
    }

    /** A decision is quoted in its short form: that closes with it, and the line still says there was one. */
    @Test
    void aDecisionIsClosedWhereItIsQuoted() {
        LifeFact decision = fact(FactType.DECISION).headline("Döntés: nem hívom fel többet").build();
        label(decision, "decision", "relationship");

        assertThat(one(OpenAreas.PROACTIVE, "", decision).headline()).isEqualTo("Döntés");
        assertThat(one(OpenAreas.PROACTIVE, SensitivityGate.CLOSED_PART, decision).headline())
            .isEqualTo("Döntés: " + SensitivityGate.CLOSED_PART);
    }

    /** A calendar title is somebody's sentence too: closed, the line still says when he is busy. */
    @Test
    void aCalendarTitleIsClosedByItsWords() {
        LifeFact event = fact(FactType.CALENDAR_EVENT)
            .headline("Naptári elfoglaltság, 50 perc: „Összevesztem a párommal”").build();
        LifeFact plain = fact(FactType.CALENDAR_EVENT).headline("Naptári elfoglaltság, 50 perc: „Negyedéves terv”").build();

        assertThat(one(OpenAreas.PROACTIVE, "", event).headline()).isEqualTo("Naptári elfoglaltság, 50 perc");
        assertThat(one(OpenAreas.PROACTIVE, "", plain)).isEqualTo(plain);
        assertThat(one(OpenAreas.ALL, "", event)).isEqualTo(event);
    }

    /** What he wrote of a person is about that person, whatever its words say. */
    @Test
    void whatHeSaidOfAPersonOpensOnlyWithTheRelations() {
        PersonEntity anna = persons.createPerson(user, "Anna");
        LifeFact mention = fact(FactType.MENTION).headline("Említés: " + anna.getName()).note(HIDDEN).build();

        LifeFact closed = one(OpenAreas.PROACTIVE, "", mention);

        assertThat(closed.headline()).isEqualTo("Említés: Anna");
        assertThat(closed.note()).isEmpty();
        assertThat(one(new OpenAreas(false, true, true, Set.of(), Set.of()), "", mention).note())
            .isEqualTo(HIDDEN);
    }

    /** The same sentence once more: a mention is as closed as the entry it was read from. */
    @Test
    void aMentionCarriesTheLabelOfTheEntryItCameFrom() {
        OpenAreas relations = new OpenAreas(false, true, true, Set.of(), Set.of());
        MentionEntity row = mentions.createMention(user, persons.createPerson(user, "Anna").getId(),
            DAY.atTime(12, 0).toInstant(ZoneOffset.UTC), null);
        UUID entry = UUID.randomUUID();
        jdbc.update("update mention set source_ref_kind = 'journal_entry', source_ref_id = ? where id = ?", entry, row.getId());
        LifeFact mention = LifeFact.of(FactType.MENTION, row.getId(), DAY).headline("Említés: Anna").note(HIDDEN).build();
        assertThat(one(relations, "", mention).note()).isEqualTo(HIDDEN);

        label(LifeFact.of(FactType.JOURNAL, entry, DAY).headline("Naplóbejegyzés").build(), "journal_entry", "special");

        assertThat(one(relations, "", mention).note()).isEmpty();
    }

    /** A meal's name, a note next to a weight and an injury stay: his health may shape every answer. */
    @Test
    void measurementsAndHealthStay() {
        LifeFact meal = fact(FactType.MEAL).headline("Ebéd: Randi előtti saláta, 420 kcal").build();
        LifeFact checkIn = fact(FactType.CHECK_IN).headline("Bejelentkezés: energia 4/10").note("Fáj a térdem.").build();

        assertThat(gate.shown(user, OpenAreas.PROACTIVE, "", List.of(meal, checkIn))).containsExactly(meal, checkIn);
    }

    private LifeFact one(OpenAreas areas, String mark, LifeFact fact) {
        return gate.shown(user, areas, mark, List.of(fact)).getFirst();
    }

    private static LifeFact.Builder fact(FactType type) {
        return LifeFact.of(type, UUID.randomUUID(), DAY);
    }

    private void label(LifeFact fact, String kind, String sensitivity) {
        MemoryItemEntity item = items.item(user, kind, fact.sourceId(), "emlék", DAY);
        jdbc.update("update memory_item set sensitivity = ? where id = ?", sensitivity, item.getId());
    }
}
