package io.mrkuhne.mezo.feature.lifelog.fact;

import java.time.LocalDate;
import java.util.UUID;

/**
 * One thing Atlas concluded or wrote (mezo-r36n9.585, spec §5.3). What he forgot, muted or turned down never becomes
 * one; that is the reader's duty.
 *
 * @param source        who or what says it, in words he knows
 * @param to            the last day it is about; null while it holds
 * @param personal      it is about another person, who comes up only where the mentions of people do
 */
public record LifeFinding(FindingType type, UUID sourceId, String headline, String source, LocalDate from, LocalDate to,
                          Certainty certainty, boolean personal) {

    public static LifeFinding of(FindingType type, UUID sourceId, String headline, String source, LocalDate from,
                                 LocalDate to, Certainty certainty) {
        return new LifeFinding(type, sourceId, headline, source, from, to, certainty, false);
    }

    public LifeFinding aboutSomebody() {
        return new LifeFinding(type, sourceId, headline, source, from, to, certainty, true);
    }
}
