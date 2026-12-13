package io.mrkuhne.mezo.feature.companion.service;

import org.springframework.boot.context.properties.ConfigurationProperties;

/** mezo-r36n9.453: whether simple chat requests may take the cheap one-round path ({@link FastPathClassifier}). */
@ConfigurationProperties(prefix = "mezo.companion.conversation.fast-path")
public record FastPathProperties(boolean enabled) { }
