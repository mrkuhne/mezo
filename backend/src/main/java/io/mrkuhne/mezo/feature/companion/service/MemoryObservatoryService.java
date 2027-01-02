package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.api.dto.MemoryLlmUsageDay;
import io.mrkuhne.mezo.api.dto.MemoryLlmUsageResponse;
import io.mrkuhne.mezo.api.dto.MemoryLlmUsageTotals;
import io.mrkuhne.mezo.api.dto.MemoryEmbeddingKindCount;
import io.mrkuhne.mezo.api.dto.MemoryFactSourceCount;
import io.mrkuhne.mezo.api.dto.MemoryOverviewJobs;
import io.mrkuhne.mezo.api.dto.MemoryOverviewL0;
import io.mrkuhne.mezo.api.dto.MemoryOverviewL1;
import io.mrkuhne.mezo.api.dto.MemoryOverviewL2;
import io.mrkuhne.mezo.api.dto.MemoryOverviewL3;
import io.mrkuhne.mezo.api.dto.MemoryOverviewResponse;
import io.mrkuhne.mezo.api.dto.MemoryPatternCount;
import io.mrkuhne.mezo.api.dto.MemorySummaryItem;
import io.mrkuhne.mezo.api.dto.MemorySummaryListResponse;
import io.mrkuhne.mezo.api.dto.SimilarDayItem;
import io.mrkuhne.mezo.api.dto.SimilarDaysResponse;
import io.mrkuhne.mezo.feature.companion.config.CompanionProperties;
import io.mrkuhne.mezo.feature.companion.reflection.config.ReflectionProperties;
import io.mrkuhne.mezo.feature.companion.entity.DailySummaryEntity;
import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import io.mrkuhne.mezo.feature.companion.entity.PatternEntity;
import io.mrkuhne.mezo.feature.companion.memory.config.MemoryPlatformProperties;
import io.mrkuhne.mezo.feature.companion.memory.dto.ConsumerPolicy;
import io.mrkuhne.mezo.feature.companion.memory.dto.MemoryContextItem;
import io.mrkuhne.mezo.feature.companion.memory.repository.MemoryItemRepository;
import io.mrkuhne.mezo.feature.companion.memory.service.SimilarDaysRecall;
import io.mrkuhne.mezo.feature.companion.repository.DailySummaryRepository;
import io.mrkuhne.mezo.feature.companion.repository.KnowledgeFactRepository;
import io.mrkuhne.mezo.feature.companion.repository.LearnedFactRepository;
import io.mrkuhne.mezo.feature.companion.repository.PatternRepository;
import io.mrkuhne.mezo.feature.llmlog.repository.LlmDailyAggregate;
import io.mrkuhne.mezo.feature.llmlog.service.LlmUsageService;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneOffset;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;

