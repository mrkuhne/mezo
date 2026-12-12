package io.mrkuhne.mezo.feature.atlas.core.block;

import java.time.LocalDate;
import java.time.ZoneId;

/** What a resolver needs about "now": the owner's today, his zone and his language ({@code "hu"} or {@code "en"}). */
public record AtlasResolveContext(LocalDate today, ZoneId zone, String language) {
}
