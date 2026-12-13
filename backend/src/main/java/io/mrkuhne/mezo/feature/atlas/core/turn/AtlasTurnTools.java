package io.mrkuhne.mezo.feature.atlas.core.turn;

import java.util.List;
import org.springframework.ai.tool.ToolCallback;

/**
 * Tools a capability offers to the chat turn. The chat reaches them only through the consumer-owned
 * {@code AtlasTurnPort}, whose adapter collects every bean of this type — so a capability adds a tool without
 * touching the chat or another capability. The callbacks are returned unwrapped; the chat wraps them for its audit.
 */
public interface AtlasTurnTools {

    List<ToolCallback> tools();
}