/**
 * Memória-obszervatórium (mezo-al1i): a 3-4 rétegű memória (L0 nyers adat → L1 epizodikus napló +
 * vektorok → L2 ítélet-inbox → L3 tartós tudás) read-only pillanatképe a /insights/memoria tabnak.
 * Semmit nem ír; az L0 a {@link PatternMonitorService} sorozat-cache idiómáját követi (metrikánként
 * egy series()-hívás), így az áttekintés ugyanazt a világot látja, mint a minta-motor.
 */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class MemoryObservatoryService {

    private final MetricSeriesService metricSeriesService;
    private final DailySummaryRepository dailySummaryRepository;
    private final io.mrkuhne.mezo.feature.companion.repository.PeriodSummaryRepository periodSummaryRepository;
    private final MemoryItemRepository memoryItemRepository;
    private final PatternRepository patternRepository;
    private final LearnedFactRepository learnedFactRepository;
    private final KnowledgeFactRepository knowledgeFactRepository;
    private final CompanionProperties properties;
    /** S2 (mezo-eq85.2): the nightly reflection pass owns the hypothesis schedule now. */
    private final ReflectionProperties reflectionProperties;
    private final SimilarDaysRecall similarDaysRecall;
    private final MemoryPlatformProperties memoryPlatformProperties;
    private final LlmUsageService llmUsageService;

    /** memory_item.source_kind for a nightly summary — used by the L1 embedded-coverage read
     *  below. The similar-days filter on the same constant now lives in {@link SimilarDaysRecall},
     *  the single collaborator both this surface and the chat tool read through. */
    private static final String SOURCE_KIND_DAILY_SUMMARY = ConsumerPolicy.SOURCE_KIND_DAILY_SUMMARY;

    @Transactional(readOnly = true)
    public MemoryOverviewResponse overview(UUID userId) {
        CompanionProperties.Patterns patterns = properties.patterns();
        LocalDate to = LocalDate.now().minusDays(1);
        LocalDate from = to.minusDays(patterns.lookbackDays() - 1L);

        // L0 — a minta-ablak napjai, amelyeken BÁRMELY metrika ad adatot (kulcs-unió). A WEEKEND és a
        // COMBINED_LOAD_MIN naptári metrikák kimaradnak: mindketten minden napra adnak értéket
        // (MetricSeriesService#weekend, illetve #combinedLoad a nem-logolt napokra 0.0-t ír), sosem
        // hiányoznak — ez a naptár bizonyítéka, nem azé, hogy a user bármit is logolt. Egy valódi-adat
        // uniójába keverve mindig a teljes ablakot mutatnák.
        Set<LocalDate> daysWithData = new HashSet<>();
        for (MetricKey metric : MetricKey.values()) {
            if (metric == MetricKey.WEEKEND || metric == MetricKey.COMBINED_LOAD_MIN
                    || metric == MetricKey.DAY_CAPACITY_LOAD // r36n9.321: planned days fill it too
                    || metric == MetricKey.NEEDS_LEVEL) { // r36n9.585: the app closes every day's needs by itself
                continue;
            }
            daysWithData.addAll(PatternGate.window(
                    metricSeriesService.series(userId, metric, from, to), from, to).keySet());
        }

        LocalDate firstDate = dailySummaryRepository.findTop1ByCreatedByOrderBySummaryDateAsc(userId)
                .map(DailySummaryEntity::getSummaryDate).orElse(null);
        LocalDate lastDate = dailySummaryRepository.findTop1ByCreatedByOrderBySummaryDateDesc(userId)
                .map(DailySummaryEntity::getSummaryDate).orElse(null);

        // L2 — kind×status rollup Java-ban: egy user élő mintái kevesen vannak, nem kell GROUP BY.
        Map<String, Integer> byKindStatus = new LinkedHashMap<>();
        Instant lastDetectedAt = null;
        for (PatternEntity row : patternRepository.findByCreatedByAndDeletedFalseOrderByLastDetectedAtDesc(userId)) {
            byKindStatus.merge(row.getKind() + "|" + row.getStatus(), 1, Integer::sum);
            if (PatternEntity.KIND_STATISTICAL.equals(row.getKind()) && row.getLastDetectedAt() != null
                    && (lastDetectedAt == null || row.getLastDetectedAt().isAfter(lastDetectedAt))) {
                lastDetectedAt = row.getLastDetectedAt();
            }
        }
        List<MemoryPatternCount> patternCounts = byKindStatus.entrySet().stream()
                .map(entry -> {
                    String[] key = entry.getKey().split("\\|", 2);
                    return MemoryPatternCount.builder().kind(key[0]).status(key[1]).count(entry.getValue()).build();
                })
                .toList();

        Map<String, Integer> bySource = new LinkedHashMap<>();
        int totalReinforcements = 0;
        int factsInPrompt = 0;
        for (KnowledgeFactEntity fact : knowledgeFactRepository
                .findByCreatedByAndDeletedFalseOrderByReinforcementCountDescCreatedAtDesc(userId)) {
            bySource.merge(fact.getSource(), 1, Integer::sum);
            totalReinforcements += fact.getReinforcementCount();
            if (fact.isIncludeInPrompt()) {
                factsInPrompt++;
            }
        }

        return MemoryOverviewResponse.builder()
                .l0(MemoryOverviewL0.builder()
                        .daysWithAnyData(daysWithData.size())
                        .windowDays(patterns.lookbackDays())
                        .build())
                .l1(MemoryOverviewL1.builder()
                        .summaryCount((int) dailySummaryRepository.countByCreatedBy(userId))
                        .firstDate(firstDate)
                        .lastDate(lastDate)
                        .embeddings(memoryItemRepository
                                .countBySourceKindForUser(userId, memoryPlatformProperties.servingEmbeddingVersion())
                                .stream()
                                .map(row -> MemoryEmbeddingKindCount.builder()
                                        .kind(row.getKind())
                                        .count((int) row.getCount())
                                        .build())
                                .toList())
                        .build())
                .l2(MemoryOverviewL2.builder()
                        .patterns(patternCounts)
                        .pendingFactCandidates((int) learnedFactRepository
                                .countPendingVisible(userId, Instant.now()))
                        .build())
                .l3(MemoryOverviewL3.builder()
                        .facts(bySource.entrySet().stream()
                                .map(entry -> MemoryFactSourceCount.builder()
                                        .source(entry.getKey()).count(entry.getValue()).build())
                                .toList())
                        .totalReinforcements(totalReinforcements)
                        .factsInPrompt(factsInPrompt)
                        .build())
                .jobs(MemoryOverviewJobs.builder()
                        .summaryCron(properties.summary().cron())
                        .patternCron(patterns.cron())
                        // S2 (mezo-eq85.2): the weekly HypothesisJob is retired — the hypothesis
                        // loop now runs inside the nightly ReflectionJob, so THAT is its schedule
                        .hypothesisCron(reflectionProperties.cron())
                        .lastSummaryDate(lastDate)
                        .lastDetectedAt(lastDetectedAt == null ? null : lastDetectedAt.atOffset(ZoneOffset.UTC))
                        .build())
                .build();
    }

    /** One consolidation-ladder rung (week / month) of the user by its first day — Boop „A heted" (mezo-r36n9.320). */
    @Transactional(readOnly = true)
    public io.mrkuhne.mezo.api.dto.PeriodSummaryResponse periodSummary(UUID userId, String granularity, LocalDate start) {
        return periodSummaryRepository.findByCreatedByAndGranularityAndPeriodStart(userId, granularity, start)
                .map(row -> io.mrkuhne.mezo.api.dto.PeriodSummaryResponse.builder()
                        .granularity(row.getGranularity())
                        .periodStart(row.getPeriodStart())
                        .text(row.getSummaryText())
                        .build())
                .orElseThrow(() -> new io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException(
                        io.mrkuhne.mezo.techcore.exception.SystemMessage.error("RESOURCE_NOT_FOUND").build(),
                        org.springframework.http.HttpStatus.NOT_FOUND));
    }

    /** A napló listája — a hiányzó határok tág defaultra esnek, így egyetlen query-ág van. */
    @Transactional(readOnly = true)
    public MemorySummaryListResponse summaries(UUID userId, LocalDate from, LocalDate to) {
        LocalDate lo = from != null ? from : LocalDate.of(1970, 1, 1);
        LocalDate hi = to != null ? to : LocalDate.now();
        Set<UUID> embeddedRefs = memoryItemRepository.findSourceIdsWithLiveVector(
                userId, SOURCE_KIND_DAILY_SUMMARY, memoryPlatformProperties.servingEmbeddingVersion());
        List<MemorySummaryItem> items = dailySummaryRepository
                .findByCreatedByAndSummaryDateBetweenOrderBySummaryDateDesc(userId, lo, hi)
                .stream()
                .map(summary -> MemorySummaryItem.builder()
                        .date(summary.getSummaryDate())
                        .narrative(summary.getNarrative())
                        .embedded(embeddedRefs.contains(summary.getId()))
                        .build())
                .toList();
        return MemorySummaryListResponse.builder().items(items).build();
    }

    /**
     * Memória mindenhol S10 (mezo-eq85.10): a kereső a memória-platformot hívja
     * {@link ConsumerPolicy#SIMILAR_DAYS} policy-vel, amely magát a LEKÉRDEZÉST szűkíti
     * {@code daily_summary} forrásra és megtartja a nyers-koszinusz küszöböt
     * ({@code recall.min-similarity} = 0.25: alatta nem hasonló nap, hanem zaj) — a
     * tool ({@code find_similar_past_days}) ugyanezt az utat járja, garantáltan ugyanazt a
     * memóriát látják. Szándékosan NEM @Transactional: az embed hálózati hívása alatt nem
     * tartunk DB-kapcsolatot (a retiredre kerülő {@code MemoryRecallService} saját indoklása is
     * ez volt).
     */
    public SimilarDaysResponse similarDays(UUID userId, String query, Integer k) {
        int limit = k != null ? k : 3;
        int renderCap = properties.recall().renderMaxChars();
        // The read itself lives in SimilarDaysRecall — the SAME collaborator the chat tool calls,
        // so "a tool és a felület ugyanazt a memóriát látja" is structural now rather than two
        // copies kept in step by hand (mezo-eq85.10 fix round 2, FIX C). It raises on a total
        // outage of the retrievers the run asked (FIX A) instead of handing back an empty list
        // this surface would render as "nincs ilyen napod"; the failure propagates to the FE.
        SimilarDaysRecall.Recall recall = similarDaysRecall.recall(userId, query, limit, OpenAreas.ALL, false); // his own screen
        List<SimilarDayItem> items = new ArrayList<>();
        int rank = 0;
        for (MemoryContextItem item : recall.days()) {
            rank++;
            items.add(SimilarDayItem.builder()
                    .date(item.occurredOn())
                    .excerpt(excerpt(item.content(), renderCap))
                    .rank(rank)
                    .memoryItemId(item.memoryItemId())
                    .build());
        }
        return SimilarDaysResponse.builder().items(items)
                // null iff the policy's kill switch is off: there is no run row to point at.
                .retrievalRunId(recall.retrievalRunId()).build();
    }

    /** A tool render-vágásának párja (MemoryTools) — a stored text hosszú, a kártyára kivonat megy. */
    private static String excerpt(String content, int cap) {
        return content.length() > cap ? content.substring(0, cap) + "…" : content;
    }

    /**
     * Az Audit nézet LLM-rollupja (ADR 0014 v1 fölött). Kikapcsolt audit-lognál a query le sem fut:
     * enabled=false + üres sorok — a FE őszinte „audit kikapcsolva" állapotot mutat (spec §4).
     *
     * <p>Per-user szűrt (mezo-qw37.7): minden felhasználó csak a SAJÁT hívásait látja, a
     * {@code created_by IS NULL} sorok (S6 előtti cron-forgalom, stream-írások) senkihez sem
     * tartoznak, ezért kimaradnak. A telepítés-szintű, minden accountot átfogó nézetet a
     * {@code /api/llm-usage/*} OWNER-only felület adja (mezo-qw37.3).
     */
    @Transactional(readOnly = true)
    public MemoryLlmUsageResponse llmUsage(UUID userId, Integer days) {
        if (!llmUsageService.auditEnabled()) {
            return MemoryLlmUsageResponse.builder()
                    .enabled(false)
                    .perDay(List.of())
                    .totals(MemoryLlmUsageTotals.builder()
                            .calls(0L).inputTokens(0L).outputTokens(0L).costUsd(null).build())
                    .build();
        }
        List<MemoryLlmUsageDay> perDay = new ArrayList<>();
        long calls = 0;
        long inputTokens = 0;
        long outputTokens = 0;
        BigDecimal cost = null;
        for (LlmDailyAggregate row : llmUsageService.perDay(userId, days != null ? days : 30)) {
            perDay.add(MemoryLlmUsageDay.builder()
                    .date(row.getDay())
                    .calls(row.getCalls())
                    .inputTokens(row.getInputTokens())
                    .outputTokens(row.getOutputTokens())
                    .costUsd(row.getCostUsd() == null ? null : row.getCostUsd().doubleValue())
                    .build());
            calls += row.getCalls();
            inputTokens += row.getInputTokens();
            outputTokens += row.getOutputTokens();
            if (row.getCostUsd() != null) {
                cost = (cost == null ? BigDecimal.ZERO : cost).add(row.getCostUsd());
            }
        }
        return MemoryLlmUsageResponse.builder()
                .enabled(true)
                .perDay(perDay)
                .totals(MemoryLlmUsageTotals.builder()
                        .calls(calls).inputTokens(inputTokens).outputTokens(outputTokens)
                        .costUsd(cost == null ? null : cost.doubleValue())
                        .build())
                .build();
    }
}
