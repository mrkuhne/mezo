package io.mrkuhne.mezo.feature.boop.service;

import io.mrkuhne.mezo.feature.boop.entity.BoopNightReviewEntity;
import io.mrkuhne.mezo.feature.boop.repository.BoopNightReviewRepository;
import java.time.Instant;
import java.time.LocalDate;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** The one row of a night's evaluation (mezo-r36n9.595); its own bean so the write commits off the request. */
@Service
@RequiredArgsConstructor
public class NightReviewStore {

    private final BoopNightReviewRepository reviews;

    @Transactional
    public void save(UUID owner, LocalDate date, String nightKey, String nightPart, String payload, boolean aiWords,
                     Instant at) {
        BoopNightReviewEntity row = reviews.findByCreatedByAndDate(owner, date).orElseGet(() -> {
            BoopNightReviewEntity fresh = new BoopNightReviewEntity();
            fresh.setCreatedBy(owner);
            fresh.setDate(date);
            return fresh;
        });
        row.setNightKey(nightKey);
        row.setNightPart(nightPart);
        row.setPayload(payload);
        row.setAiWords(aiWords);
        row.setGeneratedAt(at);
        reviews.saveAndFlush(row);
    }
}
