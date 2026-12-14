package io.mrkuhne.mezo.feature.character;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verifyNoInteractions;

import io.mrkuhne.mezo.feature.auth.service.PromptPersona;
import io.mrkuhne.mezo.feature.character.config.CharacterCouncilDebateProperties;
import io.mrkuhne.mezo.feature.character.service.CharacterCouncilEvidenceTools;
import io.mrkuhne.mezo.feature.character.service.ClaimProposal;
import io.mrkuhne.mezo.feature.character.service.KonziliumChapterResolver;
import io.mrkuhne.mezo.feature.character.service.KonziliumCrossTalkRound;
import io.mrkuhne.mezo.feature.companion.CompanionLlm;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContextHolder;
import java.math.BigDecimal;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import tools.jackson.databind.ObjectMapper;

/**
 * mezo-r36n9.486: with the cross-talk switch off (production) the round makes no call and returns no
 * reaction, whatever it is given — the verdict round then rules on the proposals alone.
 */
class KonziliumCrossTalkSwitchTest {

    @Test
    void testRunForPeriod_shouldMakeNoCallAndReturnNoReaction_whenTheSwitchIsOff() {
        KonziliumChapterResolver chapters = mock(KonziliumChapterResolver.class);
        CompanionLlm llm = mock(CompanionLlm.class);
        CharacterCouncilEvidenceTools tools = mock(CharacterCouncilEvidenceTools.class);
        KonziliumCrossTalkRound round = new KonziliumCrossTalkRound(chapters, llm, new ObjectMapper(),
            new LlmCallContextHolder(), mock(PromptPersona.class),
            new CharacterCouncilDebateProperties(3, 4, 6, 8, 24, 90, false), tools);

        KonziliumCrossTalkRound.Result result = round.runForPeriod(UUID.randomUUID(), "Hét", List.of(
            new ClaimProposal("edzo", "NEW", "recovery", null, "például: jobban alszik edzésnap után",
                BigDecimal.valueOf(0.6), false, "teszt"),
            new ClaimProposal("doki", "NEW", "recovery", null, "például: a késői kávé rontja az alvást",
                BigDecimal.valueOf(0.5), false, "teszt")), null);

        assertThat(result.reactions()).isEmpty();
        verifyNoInteractions(chapters, llm, tools);
    }
}
