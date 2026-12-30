package io.mrkuhne.mezo.feature.llmlog.context;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import org.junit.jupiter.api.Test;

class LlmCallContextTest {

    @Test
    void keepsPayloadFalseForMailSlugs() {
        for (String slug : new String[] {AiFeature.MAIL_CLASSIFY.feature(), AiFeature.MAIL_SCORE.feature(),
                AiFeature.MAIL_SCREEN.feature()}) {
            assertThat(CallLabels.label(slug, "x", null, null).keepsPayload()).as(slug).isFalse();
        }
        assertThat(AiFeature.MAIL_CLASSIFY.feature()).isEqualTo("mail_classify");
        assertThat(AiFeature.MAIL_SCORE.feature()).isEqualTo("mail_score");
        assertThat(AiFeature.MAIL_SCREEN.feature()).isEqualTo("mail_screen");
    }

    @Test
    void keepsPayloadStaysTrueForOrdinaryFeatures() {
        assertThat(CallLabels.label("companion_chat", null, null, null).keepsPayload()).isTrue();
        assertThat(CallLabels.label(AiFeature.MONEY_SMS.feature(), null, null, null).keepsPayload()).isFalse();
    }
}
