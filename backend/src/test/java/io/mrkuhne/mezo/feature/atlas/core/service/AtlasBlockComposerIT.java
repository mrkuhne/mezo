package io.mrkuhne.mezo.feature.atlas.core.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.AtlasBlock;
import io.mrkuhne.mezo.api.dto.AtlasEvidenceRef;
import io.mrkuhne.mezo.api.dto.AtlasResponse;
import io.mrkuhne.mezo.api.dto.AtlasUncertainty;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasBlockPayloads;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasBlockRequest;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasBlockResolver;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasBlockResult;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasComposition;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasResolveContext;
import io.mrkuhne.mezo.feature.atlas.core.evidence.EvidenceRefs;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.populator.UserPopulator;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;

/** The composer and the validator over a test-only resolver and a test-only payload class. */
class AtlasBlockComposerIT extends AbstractIntegrationTest {

    static final UUID KNOWN_PATTERN = UUID.fromString("11111111-1111-4111-8111-111111111111");

    record TestPayload(@NotBlank String label, @Min(0) Integer value) {
    }

    @TestConfiguration
    static class Beans {
        @Bean
        AtlasBlockPayloads atlasTestPayloads() {
            return () -> Map.of("test_metric", TestPayload.class);
        }

        @Bean
        AtlasBlockResolver atlasTestResolver() {
            return new AtlasBlockResolver() {
                @Override
                public Set<String> kinds() {
                    return Set.of("ok", "bad_payload", "bad_constraint", "markup", "throws", "refusing", "with_evidence",
                        "unknown_type", "fixed_id", "language");
                }

                @Override
                public AtlasBlockResult resolve(UUID owner, AtlasBlockRequest request, AtlasResolveContext context) {
                    return switch (request.kind()) {
                        case "ok" -> AtlasBlockResult.of(block("", "test_metric", "Alvás: 7,4 óra", payload("Alvás", 7)), List.of(), "alvás 7,4 óra");
                        case "bad_payload" -> AtlasBlockResult.of(block("", "test_metric", "x", Map.of("label", "x", "bogus", 1)), List.of(), "d");
                        case "bad_constraint" -> AtlasBlockResult.of(block("", "test_metric", "x", payload("", -1)), List.of(), "d");
                        case "markup" -> AtlasBlockResult.of(block("", "test_metric", "<script>alert(1)</script>", payload("x", 1)), List.of(), "d");
                        case "throws" -> throw new UnsupportedOperationException("boom with personal text");
                        case "refusing" -> AtlasBlockResult.refused("nincs adat erre a napra");
                        case "unknown_type" -> AtlasBlockResult.of(block("", "no_such_type", "x", Map.of()), List.of(), "d");
                        case "fixed_id" -> AtlasBlockResult.of(block("same", "test_metric", "x", payload("x", 1)), List.of(), "d");
                        case "language" -> AtlasBlockResult.of(
                            block("", "test_metric", context.language() + " " + context.today(), payload("x", 1)), List.of(), "d");
                        default -> evidenceBlock();
                    };
                }

                private AtlasBlockResult evidenceBlock() {
                    AtlasBlock block = block("", "test_metric", "mintázat", payload("x", 1));
                    AtlasEvidenceRef known = EvidenceRefs.pattern(KNOWN_PATTERN, "Ismert mintázat");
                    block.setEvidenceRefs(new ArrayList<>(List.of(known.getId(), "pattern:" + UUID.randomUUID())));
                    block.setUncertainty(AtlasUncertainty.builder().level("high").reasons(List.of("low_coverage")).build());
                    return AtlasBlockResult.of(block, List.of(known), "mintázat");
                }
            };
        }
    }

    static Map<String, Object> payload(String label, int value) {
        Map<String, Object> m = new HashMap<>();
        m.put("label", label);
        m.put("value", value);
        return m;
    }

    static AtlasBlock block(String id, String type, String fallback, Map<String, Object> payload) {
        return AtlasBlock.builder().id(id).type(type).fallbackText(fallback).payload(new HashMap<>(payload))
            .evidenceRefs(new ArrayList<>()).build();
    }

