package io.mrkuhne.mezo.feature.atlas.twin;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.AtlasTwin;
import io.mrkuhne.mezo.api.dto.AtlasTwinCategorySummary;
import io.mrkuhne.mezo.api.dto.AtlasTwinDataUse;
import io.mrkuhne.mezo.api.dto.AtlasTwinDataUseDomain;
import io.mrkuhne.mezo.api.dto.AtlasTwinDataUseUpdate;
import io.mrkuhne.mezo.api.dto.AtlasTwinDataUseUpdateDomainsInner;
import io.mrkuhne.mezo.feature.companion.entity.PatternEntity;
import io.mrkuhne.mezo.feature.people.entity.PersonEntity;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpMethod;
import org.springframework.http.HttpStatus;

/** GET | PUT /api/atlas/twin/data-use and what a switched-off domain does to the twin. */
class AtlasTwinDataUseIT extends AtlasTwinITBase {

    private static AtlasTwinDataUseUpdate update(String domain, boolean allowed) {
        return AtlasTwinDataUseUpdate.builder().domains(List.of(
            AtlasTwinDataUseUpdateDomainsInner.builder().domain(domain).allowed(allowed).build())).build();
    }

    @Test
    void testDataUse_shouldListEveryDomainAllowed_andRoundTripAChange() {
        HttpHeaders auth = ownerAuthHeaders();

        AtlasTwinDataUse before = getForBody("/api/atlas/twin/data-use", auth, HttpStatus.OK, AtlasTwinDataUse.class);
        assertThat(before.getDomains()).extracting(AtlasTwinDataUseDomain::getDomain).containsExactly(
            "sleep", "recovery", "training", "nutrition", "body", "mood", "habits", "journal", "memory", "people", "documents");
        assertThat(before.getDomains()).allSatisfy(d -> {
            assertThat(d.getAllowed()).isTrue();
            assertThat(d.getLabel()).isNotBlank();
            assertThat(d.getAffects()).contains("twin");
        });

        AtlasTwinDataUse after = putForBody("/api/atlas/twin/data-use", update("sleep", false), auth, HttpStatus.OK, AtlasTwinDataUse.class);
        assertThat(after.getDomains()).filteredOn(d -> "sleep".equals(d.getDomain())).singleElement().satisfies(d -> assertThat(d.getAllowed()).isFalse());
        assertThat(after.getDomains()).filteredOn(d -> !"sleep".equals(d.getDomain())).allSatisfy(d -> assertThat(d.getAllowed()).isTrue());
        AtlasTwinDataUse reread = getForBody("/api/atlas/twin/data-use", auth, HttpStatus.OK, AtlasTwinDataUse.class);
        assertThat(reread.getDomains()).filteredOn(d -> "sleep".equals(d.getDomain())).singleElement().satisfies(d -> assertThat(d.getAllowed()).isFalse());

        putForBody("/api/atlas/twin/data-use", update("sleep", true), auth, HttpStatus.OK, AtlasTwinDataUse.class);
        assertThat(getForBody("/api/atlas/twin/data-use", auth, HttpStatus.OK, AtlasTwinDataUse.class).getDomains())
            .allSatisfy(d -> assertThat(d.getAllowed()).isTrue());
    }

    @Test
    void testDataUse_shouldReturn400_andChangeNothing_whenADomainIsUnknown() {
        HttpHeaders auth = ownerAuthHeaders();
        AtlasTwinDataUseUpdate mixed = AtlasTwinDataUseUpdate.builder().domains(List.of(
            AtlasTwinDataUseUpdateDomainsInner.builder().domain("sleep").allowed(false).build(),
            AtlasTwinDataUseUpdateDomainsInner.builder().domain("astrology").allowed(false).build())).build();

        String body = exchangeForBody(HttpMethod.PUT, "/api/atlas/twin/data-use", mixed, auth, HttpStatus.BAD_REQUEST, String.class);

        assertHasFieldError(body, "astrology", "ATLAS_DATA_USE_DOMAIN_UNKNOWN");
        assertThat(getForBody("/api/atlas/twin/data-use", auth, HttpStatus.OK, AtlasTwinDataUse.class).getDomains())
            .allSatisfy(d -> assertThat(d.getAllowed()).isTrue());
    }

