package io.mrkuhne.mezo.feature.companion.tools;

import io.mrkuhne.mezo.api.dto.SleepGoalResponse;
import io.mrkuhne.mezo.api.dto.WeightTrendResponse;
import io.mrkuhne.mezo.feature.biometrics.checkin.entity.CheckInEntity;
import io.mrkuhne.mezo.feature.biometrics.checkin.repository.CheckInRepository;
import io.mrkuhne.mezo.feature.biometrics.checkin.service.CheckInText;
import io.mrkuhne.mezo.feature.biometrics.sleep.entity.SleepLogEntity;
import io.mrkuhne.mezo.feature.biometrics.sleep.repository.SleepLogRepository;
import io.mrkuhne.mezo.feature.biometrics.sleep.service.SleepAnchorPort;
import io.mrkuhne.mezo.feature.biometrics.sleep.service.SleepGoalService;
import io.mrkuhne.mezo.feature.biometrics.weight.entity.WeightLogEntity;
import io.mrkuhne.mezo.feature.biometrics.weight.repository.WeightLogRepository;
import io.mrkuhne.mezo.feature.biometrics.weight.service.WeightTrendService;
import io.mrkuhne.mezo.feature.companion.config.CompanionProperties;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import lombok.RequiredArgsConstructor;
import org.springframework.ai.chat.model.ToolContext;
import org.springframework.ai.tool.annotation.Tool;
import org.springframework.ai.tool.annotation.ToolParam;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.temporal.WeekFields;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.NavigableSet;
import java.util.Set;
import java.util.TreeSet;
import java.util.UUID;

/**
 * V0.5 read tools over the biometrics feature (weight trend + {@code get_recovery}: sleep log /
 * sleep goal / check-ins, mezo-xixu). Read-only, ownership-scoped via ToolContext (never model
 * args), honest "nincs adat" absences — spec §5/§6.
 */
