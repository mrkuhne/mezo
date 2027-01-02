package io.mrkuhne.mezo.feature.proactive.service;

import io.mrkuhne.mezo.feature.lifelog.fact.Certainty;
import io.mrkuhne.mezo.feature.lifelog.fact.FindingType;
import io.mrkuhne.mezo.feature.lifelog.fact.LifeFinding;
import io.mrkuhne.mezo.feature.lifelog.port.FindingReader;
import io.mrkuhne.mezo.feature.proactive.repository.WeeklyReviewRepository;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import java.util.stream.Stream;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** The words of the last finished week's review, as he has read them (mezo-r36n9.585, spec §5.3). */
@Service
@RequiredArgsConstructor
public class WeeklyReviewFindingReader implements FindingReader {

    private static final int LAST_DAY = 6;

    private final WeeklyReviewRepository reviews;

    @Override
    public FindingType type() {
        return FindingType.WEEKLY_REVIEW;
    }

    @Override
    @Transactional(readOnly = true)
    public List<LifeFinding> read(UUID user, LocalDate from, LocalDate to) {
        return reviews.findByCreatedByAndWeekStartGreaterThanEqual(user, from.minusDays(LAST_DAY)).stream()
            .filter(review -> review.getWeekStart().plusDays(LAST_DAY).isBefore(to))
            .flatMap(review -> Stream.of(review.getSummary(), review.getWentWell(), review.getWatchOut())
                .filter(text -> text != null && !text.isBlank())
                .map(text -> LifeFinding.of(FindingType.WEEKLY_REVIEW, review.getId(), text, "", review.getWeekStart(),
                    review.getWeekStart().plusDays(LAST_DAY), Certainty.TOLD)))
            .toList();
    }
}
