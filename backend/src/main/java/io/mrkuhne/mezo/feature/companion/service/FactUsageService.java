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
    private final io.mrkuhne.mezo.feature.companion.repository.AiMessageRepository messageRepository;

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
        // mezo-r36n9.371: chat no longer retrieves facts — the facts an answer built on come from its attribution
        int chat = PLACES.indexOf(FactUsagePlaces.CHAT);
        for (var row : messageRepository.findAttributedFacts(userId, since)) {
            placeCounts.computeIfAbsent(row.getFactId(), k -> new int[PLACES.size()])[chat]++;
            lastUsed.merge(row.getFactId(), row.getUsedAt(), (a, b) -> a.isAfter(b) ? a : b);
            recent.computeIfAbsent(row.getFactId(), k -> new ArrayList<>()).add(FactUsagePick.builder()
                    .date(row.getUsedAt().atZone(ZONE).toLocalDate())
                    .place(FactUsagePlaces.CHAT)
                    .question(row.getQuestion() == null || row.getQuestion().isBlank() ? null : row.getQuestion())
                    .build());
        }
        recent.replaceAll((id, picks) -> picks.stream()
                .sorted(Comparator.comparing(FactUsagePick::getDate).reversed()).limit(3).toList());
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
