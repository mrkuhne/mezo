package io.mrkuhne.mezo.feature.season.entity;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;

/**
 * A season as the owner plans it — the contract's {@code SeasonDraft} as a plain record, used both as the
 * domain input of the preview / lifecycle services and as the {@code season.draft} / {@code season_revision.draft}
 * jsonb snapshot. Plain record, no Jackson/Hibernate annotations (the {@code @JdbcTypeCode(SqlTypes.JSON)} on the
 * field serializes it via the app {@code ObjectMapper}). Weekdays are 0 = hétfő .. 6 = vasárnap.
 */
public record SeasonDraftJson(
    String title,
    String trajectory,          // cut | bulk | maintain
    BigDecimal targetWeightKg,  // cut / bulk only
    BigDecimal ratePctPerWeek,  // weekly pace in %BW (alternative to kgPerWeek)
    BigDecimal kgPerWeek,       // weekly pace in kg, unsigned
    LocalDate startDate,
    Integer weeks,
    List<Integer> gymDays,
    String gymTime,
    List<SportSlot> sport,
    SleepAnchor sleepAnchor,
    List<UUID> allowedRecipeIds,
    Block block,
    Rutin rutin                 // the Rutin wizard's own choices (mezo-r36n9.317); null for a season before it
) {

    /** The pre-Rutin shape (every caller that does not know the Rutin fields). */
    public SeasonDraftJson(String title, String trajectory, BigDecimal targetWeightKg, BigDecimal ratePctPerWeek,
                           BigDecimal kgPerWeek, LocalDate startDate, Integer weeks, List<Integer> gymDays, String gymTime,
                           List<SportSlot> sport, SleepAnchor sleepAnchor, List<UUID> allowedRecipeIds, Block block) {
        this(title, trajectory, targetWeightKg, ratePctPerWeek, kgPerWeek, startDate, weeks, gymDays, gymTime, sport,
            sleepAnchor, allowedRecipeIds, block, null);
    }

    /**
     * What only the Rutin wizard sets. {@code goalKind}: cut | maintain | lean_bulk | bulk (display + pace presets; the
     * engine's trajectory stays cut | maintain | bulk). {@code nutritionMode}: even | by_day | strong_cycle.
     * {@code sleepMinutes}: his own sleep length instead of the derived need. {@code sessionMinutes}: a gym session's
     * length. {@code gymTimes} / {@code sportDetails}: per-weekday detail the weekly slots do not carry.
     */
    public record Rutin(String goalKind, String nutritionMode, Integer sleepMinutes, Integer sessionMinutes,
                        List<GymTime> gymTimes, List<SportDetail> sportDetails,
                        // the diet-style step (mezo-r36n9.339); macroStyle null = not touched
                        String macroStyle, Integer proteinGkgX10, Integer fatPctX10) {

        public Rutin(String goalKind, String nutritionMode, Integer sleepMinutes, Integer sessionMinutes,
                     List<GymTime> gymTimes, List<SportDetail> sportDetails) {
            this(goalKind, nutritionMode, sleepMinutes, sessionMinutes, gymTimes, sportDetails, null, null, null);
        }
    }

    public record GymTime(Integer dayOfWeek, String time) {
    }

    public record SportDetail(Integer dayOfWeek, String intensity, String kind) {
    }

    /** The Rutin's nutrition mode wire value; null when not a Rutin. */
    public String nutritionMode() {
        return rutin == null ? null : rutin.nutritionMode();
    }

    /** His own sleep length, when the Rutin sets one. */
    public Integer sleepMinutes() {
        return rutin == null ? null : rutin.sleepMinutes();
    }

    /**
     * One weekly sport slot. {@code kind} (training | match) tells whether the draft knows the whole slot: then
     * {@code location} and {@code intensityLabel} are his too, null = none. Without a kind (an older app, an older
     * stored draft) the schedule's own values stay (mezo-r36n9.640).
     */
    public record SportSlot(Integer dayOfWeek, String time, Integer durationMin, String sport, String kind,
                            String location, String intensityLabel) {

        public SportSlot(Integer dayOfWeek, String time, Integer durationMin, String sport) {
            this(dayOfWeek, time, durationMin, sport, null, null, null);
        }
    }

    public record SleepAnchor(String anchor, String time) {
    }

    public record Block(String source, UUID mesocycleId, UUID templateId) {
    }

    /** The same draft holding {@code block} instead. */
    public SeasonDraftJson withBlock(Block block) {
        return new SeasonDraftJson(title, trajectory, targetWeightKg, ratePctPerWeek, kgPerWeek, startDate, weeks, gymDays,
            gymTime, sport, sleepAnchor, allowedRecipeIds, block, rutin);
    }

    /** The same draft allowing these recipes (keeps the block and the Rutin's own choices). */
    public SeasonDraftJson withAllowed(List<UUID> recipeIds) {
        return new SeasonDraftJson(title, trajectory, targetWeightKg, ratePctPerWeek, kgPerWeek, startDate, weeks, gymDays,
            gymTime, sport, sleepAnchor, recipeIds, block, rutin);
    }

    /** {@code startDate + weeks*7 - 1} — the season's last day. */
    public LocalDate endDate() {
        return startDate.plusDays(weeks * 7L - 1);
    }

    public List<Integer> gymDaysOrEmpty() {
        return gymDays == null ? List.of() : gymDays;
    }

    public List<SportSlot> sportOrEmpty() {
        return sport == null ? List.of() : sport;
    }

    public List<UUID> allowedOrEmpty() {
        return allowedRecipeIds == null ? List.of() : allowedRecipeIds;
    }
}
