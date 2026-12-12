package io.mrkuhne.mezo.feature.chataction.service;

import io.mrkuhne.mezo.api.dto.DietSettingsPreviewResponse;
import io.mrkuhne.mezo.api.dto.DietSettingsResponse;
import io.mrkuhne.mezo.api.dto.FuelSettingsResponse;
import io.mrkuhne.mezo.api.dto.SeasonResponse;
import io.mrkuhne.mezo.api.dto.SetDietSettingsRequest;
import io.mrkuhne.mezo.api.dto.SetFuelSettingsRequest;
import io.mrkuhne.mezo.feature.chataction.config.ChatActionsEnabled;
import io.mrkuhne.mezo.feature.fuel.service.FuelSettingsService;
import io.mrkuhne.mezo.feature.nutrition.service.DietSettingsService;
import io.mrkuhne.mezo.feature.nutrition.service.Sensitivity;
import io.mrkuhne.mezo.feature.nutrition.service.SensitivityLevel;
import io.mrkuhne.mezo.feature.nutrition.service.SensitivityProfile;
import io.mrkuhne.mezo.feature.nutrition.service.SensitivityService;
import io.mrkuhne.mezo.feature.season.service.SeasonApiService;
import java.time.LocalTime;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Objects;
import java.util.Optional;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.stereotype.Component;
import tools.jackson.core.type.TypeReference;
import tools.jackson.databind.ObjectMapper;

/**
 * His food settings: {@code {rows: [{label, from, to}], effect?, change, weakens?, ask?, warning?}}. Only what he named
 * changes, the rest is written back as it is. Easing a sensitivity ({@code weakens}) is a card of its own, which the phone
 * asks about a second time: everything Boop recommends leans on that list.
 */
@Component
@RequiredArgsConstructor
@ChatActionsEnabled
public class FoodSettingsActionHandler implements ChatActionHandler {

    private static final List<String> CHANGES = List.of("style", "proteinTier", "mealsPerDay", "caffeineCutoff", "sensitivity", "level");
    private static final String NO_LIMIT = "none";
    private static final Map<String, String> STYLE = Map.of("balanced", "Kiegyensúlyozott", "low_fat", "Alacsony zsír",
        "low_carb", "Alacsony szénhidrát", "high_carb", "Magas szénhidrát", "high_protein", "Magas fehérje", "keto", "Keto",
        "custom", "Egyéni");
    private static final Map<String, String> TIER = Map.of("low", "Alacsony", "moderate", "Mérsékelt", "high", "Magas");
    private static final Map<SensitivityLevel, String> LEVEL = Map.of(SensitivityLevel.ALLERGY, "Allergia",
        SensitivityLevel.INTOLERANCE, "Intolerancia", SensitivityLevel.AVOID, "Kerülöm");
    private static final Map<String, String> ALLERGEN = Map.ofEntries(Map.entry("gluten", "Glutén"),
        Map.entry("crustaceans", "Rákfélék"), Map.entry("eggs", "Tojás"), Map.entry("fish", "Hal"),
        Map.entry("peanuts", "Földimogyoró"), Map.entry("soybeans", "Szója"), Map.entry("milk", "Tej"),
        Map.entry("nuts", "Diófélék"), Map.entry("celery", "Zeller"), Map.entry("mustard", "Mustár"),
        Map.entry("sesame", "Szezám"), Map.entry("sulphites", "Szulfitok"), Map.entry("lupin", "Csillagfürt"),
        Map.entry("molluscs", "Puhatestűek"));
    private static final TypeReference<LinkedHashMap<String, Object>> MAP = new TypeReference<>() {
    };

    private final ObjectProvider<DietSettingsService> diets;
    private final ObjectProvider<FuelSettingsService> fuels;
    private final SensitivityService sensitivities;
    private final SeasonApiService seasons;
    private final ObjectMapper objectMapper;

    @Override
    public String type() {
        return "food_settings";
    }

