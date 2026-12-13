package io.mrkuhne.mezo.feature.atlas.safety.service;

import java.util.List;
import java.util.Map;
import java.util.UUID;

/** One coded health rule; it reads the owner's data itself and never trusts extras a card added to its payload. */
public interface SafetyRule {

    List<SafetyFinding> evaluate(UUID owner, String actionType, Map<String, Object> payload);
}
