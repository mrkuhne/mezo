package io.mrkuhne.mezo.feature.atlas.safety.config;

import io.mrkuhne.mezo.feature.atlas.safety.service.HealthSafetyGuard;
import io.mrkuhne.mezo.feature.atlas.safety.service.SafetyFinding;
import io.mrkuhne.mezo.feature.atlas.safety.service.SafetyVerdict;
import io.mrkuhne.mezo.feature.chataction.service.ChatActionHandler;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.aop.framework.Advised;
import org.springframework.aop.framework.ProxyFactory;
import org.springframework.beans.BeansException;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.beans.factory.config.BeanPostProcessor;

/**
 * Puts the health guard in front of EVERY card handler without editing one: each {@link ChatActionHandler} bean is
 * replaced by a class-based proxy (handlers are also injected by their concrete class, so an interface wrapper would not
 * do) whose {@code prepare} runs the guard on the prepared payload. The registry therefore sees every handler exactly once,
 * and {@code type()}, {@code execute}, {@code undo} and the rest are the handler's own.
 *
 * <p>A blocked entry throws a {@code 422} with the rule's message code (the card is not made, or an open one expires with
 * that reason). An unusual one passes with {@code confirmationRequired=true} and {@code safetyReasons} added to the payload.
 */
public class GuardedHandlerPostProcessor implements BeanPostProcessor {

    public static final String CONFIRMATION_REQUIRED = "confirmationRequired";
    public static final String SAFETY_REASONS = "safetyReasons";

    private final ObjectProvider<HealthSafetyGuard> guard;

    public GuardedHandlerPostProcessor(ObjectProvider<HealthSafetyGuard> guard) {
        this.guard = guard;
    }

    @Override
    public Object postProcessAfterInitialization(Object bean, String beanName) throws BeansException {
        if (!(bean instanceof ChatActionHandler)) {
            return bean;
        }
        ProxyFactory factory = new ProxyFactory(bean);
        factory.setProxyTargetClass(true);
        factory.setExposeProxy(false);
        factory.addAdvice((org.aopalliance.intercept.MethodInterceptor) invocation -> {
            Object result = invocation.proceed();
            if (!"prepare".equals(invocation.getMethod().getName()) || invocation.getArguments().length != 2
                || !(result instanceof Map<?, ?>)) {
                return result;
            }
            @SuppressWarnings("unchecked")
            Map<String, Object> prepared = (Map<String, Object>) result;
            return guarded(invocation.getThis() instanceof ChatActionHandler h ? h.type() : "", (UUID) invocation.getArguments()[0],
                prepared);
        });
        return factory.getProxy(bean.getClass().getClassLoader());
    }

    private Map<String, Object> guarded(String type, UUID owner, Map<String, Object> prepared) {
        HealthSafetyGuard g = guard.getIfAvailable();
        if (g == null) {
            return prepared;
        }
        SafetyVerdict verdict = g.check(owner, type, prepared);
        if (!verdict.confirmationRequired()) {
            return prepared;
        }
        Map<String, Object> out = new LinkedHashMap<>(prepared);
        out.put(CONFIRMATION_REQUIRED, Boolean.TRUE);
        out.put(SAFETY_REASONS, reasons(verdict));
        return out;
    }

    private static List<Map<String, Object>> reasons(SafetyVerdict verdict) {
        List<Map<String, Object>> out = new ArrayList<>();
        for (SafetyFinding f : verdict.findings()) {
            Map<String, Object> m = new LinkedHashMap<>();
            m.put("code", f.code());
            if (f.field() != null) {
                m.put("field", f.field());
            }
            m.put("args", f.args());
            out.add(m);
        }
        return out;
    }
}
