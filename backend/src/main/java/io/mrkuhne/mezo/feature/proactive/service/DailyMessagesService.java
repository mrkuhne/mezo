package io.mrkuhne.mezo.feature.proactive.service;

import io.mrkuhne.mezo.api.dto.DailyMessageResponse;
import io.mrkuhne.mezo.api.dto.DailyMessagesResponse;
import io.mrkuhne.mezo.feature.companion.DailyMessagesSource;
import io.mrkuhne.mezo.feature.proactive.entity.CompanionMessageEntity;
import io.mrkuhne.mezo.feature.proactive.mapper.ProactiveMapper;
import io.mrkuhne.mezo.feature.proactive.repository.CompanionMessageRepository;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.time.LocalDate;
import java.util.Comparator;
import java.util.List;
import java.util.UUID;
import java.util.stream.Collectors;
import java.util.stream.Stream;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Atlas's three messages of a day as the app and the conversation read them (mezo-r36n9.574); a read never generates. */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(
        name = {FeaturesConfiguration.COMPANION_SWITCH, FeaturesConfiguration.PROACTIVE_SWITCH},
        havingValue = "true")
public class DailyMessagesService implements DailyMessagesSource {

    private final CompanionMessageRepository messages;
    private final ProactiveMapper mapper;

    @Transactional(readOnly = true)
    public DailyMessagesResponse day(UUID userId, LocalDate date) {
        LocalDate day = date != null ? date : LocalDate.now();
        return DailyMessagesResponse.builder().date(day).messages(of(userId, day))
            .days(messages.findDaysWith(userId, CompanionMessageEntity.DAILY_KINDS)).build();
    }

    /** Yesterday's too: he can open it from the look-back and go on to the conversation from there. */
    @Override
    @Transactional(readOnly = true)
    public String chatBlock(UUID userId, LocalDate today) {
        String lines = Stream.of(today.minusDays(1), today)
            .flatMap(day -> of(userId, day).stream().map(message -> "- " + FeedDays.of(day, today) + ", "
                + name(message.getPart()) + " — " + message.getTitle() + ": " + String.join(" ", message.getBody())))
            .collect(Collectors.joining("\n"));
        return lines.isEmpty() ? "" : "\n[Az üzeneteid neki — ezeket te írtad, a Ma oldalon olvassa]\n" + lines + "\n";
    }

    private List<DailyMessageResponse> of(UUID userId, LocalDate day) {
        return messages.findByCreatedByAndMessageDateOrderByGeneratedAtAsc(userId, day).stream()
            .filter(message -> CompanionMessageEntity.DAILY_KINDS.contains(message.getKind()))
            .sorted(Comparator.comparing(message -> CompanionMessageEntity.DAILY_KINDS.indexOf(message.getKind())))
            .map(mapper::toDailyMessage).toList();
    }

    private static String name(DailyMessageResponse.PartEnum part) {
        return switch (part) {
            case MORNING -> "reggel";
            case MIDDAY -> "délben";
            case EVENING -> "este";
        };
    }
}