    @Autowired private AtlasBlockComposer composer;
    @Autowired private AtlasBlockValidator validator;
    @Autowired private UserPopulator users;

    private static AtlasBlockRequest req(String kind) {
        return new AtlasBlockRequest(kind, Map.of());
    }

    @Test
    void testCompose_shouldKeepAValidBlock_andAssignAnIdWhenTheResolverLeftItEmpty() {
        UUID owner = users.createUser().getId();

        AtlasComposition result = composer.compose(owner, List.of(req("ok"), req("ok")));

        AtlasResponse response = result.response();
        assertThat(response.getBlocks()).extracting(AtlasBlock::getId).containsExactly("b1", "b2");
        assertThat(response.getSchemaVersion()).isEqualTo(1);
        assertThat(response.getResponseId()).isNotNull();
        assertThat(response.getGeneratedAt()).isNotNull();
        assertThat(result.digests()).containsExactly("alvás 7,4 óra", "alvás 7,4 óra");
        assertThat(result.refusals()).isEmpty();
    }

    @Test
    void testCompose_shouldMakeADuplicateResolverIdUnique() {
        AtlasComposition result = composer.compose(users.createUser().getId(), List.of(req("fixed_id"), req("fixed_id")));
        assertThat(result.response().getBlocks()).extracting(AtlasBlock::getId).containsExactly("same", "b2");
    }

    @Test
    void testCompose_shouldDropAnInvalidPayloadWithARefusal_whenAPropertyIsUnknown() {
        AtlasComposition result = composer.compose(users.createUser().getId(), List.of(req("bad_payload"), req("ok")));

        assertThat(result.response().getBlocks()).hasSize(1);
        assertThat(result.refusals()).singleElement().satisfies(r -> assertThat(r).startsWith("block_invalid:bad_payload:payload_invalid"));
    }

    @Test
    void testCompose_shouldDropABlock_whenBeanValidationFails() {
        AtlasComposition result = composer.compose(users.createUser().getId(), List.of(req("bad_constraint")));

        assertThat(result.response().getBlocks()).isEmpty();
        assertThat(result.refusals()).singleElement().satisfies(r -> assertThat(r).contains("payload_constraint"));
    }

    @Test
    void testCompose_shouldDropABlock_whenTheFallbackCarriesMarkup() {
        AtlasComposition result = composer.compose(users.createUser().getId(), List.of(req("markup")));

        assertThat(result.response().getBlocks()).isEmpty();
        assertThat(result.refusals()).singleElement().satisfies(r -> assertThat(r).contains("text_markup:fallbackText"));
    }

    @Test
    void testCompose_shouldDropABlock_whenItsTypeIsNotDeclaredByAnyPayloadBean() {
        AtlasComposition result = composer.compose(users.createUser().getId(), List.of(req("unknown_type")));

        assertThat(result.response().getBlocks()).isEmpty();
        assertThat(result.refusals()).singleElement().satisfies(r -> assertThat(r).contains("type_unknown:no_such_type"));
    }

    @Test
    void testCompose_shouldRefuseAnUnknownKind_withoutFailing() {
        AtlasComposition result = composer.compose(users.createUser().getId(), List.of(req("nope"), new AtlasBlockRequest(null, null)));

        assertThat(result.response().getBlocks()).isEmpty();
        assertThat(result.refusals()).containsExactly("unknown_kind:nope", "unknown_kind:null");
    }

    @Test
    void testCompose_shouldTurnAThrowingResolverIntoARefusal_andKeepTheOthers() {
        AtlasComposition result = composer.compose(users.createUser().getId(), List.of(req("throws"), req("ok")));

        assertThat(result.response().getBlocks()).hasSize(1);
        assertThat(result.refusals()).containsExactly("resolver_failed:throws");
    }

    @Test
    void testCompose_shouldPassTheResolversPlainRefusalOn() {
        AtlasComposition result = composer.compose(users.createUser().getId(), List.of(req("refusing")));

        assertThat(result.refusals()).containsExactly("nincs adat erre a napra");
    }

