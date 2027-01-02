package io.mrkuhne.mezo.feature.people.config;

import com.fasterxml.jackson.annotation.JsonInclude;
import io.mrkuhne.mezo.api.dto.PersonFactResponse;
import io.mrkuhne.mezo.api.dto.PersonResponse;
import io.mrkuhne.mezo.api.dto.TurnMemoryResponse;
import java.time.OffsetDateTime;
import java.util.List;
import org.springframework.boot.jackson.autoconfigure.JsonMapperBuilderCustomizer;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

/** mezo-r36n9.485.52: the let-go fields are written only when set, so with {@code way-back} off the JSON is as before. */
@Configuration
public class LetGoWireConfiguration {

    @Bean
    JsonMapperBuilderCustomizer letGoFieldsOnlyWhenSet() {
        return builder -> builder.addMixIn(PersonFactResponse.class, FactFields.class)
            .addMixIn(PersonResponse.class, PersonFields.class)
            .addMixIn(TurnMemoryResponse.class, TurnFields.class);
    }

    abstract static class FactFields {
        @JsonInclude(JsonInclude.Include.NON_NULL) abstract OffsetDateTime getRetiredAt();
        @JsonInclude(JsonInclude.Include.NON_NULL) abstract String getRetiredHow();
        @JsonInclude(JsonInclude.Include.NON_NULL) abstract String getReplacedByText();
    }

    abstract static class PersonFields {
        @JsonInclude(JsonInclude.Include.NON_NULL) abstract List<?> getLetGoFacts();
    }

    abstract static class TurnFields {
        @JsonInclude(JsonInclude.Include.NON_NULL) abstract List<?> getLetGo();
    }
}
