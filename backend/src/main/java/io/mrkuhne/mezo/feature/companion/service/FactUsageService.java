package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.api.dto.FactUsagePick;
import io.mrkuhne.mezo.api.dto.FactUsagePlaceCounts;
import io.mrkuhne.mezo.api.dto.FactUsageResponse;
import io.mrkuhne.mezo.feature.companion.memory.repository.FactUsageCountRow;
import io.mrkuhne.mezo.feature.companion.memory.repository.FactUsagePickRow;
import io.mrkuhne.mezo.feature.companion.memory.repository.MemoryRetrievalResultRepository;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;

import java.time.Duration;
import java.time.Instant;
import java.time.ZoneId;
import java.time.ZoneOffset;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

/**
 * „Legutóbb ehhez kellett" (mezo-r36n9.319): where Boop actually used each of the owner's facts,
 * read from the retrieval audit — only picks that reached a prompt count, facts never used are absent.
 */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class FactUsageService {

    private static final ZoneId ZONE = ZoneId.of("Europe/Budapest");

    private final MemoryRetrievalResultRepository resultRepository;

    public List<FactUsageResponse> usage(UUID userId, int days) {
        Instant since = Instant.now().minus(Duration.ofDays(days));
        Map<UUID, int[]> placeCounts = new LinkedHashMap<>();
        Map<UUID, Instant> lastUsed = new LinkedHashMap<>();
        for (FactUsageCountRow row : resultRepository.countFactUsage(userId, since)) {
            String place = FactUsagePlaces.of(row.getConsumerPolicy(),
                    Boolean.TRUE.equals(row.getDaySummary()) ? FactUsagePlaces.DAY_SUMMARY_QUERY_PREFIX : null);
            placeCounts.computeIfAbsent(row.getFactId(), k -> new int[PLACES.size()])[PLACES.indexOf(place)] += (int) row.getPicks();
            lastUsed.merge(row.getFactId(), row.getLastUsedAt(), (a, b) -> a.isAfter(b) ? a : b);
        }
        Map<UUID, List<FactUsagePick>> recent = new LinkedHashMap<>();
        for (FactUsagePickRow row : resultRepository.recentFactPicks(userId, since)) {
            String place = FactUsagePlaces.of(row.getConsumerPolicy(), row.getQueryHead());
            recent.computeIfAbsent(row.getFactId(), k -> new ArrayList<>()).add(FactUsagePick.builder()
                    .date(row.getUsedAt().atZone(ZONE).toLocalDate())
                    .place(place)
                    .question(FactUsagePlaces.CHAT.equals(place) && !row.getQueryHead().isBlank()
                            ? row.getQueryHead() : null)
                    .build());
        }
        return placeCounts.entrySet().stream()
                .map(e -> response(e.getKey(), e.getValue(), lastUsed.get(e.getKey()), recent.getOrDefault(e.getKey(), List.of())))
                .sorted(Comparator.comparing(FactUsageResponse::getLastUsedAt).reversed())
                .toList();
    }

    private static final List<String> PLACES = List.of(
            FactUsagePlaces.MORNING, FactUsagePlaces.CHAT, FactUsagePlaces.WEEKLY,
            FactUsagePlaces.LEARNING, FactUsagePlaces.BACKGROUND, FactUsagePlaces.DAY_SUMMARY);

    private static FactUsageResponse response(UUID factId, int[] c, Instant last, List<FactUsagePick> recent) {
        return FactUsageResponse.builder()
                .factId(factId)
                .total(java.util.Arrays.stream(c).sum())
                .places(FactUsagePlaceCounts.builder()
                        .morning(c[0]).chat(c[1]).weekly(c[2]).learning(c[3]).background(c[4]).daySummary(c[5])
                        .build())
                .lastUsedAt(last.atOffset(ZoneOffset.UTC))
                .recent(recent)
                .build();
    }
}