    @Test
    void testCompose_shouldKeepAtMostTheConfiguredNumberOfBlocks() {
        List<AtlasBlockRequest> thirteen = new ArrayList<>();
        for (int i = 0; i < 13; i++) {
            thirteen.add(req("ok"));
        }

        AtlasComposition result = composer.compose(users.createUser().getId(), thirteen);

        assertThat(result.response().getBlocks()).hasSize(12);
        assertThat(result.refusals()).containsExactly("block_limit:ok");
    }

    @Test
    void testCompose_shouldRemoveEvidenceIdsTheResponseDoesNotCarry_andUseTheWorstUncertainty() {
        AtlasComposition result = composer.compose(users.createUser().getId(), List.of(req("ok"), req("with_evidence")));

        AtlasResponse response = result.response();
        assertThat(response.getEvidence()).extracting(AtlasEvidenceRef::getId).containsExactly("pattern:" + KNOWN_PATTERN);
        assertThat(response.getBlocks().get(1).getEvidenceRefs()).containsExactly("pattern:" + KNOWN_PATTERN);
        assertThat(response.getUncertainty().getLevel()).isEqualTo("high");
    }

    @Test
    void testCompose_shouldNotCarryEvidenceOfADroppedBlock() {
        AtlasComposition result = composer.compose(users.createUser().getId(), List.of(req("bad_payload")));

        assertThat(result.response().getEvidence()).isEmpty();
        assertThat(result.response().getUncertainty()).isNull();
    }

    @Test
    void testCompose_shouldHandOwnersLanguageAndTodayToTheResolver() {
        UUID owner = users.createUser().getId();
        AtlasResolveContext context = new AtlasResolveContext(LocalDate.of(2026, 12, 12), ZoneId.of("Europe/Budapest"), "en");

        AtlasComposition explicit = composer.compose(owner, List.of(req("language")), context);
        AtlasComposition implicit = composer.compose(owner, List.of(req("language")));

        assertThat(explicit.response().getBlocks().getFirst().getFallbackText()).isEqualTo("en 2026-12-12");
        assertThat(implicit.response().getBlocks().getFirst().getFallbackText()).startsWith("hu ");
    }

    @Test
    void testKnownKinds_shouldListEveryResolverKind() {
        assertThat(composer.knownKinds()).contains("ok", "throws", "with_evidence");
    }

    @Test
    void testWrap_shouldValidateTheCallersBlocks_andDropTheInvalidOnes() {
        AtlasBlock good = block("", "test_metric", "rendben", payload("x", 1));
        AtlasBlock bad = block("", "test_metric", " ", payload("x", 1));
        AtlasEvidenceRef ref = EvidenceRefs.pattern(KNOWN_PATTERN, "p");
        good.setEvidenceRefs(new ArrayList<>(List.of(ref.getId(), "pattern:gone")));

        AtlasResponse response = composer.wrap(List.of(good, bad), List.of(ref));

        assertThat(response.getBlocks()).hasSize(1);
        assertThat(response.getBlocks().getFirst().getId()).isEqualTo("b1");
        assertThat(response.getBlocks().getFirst().getEvidenceRefs()).containsExactly(ref.getId());
        assertThat(response.getEvidence()).hasSize(1);
    }

    @Test
    void testViolations_shouldBeEmpty_forAValidBlock_andListEveryProblemOtherwise() {
        assertThat(validator.violations(block("b1", "test_metric", "rendben", payload("x", 1)))).isEmpty();
        assertThat(validator.violations(null)).containsExactly("block_missing");

        AtlasBlock tooLong = block("b1", "test_metric", "x".repeat(1201), payload("x", 1));
        assertThat(validator.violations(tooLong)).contains("text_too_long:fallbackText");

        AtlasBlock hostilePayload = block("b1", "test_metric", "rendben", payload("<b>bold</b>", 1));
        assertThat(validator.violations(hostilePayload)).contains("text_markup:payload.label");

        AtlasBlock noFallback = block("b1", "test_metric", "", payload("x", 1));
        assertThat(validator.violations(noFallback)).contains("fallback_missing");
    }
}
