package io.mrkuhne.mezo.feature.proactive.service;

import java.util.regex.Pattern;
import java.util.stream.Collectors;

/**
 * The day's snapshot without what he did not log, for the three daily messages (mezo-r36n9.574): told not to, the model
 * still asked for check-ins and called the log empty in most messages of a replayed week. What it does not read it
 * cannot hold against him.
 */
final class WithoutGaps {

    private static final Pattern EMPTY_LINE = Pattern.compile(
        "^\\[[^\\]]+\\] nincs adat$|^\\[Mai üzemanyag\\] 0/.*, víz 0/.*"
            + "|^\\[Napi gyakorlat\\].*mai fókusz: nincs adat; napzárás: (nyitva|nincs adat)$");
    /** Ends its line: the last check-in of another day, with its values. */
    private static final Pattern NO_CHECK_IN = Pattern.compile(";? ?check-in: (MA MÉG NINCS.*|nincs adat)$");
    private static final Pattern NOTHING_MOVED = Pattern.compile(
        "Ma eddig naplózva: gym: nincs elvégzett edzés; sport: 0 alkalom; futás: 0 alkalom(; )?");
    private static final Pattern NO_WATER = Pattern.compile(", víz 0/[\\d ]+ ml");

    private WithoutGaps() { }

    static String of(String snapshot) {
        return snapshot.lines()
            .filter(line -> !EMPTY_LINE.matcher(line).matches())
            .map(line -> NO_CHECK_IN.matcher(line).replaceFirst(""))
            .map(line -> NOTHING_MOVED.matcher(line).replaceFirst(""))
            .map(line -> NO_WATER.matcher(line).replaceFirst(""))
            .filter(line -> !line.equals("[Regeneráció]"))
            .collect(Collectors.joining("\n"));
    }
}
