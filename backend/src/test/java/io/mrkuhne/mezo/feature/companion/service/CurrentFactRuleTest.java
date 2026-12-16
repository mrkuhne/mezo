package io.mrkuhne.mezo.feature.companion.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import java.time.LocalDate;
import java.util.UUID;
import org.junit.jupiter.api.Test;

/** Atlas 1.2 (mezo-r36n9.485.2): the one current-fact rule, pure. */
class CurrentFactRuleTest {

    private static final LocalDate TODAY = LocalDate.of(2026, 6, 30);

    private static KnowledgeFactEntity fact(LocalDate from, LocalDate to) {
        KnowledgeFactEntity f = new KnowledgeFactEntity();
        f.setValidFrom(from);
        f.setValidTo(to);
        return f;
    }

    /** Review focus 1: all production facts are undated — they must stay current when the switch flips. */
    @Test
    void testCurrentRule_shouldKeepUndatedFact() {
        assertThat(CurrentFactRule.isCurrent(fact(null, null), TODAY)).isTrue();
    }

    @Test
    void testCurrentRule_shouldKeepFactValidOnBothEdges() {
        assertThat(CurrentFactRule.isCurrent(fact(TODAY, TODAY), TODAY)).isTrue();
        assertThat(CurrentFactRule.isCurrent(fact(TODAY.minusDays(30), null), TODAY)).isTrue();
    }

    @Test
    void testCurrentRule_shouldDropFutureValidFrom() {
        assertThat(CurrentFactRule.isCurrent(fact(TODAY.plusDays(1), null), TODAY)).isFalse();
    }

    @Test
    void testCurrentRule_shouldDropExpiredValidTo() {
        assertThat(CurrentFactRule.isCurrent(fact(null, TODAY.minusDays(1)), TODAY)).isFalse();
    }

    @Test
    void testCurrentRule_shouldDropSupersededFact() {
        KnowledgeFactEntity f = fact(null, null);
        f.setSupersededBy(UUID.randomUUID());
        assertThat(CurrentFactRule.isCurrent(f, TODAY)).isFalse();
    }

    @Test
    void testCurrentRule_shouldDropDeletedFact() {
        KnowledgeFactEntity f = fact(null, null);
        f.setDeleted(true);
        assertThat(CurrentFactRule.isCurrent(f, TODAY)).isFalse();
    }

    @Test
    void testCurrentRule_shouldNotLookAtIncludeInPrompt() {
        KnowledgeFactEntity f = fact(null, null);
        f.mute(KnowledgeFactEntity.MUTED_USER, java.time.Instant.now());
        assertThat(CurrentFactRule.isCurrent(f, TODAY)).as("muting is the prompt's filter, not history").isTrue();
    }

    @Test
    void testSql_shouldBindOneNamedAsOfParameter() {
        assertThat(CurrentFactRule.sql("t"))
                .contains("t.superseded_by is null")
                .contains("t.valid_from <= :currentAsOf")
                .contains("t.valid_to >= :currentAsOf");
    }

    @Test
    void testUnmute_shouldClearTheSupersessionEnd_whenTheFactWasSuperseded() {
        KnowledgeFactEntity f = fact(null, TODAY.minusDays(1));
        f.mute(KnowledgeFactEntity.MUTED_SUPERSEDED, java.time.Instant.now());
        f.setSupersededBy(UUID.randomUUID());

        f.unmute();

        assertThat(CurrentFactRule.isCurrent(f, TODAY)).as("a revived superseded fact is current again").isTrue();
    }

    /** Review finding: a refute after the supersession rewrites the reason — the end must still go with the link. */
    @Test
    void testUnmute_shouldClearTheSupersessionEnd_whenALaterMuteRewroteTheReason() {
        KnowledgeFactEntity f = fact(null, TODAY.minusDays(1));
        f.mute(KnowledgeFactEntity.MUTED_SUPERSEDED, java.time.Instant.now());
        f.setSupersededBy(UUID.randomUUID());
        f.mute(KnowledgeFactEntity.MUTED_REFUTED, java.time.Instant.now());

        f.unmute();

        assertThat(f.getValidTo()).isNull();
    }

    @Test
    void testUnmute_shouldKeepValidTo_whenTheMuteWasTheUsers() {
        KnowledgeFactEntity f = fact(null, TODAY.minusDays(1));
        f.mute(KnowledgeFactEntity.MUTED_USER, java.time.Instant.now());

        f.unmute();

        assertThat(f.getValidTo()).isEqualTo(TODAY.minusDays(1));
    }
}
