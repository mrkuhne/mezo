package io.mrkuhne.mezo.feature.atlas.core.service;

import io.mrkuhne.mezo.feature.auth.service.UserLanguage;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;

/** The language the owner chose for the interface and the AI ({@code "hu"} or {@code "en"}) — the existing per-account setting. */
@Service
@RequiredArgsConstructor
public class AtlasLanguage {

    private final UserLanguage userLanguage;

    public String of(UUID owner) {
        return userLanguage.of(owner);
    }
}
