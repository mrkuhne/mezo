package io.mrkuhne.mezo.support;

import io.mrkuhne.mezo.feature.companion.CompanionLlm;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContext;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContextHolder;
import java.lang.reflect.InvocationTargetException;
import java.lang.reflect.Method;
import java.lang.reflect.Proxy;
import java.util.Arrays;
import java.util.List;
import java.util.concurrent.CopyOnWriteArrayList;
import java.util.stream.Collectors;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.beans.factory.config.BeanPostProcessor;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;

/**
 * Stands in front of the model and writes down what every call was given, whatever method it came through (text, smart
 * model, picture, sound, streamed), also a method added later: {@code @Import(RecordingCompanionLlm.class)}
 * (mezo-r36n9.585, G5). The answer still comes from the bean behind it.
 */
@TestConfiguration
public class RecordingCompanionLlm {

    /** @param prompt every text the call carried: instructions, the earlier messages, the question */
    public record Call(String method, LlmCallContext label, String prompt) {}

    private final List<Call> calls = new CopyOnWriteArrayList<>();

    public List<Call> calls() {
        return List.copyOf(calls);
    }

    public void forget() {
        calls.clear();
    }

    @Bean
    static BeanPostProcessor recordingCompanionLlmInstaller(ObjectProvider<RecordingCompanionLlm> recorder,
                                                            ObjectProvider<LlmCallContextHolder> holder) {
        return new BeanPostProcessor() {
            @Override
            public Object postProcessAfterInitialization(Object bean, String name) {
                return bean instanceof CompanionLlm llm ? recorder.getObject().inFrontOf(llm, holder.getObject()) : bean;
            }
        };
    }

    public CompanionLlm inFrontOf(CompanionLlm llm, LlmCallContextHolder holder) {
        return (CompanionLlm) Proxy.newProxyInstance(CompanionLlm.class.getClassLoader(),
            new Class<?>[] {CompanionLlm.class}, (proxy, method, args) -> {
                if (method.getDeclaringClass() == CompanionLlm.class) {
                    calls.add(new Call(method.getName(), holder.get(), prompt(args)));
                }
                return invoke(llm, method, args);
            });
    }

    private static Object invoke(CompanionLlm llm, Method method, Object[] args) throws Throwable {
        try {
            return method.invoke(llm, args);
        } catch (InvocationTargetException e) {
            throw e.getCause();
        }
    }

    private static String prompt(Object[] args) {
        return Arrays.stream(args == null ? new Object[0] : args)
            .flatMap(a -> a instanceof List<?> list ? list.stream() : java.util.stream.Stream.of(a))
            .map(a -> a instanceof CompanionLlm.Turn turn ? turn.content() : a)
            .filter(String.class::isInstance).map(String.class::cast).collect(Collectors.joining("\n"));
    }
}
