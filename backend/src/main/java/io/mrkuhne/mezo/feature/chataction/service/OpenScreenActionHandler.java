package io.mrkuhne.mezo.feature.chataction.service;

import io.mrkuhne.mezo.feature.chataction.config.ChatActionsEnabled;
import java.util.Map;
import java.util.UUID;
import org.springframework.stereotype.Component;

/**
 * A way to the screen where he can do what has no card yet: {@code {screen, title}} from a closed list. It writes
 * nothing and is never confirmed — the phone opens the screen itself.
 */
@Component
@ChatActionsEnabled
public class OpenScreenActionHandler implements ChatActionHandler {

    /** The closed list: wire name → the screen's name in the app. The tool's description names the same ones. */
    private static final Map<String, String> SCREENS = Map.ofEntries(Map.entry("ma", "Ma"),
        Map.entry("naplo", "Napló"), Map.entry("edzes", "Edzés"), Map.entry("sajat_edzes", "Egyedi edzés"),
        Map.entry("test", "Test"), Map.entry("etel", "Étel"), Map.entry("alvas", "Alvás"), Map.entry("suly", "Súly"),
        Map.entry("testadatok", "Testadatok"), Map.entry("a_heted", "A heted"));

    @Override
    public String type() {
        return "open_screen";
    }

    @Override
    public Map<String, Object> prepare(UUID owner, Map<String, Object> input) {
        String screen = new ActionPayload(input).requireText("screen");
        if (!SCREENS.containsKey(screen)) {
            throw ChatActionErrors.field("screen");
        }
        return ActionPayload.of("screen", screen, "title", SCREENS.get(screen));
    }

    @Override
    public Map<String, Object> execute(UUID owner, UUID ref, Map<String, Object> payload) {
        return Map.of();
    }

    @Override
    public void undo(UUID owner, Map<String, Object> payload, Map<String, Object> undo) {
        // nothing was written
    }

    @Override
    public String line(Map<String, Object> payload) {
        return "gomb, amely csak megnyitja ezt a képernyőt (létrehozni vagy beírni semmit nem tud): " + payload.get("title");
    }

    @Override
    public String slot(Map<String, Object> payload) {
        return "screen";
    }
}
