package io.mrkuhne.mezo.common.wait;

import io.mrkuhne.mezo.api.dto.WaitCount;
import io.mrkuhne.mezo.api.dto.WaitProgress;
import java.util.ArrayList;
import java.util.List;

/**
 * What a result still waits for (mezo-r36n9.526): the phone shows it in place of the result, as "have / need unit".
 * A read model carries it only while its result is not ready; a ready result has none (null). The targets always
 * come from the constant or property the rule itself uses, never typed again.
 *
 * <ul>
 *   <li>{@link State#COLLECTING} — not enough data yet; {@code counts} say how much there is of how much;</li>
 *   <li>{@link State#NO_FINDING} — enough data was looked at and nothing was found; {@code counts} is empty.</li>
 * </ul>
 */
public record Waiting(State state, List<Count> counts) {

    /** {@code wire} is the contract's value (an open string there, so an older phone survives a new one). */
    public enum State {
        COLLECTING("collecting"), NO_FINDING("noFinding");

        private final String wire;

        State(String wire) {
            this.wire = wire;
        }

        public String wire() {
            return wire;
        }
    }

    /** The thing counted; {@code wire} is the contract's value. */
    public enum Unit {
        NIGHT("night"), DAY("day"), CLOSED_DAY("closedDay"), TRAINING_DAY("trainingDay"), WEIGH_IN("weighIn"),
        MEASUREMENT("measurement"), REPETITION("repetition"), PREDICTION("prediction"), WEEK("week"),
        SHORT_NIGHT("shortNight"), OTHER_NIGHT("otherNight");

        private final String wire;

        Unit(String wire) {
            this.wire = wire;
        }

        public String wire() {
            return wire;
        }
    }

    /** {@code have} is kept inside {@code 0..need}; {@code need} is at least 1. */
    public record Count(int have, int need, Unit unit) {
        public Count {
            need = Math.max(1, need);
            have = Math.clamp(have, 0, need);
        }

        public boolean met() {
            return have >= need;
        }
    }

    public Waiting {
        counts = List.copyOf(counts);
    }

    public static Count count(int have, int need, Unit unit) {
        return new Count(have, need, unit);
    }

    public static Waiting collecting(Count... counts) {
        return new Waiting(State.COLLECTING, List.of(counts));
    }

    public static Waiting noFinding() {
        return new Waiting(State.NO_FINDING, List.of());
    }

    /** {@code collecting} while any count is short, else null: the result is ready (or the caller decides further). */
    public static Waiting whileShort(Count... counts) {
        for (Count c : counts) {
            if (!c.met()) {
                return collecting(counts);
            }
        }
        return null;
    }

    public WaitProgress toDto() {
        List<WaitCount> out = new ArrayList<>(counts.size());
        for (Count c : counts) {
            out.add(new WaitCount(c.have(), c.need(), c.unit().wire()));
        }
        return new WaitProgress(state.wire(), out);
    }

    /** Null-safe {@link #toDto()} for a mapper. */
    public static WaitProgress dto(Waiting w) {
        return w == null ? null : w.toDto();
    }
}
