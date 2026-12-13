package io.mrkuhne.mezo.feature.atlas.vision.model;

import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.util.List;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;
import tools.jackson.core.JacksonException;
import tools.jackson.databind.json.JsonMapper;

/** Reads and writes the JSON columns of a proposal. A column that cannot be read is a server fault, never a guess. */
@Component
public class ProposalCodec {

    private static final JsonMapper MAPPER = JsonMapper.builder().build();

    public String write(Object value) {
        try {
            return MAPPER.writeValueAsString(value);
        } catch (JacksonException e) {
            throw fault();
        }
    }

    public <T> T read(String json, Class<T> type) {
        try {
            return MAPPER.readValue(json, type);
        } catch (JacksonException e) {
            throw fault();
        }
    }

    public <T> List<T> readList(String json, Class<T> type) {
        try {
            return MAPPER.readValue(json, MAPPER.getTypeFactory().constructCollectionType(List.class, type));
        } catch (JacksonException e) {
            throw fault();
        }
    }

    private static SystemRuntimeErrorException fault() {
        return new SystemRuntimeErrorException(SystemMessage.error("INTERNAL_ERROR").build(), HttpStatus.INTERNAL_SERVER_ERROR);
    }
}
