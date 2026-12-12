package io.mrkuhne.mezo.feature.atlas.core.stats;

import java.time.LocalDate;
import java.util.OptionalDouble;

/** What "normal" looked like in a window: {@code n} days with a value out of the window {@code from..to} (both inclusive). */
public record Baseline(OptionalDouble mean, OptionalDouble sd, int n, double coverage, LocalDate from, LocalDate to) {
}
