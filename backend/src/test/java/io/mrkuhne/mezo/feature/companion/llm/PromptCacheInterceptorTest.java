package io.mrkuhne.mezo.feature.companion.llm;

import static com.github.tomakehurst.wiremock.client.WireMock.aResponse;
import static com.github.tomakehurst.wiremock.client.WireMock.any;
import static com.github.tomakehurst.wiremock.client.WireMock.anyUrl;
import static org.assertj.core.api.Assertions.assertThat;

import com.github.tomakehurst.wiremock.WireMockServer;
import com.github.tomakehurst.wiremock.core.WireMockConfiguration;
import com.github.tomakehurst.wiremock.verification.LoggedRequest;
import okhttp3.MediaType;
import okhttp3.OkHttpClient;
import okhttp3.Request;
import okhttp3.RequestBody;
import okhttp3.Response;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;

/** mezo-r36n9.453 Task 2: what actually leaves the process once the interceptor has run. */
class PromptCacheInterceptorTest {

    private static final JsonMapper JSON = JsonMapper.builder().build();
    private static final MediaType JSON_TYPE = MediaType.get("application/json");
    private static final String STREAMED = "{\"model\":\"gpt-5.6-terra\",\"stream\":true,"
        + "\"stream_options\":{\"include_usage\":true},"
        + "\"messages\":[{\"role\":\"system\",\"content\":\"S\"},{\"role\":\"user\",\"content\":\"U\"}]}";

    private WireMockServer server;
    private OkHttpClient client;

    @BeforeEach
    void start() {
        server = new WireMockServer(WireMockConfiguration.options().dynamicPort());
        server.start();
        server.stubFor(any(anyUrl()).willReturn(aResponse().withStatus(200).withBody("{}")));
        client = new OkHttpClient.Builder().addInterceptor(new PromptCacheInterceptor()).build();
    }

    @AfterEach
    void stop() {
        server.stop();
    }

    @Test
    void testIntercept_shouldMarkTheChatBody_andDropTheInternalHeader() throws Exception {
        LoggedRequest sent = send("/v1/chat/completions", STREAMED, "1");

        JsonNode body = JSON.readTree(sent.getBodyAsString());
        assertThat(body.at("/messages/0/content/0/prompt_cache_breakpoint/mode").asString()).isEqualTo("explicit");
        assertThat(body.at("/prompt_cache_options/mode").asString()).isEqualTo("implicit");
        assertThat(sent.containsHeader(PromptCacheInterceptor.HEADER)).isFalse();
    }

    @Test
    void testIntercept_shouldKeepStreamingUsage_soStreamedRowsStillCarryCost() throws Exception {
        JsonNode body = JSON.readTree(send("/v1/chat/completions", STREAMED, "1").getBodyAsString());

        assertThat(body.at("/stream_options/include_usage").asBoolean()).isTrue();
        assertThat(body.at("/stream").asBoolean()).isTrue();
    }

    @Test
    void testIntercept_shouldLeaveARequestWithoutTheHeaderByteIdentical() throws Exception {
        assertThat(send("/v1/chat/completions", STREAMED, null).getBodyAsString()).isEqualTo(STREAMED);
    }

    @Test
    void testIntercept_shouldNotTouchOtherEndpoints_butStillDropTheHeader() throws Exception {
        String embed = "{\"input\":\"x\",\"model\":\"text-embedding-3-small\"}";
        LoggedRequest sent = send("/v1/embeddings", embed, "1");

        assertThat(sent.getBodyAsString()).isEqualTo(embed);
        assertThat(sent.containsHeader(PromptCacheInterceptor.HEADER)).isFalse();
    }

    @Test
    void testIntercept_shouldPassAnUnparsableBodyThrough() throws Exception {
        assertThat(send("/v1/chat/completions", "not json", "1").getBodyAsString()).isEqualTo("not json");
    }

    private LoggedRequest send(String path, String json, String header) throws Exception {
        Request.Builder request = new Request.Builder().url(server.baseUrl() + path).post(RequestBody.create(json, JSON_TYPE));
        if (header != null) {
            request.header(PromptCacheInterceptor.HEADER, header);
        }
        try (Response ignored = client.newCall(request.build()).execute()) {
            return server.getAllServeEvents().getFirst().getRequest();
        }
    }
}
