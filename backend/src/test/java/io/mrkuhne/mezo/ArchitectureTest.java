package io.mrkuhne.mezo;

import static com.tngtech.archunit.lang.syntax.ArchRuleDefinition.classes;
import static com.tngtech.archunit.lang.syntax.ArchRuleDefinition.noClasses;
import static com.tngtech.archunit.library.GeneralCodingRules.NO_CLASSES_SHOULD_USE_FIELD_INJECTION;

import com.tngtech.archunit.base.DescribedPredicate;
import com.tngtech.archunit.core.domain.JavaClass;
import com.tngtech.archunit.core.domain.JavaConstructorCall;
import com.tngtech.archunit.core.domain.JavaParameterizedType;
import com.tngtech.archunit.core.importer.ImportOption;
import com.tngtech.archunit.core.importer.Location;
import com.tngtech.archunit.junit.AnalyzeClasses;
import com.tngtech.archunit.junit.ArchTest;
import com.tngtech.archunit.lang.ArchCondition;
import com.tngtech.archunit.lang.ArchRule;
import com.tngtech.archunit.lang.ConditionEvents;
import com.tngtech.archunit.lang.SimpleConditionEvent;
import com.tngtech.archunit.library.dependencies.SlicesRuleDefinition;
import com.tngtech.archunit.library.freeze.FreezingArchRule;
import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import jakarta.persistence.Table;
import java.util.Arrays;
import java.util.Set;
import java.util.stream.Collectors;

/**
 * Machine-enforced house rules (mezo-ah18.7 / ADR 0007) — the executable half of
 * docs/references/{java_package_structure,spring_patterns,error_handling,
 * configuration_conventions,api_contract_conventions}.md. Runs inside the normal
 * {@code ./mvnw test} (Surefire {@code *Test} include), no Spring context needed.
 *
 * <p>Generated OpenAPI sources ({@code io.mrkuhne.mezo.api..}) are excluded from the import —
 * we do not lint generated code. Startup catalog loaders keep their fail-fast
 * {@code IllegalStateException} by design (documented exception in error_handling.md).
 */
@AnalyzeClasses(
    packages = "io.mrkuhne.mezo",
    importOptions = {ImportOption.DoNotIncludeTests.class, ArchitectureTest.ExcludeGeneratedApi.class})
class ArchitectureTest {

    /** Generated contract sources are not ours to lint. */
    static class ExcludeGeneratedApi implements ImportOption {
        @Override
        public boolean includes(Location location) {
            return !location.contains("/io/mrkuhne/mezo/api/");
        }
    }

    // ── java_package_structure.md — placement by stereotype ─────────────────────

    @ArchTest
    static final ArchRule controllers_live_in_controller_packages =
        classes().that().areAnnotatedWith("org.springframework.web.bind.annotation.RestController")
            .should().resideInAPackage("..controller..");

    @ArchTest
    static final ArchRule services_live_in_service_packages =
        classes().that().areAnnotatedWith("org.springframework.stereotype.Service")
            .should().resideInAPackage("..service..");

    @ArchTest
    static final ArchRule entities_live_in_entity_packages =
        classes().that().areAnnotatedWith("jakarta.persistence.Entity")
            .should().resideInAPackage("..entity..");

    @ArchTest
    static final ArchRule repositories_live_in_repository_packages =
        classes().that().areAssignableTo("org.springframework.data.repository.Repository")
            .and().resideOutsideOfPackage("..techcore..")
            .should().resideInAPackage("..repository..");

    /**
     * The seam mezo-ah18.12 restored: feature packages must stay cycle-free. FROZEN: two
     * pre-existing cycles (biometrics↔goal — mezo-ah18.15, meal↔recipe — mezo-ah18.16) are
     * recorded in {@code src/test/resources/archunit-store} and tolerated; any NEW cycle (or
     * widening of a frozen one) fails. Resolving a frozen cycle shrinks the store — commit it.
     */
    @ArchTest
    static final ArchRule feature_slices_are_cycle_free =
        FreezingArchRule.freeze(
            SlicesRuleDefinition.slices().matching("io.mrkuhne.mezo.feature.(*)..").should().beFreeOfCycles());

