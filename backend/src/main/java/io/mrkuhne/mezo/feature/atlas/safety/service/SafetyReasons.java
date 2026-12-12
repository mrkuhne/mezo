package io.mrkuhne.mezo.feature.atlas.safety.service;

import io.mrkuhne.mezo.api.dto.AtlasSafetyReason;
import io.mrkuhne.mezo.techcore.message.UserMessages;
import java.util.List;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;

/** Renders findings (and the codes stored on a card) as the contract's reasons, in the owner's language. */
@Component
@RequiredArgsConstructor
public class SafetyReasons {

    private final UserMessages messages;

    public AtlasSafetyReason reason(String code, String kind, String field, List<String> args) {
        return AtlasSafetyReason.builder().code(code).kind(kind)
            .message(messages.text(code, args == null ? new Object[0] : args.toArray())).field(field).build();
    }

    public AtlasSafetyReason of(SafetyFinding f) {
        return reason(f.code(), f.kind().wire(), f.field(), f.args());
    }
}
