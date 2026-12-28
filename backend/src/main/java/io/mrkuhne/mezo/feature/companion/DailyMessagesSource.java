package io.mrkuhne.mezo.feature.companion;

import java.time.LocalDate;
import java.util.UUID;

/**
 * Read seam for Atlas's morning, midday and evening messages (mezo-r36n9.574), so the conversation opened from one knows
 * what it says. They live in {@code feature.proactive}, which companion must not import (proactive → companion exists;
 * the ArchUnit cycle rule), so proactive implements this port and companion reads it through an {@code ObjectProvider}.
 */
public interface DailyMessagesSource {

    /** The messages of {@code today} and the day before as one prompt block; "" when there are none. */
    String chatBlock(UUID owner, LocalDate today);
}
