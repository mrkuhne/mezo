package io.mrkuhne.mezo.feature.people;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.auth.OwnerProperties;
import io.mrkuhne.mezo.feature.auth.repository.AppUserRepository;
import io.mrkuhne.mezo.feature.people.entity.PersonEntity;
import io.mrkuhne.mezo.feature.people.entity.PersonFactEntity;
import io.mrkuhne.mezo.feature.people.repository.PersonFactRepository;
import io.mrkuhne.mezo.feature.people.service.PersonFactService;
import io.mrkuhne.mezo.feature.people.service.PersonFactService.PersonFactCapture;
import io.mrkuhne.mezo.support.ApiIntegrationTest;
import io.mrkuhne.mezo.support.populator.PersonPopulator;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.test.context.TestPropertySource;

/** mezo-r36n9.485.52 with {@code way-back} off: nothing is listed, nothing comes back; the reason is recorded all the same. */
@TestPropertySource(properties = "mezo.people.way-back=false")
class PersonFactWayBackOffIT extends ApiIntegrationTest {

    @Autowired private PersonFactService facts;
    @Autowired private PersonFactRepository repository;
    @Autowired private PersonPopulator people;
    @Autowired private AppUserRepository users;
    @Autowired private OwnerProperties ownerProperties;

    @Test
    void testOff_shouldSendNothingAndRefuse_butRecordWhy() {
        UUID owner = users.findByEmail(ownerProperties.ownerEmail()).orElseThrow().getId();
        PersonEntity anna = people.createPerson(owner, "Anna");
        PersonFactEntity old = facts.capture(owner, PersonFactEntity.SOURCE_CHAT_TURN, "m1", List.of(new PersonFactCapture(
            anna.getId(), PersonFactEntity.KIND_PREFERENCE, "Szereti a tengert", "high")), true).getFirst();
        facts.capture(owner, PersonFactEntity.SOURCE_CHAT_TURN, "m2", List.of(new PersonFactCapture(
            anna.getId(), PersonFactEntity.KIND_PREFERENCE, "Már nem szereti a tengert", "high", old.getId())), true);

        assertThat(getForBody("/api/people", ownerAuthHeaders(), HttpStatus.OK, String.class))
            .doesNotContain("Szereti a tengert\"").contains("Már nem szereti a tengert")
            .doesNotContain("letGoFacts", "retiredAt", "retiredHow", "replacedByText"); // the JSON is as it was before
        assertThat(facts.letGoBy(owner, "m2")).isEmpty();
        postForBody("/api/people/" + anna.getId() + "/facts/" + old.getId() + "/restore", null, ownerAuthHeaders(),
            HttpStatus.NOT_FOUND, String.class);
        assertThat(repository.findById(old.getId()).orElseThrow().getRetiredHow())
            .isEqualTo(PersonFactEntity.RETIRED_REPLACED);
    }
}
