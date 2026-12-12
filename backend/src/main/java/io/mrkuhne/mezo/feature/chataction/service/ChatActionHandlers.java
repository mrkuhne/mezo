package io.mrkuhne.mezo.feature.chataction.service;

import io.mrkuhne.mezo.feature.chataction.config.ChatActionProperties;
import io.mrkuhne.mezo.feature.chataction.config.ChatActionsEnabled;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.function.Function;
import java.util.stream.Collectors;
import org.springframework.stereotype.Component;

/** The enabled card types, by name. */
@Component
@ChatActionsEnabled
public class ChatActionHandlers {

    private final Map<String, ChatActionHandler> byType;

    public ChatActionHandlers(List<ChatActionHandler> handlers, ChatActionProperties properties) {
        this.byType = handlers.stream().filter(h -> properties.types().contains(h.type()))
            .collect(Collectors.toMap(ChatActionHandler::type, Function.identity()));
    }

    public Optional<ChatActionHandler> find(String type) {
        return Optional.ofNullable(byType.get(type));
    }

    public ChatActionHandler require(String type) {
        return find(type).orElseThrow(ChatActionErrors::notFound);
    }

    public boolean enabled(String type) {
        return byType.containsKey(type);
    }
}
