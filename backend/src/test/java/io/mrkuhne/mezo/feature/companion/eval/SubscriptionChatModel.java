package io.mrkuhne.mezo.feature.companion.eval;

import java.io.IOException;
import java.io.UncheckedIOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;
import java.util.concurrent.TimeUnit;
import java.util.stream.Collectors;
import org.springframework.ai.anthropic.AnthropicChatOptions;
import org.springframework.ai.chat.messages.AssistantMessage;
import org.springframework.ai.chat.messages.Message;
import org.springframework.ai.chat.messages.MessageType;
import org.springframework.ai.chat.messages.UserMessage;
import org.springframework.ai.chat.metadata.ChatGenerationMetadata;
import org.springframework.ai.chat.metadata.ChatResponseMetadata;
import org.springframework.ai.chat.metadata.DefaultUsage;
import org.springframework.ai.chat.model.ChatModel;
import org.springframework.ai.chat.model.ChatResponse;
import org.springframework.ai.chat.model.Generation;
import org.springframework.ai.chat.prompt.ChatOptions;
import org.springframework.ai.chat.prompt.Prompt;
import org.springframework.beans.factory.config.BeanPostProcessor;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;
import reactor.core.publisher.Flux;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;

/**
 * Answers the app's plain Claude calls through the local {@code claude} CLI, on the owner's subscription instead of API
 * credit (mezo-r36n9.573; the judge works the same way). For comparing versions while tuning: the prompts are built by the
 * real code, the model and effort are the ones the router chose. Compare such a round only with another such round,
 * the CLI adds its own short preamble. A call with tools, images or a history is not something the CLI can repeat, so
 * it goes to the real, paid model and the ledger books it.
 *
 * <p>The token count is a token one: the price row makes it a hundred-thousandth of a cent, and a missing count would
 * be booked as an unknown price.
 */
final class SubscriptionChatModel implements ChatModel {

    static final String PROPERTY = "mezo.eval.via";
    private static final long TIMEOUT_MINUTES = 5;

    private final ChatModel paid;
    private final ObjectMapper json = new ObjectMapper();

    SubscriptionChatModel(ChatModel paid) {
        this.paid = paid;
    }

    @Override
    public ChatResponse call(Prompt prompt) {
        if (!(prompt.getOptions() instanceof AnthropicChatOptions options) || !plain(prompt, options)) {
            return paid.call(prompt);
        }
        String system = prompt.getInstructions().stream().filter(m -> m.getMessageType() == MessageType.SYSTEM)
            .map(Message::getText).collect(Collectors.joining("\n\n"));
        String user = prompt.getInstructions().stream().filter(m -> m.getMessageType() == MessageType.USER)
            .map(Message::getText).collect(Collectors.joining("\n\n"));
        String effort = options.getOutputConfig() == null ? null
            : options.getOutputConfig().effort().map(Object::toString).orElse(null);
        JsonNode answer = ask(command(options.getModel(), effort, system), user);
        if (answer.path("is_error").asBoolean(false)) {
            throw new IllegalStateException("claude CLI: " + answer.path("result").asString(""));
        }
        Generation generation = new Generation(new AssistantMessage(answer.path("result").asString("")),
            ChatGenerationMetadata.builder().finishReason(answer.path("stop_reason").asString("end_turn")).build());
        return new ChatResponse(List.of(generation), ChatResponseMetadata.builder()
            .model(options.getModel()).usage(new DefaultUsage(1, 0, 1)).build());
    }

    /** One system part and one user text: the only shape {@code claude -p} repeats exactly. */
    static boolean plain(Prompt prompt, AnthropicChatOptions options) {
        List<Message> talk = prompt.getInstructions().stream()
            .filter(m -> m.getMessageType() != MessageType.SYSTEM).toList();
        return (options.getToolCallbacks() == null || options.getToolCallbacks().isEmpty()) && talk.size() == 1
            && talk.getFirst() instanceof UserMessage only && only.getMedia().isEmpty();
    }

    static List<String> command(String model, String effort, String system) {
        List<String> command = new java.util.ArrayList<>(List.of("claude", "-p", "--model", model));
        if (effort != null) {
            command.addAll(List.of("--effort", effort));
        }
        command.addAll(List.of("--system-prompt", system, "--output-format", "json", "--tools", "",
            "--setting-sources", "", "--strict-mcp-config", "--no-session-persistence"));
        return command;
    }

    private JsonNode ask(List<String> command, String user) {
        Path out = null;
        try {
            // an empty folder: the CLI must not read this repo's instructions
            Path dir = Files.createTempDirectory("mezo-eval-cli");
            out = Files.createTempFile("mezo-eval-cli", ".json");
            ProcessBuilder builder = new ProcessBuilder(command).directory(dir.toFile())
                .redirectOutput(out.toFile()).redirectError(ProcessBuilder.Redirect.DISCARD);
            // with a key in its environment the CLI would bill the API
            builder.environment().keySet().removeAll(List.of("ANTHROPIC_API_KEY", "ANTHROPIC_AUTH_TOKEN"));
            Process process = builder.start();
            try (var stdin = process.getOutputStream()) {
                stdin.write(user.getBytes(StandardCharsets.UTF_8));
            }
            if (!process.waitFor(TIMEOUT_MINUTES, TimeUnit.MINUTES)) {
                process.destroy();
                throw new IllegalStateException("claude CLI gave no answer in " + TIMEOUT_MINUTES + " minutes");
            }
            return json.readTree(Files.readString(out));
        } catch (IOException e) {
            throw new UncheckedIOException(e);
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            throw new IllegalStateException("interrupted while waiting for the claude CLI", e);
        } finally {
            if (out != null) {
                out.toFile().delete();
            }
        }
    }

    @Override
    public Flux<ChatResponse> stream(Prompt prompt) {
        return paid.stream(prompt);
    }

    @Override
    public ChatOptions getOptions() {
        return paid.getOptions();
    }

    @Override
    @SuppressWarnings("deprecation")
    public ChatOptions getDefaultOptions() {
        return paid.getDefaultOptions();
    }

    /** Active only with {@code -Dmezo.eval.via=subscription}. */
    @TestConfiguration
    static class Wiring {

        @Bean
        static BeanPostProcessor subscriptionChatModel() {
            return new BeanPostProcessor() {
                @Override
                public Object postProcessAfterInitialization(Object bean, String beanName) {
                    return "subscription".equals(System.getProperty(PROPERTY)) && "anthropicChatModel".equals(beanName)
                        ? new SubscriptionChatModel((ChatModel) bean) : bean;
                }
            };
        }
    }
}
