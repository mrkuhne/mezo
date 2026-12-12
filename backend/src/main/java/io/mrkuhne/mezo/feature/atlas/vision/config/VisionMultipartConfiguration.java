package io.mrkuhne.mezo.feature.atlas.vision.config;

import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.boot.tomcat.servlet.TomcatServletWebServerFactory;
import org.springframework.boot.web.server.WebServerFactoryCustomizer;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

/**
 * Tomcat accepts at most 10 multipart parts per request by default, which a movement analysis (3 to 12 stills plus its
 * form fields) exceeds. Only while the movement switch is on, the limit is raised to the contract's maximum (40 stills
 * plus the fields); the request size caps ({@code spring.servlet.multipart}) are unchanged.
 */
@Configuration
@ConditionalOnProperty(name = FeaturesConfiguration.ATLAS_MOVEMENT_SWITCH, havingValue = "true")
public class VisionMultipartConfiguration {

    /** Frames the contract allows plus the form fields. */
    static final int MAX_PARTS = 50;

    @Bean
    public WebServerFactoryCustomizer<TomcatServletWebServerFactory> atlasMovementPartLimit() {
        return factory -> factory.addConnectorCustomizers(connector -> connector.setMaxPartCount(MAX_PARTS));
    }
}
