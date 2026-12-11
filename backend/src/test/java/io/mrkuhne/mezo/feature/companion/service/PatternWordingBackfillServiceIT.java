package io.mrkuhne.mezo.feature.companion.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import io.mrkuhne.mezo.feature.companion.entity.PatternEntity;
import io.mrkuhne.mezo.feature.companion.repository.KnowledgeFactRepository;
import io.mrkuhne.mezo.feature.companion.repository.PatternRepository;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.populator.PatternPopulator;
import io.mrkuhne.mezo.support.populator.UserPopulator;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.event.ApplicationEvents;
import org.springframework.test.context.event.RecordApplicationEvents;

/** mezo-r36n9.403: old "A ↔ B" statistical rows and their facts get the plain wording — dry-run first. */
@ActiveProfiles("companion-fake")
@RecordApplicationEvents
class PatternWordingBackfillServiceIT extends AbstractIntegrationTest {

    private static final String OLD_TITLE = "Alvásminőség ↔ másnapi edzés-RPE";
    private static final String OLD_MECHANISM = "Közepes erősségű negatív együttjárás a(z) alvásminőség és a(z) edzés-RPE között.";

    @Autowired private PatternWordingBackfillService backfill;
    @Autowired private PatternService patternService;
    @Autowired private PatternRepository patternRepository;
    @Autowired private KnowledgeFactRepository factRepository;
    @Autowired private PatternPopulator patternPopulator;
    @Autowired private UserPopulator userPopulator;
    @Autowired private ApplicationEvents applicationEvents;

    /** A confirmed catalog row written with the pre-.403 wording; its fact text is that old title. */
    private PatternEntity legacyConfirmed(UUID owner, String pairKey, String oldTitle) {
        PatternEntity row = patternPopulator.statistical(owner, pairKey, PatternEntity.STATUS_MONITORING);
        row.setTitle(oldTitle);
        row.setMechanism(OLD_MECHANISM);
        patternPopulator.save(row);
        patternService.applyUserConfirm(owner, row);
        return patternRepository.saveAndFlush(row);
    }

    @Test
    void testPlanThenApply_shouldRewordRowsAndUntouchedFacts_leaveEditedFacts_andBeIdempotent() {
        UUID owner = userPopulator.createUser().getId();
        PatternEntity row = legacyConfirmed(owner, "sleep-quality~next-day-training-rpe", OLD_TITLE);
        KnowledgeFactEntity fact = factRepository.findById(row.getPromotedFactId()).orElseThrow();
        assertThat(fact.getFactText()).isEqualTo(OLD_TITLE);

        PatternEntity edited = legacyConfirmed(owner, "late-meal~next-sleep-quality", "Késői étkezés ↔ rákövetkező alvásminőség");
        KnowledgeFactEntity editedFact = factRepository.findById(edited.getPromotedFactId()).orElseThrow();
        editedFact.setFactText("A saját mondatom a késői evésről.");
        factRepository.saveAndFlush(editedFact);

        List<PatternWordingBackfillService.Change> plan = backfill.plan(owner);

        assertThat(plan).filteredOn(c -> c.patternId().equals(row.getId()))
                .extracting(PatternWordingBackfillService.Change::what, PatternWordingBackfillService.Change::after)
                .containsExactlyInAnyOrder(
                        org.assertj.core.groups.Tuple.tuple("title", PatternPopulator.PLAIN_TITLE),
                        org.assertj.core.groups.Tuple.tuple("mechanism", PatternPopulator.PLAIN_MECHANISM),
                        org.assertj.core.groups.Tuple.tuple("fact", PatternPopulator.PLAIN_TITLE));
        assertThat(plan).noneMatch(c -> editedFact.getId().equals(c.factId())); // the owner's own words stay
        assertThat(patternRepository.findById(row.getId()).orElseThrow().getTitle()).isEqualTo(OLD_TITLE); // dry-run
        assertThat(applicationEvents.stream(KnowledgeFactChangedEvent.class)).isEmpty();

        backfill.apply(owner);

        PatternEntity after = patternRepository.findById(row.getId()).orElseThrow();
        assertThat(after.getTitle()).isEqualTo(PatternPopulator.PLAIN_TITLE);
        assertThat(after.getMechanism()).isEqualTo(PatternPopulator.PLAIN_MECHANISM);
        assertThat(after.getStatus()).isEqualTo(PatternEntity.STATUS_CONFIRMED);
        assertThat(factRepository.findById(fact.getId()).orElseThrow().getFactText()).isEqualTo(PatternPopulator.PLAIN_TITLE);
        assertThat(factRepository.findById(editedFact.getId()).orElseThrow().getFactText())
                .isEqualTo("A saját mondatom a késői evésről.");
        assertThat(patternRepository.findById(edited.getId()).orElseThrow().getTitle()).doesNotContain("↔");
        assertThat(applicationEvents.stream(KnowledgeFactChangedEvent.class))
                .extracting(KnowledgeFactChangedEvent::factId).containsExactly(fact.getId());
        assertThat(backfill.plan(owner)).isEmpty();
    }
}
