package io.mrkuhne.mezo.feature.companion.entity;

import java.util.List;
import java.util.UUID;

/** One topic shelf of the stored portrait — an element of {@code knowledge_portrait.groups} (jsonb). */
public record PortraitGroup(String topic, String name, String art, List<UUID> factIds) {}