@Component
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class BiometricsTools {

    /** get_recovery's supported scope values; anything else (incl. null) falls back to "sleep". */
    private static final List<String> RECOVERY_SCOPES = List.of("sleep", "sleep-goal", "checkins");

    private final WeightTrendService weightTrendService;
    /** mezo-8z79: the RAW daily weigh-ins behind get_weight_log — the trend service only exposes
     *  the smoothed EWMA series, which is precisely what hides the day-to-day fluctuation. */
    private final WeightLogRepository weightLogRepository;
    private final SleepLogRepository sleepLogRepository;
    /** The single wake/bed derivation (spec D1/D4) — ungated, the HabitTargets/RitualService/
     *  ContextSnapshotAssembler precedent — so scope=sleep-goal keeps resolving even if SleepGoalService
     *  itself is unavailable. */
    private final SleepAnchorPort sleepAnchorPort;
    /** SLEEP_GOAL_SWITCH-gated independent of COMPANION_SWITCH: read defensively via ObjectProvider
     *  (the ContextSnapshotAssembler habit/intention/ritual precedent) so a disabled sleep-goal feature
     *  degrades scope=sleep-goal to "nincs adat" rather than failing Spring context startup. */
    private final ObjectProvider<SleepGoalService> sleepGoalService;
    private final CheckInRepository checkInRepository;
    /** Review 2026-12-27, A3: the free-text notes follow the sensitivity gate, like the same notes in the recall. */
    private final io.mrkuhne.mezo.feature.companion.service.SensitivityGate gate;
    private final CompanionProperties properties;

    // mezo-a64t: figures the model QUOTES BACK to the user go through ToolText.huWeight/huRate/
    // huHours — the precision is bound to the QUANTITY by name, so this renderer and every other
    // one hand the model the same number the same way. ToolText.num stays for payloads it PARSES.

    @Tool(name = "get_weight_trend", description = "Súlytrend az elmúlt hetekre: EWMA trendsúly, "
            + "a teljes EWMA-sor hétre átszámított meredeksége és az utolsó 28 nap EWMA-pontjainak üteme, "
            + "nem a nyers mérések heti változása. A weeks csak a megjelenített heti pontok ablakát adja. "
            + "Használd, amikor a user a súlyáról, "
            + "súlyváltozásáról, fogyásról vagy annak üteméről kérdez."
            + " Teljes részletek, további mezők és előzmények: read_personal_records(source=weight_log, id/from/to/parentId/offset/contentOffset).")
    public String getWeightTrend(
            @ToolParam(required = false, description = "Hány hétre visszamenőleg (alapértelmezés 4).") Integer weeks,
            ToolContext toolContext) {
        UUID userId = ToolContexts.userId(toolContext);
        int w = ToolText.clamp(weeks, 1, properties.tools().maxTrendWeeks(), 4);
        WeightTrendResponse trend = weightTrendService.computeTrend(userId);
        // empty series / NONE sufficiency = no usable trend — zeros would read as fabricated numbers
        if (trend.getLatestTrendKg() == null || trend.getEwmaSeries().isEmpty()
                || trend.getDataSufficiency() == WeightTrendResponse.DataSufficiencyEnum.NONE) {
            return "Súlytrend (" + w + " hét): " + ToolText.NO_DATA;
        }
        StringBuilder b = new StringBuilder("Súlytrend (").append(w).append(" hét): trendsúly ")
                .append(ToolText.huWeight(trend.getLatestTrendKg())).append(" kg");
        if (trend.getWeeklyRateKgPerWeek() != null) {
            b.append(", heti ütem ")
                    .append(ToolText.huRate(trend.getWeeklyRateKgPerWeek())).append(" kg");
        }
        if (trend.getWeeklyRatePctPerWeek() != null) {
            b.append(" (")
                    .append(ToolText.huRate(trend.getWeeklyRatePctPerWeek())).append("%/hét)");
        }
        if (trend.getLast4wRateKgPerWeek() != null) {
            b.append(", 4 hetes ütem ")
                    .append(ToolText.huRate(trend.getLast4wRateKgPerWeek())).append(" kg/hét");
        }
        var series = trend.getEwmaSeries();
        var last = series.getLast().getDate();
        var recent = series.stream().filter(p -> !p.getDate().isBefore(last.minusDays(28))).toList();
        b.append("\nA heti ütem alapja a teljes EWMA-sor: ").append(series.getFirst().getDate())
                .append(" – ").append(last).append("; nem az utolsó hét nyers súlyváltozása.");
        if (recent.size() >= 2) b.append("\nA 4 hetes jelzés az EWMA-pontok üteme: ")
                .append(recent.getFirst().getDate()).append(" – ").append(last)
                .append("; nem a nyers méréssor üteme. A simítás régebbi mérések hatását is őrzi.");
        LocalDate from = LocalDate.now().minusWeeks(w);
        // one point per ISO week (the last EWMA point of each week) — token budget by construction
        Map<Integer, String> weekly = new LinkedHashMap<>();
        trend.getEwmaSeries().stream()
                .filter(p -> !p.getDate().isBefore(from))
                .forEach(p -> weekly.put(
                        p.getDate().get(WeekFields.ISO.weekBasedYear()) * 100
                                + p.getDate().get(WeekFields.ISO.weekOfWeekBasedYear()),
                        p.getDate() + ": "
                                + ToolText.huWeight(p.getTrendKg()) + " kg"));
        if (!weekly.isEmpty()) {
            b.append("\nHeti trendpontok: ").append(String.join("; ", weekly.values()));
        }
        ToolContexts.audit(toolContext).addRef("WeightTrend", w + "h");
        return b.toString();
    }

    @Tool(name = "get_weight_log", description = "Napi NYERS súlymérések egy időablakban: dátum, "
            + "mért kg, és az előző méréshez képesti változás. Ezt használd, amikor a user a napi "
            + "súlyokról, a mérések INGADOZÁSÁRÓL, kilengéséről vagy egy-egy konkrét nap súlyáról "
            + "kérdez — a get_weight_trend simított trendsúlyt ad, amiből a napi kilengés nem látszik."
            + " Teljes részletek, további mezők és előzmények: read_personal_records(source=weight_log, id/from/to/parentId/offset/contentOffset).")
    public String getWeightLog(
            @ToolParam(required = false, description = "Hány napra visszamenőleg (alapértelmezés 7).") Integer days,
            ToolContext toolContext) {
        UUID userId = ToolContexts.userId(toolContext);
        int d = ToolText.clamp(days, 1, properties.tools().maxWindowDays(), 7);
        LocalDate from = LocalDate.now().minusDays(d - 1L);
        List<WeightLogEntity> rows =
                weightLogRepository.findByCreatedByAndDeletedFalseAndDateGreaterThanEqualOrderByDateDesc(userId, from);
        String header = "Napi súlymérések (utolsó " + d + " nap):";
        if (rows.isEmpty()) {
            return header + " " + ToolText.NO_DATA;
        }
        io.mrkuhne.mezo.feature.companion.service.OpenAreas areas = gate.forMeasurements(toolContext);
        StringBuilder b = new StringBuilder(header);
        for (int i = 0; i < rows.size(); i++) {
            WeightLogEntity row = rows.get(i);
            b.append('\n').append(row.getDate()).append(": ")
                    .append(ToolText.huWeight(row.getWeightKg())).append(" kg")
                    .append(" (pontos mérés: ").append(ToolText.num(row.getWeightKg()).replace('.', ','))
                    .append(" kg)");
            // Day-over-day delta against the NEXT row (the list is newest-first), i.e. the previous
            // weigh-in — this is the fluctuation the trend tool smooths away. The oldest row in the
            // window has no predecessor here, so it gets no delta rather than a fabricated zero.
            if (i + 1 < rows.size()) {
                BigDecimal delta = row.getWeightKg().subtract(rows.get(i + 1).getWeightKg());
                // a weight DELTA is still a body weight — same precision; huNum renders the minus
                // itself, so only the positive sign needs the explicit prefix it always had
                b.append(" (").append(delta.signum() > 0 ? "+" : "")
                        .append(ToolText.huWeight(delta)).append(" kg)");
            }
            if (row.getNote() != null && !row.getNote().isBlank()) {
                b.append(" — ").append(io.mrkuhne.mezo.feature.companion.service.SensitivityGate.note(areas, row.getNote()));
            }
        }
        rows.stream().limit(5).forEach(r ->
                ToolContexts.audit(toolContext).addRef("Weight", r.getDate().toString()));
        return b.toString();
    }

    @Tool(name = "get_recovery", description = "Regeneráció: alvás, alvási cél és napi közérzet. "
            + "scope=sleep (alapértelmezés) — alvásnapló az elmúlt napokra: dátum, óra, minőség (1-5), "
            + "ébredések. scope=sleep részletes nézet — a date (max 3 nap) vagy from/to paraméterekkel "
            + "a kért napok teljes adatai: lefekvés/ébredés időpont, alvási idő, ágyban/ébren/könnyű/REM/"
            + "mély percek, minőség, ébredések, forrás (minőséggel), hypnogram, megjegyzés. scope=sleep-goal "
            + "— az alvási cél: cél alvásidő (óra/perc), ébredés/lefekvés időpontja, szabályossági sáv "
            + "(± perc). scope=checkins — bejelentkezések az elmúlt napokra, minden rögzített időpontra a "
            + "megválaszolt tételek (1-10): energia, hangulat, stressz, testi érzés, fejtisztaság, kipihentség, "
            + "izomláz, fájdalom (hol + mennyire), motiváció, éhség, sóvárgás (mire), emésztés, kapcsolódás, "
            + "a nap mérlege, plusz a jegyzet. Használd, amikor a user alvásról, alvás-céljáról/"
            + "ritmusáról, vagy közérzetéről (energia, hangulat, stressz, fájdalom, éhség) kérdez — vagy amikor a user konkrét nap "
            + "alvási adatait / fázisait kérdezi (akkor a date vagy from/to paraméterrel). "
            + "scope: sleep (alapértelmezés), sleep-goal, checkins. Régebbi és teljes adatok: "
            + "read_personal_records(source=sleep_log|sleep_goal|check_in, from, to).")
    public String getRecovery(
            @ToolParam(required = false, description = "sleep|sleep-goal|checkins (alapértelmezés: sleep).")
            String scope,
            @ToolParam(required = false, description = "Hány napra visszamenőleg — scope=sleep/checkins "
                    + "esetén (alapértelmezés 7); scope=sleep-goal esetén nincs hatása.") Integer days,
            @ToolParam(required = false, description = "Konkrét alvásnapok teljes részlete "
                    + "(YYYY-MM-DD), maximum 3 nap — csak scope=sleep, más scope-on nincs hatása. "
                    + "pl. [\"2026-08-23\"].")
            List<LocalDate> date,
            @ToolParam(required = false, description = "Részletes nézet kezdő napja (YYYY-MM-DD), "
                    + "bezárólag; ha a 'to' hiányzik, a mai napig — csak scope=sleep, más "
                    + "scope-on nincs hatása.")
            LocalDate from,
            @ToolParam(required = false, description = "Részletes nézet záró napja (YYYY-MM-DD), "
                    + "bezárólag; elhagyva: mai nap — csak scope=sleep, más scope-on nincs hatása.")
            LocalDate to,
            ToolContext toolContext) {
        UUID userId = ToolContexts.userId(toolContext);
        String s = normalizeRecoveryScope(scope);
        if ("sleep-goal".equals(s)) {
            return renderSleepGoal(userId, toolContext);
        }
        if ("checkins".equals(s)) {
            return renderCheckIns(userId, days, toolContext);
        }
        boolean detail = date != null && !date.isEmpty() || from != null || to != null;
        return detail ? renderSleepDetail(userId, date, from, to, toolContext)
                : renderSleep(userId, days, toolContext);
    }

    private static String normalizeRecoveryScope(String scope) {
        if (scope == null) {
            return "sleep";
        }
        String s = scope.trim().toLowerCase();
        return RECOVERY_SCOPES.contains(s) ? s : "sleep";
    }

    /** scope=sleep (default) — the original get_sleep body, unchanged: last-N-days window, newest first. */
    private String renderSleep(UUID userId, Integer days, ToolContext toolContext) {
        int d = ToolText.clamp(days, 1, properties.tools().maxWindowDays(), 7);
        LocalDate from = LocalDate.now().minusDays(d - 1L);
        List<SleepLogEntity> rows =
                sleepLogRepository.findByCreatedByAndDeletedFalseAndDateGreaterThanEqualOrderByDateDesc(userId, from);
        String header = "Alvás (utolsó " + d + " nap):";
        if (rows.isEmpty()) {
            return header + " " + ToolText.NO_DATA;
        }
        StringBuilder b = new StringBuilder(header);
        for (SleepLogEntity row : rows) {
            b.append('\n').append(row.getDate()).append(": ")
                    .append(ToolText.huHours(row.getDurationH())).append(" h");
            // mezo-b6zt: the scale's ceiling is 10 (sleep.yml SleepLogRequest.quality), not the "/5"
            // this line hardcoded — the shared fragment owns the denominator now.
            String quality = ToolText.sleepQuality(row.getQuality());
            if (quality != null) {
                b.append(", minőség ").append(quality);
            }
            if (row.getAwakenings() != null) {
                b.append(", ébredés: ").append(row.getAwakenings());
            }
        }
        rows.stream().limit(5).forEach(r ->
                ToolContexts.audit(toolContext).addRef("Sleep", r.getDate().toString()));
        return b.toString();
    }

    /** scope=sleep detail mode (mezo-ohce) — full sleep_log rows for explicitly requested days.
     *  One read over the clamped window, in-memory filter; every field null-guarded (absent =
     *  omitted, never fabricated); a requested day without a row says "nincs rögzített alvás". */
    private String renderSleepDetail(UUID userId, List<LocalDate> date, LocalDate from, LocalDate to,
            ToolContext toolContext) {
        LocalDate today = LocalDate.now();
        LocalDate windowFrom = today.minusDays(properties.tools().maxWindowDays() - 1L);
        boolean clamped = false;

        Set<LocalDate> requested = new TreeSet<>();
        if (date != null) {
            requested.addAll(date);
        }
        if (from != null || to != null) {
            LocalDate lo = from != null ? from : windowFrom;
            LocalDate hi = to == null ? today : to;
            if (hi.isAfter(today)) {
                clamped = true;
                hi = today;
            }
            if (lo.isBefore(windowFrom)) {
                clamped = true;
                lo = windowFrom;
            }
            if (!lo.isAfter(hi)) {
                for (LocalDate d = lo; !d.isAfter(hi); d = d.plusDays(1)) {
                    requested.add(d);
                }
            }
        }

        NavigableSet<LocalDate> days = new TreeSet<>();
        for (LocalDate d : requested) {
            if (d.isBefore(windowFrom) || d.isAfter(today)) {
                clamped = true;
            } else {
                days.add(d);
            }
        }

        String header = "Alvás — részletes nézet"
                + (clamped ? ", visszavágva " + days.size() + " napra" : "") + ":"
                + (clamped ? ToolText.detailHint("sleep_log") : "");
        if (days.isEmpty()) {
            return header + " " + ToolText.NO_DATA;
        }

        List<SleepLogEntity> rows = sleepLogRepository
                .findByCreatedByAndDeletedFalseAndDateBetweenOrderByDateDesc(
                        userId, days.first(), days.last());
        Map<LocalDate, SleepLogEntity> byDate = new HashMap<>();
        for (SleepLogEntity r : rows) {
            byDate.putIfAbsent(r.getDate(), r);
        }

        io.mrkuhne.mezo.feature.companion.service.OpenAreas areas = gate.forMeasurements(toolContext);
        StringBuilder b = new StringBuilder(header);
        for (LocalDate d : days.descendingSet()) {
            SleepLogEntity row = byDate.get(d);
            b.append('\n').append(d)
                    .append(row == null ? ": nincs rögzített alvás" : ": " + renderDetailLine(row, areas));
        }
        days.descendingSet().stream().limit(5)
                .forEach(d -> ToolContexts.audit(toolContext).addRef("Sleep", d.toString()));
        return b.toString();
    }

    /** One detail line for a populated row — fixed field order, every field null-guarded
     *  (absent fields omitted; spec §3). Clocks render as stored HH:MM strings. */
    private String renderDetailLine(SleepLogEntity row, io.mrkuhne.mezo.feature.companion.service.OpenAreas areas) {
        StringBuilder b = new StringBuilder();
        if (row.getBedtime() != null) {
            b.append("lefekvés ").append(row.getBedtime());
        }
        if (row.getWakeup() != null) {
            if (b.length() > 0) {
                b.append(", ");
            }
            b.append("ébredés ").append(row.getWakeup());
        }
        if (b.length() > 0) {
            b.append("; ");
        }
        if (row.getDurationH() != null) {
            b.append(hm(row.getDurationH()));
        }
        if (row.getInBedMin() != null) {
            if (b.length() > 0) {
                b.append("; ");
            }
            b.append("ágyban ").append(row.getInBedMin()).append("p");
        }
        List<String> stages = new ArrayList<>();
        if (row.getAwakeMin() != null) {
            stages.add("ébren " + row.getAwakeMin() + "p");
        }
        if (row.getLightMin() != null) {
            stages.add("könnyű " + row.getLightMin() + "p");
        }
        if (row.getRemMin() != null) {
            stages.add("REM " + row.getRemMin() + "p");
        }
        if (row.getDeepMin() != null) {
            stages.add("mély " + row.getDeepMin() + "p");
        }
        if (!stages.isEmpty()) {
            if (b.length() > 0) {
                b.append("; ");
            }
            b.append(String.join(" · ", stages));
        }
        // mezo-b6zt: same fix as renderSleep above — one denominator, owned by ToolText.
        String quality = ToolText.sleepQuality(row.getQuality());
        if (quality != null) {
            if (b.length() > 0) {
                b.append("; ");
            }
            b.append("minőség ").append(quality);
        }
        if (row.getAwakenings() != null) {
            if (b.length() > 0) {
                b.append("; ");
            }
            b.append("ébredések ").append(row.getAwakenings());
        }
        if (row.getSource() != null) {
            if (b.length() > 0) {
                b.append("; ");
            }
            b.append("forrás: ").append(row.getSource());
            if (row.getSourceQualityPct() != null) {
                b.append(" (").append(row.getSourceQualityPct()).append("%)");
            }
        }
        if (row.getHypnogram() != null) {
            if (b.length() > 0) {
                b.append("; ");
            }
            b.append("hypnogram: ").append(row.getHypnogram().bucketMin()).append(' ')
                    .append(row.getHypnogram().stages());
        }
        if (row.getNotes() != null && !row.getNotes().isBlank()) {
            if (b.length() > 0) {
                b.append("; ");
            }
            b.append("megjegyzés: ").append(io.mrkuhne.mezo.feature.companion.service.SensitivityGate.note(areas, row.getNotes()));
        }
        return b.toString();
    }

    /** 7.5 -> "7h 30p", 7.0 -> "7h" (house Hungarian compact hours). */
    private static String hm(BigDecimal hours) {
        int h = hours.intValue();
        int p = (int) Math.round((hours.doubleValue() - h) * 60);
        if (p == 60) {
            return (h + 1) + "h";
        }
        return p == 0 ? h + "h" : h + "h " + p + "p";
    }

    /** scope=sleep-goal (mezo-xixu) — target + bed/wake anchor + regularity band. Bed/wake comes from
     *  {@link SleepAnchorPort#resolve} (the single wake/bed derivation, ungated); target minutes +
     *  regularity band only exist on the {@code SLEEP_GOAL_SWITCH}-gated {@link SleepGoalService},
     *  read defensively via the {@link #sleepGoalService} ObjectProvider — an absent bean degrades to
     *  "nincs adat" rather than a missing-bean Spring startup failure. Otherwise never "nincs adat":
     *  {@code getGoal} composes a config-default ghost when the user never set a goal row. */
    private String renderSleepGoal(UUID userId, ToolContext toolContext) {
        SleepGoalService goalService = sleepGoalService.getIfAvailable();
        if (goalService == null) {
            return "Alvási cél: " + ToolText.NO_DATA;
        }
        SleepGoalResponse goal = goalService.getGoal(userId);
        SleepAnchorPort.SleepAnchor anchor = sleepAnchorPort.resolve(userId);
        int hours = goal.getTargetMinutes() / 60;
        int minutes = goal.getTargetMinutes() % 60;
        StringBuilder b = new StringBuilder("Alvási cél: ").append(hours).append("ó");
        if (minutes > 0) {
            b.append(' ').append(minutes).append('p');
        }
        b.append(" alvás, ébredés ").append(anchor.wake()).append(", lefekvés ").append(anchor.bed())
                .append("; szabályosság ±").append(goal.getRegularityBandMin()).append(" perc");
        ToolContexts.audit(toolContext).addRef("SleepGoal", anchor.wake().toString());
        return b.toString();
    }

    /** scope=checkins (mezo-xixu; every Check-in 2.0 item since mezo-ck2) — each row's answered
     *  items across the day-window, one owner-scoped day read per day, newest day first; an
     *  unanswered item is omitted (a slot with no answers renders "nincs adat", never a
     *  fabricated number). */
    private String renderCheckIns(UUID userId, Integer days, ToolContext toolContext) {
        int d = ToolText.clamp(days, 1, properties.tools().maxWindowDays(), 7);
        LocalDate today = LocalDate.now();
        List<CheckInEntity> rows = new ArrayList<>();
        for (int i = 0; i < d; i++) {
            rows.addAll(checkInRepository.findByCreatedByAndDateOrderBySlotTime(userId, today.minusDays(i)));
        }
        String header = "Bejelentkezések (utolsó " + d + " nap):";
        if (rows.isEmpty()) {
            return header + " " + ToolText.NO_DATA;
        }
        io.mrkuhne.mezo.feature.companion.service.OpenAreas areas = gate.forMeasurements(toolContext);
        StringBuilder b = new StringBuilder(header);
        for (CheckInEntity c : rows) {
            b.append('\n').append(c.getDate()).append(' ').append(c.getSlotTime()).append(": ");
            // Check-in 2.0 (mezo-ck2): every answered item through the shared CheckInText — the
            // same line the snapshot and the daily summary print; NULL = omitted, never defaulted.
            String values = CheckInText.render(c);
            b.append(values.isEmpty() ? ToolText.NO_DATA : values);
            if (c.getNote() != null && !c.getNote().isBlank()) {
                b.append("; jegyzet: ").append(io.mrkuhne.mezo.feature.companion.service.SensitivityGate.note(areas, c.getNote()));
            }
        }
        rows.stream().limit(5).forEach(c ->
                ToolContexts.audit(toolContext).addRef("CheckIn", c.getDate().toString()));
        return b.toString();
    }
}