    // ── spring_patterns.md — DI + transactions ───────────────────────────────────

    @ArchTest
    static final ArchRule no_field_injection = NO_CLASSES_SHOULD_USE_FIELD_INJECTION;

    @ArchTest
    static final ArchRule no_class_level_transactional =
        noClasses().should().beAnnotatedWith("org.springframework.transaction.annotation.Transactional")
            .orShould().beAnnotatedWith("jakarta.transaction.Transactional")
            .because("spring_patterns.md: @Transactional is method-level ONLY, never class-level");

    // ── configuration_conventions.md — no Spring @Value anywhere ────────────────

    @ArchTest
    static final ArchRule no_spring_value_annotation =
        noClasses().should(new ArchCondition<>("declare a member annotated with Spring @Value") {
            @Override
            public void check(JavaClass clazz, ConditionEvents events) {
                clazz.getMembers().stream()
                    .filter(m -> m.isAnnotatedWith("org.springframework.beans.factory.annotation.Value"))
                    .forEach(m -> events.add(SimpleConditionEvent.violated(
                        clazz, clazz.getName() + "." + m.getName()
                            + " uses Spring @Value — use a @Validated *Properties record instead")));
            }
        }).because("configuration_conventions.md bans @Value(\"${...}\") in favour of *Properties records");

    // ── companion spec §6 — IDENT-2 internal-sphere-only tool registry ──────────

    /** IDENT-2 (spec §6): the tool registry NEVER contains an outward-acting tool — structural, not prompt-level. */
    @ArchTest
    static final ArchRule companion_tools_are_internal_sphere_only =
        noClasses().that().resideInAPackage("..feature.companion.tools..")
            .should().dependOnClassesThat().resideInAnyPackage(
                "org.springframework.web.client..",
                "org.springframework.web.reactive.function.client..",
                "java.net.http..",
                "jakarta.mail..",
                "org.apache.hc..",
                "okhttp3..")
            .because("IDENT-2: companion tools are internal-sphere reads only (no HTTP/mail/outward action)");

    // ── Atlas 5.2a (mezo-r36n9.485.17) — one read path ──────────────────────────

    /**
     * The one class that still keeps the legacy {@code memory_embedding} table: its writer (the write side until
     * Atlas 5.2c; since 5.2b the note catch-up asks the writer instead of the table). The entity's {@code KIND_*} constants are inlined by the compiler, so
     * reading one is no dependency. Nothing that answers a question is here — a new entry needs a reason of the same kind. Raw SQL on the table is
     * held by {@code LegacyMemoryTableSqlGuardTest}.
     */
    private static final Set<String> LEGACY_MEMORY_TABLE_KEEPERS = Set.of(
        "io.mrkuhne.mezo.feature.companion.embedding.MemoryEmbeddingWriter");

    /** No recall, prompt assembler or tool reads the legacy table: one store answers, {@code memory_item}. */
    @ArchTest
    static final ArchRule legacy_memory_table_is_not_read_for_recall =
        noClasses().that(new DescribedPredicate<>("are not keepers of the legacy memory table") {
                @Override
                public boolean test(JavaClass clazz) {
                    String outer = clazz.getName().replaceAll("\\$.*", "");
                    return !LEGACY_MEMORY_TABLE_KEEPERS.contains(outer)
                        && !outer.equals("io.mrkuhne.mezo.feature.companion.repository.MemoryEmbeddingRepository")
                        && !outer.equals("io.mrkuhne.mezo.feature.companion.entity.MemoryEmbeddingEntity");
                }
            })
            .should().dependOnClassesThat().haveFullyQualifiedName(
                "io.mrkuhne.mezo.feature.companion.repository.MemoryEmbeddingRepository")
            .orShould().dependOnClassesThat().haveFullyQualifiedName(
                "io.mrkuhne.mezo.feature.companion.entity.MemoryEmbeddingEntity")
            .because("Atlas 5.2a: memory_embedding is written until 5.2c drops it, and read by nothing that answers");