    @Override
    @SuppressWarnings("unchecked")
    public Map<String, Object> prepare(UUID owner, Map<String, Object> input) {
        Map<String, Object> from = input.get("change") instanceof Map<?, ?> m ? (Map<String, Object>) m : input;
        Map<String, Object> change = new LinkedHashMap<>();
        CHANGES.stream().filter(k -> new ActionPayload(from).has(k)).forEach(k -> change.put(k, from.get(k)));
        if (change.isEmpty()) {
            throw ChatActionErrors.field("style");
        }
        ActionPayload c = new ActionPayload(change);
        List<Map<String, Object>> rows = new ArrayList<>();
        String effect = null;
        if (touchesDiet(c)) {
            if (rutinSetsFood(owner)) {
                throw ChatActionErrors.stale("CHAT_ACTION_RUTIN_SETS_FOOD");
            }
            DietSettingsResponse now = diet().getSettings(owner);
            SetDietSettingsRequest to = diet(now, c);
            row(rows, "Étrendi stílus", STYLE.get(now.getSplitPreset().getValue()), STYLE.get(to.getSplitPreset().getValue()));
            row(rows, "Fehérje", tier(now.getProteinTier().getValue(), now.getProteinGkgX10()), tier(to.getProteinTier().getValue(), to.getProteinGkgX10()));
            effect = effect(diet().previewSettings(owner, diet(now, new ActionPayload(Map.of()))), diet().previewSettings(owner, to));
        }
        if (touchesFuel(c)) {
            FuelSettingsResponse now = fuel().getSettings(owner);
            SetFuelSettingsRequest to = fuel(now, c);
            row(rows, "Étkezések naponta", String.valueOf(now.getMealsPerDay()), String.valueOf(to.getMealsPerDay()));
            row(rows, "Utolsó kávé", now.getCaffeineCutoff(), to.getCaffeineCutoff());
            if (effect == null && !now.getMealsPerDay().equals(to.getMealsPerDay())) {
                effect = "A napi kereted nem változik, csak másképp oszlik el.";
            }
        }
        boolean weakens = false;
        String what = null;
        if (c.has("sensitivity") || c.has("level")) {
            SensitivityProfile now = sensitivities.profile(owner);
            String key = key(now, c.requireText("sensitivity"));
            change.put("sensitivity", key);
            SensitivityLevel old = level(now, key);
            SensitivityLevel to = level(c);
            what = name(key);
            row(rows, what, limit(old), limit(to));
            weakens = old != null && (to == null || to.ordinal() > old.ordinal());
        }
        if (rows.isEmpty()) {
            throw ChatActionErrors.stale("CHAT_ACTION_NOTHING_CHANGES");
        }
        if (weakens && (touchesDiet(c) || touchesFuel(c))) {
            throw ChatActionErrors.stale("CHAT_ACTION_SENSITIVITY_ALONE");
        }
        if (weakens && input.containsKey("change") && !Boolean.TRUE.equals(input.get("weakens"))) {
            throw ChatActionErrors.stale(ChatActionErrors.DAY_PASSED); // tightened elsewhere since: the phone asked no second time
        }
        return ActionPayload.of("rows", rows, "effect", effect, "change", change, "weakens", weakens ? Boolean.TRUE : null,
            "ask", weakens ? "Biztosan enyhíted ezt: " + what + "?" : null,
            "warning", weakens ? "Ezután Boop olyan ételt is ajánlhat, amelyben ez benne van: " + what.toLowerCase(Locale.ROOT) + "." : null);
    }

    private static boolean touchesDiet(ActionPayload c) {
        return c.has("style") || c.has("proteinTier");
    }

    private static boolean touchesFuel(ActionPayload c) {
        return c.has("mealsPerDay") || c.has("caffeineCutoff");
    }

    private static void row(List<Map<String, Object>> rows, String label, String from, String to) {
        if (!Objects.equals(from, to)) {
            rows.add(CardWords.change(label, from, to));
        }
    }

    private static String tier(String tier, Integer gkgX10) {
        return gkgX10 == null ? TIER.get(tier) : CardWords.number(java.math.BigDecimal.valueOf(gkgX10, 1)) + " g/testsúlykg";
    }

    private static String effect(DietSettingsPreviewResponse now, DietSettingsPreviewResponse to) {
        List<String> parts = new ArrayList<>();
        part(parts, now.getKcal(), to.getKcal(), "kcal");
        part(parts, now.getProteinG(), to.getProteinG(), "g fehérje");
        part(parts, now.getCarbsG(), to.getCarbsG(), "g szénhidrát");
        part(parts, now.getFatG(), to.getFatG(), "g zsír");
        return parts.isEmpty() ? null : "Ma: " + String.join(", ", parts);
    }

