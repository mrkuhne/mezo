package io.mrkuhne.mezo.feature.atlas.agent.service;

/**
 * Optional: a card handler that states its own impact class and reversibility for plans (a type added later, or a test
 * type). Without it the {@link AgentStepKinds} registry decides, and an unknown type is never promised an undo.
 */
public interface AgentStepTraits {

    String planImpact();

    boolean planReversible();
}
