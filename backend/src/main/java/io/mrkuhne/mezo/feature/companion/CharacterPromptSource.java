package io.mrkuhne.mezo.feature.companion;

import io.mrkuhne.mezo.feature.companion.service.OpenAreas;
import java.util.UUID;

/**
 * Port for the [Karakter] dossier block (Karakter spec §8, mezo-1gim.8): the companion needs the
 * rendered prompt text, while the dossier itself belongs to {@code feature/character}, which
 * implements this ({@code character/service/CharacterPromptAssembler}). The dependency stays
 * character → companion, never back — {@code feature/character} already depends on companion (the
 * {@code CompanionLlm} port), so a direct {@code companion.service → character.repository} import
 * would close a NEW slice cycle ({@code ArchitectureTest#feature_slices_are_cycle_free}); this port
 * keeps it one-directional, the {@code WeekReviewSource}/{@code TodayQuestSource} precedent. The
 * bean exists only when both the character and companion switches are on; consume via
 * {@code ObjectProvider} — an absent bean means the block is OMITTED, never fabricated.
 */
public interface CharacterPromptSource {

    /** The deterministic [Karakter] block, or "" when the dossier has nothing worth injecting. */
    String render(UUID userId);

    /**
     * mezo-r36n9.321: the expert claims {@link #render} injects (same qualifying rule and size budget; the self-audit
     * and sensitive claims left out), with the expert who holds each — what the after-answer attribution matches the answer against („Szakértők” under the answer).
     */
    default java.util.List<Claim> claims(UUID userId) {
        return java.util.List.of();
    }

    /**
     * Atlas 4.2 (sensitivity-gate): the block with only what {@code areas} allow. A source that does not know the areas
     * gives nothing once one is closed.
     */
    default String render(UUID userId, OpenAreas areas) {
        return areas.all() ? render(userId) : "";
    }

    /** The claims {@link #render(UUID, OpenAreas)} injects. */
    default java.util.List<Claim> claims(UUID userId, OpenAreas areas) {
        return areas.all() ? claims(userId) : java.util.List.of();
    }

    /** What {@code areas} open beyond {@code always} — the question's part of the dossier; „” when nothing. */
    default String renderOpened(UUID userId, OpenAreas always, OpenAreas areas) {
        return "";
    }

    /** One expert's claim: {@code expert} = the expert's display name (or the dimension title as a fallback). */
    record Claim(UUID id, String expert, String text) {
    }
}
