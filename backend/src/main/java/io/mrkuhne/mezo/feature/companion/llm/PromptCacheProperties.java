package io.mrkuhne.mezo.feature.companion.llm;

import java.util.Map;
import org.springframework.boot.context.properties.ConfigurationProperties;

/**
 * The explicit prompt-cache breakpoint (mezo-r36n9.453), OpenAI only. {@code leadingSystemMessages}:
 * {@code LlmCallContext.feature()} -> how many leading system messages carry a stable prefix worth a
 * cache write (bracket-quote the key in YAML). Unlisted features mark one: the voice/persona/catalogue
 * block every call starts with.
 */
@ConfigurationProperties(prefix = "mezo.companion.llm.openai.prompt-cache")
public record PromptCacheProperties(boolean enabled, Map<String, Integer> leadingSystemMessages) {

    public PromptCacheProperties {
        leadingSystemMessages = leadingSystemMessages == null ? Map.of() : leadingSystemMessages;
    }

    int countFor(String feature) {
        Integer count = feature == null ? null : leadingSystemMessages.get(feature);
        return count == null || count < 1 ? 1 : count;
    }
}