    @Test
    void testTwin_shouldWithholdTheNodesOfASwitchedOffDomain_andSayWhichCategory() {
        UUID owner = ownerId();
        HttpHeaders auth = ownerAuthHeaders();
        seedSleep(owner);
        String training = "fact:" + fact("Hetente háromszor edzek.", "train", "manual", null).getId();
        String sleepPattern = "pattern:" + patterns.statistical(owner, "sleep-quality~next-day-training-rpe", "proposed").getId();
        PersonEntity person = people.createPerson(owner, "Anna");
        assertThat(twin(auth, "limit=200").getNodes()).extracting(n -> n.getId()).contains("metric:SLEEP_DURATION_H", sleepPattern, training);

        putForBody("/api/atlas/twin/data-use", update("sleep", false), auth, HttpStatus.OK, AtlasTwinDataUse.class);

        AtlasTwin twin = twin(auth, "limit=200");
        assertThat(twin.getNodes()).extracting(n -> n.getId()).doesNotContain("metric:SLEEP_DURATION_H", "metric:SLEEP_QUALITY", sleepPattern)
            .contains(training, "person:" + person.getId());
        AtlasTwinCategorySummary measured = twin.getSummary().stream().filter(s -> "measured".equals(s.getCategory())).findFirst().orElseThrow();
        assertThat(measured.getCount()).isZero();
        assertThat(measured.getWithheld()).isTrue();
        assertThat(measured.getWithheldDomains()).containsExactly("sleep");
        assertThat(twin.getSummary().stream().filter(s -> "statistical_observation".equals(s.getCategory())).findFirst().orElseThrow().getWithheld()).isTrue();
        assertThat(twin.getSummary().stream().filter(s -> "stated_fact".equals(s.getCategory())).findFirst().orElseThrow().getWithheld()).isFalse();
        getForBody(path("metric:SLEEP_DURATION_H"), auth, HttpStatus.NOT_FOUND, String.class);
        getForBody(path(sleepPattern), auth, HttpStatus.NOT_FOUND, String.class);

        putForBody("/api/atlas/twin/data-use", update("sleep", true), auth, HttpStatus.OK, AtlasTwinDataUse.class);
        assertThat(twin(auth, "limit=200").getNodes()).extracting(n -> n.getId()).contains("metric:SLEEP_DURATION_H", sleepPattern);
    }

    @Test
    void testTwin_shouldWithholdMemoriesAndFactsOfTheirDomain() {
        UUID owner = ownerId();
        HttpHeaders auth = ownerAuthHeaders();
        String memory = "memory:" + memories.item(owner, "daily_summary", UUID.randomUUID(), "Egy jó nap volt.", ownerToday.today().minusDays(1)).getId();
        String food = "fact:" + fact("Reggelire zabot eszik.", "fuel", "manual", null).getId();
        PatternEntity unrelated = patterns.reflectionNoPlan(owner, "proposed");

        putForBody("/api/atlas/twin/data-use", update("memory", false), auth, HttpStatus.OK, AtlasTwinDataUse.class);
        putForBody("/api/atlas/twin/data-use", update("nutrition", false), auth, HttpStatus.OK, AtlasTwinDataUse.class);

        AtlasTwin twin = twin(auth, "limit=200");
        assertThat(twin.getNodes()).extracting(n -> n.getId()).doesNotContain(memory, food).contains("pattern:" + unrelated.getId());
        assertThat(twin.getSummary().stream().filter(s -> "stated_fact".equals(s.getCategory())).findFirst().orElseThrow().getWithheldDomains())
            .containsExactlyInAnyOrder("memory", "nutrition");
    }

    @Test
    void testDataUse_shouldBePerUser_andRequireAToken() {
        HttpHeaders auth = ownerAuthHeaders();
        RegisteredUser other = registerUser("Atlas Twin Use B");

        putForBody("/api/atlas/twin/data-use", update("journal", false), auth, HttpStatus.OK, AtlasTwinDataUse.class);

        assertThat(getForBody("/api/atlas/twin/data-use", other.headers(), HttpStatus.OK, AtlasTwinDataUse.class).getDomains())
            .allSatisfy(d -> assertThat(d.getAllowed()).isTrue());
        assertThat(exchangeForResponse(HttpMethod.PUT, "/api/atlas/twin/data-use", update("journal", false), null).getStatusCode())
            .isEqualTo(HttpStatus.UNAUTHORIZED);
    }
}
