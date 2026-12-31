package io.mrkuhne.mezo.feature.proactive.service;

import java.util.regex.Pattern;
import java.util.stream.Collectors;

/**
 * The day's snapshot without what he did not log, for the three daily messages (mezo-r36n9.574): told not to, the model
 * still asked for check-ins and called the log empty in most messages of a replayed week. What it does not read it
 * cannot hold against him.
 */
final class WithoutGaps {

    /** Whole lines that only say what is missing, or how long ago something was last there. */
    private static final Pattern GAP = Pattern.compile("^\\[Mai üzemanyag\\] 0/.*, víz 0/.*"
        + "|^\\[Regeneráció\\] check-in: MA MÉG NINCS$|^Utoljára: .*"
        + "|^Nincs (ide tartozó )?bejegyzés (erre a napra|ezeken a napokon): .*");
    private static final Pattern NOTHING_MOVED = Pattern.compile(
        "Ma eddig naplózva: gym: nincs elvégzett edzés; sport: 0 alkalom; futás: 0 alkalom(; )?");
    private static final Pattern NO_WATER = Pattern.compile(", víz 0/[\\d ]+ ml");

    private WithoutGaps() { }

    static String of(String snapshot) {
        return snapshot.lines()
            .filter(line -> !GAP.matcher(line).matches())
            .map(line -> NOTHING_MOVED.matcher(line).replaceFirst(""))
            .map(line -> NO_WATER.matcher(line).replaceFirst(""))
            .collect(Collectors.joining("\n"));
    }
}
