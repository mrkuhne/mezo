package io.mrkuhne.mezo.feature.companion.eval;

import static net.bytebuddy.matcher.ElementMatchers.is;
import static net.bytebuddy.matcher.ElementMatchers.named;
import static net.bytebuddy.matcher.ElementMatchers.none;
import static net.bytebuddy.matcher.ElementMatchers.takesNoArguments;

import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.LocalTime;
import java.util.ArrayList;
import java.util.List;
import net.bytebuddy.agent.ByteBuddyAgent;
import net.bytebuddy.agent.builder.AgentBuilder;
import net.bytebuddy.asm.Advice;
import net.bytebuddy.utility.JavaModule;

/**
 * Pins the eval JVM to one calendar day (mezo-r36n9.534), so a measurement and its re-measurement days later see the
 * same "today". Pinning only the personas would not do: production code reads the system clock directly in hundreds of
 * places, and seeds and generators would disagree.
 *
 * <p>ByteBuddy rewrites {@code java.time.Clock.currentInstant()}, the one source behind {@code Instant.now()} and every
 * {@code java.time} {@code now()} on the system clock, to add the offset held in {@value #OFFSET_PROPERTY}. Without
 * that property the method behaves as before. <b>Not shifted</b>, on purpose or unavoidably:
 * {@code System.currentTimeMillis()} and {@code nanoTime()} (so TLS, timeouts and latency stay true),
 * {@code new Date()} / {@code Calendar}, {@code Clock.systemUTC().millis()} (the JDK reads the machine directly) and
 * the database's {@code now()}.
 */
public final class EvalClock {

    private static final String OFFSET_PROPERTY = "mezo.eval.clock-offset-s";
    private static final String DAY_PROPERTY = "mezo.eval.day";
    private static final String DEFAULT_DAY = "2026-12-02";
    private static final LocalTime PINNED_TIME = LocalTime.of(10, 0);

    private static boolean installed;

    private EvalClock() {
    }

    /** Idempotent; the rewrite lasts as long as the JVM and does nothing until {@link #at} is called. */
    public static synchronized void install() {
        if (installed) {
            return;
        }
        List<Throwable> failures = new ArrayList<>();
        new AgentBuilder.Default()
            .disableClassFormatChanges()
            .with(AgentBuilder.RedefinitionStrategy.RETRANSFORMATION)
            .with(new AgentBuilder.Listener.Adapter() {
                @Override
                public void onError(String typeName, ClassLoader loader, JavaModule module,
                                    boolean loaded, Throwable throwable) {
                    if (Clock.class.getName().equals(typeName)) {
                        failures.add(throwable);
                    }
                }
            })
            // the default ignores every bootstrap class, java.time.Clock included
            .ignore(none())
            .type(is(Clock.class))
            .transform((builder, type, loader, module, domain) ->
                builder.visit(Advice.to(Shift.class).on(named("currentInstant").and(takesNoArguments()))))
            .installOn(ByteBuddyAgent.install());
        if (!failures.isEmpty()) {
            throw new IllegalStateException("Cannot rewrite java.time.Clock", failures.getFirst());
        }
        installed = true;
    }

    /** Now becomes 10:00 Europe/Budapest on {@code day}, and keeps running from there. */
    public static void at(LocalDate day) {
        at(day.atTime(PINNED_TIME));
    }

    /** Now becomes {@code moment} in Europe/Budapest, and keeps running from there. */
    static void at(LocalDateTime moment) {
        install();
        Instant target = moment.atZone(ModelComparePersonas.BUDAPEST).toInstant();
        Instant real = Instant.ofEpochMilli(System.currentTimeMillis());
        System.setProperty(OFFSET_PROPERTY, Long.toString(Duration.between(real, target).toSeconds()));
    }

    public static void reset() {
        System.clearProperty(OFFSET_PROPERTY);
    }

    /** {@code -Dmezo.eval.day=YYYY-MM-DD}; the default leaves a closed week and most of a closed month seeded. */
    public static LocalDate pinnedDay() {
        return LocalDate.parse(System.getProperty(DAY_PROPERTY, DEFAULT_DAY));
    }

    /** Inlined into the JDK's method, so it may only touch bootstrap classes. */
    static final class Shift {

        @Advice.OnMethodExit
        static void exit(@Advice.Return(readOnly = false) Instant now) {
            String offset = System.getProperty(OFFSET_PROPERTY);
            if (offset != null) {
                now = now.plusSeconds(Long.parseLong(offset));
            }
        }
    }
}
