package io.mrkuhne.mezo.feature.companion.service.portrait;

import java.util.List;
import java.util.UUID;

/** What the portrait is generated from: the visible in-prompt facts (strongest first, max 40) and the people. */
public record PortraitInput(List<FactLine> facts, List<PersonLine> people) {

    public record FactLine(UUID id, String category, String text) {}

    public record PersonLine(String name, String relationshipHu) {}
}
