package io.mrkuhne.mezo.feature.people.config;

import org.springframework.boot.context.properties.ConfigurationProperties;

/**
 * @param wayBack mezo-r36n9.485.52: what Atlas let go about a person is listed and can be brought back. Why a fact was
 *                switched off is recorded whatever this says.
 */
@ConfigurationProperties("mezo.people")
public record PeopleProperties(boolean wayBack) {
}