    // ── mezo-r36n9.585 — one source of the owner's life ────────────────────────

    private static final Set<String> FACT_TABLES = Arrays.stream(FactType.values())
        .flatMap(t -> t.tables().stream()).collect(Collectors.toUnmodifiableSet());

    private static final Set<String> AI_AREAS = Set.of("companion", "proactive", "character", "boop", "capacity");

    /**
     * Guard G6: what the owner logs reaches an AI feature through {@code LifeContext} or a {@code FactReader}, never
     * through another domain's repository, because a hand-picked selection is what goes old when a new kind of data
     * arrives. FROZEN: today's bypasses are in {@code src/test/resources/archunit-store}; the list may only shrink
     * (Tasks 14–21 of the plan), a new one fails. Fix: read {@code LifeContext} with the feature's {@code AiFeature}
     * profile, or the {@code FactReader} of the kind.
     */
    @ArchTest
    static final ArchRule ai_features_read_facts_from_the_common_source =
        FreezingArchRule.freeze(
            classes().that(new DescribedPredicate<>("call a model or belong to an AI area") {
                    @Override
                    public boolean test(JavaClass clazz) {
                        return AI_AREAS.contains(featureOf(clazz)) || clazz.getDirectDependenciesFromSelf().stream()
                            .anyMatch(d -> d.getTargetClass().getName().equals(
                                "io.mrkuhne.mezo.feature.llmlog.context.LlmCallContext"));
                    }
                })
                .should(new ArchCondition<>("not read another feature's facts from its repository") {
                    @Override
                    public void check(JavaClass clazz, ConditionEvents events) {
                        clazz.getDirectDependenciesFromSelf().stream().map(d -> d.getTargetClass())
                            .filter(target -> !featureOf(target).equals(featureOf(clazz)) && keepsFacts(target))
                            .map(JavaClass::getSimpleName).distinct().sorted()
                            .forEach(repository -> events.add(SimpleConditionEvent.violated(clazz,
                                clazz.getName().replaceAll("\\$.*", "") + " reads " + repository)));
                    }
                })
                .because("everything the owner logs reaches the AI features through one source (mezo-r36n9.585)"));

    /**
     * A finding is never evidence (spec §5.3): what counts, compares or learns reads facts only, otherwise two AI
     * features could confirm each other. The shelf is told to a text that is being written, by the two places that put
     * a prompt together.
     */
    @ArchTest
    static final ArchRule findings_are_told_and_never_counted =
        classes().that().haveNameMatching(".*\\.lifelog\\.(service\\.FindingShelf|port\\.FindingReader|fact\\.LifeFinding)")
            .should().onlyHaveDependentClassesThat(new DescribedPredicate<>("keep, read or tell findings") {
                @Override
                public boolean test(JavaClass clazz) {
                    return Set.of("lifelog").contains(featureOf(clazz))
                        || clazz.getSimpleName().endsWith("FindingReader")
                        || Set.of("PatternFindings", "ContextSnapshotAssembler", "BoopBriefService", "FeedMessagePrompts")
                            .contains(clazz.getSimpleName());
                }
            })
            .because("two AI features must not confirm each other (mezo-r36n9.585)");

    /** "train" for anything under {@code feature.train}; empty outside the features. */
    private static String featureOf(JavaClass clazz) {
        String prefix = "io.mrkuhne.mezo.feature.";
        return clazz.getName().startsWith(prefix) ? clazz.getName().substring(prefix.length()).replaceAll("\\..*", "") : "";
    }