    private static void part(List<String> parts, Integer from, Integer to, String unit) {
        if (!Objects.equals(from, to)) {
            parts.add(from + " → " + to + " " + unit);
        }
    }

    private boolean rutinSetsFood(UUID owner) {
        return seasons.list(owner).stream().filter(s -> s.getStatus() == SeasonResponse.StatusEnum.ACTIVE)
            .anyMatch(s -> s.getDraft() != null && s.getDraft().getRutin() != null && s.getDraft().getRutin().getMacroStyle() != null);
    }

    private DietSettingsService diet() {
        return Optional.ofNullable(diets.getIfAvailable()).orElseThrow(ChatActionErrors::unavailable);
    }

    private FuelSettingsService fuel() {
        return Optional.ofNullable(fuels.getIfAvailable()).orElseThrow(ChatActionErrors::unavailable);
    }

    // --- the asked change on the whole setting ---

    /** A named tier replaces his own g/kg number, which would otherwise keep winning over it. */
    private static SetDietSettingsRequest diet(DietSettingsResponse now, ActionPayload c) {
        String style = c.has("style") ? c.text("style") : now.getSplitPreset().getValue();
        String tier = c.has("proteinTier") ? c.text("proteinTier") : now.getProteinTier().getValue();
        if (!STYLE.containsKey(style) || c.has("style") && "custom".equals(style)) {
            throw ChatActionErrors.field("style");
        }
        if (!TIER.containsKey(tier)) {
            throw ChatActionErrors.field("proteinTier");
        }
        boolean custom = "custom".equals(style);
        return SetDietSettingsRequest.builder()
            .splitPreset(SetDietSettingsRequest.SplitPresetEnum.fromValue(style))
            .proteinPctX10(custom ? now.getProteinPctX10() : null).carbsPctX10(custom ? now.getCarbsPctX10() : null)
            .fatPctX10(custom ? now.getFatPctX10() : null)
            .proteinTier(SetDietSettingsRequest.ProteinTierEnum.fromValue(tier))
            .proteinGkgX10(c.has("proteinTier") ? null : now.getProteinGkgX10())
            .waterMl(now.getWaterMl()).fiberG(now.getFiberG()).dayTypeShiftKcal(now.getDayTypeShiftKcal())
            .learningEnabled(now.getLearningEnabled()).build();
    }

    private static SetFuelSettingsRequest fuel(FuelSettingsResponse now, ActionPayload c) {
        Integer meals = c.integer("mealsPerDay", 3, 6);
        LocalTime coffee = c.time("caffeineCutoff");
        return new SetFuelSettingsRequest().mealsPerDay(meals == null ? now.getMealsPerDay() : meals)
            .caffeineCutoff(coffee == null ? now.getCaffeineCutoff() : coffee.truncatedTo(ChronoUnit.MINUTES).toString());
    }

    /** The key he has it under, an EU-14 key, or his own word. */
    private static String key(SensitivityProfile now, String said) {
        String key = said.strip().toLowerCase(Locale.ROOT);
        if (key.length() > 40) {
            throw ChatActionErrors.field("sensitivity");
        }
        if (level(now, key) != null || ALLERGEN.containsKey(key)) {
            return key;
        }
        return EntryWords.find(said, now.items(), s -> name(s.key())).stream().findFirst().map(Sensitivity::key)
            .or(() -> EntryWords.find(said, List.copyOf(ALLERGEN.entrySet()), Map.Entry::getValue).stream().findFirst().map(Map.Entry::getKey))
            .orElse(key);
    }

    private static String name(String key) {
        return ALLERGEN.getOrDefault(key, key.substring(0, 1).toUpperCase(Locale.ROOT) + key.substring(1));
    }

    private static SensitivityLevel level(SensitivityProfile profile, String key) {
        return profile.items().stream().filter(s -> s.key().equals(key)).map(Sensitivity::level).findFirst().orElse(null);
    }

    private static SensitivityLevel level(ActionPayload c) {
        String level = c.requireText("level").toLowerCase(Locale.ROOT);
        if (NO_LIMIT.equals(level)) {
            return null;
        }
        return LEVEL.keySet().stream().filter(l -> l.wire().equals(level)).findFirst().orElseThrow(() -> ChatActionErrors.field("level"));
    }

