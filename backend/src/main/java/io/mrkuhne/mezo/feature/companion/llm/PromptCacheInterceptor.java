package io.mrkuhne.mezo.feature.companion.llm;

import java.io.IOException;
import lombok.extern.slf4j.Slf4j;
import okhttp3.Interceptor;
import okhttp3.MediaType;
import okhttp3.Request;
import okhttp3.RequestBody;
import okhttp3.Response;
import okio.Buffer;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;
import tools.jackson.databind.node.ObjectNode;

/**
 * Applies {@link PromptCacheMarker} to the JSON of an outgoing {@code POST …/chat/completions}
 * (mezo-r36n9.453). Spring AI 2.0.1 builds every message as plain-string content, so a content-part
 * field cannot be expressed through its options; this OkHttp interceptor is the one place both the
 * blocking and the streaming OpenAI client pass through.
 *
 * <p>The request opts in per call: {@link OpenAiCompanionLlm#optionsFor} sends {@link #HEADER} with the
 * number of leading system messages to mark. The header is internal and always stripped. A request
 * without it, another endpoint, or a body that does not parse goes out unchanged — caching is an
 * optimisation and may never be why a call fails.
 */
@Slf4j
public class PromptCacheInterceptor implements Interceptor {

    public static final String HEADER = "X-Mezo-Prompt-Cache";

    private static final JsonMapper JSON = JsonMapper.builder().build();

    @Override
    public Response intercept(Chain chain) throws IOException {
        Request request = chain.request();
        String marker = request.header(HEADER);
        if (marker == null) {
            return chain.proceed(request);
        }
        Request.Builder out = request.newBuilder().removeHeader(HEADER);
        RequestBody body = request.body();
        if (body != null && request.url().encodedPath().endsWith("/chat/completions")) {
            RequestBody marked = marked(body, marker);
            if (marked != null) {
                out.method(request.method(), marked);
            }
        }
        return chain.proceed(out.build());
    }

    /** Always a fresh body: the original may be one-shot and is consumed by reading it. */
    private static RequestBody marked(RequestBody body, String marker) throws IOException {
        Buffer buffer = new Buffer();
        body.writeTo(buffer);
        String json = buffer.readUtf8();
        MediaType type = body.contentType();
        try {
            JsonNode tree = JSON.readTree(json);
            if (!(tree instanceof ObjectNode object)) {
                return RequestBody.create(json, type);
            }
            PromptCacheMarker.mark(object, Integer.parseInt(marker.trim()));
            return RequestBody.create(JSON.writeValueAsString(object), type);
        } catch (RuntimeException e) {
            log.debug("prompt cache marker skipped: {}", e.getMessage());
            return RequestBody.create(json, type);
        }
    }
}
