package io.mrkuhne.mezo.feature.atlas.view.metric;

import io.mrkuhne.mezo.feature.atlas.core.block.AtlasBlockRequest;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasResolveContext;
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.util.Optional;

/** A period of whole days, both ends inclusive. */
public record ViewPeriod(LocalDate from, LocalDate to) {

    public int days() {
        return (int) ChronoUnit.DAYS.between(from, to) + 1;
    }

    /** The period right before this one, {@code days} long. */
    public ViewPeriod previous(int days) {
        return new ViewPeriod(from.minusDays(days), from.minusDays(1));
    }

    /**
     * {@code from}/{@code to} when both are given and sane, else the {@code days} (default when absent) ending today.
     * Empty when the explicit range is reversed. A period is capped at {@code max} days (the latest ones are kept).
     */
    public static Optional<ViewPeriod> of(AtlasBlockRequest request, AtlasResolveContext context, int defaultDays, int max) {
        return of(request, context, defaultDays, max, "from", "to", "days");
    }

    public static Optional<ViewPeriod> of(AtlasBlockRequest request, AtlasResolveContext context, int defaultDays, int max,
        String fromKey, String toKey, String daysKey) {
        Optional<LocalDate> from = request.date(fromKey);
        Optional<LocalDate> to = request.date(toKey);
        LocalDate today = context.today();
        ViewPeriod period;
        if (from.isPresent() || to.isPresent()) {
            LocalDate end = to.orElse(today);
            LocalDate start = from.orElse(end.minusDays(defaultDays - 1L));
            if (start.isAfter(end)) {
                return Optional.empty();
            }
            period = new ViewPeriod(start, end);
        } else {
            int days = request.integer(daysKey).orElse(defaultDays);
            period = new ViewPeriod(today.minusDays(Math.max(1, days) - 1L), today);
        }
        if (period.days() > max) {
            period = new ViewPeriod(period.to().minusDays(max - 1L), period.to());
        }
        return Optional.of(period);
    }
}