    private static String limit(SensitivityLevel level) {
        return level == null ? "Nincs korlátozás" : LEVEL.get(level);
    }

    // --- write and take back ---

    @Override
    public Map<String, Object> execute(UUID owner, UUID ref, Map<String, Object> payload) {
        ActionPayload c = new ActionPayload(objectMapper.convertValue(payload.get("change"), MAP));
        Map<String, Object> undo = new LinkedHashMap<>();
        if (touchesDiet(c)) {
            DietSettingsResponse now = diet().getSettings(owner);
            undo.put("diet", map(diet(now, new ActionPayload(Map.of()))));
            undo.put("dietState", diet().setSettings(owner, diet(now, c)).toString());
        }
        if (touchesFuel(c)) {
            FuelSettingsResponse now = fuel().getSettings(owner);
            undo.put("fuel", map(fuel(now, new ActionPayload(Map.of()))));
            undo.put("fuelState", fuel().setSettings(owner, fuel(now, c)).toString());
        }
        if (c.has("sensitivity")) {
            SensitivityProfile now = sensitivities.profile(owner);
            undo.put("sensitivities", now.items().stream().map(this::map).toList());
            undo.put("sensitivityState", sensitivities.save(owner, eased(now, c.requireText("sensitivity"), level(c))).items().toString());
        }
        return undo;
    }

    private Map<String, Object> map(Object o) {
        Map<String, Object> m = objectMapper.convertValue(o, MAP);
        m.values().removeIf(Objects::isNull);
        return m;
    }

    /** The profile with this one entry at the new level (or gone); his note and every other entry stay. */
    private static SensitivityProfile eased(SensitivityProfile now, String key, SensitivityLevel to) {
        List<Sensitivity> items = new ArrayList<>();
        boolean had = false;
        for (Sensitivity s : now.items()) {
            if (!s.key().equals(key)) {
                items.add(s);
            } else if (to != null) {
                had = true;
                items.add(new Sensitivity(key, to, s.note()));
            }
        }
        if (to != null && !had) {
            items.add(new Sensitivity(key, to, null));
        }
        return new SensitivityProfile(items, now.novaRule());
    }

    /** All of it or none: one setting he changed since keeps the whole card. */
    @Override
    public void undo(UUID owner, Map<String, Object> payload, Map<String, Object> undo) {
        SensitivityProfile profile = undo.containsKey("sensitivities") ? sensitivities.profile(owner) : null;
        if (undo.containsKey("diet") && !diet().getSettings(owner).toString().equals(undo.get("dietState"))
            || undo.containsKey("fuel") && !fuel().getSettings(owner).toString().equals(undo.get("fuelState"))
            || profile != null && !profile.items().toString().equals(undo.get("sensitivityState"))) {
            throw ChatActionErrors.changed();
        }
        if (undo.containsKey("diet")) {
            diet().setSettings(owner, objectMapper.convertValue(undo.get("diet"), SetDietSettingsRequest.class));
        }
        if (undo.containsKey("fuel")) {
            fuel().setSettings(owner, objectMapper.convertValue(undo.get("fuel"), SetFuelSettingsRequest.class));
        }
        if (profile != null) {
            List<Sensitivity> before = new ActionPayload(undo).list("sensitivities").stream()
                .map(m -> objectMapper.convertValue(m, Sensitivity.class)).toList();
            sensitivities.save(owner, new SensitivityProfile(before, profile.novaRule()));
        }
    }

    /** One card per sensitivity, one for the rest. */
    @Override
    public boolean sameThing(Map<String, Object> a, Map<String, Object> b) {
        return Objects.equals(subject(a), subject(b));
    }

    private static Object subject(Map<String, Object> payload) {
        return payload.get("change") instanceof Map<?, ?> m ? m.get("sensitivity") : null;
    }

    @Override
    public String line(Map<String, Object> p) {
        return "étrendi beállítás: " + CardWords.changes(p) + (p.get("effect") == null ? "" : "; " + p.get("effect"))
            + (p.get("warning") == null ? "" : "; " + p.get("warning"));
    }
}
