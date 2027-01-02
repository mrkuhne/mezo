package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.feature.companion.repository.DayReviewRepository;
import io.mrkuhne.mezo.feature.lifelog.fact.Certainty;
import io.mrkuhne.mezo.feature.lifelog.fact.FindingType;
import io.mrkuhne.mezo.feature.lifelog.fact.LifeFinding;
import io.mrkuhne.mezo.feature.lifelog.port.FindingReader;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import java.util.stream.Stream;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** The words of the days' reviews, as he has read them (mezo-r36n9.585, spec §5.3). */
@Service
@RequiredArgsConstructor
public class DayReviewFindingReader implements FindingReader {

    private final DayReviewRepository reviews;

    @Override
    public FindingType type() {
        return FindingType.DAY_REVIEW;
    }

    @Override
    @Transactional(readOnly = true)
    public List<LifeFinding> read(UUID user, LocalDate from, LocalDate to) {
        return from.datesUntil(to.plusDays(1)).flatMap(day -> reviews.findByCreatedByAndDate(user, day).stream())
            .flatMap(review -> review.getEnvelope().narrative() == null ? Stream.empty()
                : review.getEnvelope().narrative().stream().filter(text -> !text.isBlank())
                    .map(text -> LifeFinding.of(FindingType.DAY_REVIEW, review.getId(), text, "", review.getDate(),
                        review.getDate(), Certainty.TOLD)))
            .toList();
    }
}
