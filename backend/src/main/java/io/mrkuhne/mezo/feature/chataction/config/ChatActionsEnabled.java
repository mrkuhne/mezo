package io.mrkuhne.mezo.feature.chataction.config;

import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.lang.annotation.ElementType;
import java.lang.annotation.Retention;
import java.lang.annotation.RetentionPolicy;
import java.lang.annotation.Target;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;

/** The bean exists only while the companion and its action cards are both switched on. */
@Target(ElementType.TYPE)
@Retention(RetentionPolicy.RUNTIME)
@ConditionalOnProperty(name = {FeaturesConfiguration.COMPANION_SWITCH, FeaturesConfiguration.CHAT_ACTIONS_SWITCH},
    havingValue = "true")
public @interface ChatActionsEnabled {
}
