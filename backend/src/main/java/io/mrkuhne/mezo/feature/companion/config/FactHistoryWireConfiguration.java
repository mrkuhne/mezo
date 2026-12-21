package io.mrkuhne.mezo.feature.companion.config;

import com.fasterxml.jackson.annotation.JsonInclude;
import io.mrkuhne.mezo.api.dto.KnowledgeFactResponse;
import java.time.LocalDate;
import java.util.List;
import org.springframework.boot.jackson.autoconfigure.JsonMapperBuilderCustomizer;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

/**
 * Atlas 3.3 (mezo-r36n9.485.11): the history fields of {@link KnowledgeFactResponse} are written only when they
 * carry something. With the {@code change-history} switch off nothing sets them, so the fact JSON is byte-identical
 * to what it was before the fields existed — an old app build and a dark server look the same.
 */
@Configuration
public class FactHistoryWireConfiguration {

    @Bean
    JsonMapperBuilderCustomizer factHistoryFieldsOnlyWhenSet() {
        return builder -> builder.addMixIn(KnowledgeFactResponse.class, OnlyWhenSet.class);
    }

    /** The five history properties, each left out of the JSON while null. */
    abstract static class OnlyWhenSet {
        @JsonInclude(JsonInclude.Include.NON_NULL) abstract LocalDate getValidFrom();
        @JsonInclude(JsonInclude.Include.NON_NULL) abstract LocalDate getValidTo();
        @JsonInclude(JsonInclude.Include.NON_NULL) abstract Boolean getEnded();
        @JsonInclude(JsonInclude.Include.NON_NULL) abstract KnowledgeFactResponse.EndedHowEnum getEndedHow();
        @JsonInclude(JsonInclude.Include.NON_NULL) abstract List<?> getHistory();
    }
}