    /** Whether it is the Spring Data repository of a table that holds facts. */
    private static boolean keepsFacts(JavaClass clazz) {
        return clazz.isInterface() && clazz.getPackageName().endsWith(".repository")
            && clazz.getInterfaces().stream().filter(JavaParameterizedType.class::isInstance)
                .map(i -> ((JavaParameterizedType) i).getActualTypeArguments().getFirst().toErasure())
                .anyMatch(entity -> entity.tryGetAnnotationOfType(Table.class)
                    .map(table -> FACT_TABLES.contains(table.name())).orElse(false));
    }

    // ── api_contract_conventions.md — contract-first controllers ────────────────

    /**
     * The ONE documented exception (V0.4 SSE precedent, _platform-api-backend.md §9): the
     * stream operation IS in the contract (tag CompanionStream), but the generated interface
     * cannot express Flux&lt;ServerSentEvent&gt;, so the controller is hand-written.
     */
    private static final Set<String> HAND_WRITTEN_CONTROLLER_ALLOWLIST = Set.of(
        "io.mrkuhne.mezo.feature.companion.controller.CompanionStreamController");

    @ArchTest
    static final ArchRule controllers_implement_generated_api =
        classes().that().areAnnotatedWith("org.springframework.web.bind.annotation.RestController")
            .should(new ArchCondition<>("implement a generated io.mrkuhne.mezo.api.controller.*Api interface") {
                @Override
                public void check(JavaClass clazz, ConditionEvents events) {
                    if (HAND_WRITTEN_CONTROLLER_ALLOWLIST.contains(clazz.getName())) {
                        return;
                    }
                    boolean ok = clazz.getAllRawInterfaces().stream()
                        .anyMatch(i -> i.getPackageName().equals("io.mrkuhne.mezo.api.controller"));
                    if (!ok) {
                        events.add(SimpleConditionEvent.violated(clazz,
                            clazz.getName() + " does not implement a generated <Tag>Api interface"));
                    }
                }
            }).because("api_contract_conventions.md: endpoints are contract-first");

    // ── error_handling.md — no raw generic exceptions on app paths ───────────────

    /**
     * Documented exceptions: startup fail-fast catalog loaders, plus the profile-gated LLM
     * test fake whose failure sentinels deliberately simulate an ARBITRARY provider exception
     * (a SystemRuntimeErrorException there would fake app-level error semantics the real
     * Gemini adapter never has).
     */
    private static final Set<String> RAW_EXCEPTION_ALLOWLIST = Set.of(
        "io.mrkuhne.mezo.feature.pantry.PantryCatalogLoader",
        "io.mrkuhne.mezo.feature.train.ExerciseCatalogLoader",
        "io.mrkuhne.mezo.feature.habit.HabitCatalog",
        "io.mrkuhne.mezo.feature.companion.llm.FakeCompanionLlm");

    private static final Set<String> RAW_EXCEPTION_TYPES = Set.of(
        "java.lang.RuntimeException", "java.lang.IllegalStateException", "java.lang.IllegalArgumentException");

    @ArchTest
    static final ArchRule no_raw_generic_exceptions_outside_techcore =
        noClasses().that().resideOutsideOfPackage("io.mrkuhne.mezo.techcore..")
            .and(new DescribedPredicate<>("are not startup catalog loaders") {
                @Override
                public boolean test(JavaClass clazz) {
                    return !RAW_EXCEPTION_ALLOWLIST.contains(clazz.getName());
                }
            })
            .should(new ArchCondition<>("construct raw RuntimeException/IllegalStateException/IllegalArgumentException") {
                @Override
                public void check(JavaClass clazz, ConditionEvents events) {
                    for (JavaConstructorCall call : clazz.getConstructorCallsFromSelf()) {
                        if (RAW_EXCEPTION_TYPES.contains(call.getTargetOwner().getName())) {
                            events.add(SimpleConditionEvent.satisfied(clazz,
                                call.getDescription() + " — use SystemRuntimeErrorException + SystemMessage"));
                        }
                    }
                }
            }).because("error_handling.md: all app-path errors go through SystemRuntimeErrorException");
}
