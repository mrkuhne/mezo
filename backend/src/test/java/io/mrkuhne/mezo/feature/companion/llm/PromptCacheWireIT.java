package io.mrkuhne.mezo.feature.companion.llm;

import static com.github.tomakehurst.wiremock.client.WireMock.aResponse;
import static com.github.tomakehurst.wiremock.client.WireMock.any;
import static com.github.tomakehurst.wiremock.client.WireMock.anyUrl;
import static org.assertj.core.api.Assertions.assertThat;

import com.github.tomakehurst.wiremock.WireMockServer;
import com.github.tomakehurst.wiremock.core.WireMockConfiguration;
import com.github.tomakehurst.wiremock.verification.LoggedRequest;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContext;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContextHolder;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.context.TestPropertySource;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;

/**
 * mezo-r36n9.453 Task 2, end to end through the real Spring AI OpenAI client: the per-call header must
 * reach OkHttp, the customizer must have installed the interceptor, and what leaves the process must
 * carry the breakpoint and not the internal header.
 */
@TestPropertySource(properties = {
    "mezo.feature.companion.enabled=true",
    "mezo.companion.llm.provider=openai"
})
class PromptCacheWireIT extends AbstractIntegrationTest {

    private static final WireMockServer OPENAI = new WireMockServer(WireMockConfiguration.options().dynamicPort());
    private static final String COMPLETION = "{\"id\":\"c\",\"object\":\"chat.completion\",\"created\":1,"
        + "\"model\":\"gpt-5.6-terra\",\"choices\":[{\"index\":0,\"message\":{\"role\":\"assistant\",\"content\":\"ok\"},"
        + "\"finish_reason\":\"stop\"}],\"usage\":{\"prompt_tokens\":1,\"completion_tokens\":1,\"total_tokens\":2}}";

    static {
        OPENAI.start();
    }

    @DynamicPropertySource
    static void openAiAtWireMock(DynamicPropertyRegistry registry) {
        registry.add("spring.ai.openai.base-url", () -> OPENAI.baseUrl() + "/v1");
    }

    @AfterAll
    static void stopServer() {
        OPENAI.stop();
    }

    @Autowired private OpenAiCompanionLlm openAiCompanionLlm;
    @Autowired private LlmCallContextHolder llmCallContextHolder;

    @BeforeEach
    void stub() {
        OPENAI.resetAll();
        OPENAI.stubFor(any(anyUrl()).willReturn(aResponse().withStatus(200)
            .withHeader("Content-Type", "application/json").withBody(COMPLETION)));
    }

    @Test
    void testSmartCall_shouldLeaveTheProcessWithTheBreakpoint_andWithoutTheInternalHeader() {
        llmCallContextHolder.runWith(new LlmCallContext("companion_hypothesis", "propose", null, null),
            () -> openAiCompanionLlm.completeSmart("STABLE PROMPT", "weekly context"));

        LoggedRequest sent = OPENAI.getAllServeEvents().getFirst().getRequest();
        JsonNode body = JsonMapper.builder().build().readTree(sent.getBodyAsString());
        assertThat(sent.getUrl()).endsWith("/chat/completions");
        assertThat(body.at("/messages/0/role").asString()).isEqualTo("system");
        assertThat(body.at("/messages/0/content/0/text").asString()).contains("STABLE PROMPT");
        assertThat(body.at("/messages/0/content/0/prompt_cache_breakpoint/mode").asString()).isEqualTo("explicit");
        assertThat(body.at("/prompt_cache_options/mode").asString()).isEqualTo("implicit");
        assertThat(sent.containsHeader(PromptCacheInterceptor.HEADER)).isFalse();
    }
}
