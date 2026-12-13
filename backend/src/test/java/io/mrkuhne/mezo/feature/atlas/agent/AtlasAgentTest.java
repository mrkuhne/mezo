package io.mrkuhne.mezo.feature.atlas.agent;

import java.lang.annotation.ElementType;
import java.lang.annotation.Retention;
import java.lang.annotation.RetentionPolicy;
import java.lang.annotation.Target;
import org.springframework.context.annotation.Import;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;

/**
 * The agent / safety test context: the fake model, the action cards on with every real type plus {@code agent_plan} and two
 * test-only types, and the test handlers. The lead adds {@code agent_plan} to the real type list at integration; here it
 * is switched on for the test only.
 */
@Target(ElementType.TYPE)
@Retention(RetentionPolicy.RUNTIME)
@ActiveProfiles("companion-fake")
@Import({AgentProbeHandler.class, AgentNoteHandler.class, AgentDoseHandler.class})
@TestPropertySource(properties = {
    "mezo.companion.conversation.enabled=true",
    "mezo.companion.actions.enabled=true",
    "mezo.companion.actions.types=water,weight,journal,checkin,day_close,meal,move_workout,workout_time,skip_workout,"
        + "skip_meal,recovery,open_screen,habit,experiment,recipe,menu,rutin,tick,sport,sport_event,pantry,supplement,"
        + "food_settings,fix,remove,agent_plan,test_probe,test_note,test_dose"})
public @interface AtlasAgentTest {
}
