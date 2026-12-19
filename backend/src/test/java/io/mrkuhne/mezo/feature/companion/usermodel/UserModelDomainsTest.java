package io.mrkuhne.mezo.feature.companion.usermodel;

import static org.assertj.core.api.Assertions.assertThat;

import org.junit.jupiter.api.Test;

/** Atlas 3.1 (mezo-r36n9.485.9): the question's domain, decided in code. */
class UserModelDomainsTest {

    @Test
    void testOf_shouldRecogniseHungarianAndEnglishQuestions() {
        assertThat(UserModelDomains.of("Mit edzek holnap, guggolás legyen?")).containsExactly("train");
        assertThat(UserModelDomains.of("What should I eat for dinner?")).containsExactly("fuel");
        assertThat(UserModelDomains.of("Miért alszom rosszul, ha fáj a térdem?")).containsExactly("health");
        assertThat(UserModelDomains.of("How is my work routine?")).containsExactly("life");
    }

    @Test
    void testOf_shouldNameEveryTiedDomain() {
        assertThat(UserModelDomains.of("Edzés után mit egyek?")).containsExactly("train", "fuel");
    }

    @Test
    void testOf_shouldFindNothingInSmallTalk() {
        assertThat(UserModelDomains.of("Szia, mi újság?")).isEmpty();
        assertThat(UserModelDomains.of("Eszembe jutott valami.")).isEmpty();
        assertThat(UserModelDomains.of(null)).isEmpty();
    }

    @Test
    void testOf_shouldNotReadWorkoutAsWork() {
        assertThat(UserModelDomains.of("What workout do you suggest for tomorrow?")).containsExactly("train");
        assertThat(UserModelDomains.of("How should I plan my work next week?")).containsExactly("life");
    }
}
