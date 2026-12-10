package io.mrkuhne.mezo.feature.companion.service.portrait;

import io.mrkuhne.mezo.feature.companion.entity.PortraitGroup;
import org.junit.jupiter.api.Test;

import java.util.List;
import java.util.Set;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;

class PortraitParserTest {

    private static final UUID A = UUID.fromString("00000000-0000-0000-0000-00000000000a");
    private static final UUID B = UUID.fromString("00000000-0000-0000-0000-00000000000b");
    private static final Set<UUID> KNOWN = Set.of(A, B);

    private static String group(String topic, String name, String art, UUID... ids) {
        String list = String.join(",", java.util.Arrays.stream(ids).map(i -> "\"" + i + "\"").toList());
        return "{\"topic\":\"" + topic + "\",\"name\":\"" + name + "\",\"art\":\"" + art + "\",\"factIds\":[" + list + "]}";
    }

    @Test
    void parsesGroups() {
        String raw = "Íme:\n```json\n{\"text\":\"  Szia, ezt tudom.  \",\"groups\":["
                + group("health", "Gyomor", "ikon-sleep", A) + "," + group("fuel", "Reggeli", "meal-breakfast", B) + "]}\n```";

        PortraitParser.Parsed parsed = PortraitParser.parse(raw, KNOWN);

        assertThat(parsed.text()).isEqualTo("Szia, ezt tudom.");
        assertThat(parsed.groups()).containsExactly(
                new PortraitGroup("health", "Gyomor", "ikon-sleep", List.of(A)),
                new PortraitGroup("fuel", "Reggeli", "meal-breakfast", List.of(B)));
    }

    @Test
    void dropsUnknownIds() {
        UUID ghost = UUID.randomUUID();
        String raw = "{\"text\":\"x\",\"groups\":[" + group("health", "Gyomor", "ikon-sleep", A, ghost) + ","
                + group("life", "Szellem", "ikon-facts", ghost) + "]}";

        PortraitParser.Parsed parsed = PortraitParser.parse(raw, KNOWN);

        assertThat(parsed.groups()).containsExactly(new PortraitGroup("health", "Gyomor", "ikon-sleep", List.of(A)));
    }

    @Test
    void artOutsideAllowListBecomesFacts() {
        String raw = "{\"text\":\"x\",\"groups\":[" + group("health", "Gyomor", "ikon-unicorn", A) + "]}";

        assertThat(PortraitParser.parse(raw, KNOWN).groups()).singleElement()
                .satisfies(g -> assertThat(g.art()).isEqualTo("ikon-facts"));
    }

    @Test
    void factInTwoGroupsKeepsFirst() {
        String raw = "{\"text\":\"x\",\"groups\":[" + group("health", "Első", "ikon-facts", A) + ","
                + group("train", "Második", "ikon-facts", A, B) + "]}";

        assertThat(PortraitParser.parse(raw, KNOWN).groups()).containsExactly(
                new PortraitGroup("health", "Első", "ikon-facts", List.of(A)),
                new PortraitGroup("train", "Második", "ikon-facts", List.of(B)));
    }

    @Test
    void garbageGivesNoGroups() {
        for (String raw : new String[] {"nem json", "", null, "{not json at all", "[1,2,3]", "{\"groups\":\"nope\"}"}) {
            PortraitParser.Parsed parsed = PortraitParser.parse(raw, KNOWN);
            assertThat(parsed.groups()).isEmpty();
            assertThat(parsed.isEmpty()).isTrue();
        }
    }

    @Test
    void blankTextIsNull() {
        PortraitParser.Parsed parsed = PortraitParser.parse(
                "{\"text\":\"   \",\"groups\":[" + group("health", "Gyomor", "ikon-sleep", A) + "]}", KNOWN);

        assertThat(parsed.text()).isNull();
        assertThat(parsed.groups()).hasSize(1);
    }

    @Test
    void unknownTopicAndOverlongNameAreHandled() {
        String raw = "{\"text\":\"x\",\"groups\":[" + group("sport", "Rossz téma", "ikon-facts", A) + ","
                + group("life", "Ez egy nagyon-nagyon hosszú csoportnév", "ikon-facts", B) + "]}";

        assertThat(PortraitParser.parse(raw, KNOWN).groups()).singleElement()
                .satisfies(g -> assertThat(g.name()).hasSizeLessThanOrEqualTo(24));
    }
}
