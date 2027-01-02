package io.mrkuhne.mezo.feature.lifelog.context;

/** Days counted from the day the text is about: 0 is that day, -1 the day before, 1 the day after. */
public record Window(int from, int to) {

    public static final Window TODAY = new Window(0, 0);

    /** The day itself and the ones before it, {@code days} in all. */
    public static Window lastDays(int days) {
        return new Window(1 - days, 0);
    }

    /** The {@code days} days after it, without the day itself; of those only the plans are told. */
    public static Window nextDays(int days) {
        return new Window(1, days);
    }

    boolean covers(int offset) {
        return offset >= from && offset <= to;
    }
}
