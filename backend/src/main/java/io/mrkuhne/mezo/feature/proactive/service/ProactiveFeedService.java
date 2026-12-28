package io.mrkuhne.mezo.feature.proactive.service;

import io.mrkuhne.mezo.api.dto.FeedMessageResponse;
import io.mrkuhne.mezo.feature.proactive.mapper.ProactiveMapper;
import io.mrkuhne.mezo.feature.proactive.repository.CompanionMessageRepository;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;

/**
 * The unified companion-feed read (companion-feed, spec §5): the day's persisted messages in generation order. A read
 * never generates — opening a screen must not start a paid call (mezo-r36n9.574); a missed daily message is made up by
 * {@link CompanionMessageJob}. An empty array is the honest empty state.
 */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(
        name = {FeaturesConfiguration.COMPANION_SWITCH, FeaturesConfiguration.PROACTIVE_SWITCH},
        havingValue = "true")
public class ProactiveFeedService {

    private final CompanionMessageRepository companionMessageRepository;
    private final ProactiveMapper mapper;

    /** date = null ⇒ the server's today (the client sends its local date). */
    public List<FeedMessageResponse> getFeed(UUID userId, LocalDate date) {
        return companionMessageRepository
                .findByCreatedByAndMessageDateOrderByGeneratedAtAsc(userId, date != null ? date : LocalDate.now())
                .stream().map(mapper::toFeedResponse).toList();
    }
}
