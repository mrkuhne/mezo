package io.mrkuhne.mezo.feature.companion.llm;

import org.springframework.ai.openai.http.okhttp.OpenAiHttpClientBuilderCustomizer;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

/**
 * Puts {@link PromptCacheInterceptor} on Spring AI's OpenAI HTTP clients — the blocking and the
 * streaming one are both built through this customizer (mezo-r36n9.453). The interceptor is inert on
 * any request that does not carry its opt-in header.
 */
@Configuration
public class PromptCacheConfiguration {

    @Bean
    OpenAiHttpClientBuilderCustomizer promptCacheInterceptorCustomizer() {
        return builder -> builder.interceptor(new PromptCacheInterceptor());
    }
}
