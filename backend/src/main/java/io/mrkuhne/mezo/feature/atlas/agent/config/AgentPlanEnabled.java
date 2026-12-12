package io.mrkuhne.mezo.feature.atlas.agent.config;

import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.lang.annotation.ElementType;
import java.lang.annotation.Retention;
import java.lang.annotation.RetentionPolicy;
import java.lang.annotation.Target;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;

/** An agent-plan bean exists only with the companion, its action cards and the agent-plan switch all on. */
@Target(ElementType.TYPE)
@Retention(RetentionPolicy.RUNTIME)
@ConditionalOnProperty(name = {FeaturesConfiguration.COMPANION_SWITCH, FeaturesConfiguration.CHAT_ACTIONS_SWITCH,
    FeaturesConfiguration.ATLAS_AGENT_PLAN_SWITCH}, havingValue = "true")
public @interface AgentPlanEnabled {
}
