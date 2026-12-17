package io.mrkuhne.mezo.feature.companion.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import java.time.LocalDate;
import org.junit.jupiter.api.Test;

/** Atlas 2.1 (mezo-r36n9.485.5): the time + source tail of a facts-always line. */
class FactProvenanceSuffixTest {

    private static KnowledgeFactEntity fact(String source, LocalDate from, LocalDate to, String explicitness) {
        KnowledgeFactEntity f = new KnowledgeFactEntity();
        f.setSource(source);
        f.setValidFrom(from);
        f.setValidTo(to);
        f.setExplicitness(explicitness);
        return f;
    }

    @Test
    void testSuffix_shouldNameSinceWhenAndFromWhom() {
        assertThat(KnowledgeFactService.provenanceSuffix(fact("chat", LocalDate.of(2026, 11, 3), null, "explicit")))
                .isEqualTo(" (2026-11 óta · te mondtad)");
    }

    @Test
    void testSuffix_shouldShowAStatedEndAndAnInference() {
        assertThat(KnowledgeFactService.provenanceSuffix(
                fact("chat", LocalDate.of(2027, 1, 1), LocalDate.of(2027, 1, 31), "inferred")))
                .isEqualTo(" (2027-01 óta, 2027-01-31-ig · te mondtad · feltételezés)");
    }

    @Test
    void testSuffix_shouldStayQuietForAnOldUndatedFactOfUnknownSource() {
        assertThat(KnowledgeFactService.provenanceSuffix(fact("legacy", null, null, null))).isEmpty();
        assertThat(KnowledgeFactService.provenanceSuffix(fact("pattern", null, null, null)))
                .isEqualTo(" (Boop észrevétele)");
    }
}
