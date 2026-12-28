package io.mrkuhne.mezo.feature.meal.service;

import io.mrkuhne.mezo.feature.nutrition.entity.MealBreakdownJson;
import io.mrkuhne.mezo.feature.nutrition.entity.MealBreakdownJson.Dimension;
import io.mrkuhne.mezo.feature.nutrition.service.DailyTargets;
import io.mrkuhne.mezo.feature.nutrition.service.MacroDirection;
import io.mrkuhne.mezo.feature.nutrition.service.MealRole;
import io.mrkuhne.mezo.feature.nutrition.service.Sensitivity;
import io.mrkuhne.mezo.feature.nutrition.service.SensitivityLevel;
import io.mrkuhne.mezo.feature.nutrition.service.SensitivityProfile;
import io.mrkuhne.mezo.feature.train.service.RecoveryFuelMode;
import io.mrkuhne.mezo.feature.train.service.WorkoutWindowQueryService.Window;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.LocalTime;
import java.util.List;
import java.util.UUID;
import java.util.stream.Collectors;

/**
 * Pure prompt assembly for {@link MealCoachService} (mezo-mr4n) — no Spring, no DB, so the
 * prompt's CONTENT (which is the real contract with the model) is unit-testable.
 *
 * <p>The honesty rule of the whole coach layer lives here: every meal block carries the day state
 * as of THAT meal's log time, never "now". That is what makes a verdict cacheable — the same meal
 * always produces the same prompt, so a breakfast read back in the evening is still judged against
 * the morning's numbers (spec §4).
 *
 * <p>A napi célok a GOAL-tudatos {@link DailyTargets}-ből jönnek (mezo-jcpt.19), nem a statikus
 * mezo.nutrition configból: cut alatt a próza korábban 3100 kcal-t idézhetett, miközben a
 * pontszám ~1500-hoz mért.
 */
final class MealCoachPrompt {

    private MealCoachPrompt() {
    }

    /**
     * One meal to narrate. {@code kcalBefore}/{@code pBefore}/{@code cBefore}/{@code fBefore} are
     * the day's totals BEFORE this meal; {@code indexInDay} is 1-based.
     */
    record MealBlock(UUID mealId, String name, String slot, LocalTime loggedAt, int indexInDay,
                     MealBreakdownJson breakdown, MealRole role,
                     BigDecimal kcalBefore, BigDecimal pBefore, BigDecimal cBefore,
                     BigDecimal fBefore, List<MealCoachStore.ItemLine> items) {

        /** The pre-glucose shape (no item lines) — the prompt then simply omits the TÉTELEK block. */
        MealBlock(UUID mealId, String name, String slot, LocalTime loggedAt, int indexInDay,
                  MealBreakdownJson breakdown, MealRole role,
                  BigDecimal kcalBefore, BigDecimal pBefore, BigDecimal cBefore, BigDecimal fBefore) {
            this(mealId, name, slot, loggedAt, indexInDay, breakdown, role, kcalBefore, pBefore,
                cBefore, fBefore, List.of());
        }
    }

    /**
     * The day's Fuel state beyond the plain targets (Kihagyás S3): the kímélő-mód fuel mode
     * ({@code null} = a normal day) and the kcal of skipped meals, which leave the day's budget.
     */
    record DayFuel(RecoveryFuelMode mode, int skippedKcal) {
        static final DayFuel NONE = new DayFuel(null, 0);
    }

    static String userMessage(LocalDate date, DailyTargets targets,
                              List<Window> workouts, List<MealBlock> meals) {
        return userMessage(date, targets, workouts, meals, null);
    }

    /**
     * With the PERSON block (owner, 2026-09-26) — the body, goal, sleep, medication and check-ins
     * that shape a glucose response. {@code person} null = omitted (no reader in the caller).
     */
    static String userMessage(LocalDate date, DailyTargets targets, List<Window> workouts,
                              List<MealBlock> meals, MealCoachContextReader.PersonContext person) {
        return userMessage(date, targets, workouts, meals, person, DayFuel.NONE);
    }

    static String userMessage(LocalDate date, DailyTargets targets, List<Window> workouts,
                              List<MealBlock> meals, MealCoachContextReader.PersonContext person,
                              DayFuel fuel) {
        boolean guidance = fuel.mode() == RecoveryFuelMode.GUIDANCE;
        StringBuilder sb = new StringBuilder();
        sb.append("NAP: ").append(date).append('\n');
        if (guidance) {
            sb.append("KÍMÉLŐ MÓD: ma nincs kalóriacél. Ne számolj hátralévő keretet; könnyű, jól "
                + "tolerálható ételt javasolj, folyadékkal.\n");
        } else {
            sb.append("NAPI CÉLOK: ").append(targets.kcal()).append(" kcal · P ").append(targets.p())
              .append("g · C ").append(targets.c()).append("g · F ").append(targets.f()).append("g\n");
            if (fuel.mode() == RecoveryFuelMode.ESTIMATE) {
                sb.append("A keret ma csak tájékoztató (utazás).\n");
            }
        }

        sb.append("MAI EDZÉSEK: ");
        if (workouts.isEmpty()) {
            sb.append("nincs\n");
        } else {
            sb.append('\n');
            for (Window w : workouts) {
                sb.append("- ").append(w.start()).append('-').append(w.end())
                  .append(" · ").append(w.kind());
                if (w.label() != null && !w.label().isBlank()) {
                    sb.append(" · ").append(w.label());
                }
                sb.append(w.done() ? " · megvolt" : " · tervezett").append('\n');
            }
        }

        if (person != null) {
            appendPerson(sb, person);
        }

        for (MealBlock m : meals) {
            appendMeal(sb, targets, m, fuel, person == null ? null : person.sensitivity());
            if (person != null) {
                appendCheckIns(sb, MealCoachContextReader.upTo(person.checkIns(),
                    m.loggedAt().toString().substring(0, 5)));
            }
        }
        return sb.toString();
    }

    /** Who eats — every field "nincs adat" when unknown; a gap is never a default person. */
    private static void appendPerson(StringBuilder sb, MealCoachContextReader.PersonContext p) {
        sb.append("\nA FELHASZNÁLÓ (a vércukor-tippekhez):\n");
        sb.append("- test: nem ").append(orNa("M".equals(p.sex()) ? "férfi" : "F".equals(p.sex()) ? "nő" : null))
          .append(" · életkor ").append(p.age() == null ? "nincs adat" : p.age() + " év")
          .append(" · magasság ").append(unit(p.heightCm(), " cm"))
          .append(" · testsúly ").append(unit(p.weightKg(), " kg"))
          .append(" · testzsír ").append(unit(p.bodyFatPct(), "%"))
          .append(" · hétköznapi mozgás ").append(orNa(activityLabel(p.activityLevel()))).append('\n');
        sb.append("- cél: ").append(orNa(trajectoryLabel(p.goalTrajectory())));
        if (!p.goalGuards().isEmpty()) {
            sb.append(" (megőrzendő: ").append(String.join(", ", p.goalGuards())).append(')');
        }
        sb.append('\n');
        MealCoachContextReader.Sleep s = p.sleep();
        sb.append("- legutóbbi alvás: ");
        if (s == null) {
            sb.append("nincs adat\n");
        } else {
            sb.append(s.date()).append(" · ").append(unit(s.durationH(), " óra"))
              .append(" · minőség ").append(s.quality() == null ? "nincs adat" : s.quality() + "/10")
              .append(" · felébredések ").append(s.awakenings() == null ? "nincs adat" : s.awakenings())
              .append('\n');
        }
        sb.append("- aktív gyógyszer: ").append(p.medication() == null ? "nincs rögzítve" : p.medication())
          .append('\n');
        appendSensitivities(sb, p.sensitivity());
        appendSeasonRules(sb, p.seasonRules());
    }

    /**
     * Boop B6 Évad S2 (mezo-r36n9.16): the active season's rules (allowed recipes, NOVA rule, day targets) — absent
     * without a season, never a "nincs adat" line (no season is not a gap in the person).
     */
    private static void appendSeasonRules(StringBuilder sb, String rules) {
        if (rules == null || rules.isBlank()) {
            return;
        }
        sb.append("- A RUTIN SZABÁLYAI (ezekhez igazítsd a javaslatot; ha egy étel megszegi, mondd ki kedvesen):\n");
        rules.strip().lines().forEach(l -> sb.append("  ").append(l).append('\n'));
    }

    /**
     * The owner's recorded food sensitivities (Boop B4, spec §7.1) — the ONLY ones the coach may
     * name. {@code null} profile = unknown ("nincs adat"), an empty one = none recorded.
     */
    private static void appendSensitivities(StringBuilder sb, SensitivityProfile profile) {
        if (profile == null) {
            sb.append("- ÉRZÉKENYSÉGEK: nincs adat\n");
            return;
        }
        if (profile.items().isEmpty()) {
            sb.append("- ÉRZÉKENYSÉGEK: nincs rögzítve\n");
            return;
        }
        sb.append("- ÉRZÉKENYSÉGEK (csak ezeket nevezheted meg):\n");
        for (Sensitivity s : profile.items()) {
            sb.append("  - ").append(oneLine(s.key())).append(" · ").append(levelLabel(s.level()));
            if (s.note() != null && !s.note().isBlank()) {
                sb.append(" · ").append(oneLine(s.note()));
            }
            sb.append('\n');
        }
    }

    private static String levelLabel(SensitivityLevel level) {
        return switch (level) {
            case ALLERGY -> "allergia";
            case INTOLERANCE -> "intolerancia";
            case AVOID -> "kerülöm";
        };
    }

    /** Profile text is the owner's own, but it still must not break the prompt's line structure. */
    private static String oneLine(String v) {
        return v.replaceAll("\\s+", " ").strip();
    }

    /**
     * Decision 17: the quiet processed-food line fires only when NOVA 3-4 carry the LARGER part of
     * the meal's kcal (the nova dimension's kcal-weighted stack, scaled by its coverage of the plate), never per ingredient. Exactly half
     * is not "the larger part"; no NOVA data, or the owner's NOVA rule off, is silence.
     */
    static boolean processedDominates(MealBreakdownJson breakdown, SensitivityProfile profile) {
        if (profile == null || profile.novaRule() == null || !profile.novaRule().enabled()
            || breakdown == null || breakdown.dimensions() == null) {
            return false;
        }
        // The stack's pct is of the CLASSIFIED kcal; the plate is what counts, so scale by coverage.
        // Unknown coverage (an old envelope) stays silent.
        return breakdown.dimensions().stream()
            .filter(d -> "nova".equals(d.id()) && d.nova() != null && d.nova().stack() != null
                && d.coverage() != null)
            .anyMatch(d -> d.coverage().doubleValue() * d.nova().stack().stream()
                .filter(r -> r.nova() >= 3).mapToInt(MealBreakdownJson.NovaStackRow::pct).sum() > 50);
    }

    /**
     * The last check-in up to this meal, every answered item (Check-in 2.0, mezo-ck2): stress and
     * a flat day move glucose; hunger, craving (+ kind) and digestion shape what the next plate
     * should be (spec §3.4, §3.4b). An unanswered item is simply absent — never "?" or a default.
     */
    private static void appendCheckIns(StringBuilder sb, List<MealCoachContextReader.CheckIn> upTo) {
        sb.append("Közérzet eddig a pontig: ");
        if (upTo.isEmpty()) {
            sb.append("nincs check-in\n");
            return;
        }
        MealCoachContextReader.CheckIn last = upTo.getLast();
        sb.append(last.slotTime()).append(" · ")
          .append(last.line() == null || last.line().isEmpty() ? "nincs megválaszolt tétel" : last.line())
          .append('\n');
    }

    private static String orNa(String v) {
        return v == null || v.isBlank() ? "nincs adat" : v;
    }

    private static String unit(BigDecimal v, String unit) {
        return v == null ? "nincs adat" : v.stripTrailingZeros().toPlainString() + unit;
    }

    private static String activityLabel(String level) {
        if (level == null) {
            return null;
        }
        return switch (level) {
            case "DESK" -> "ülőmunka";
            case "MIXED" -> "vegyes";
            case "PHYSICAL" -> "fizikai munka";
            default -> level;
        };
    }

    private static String trajectoryLabel(String trajectory) {
        if (trajectory == null) {
            return null;
        }
        return switch (trajectory) {
            case "cut" -> "fogyás (szálkásítás)";
            case "bulk" -> "tömegelés";
            case "maintain" -> "szinten tartás";
            default -> trajectory;
        };
    }

    /** Assumed refined share when no line knows its sugar — the FE `glycemicBand` twin. */
    private static final BigDecimal ASSUMED_SUGAR_SHARE = new BigDecimal("0.3");

    /**
     * The glucose band the app SHOWS for this plate — a byte-for-byte twin of the FE
     * {@code glycemicBand.ts} derivation (load − brake, &lt; 12 low, &lt; 24 mid, else high), so the
     * tips never contradict the box they appear in. The internal index is not printed.
     */
    static String glucoseBand(List<MealCoachStore.ItemLine> items) {
        double c = 0;
        double fiber = 0;
        double p = 0;
        double f = 0;
        Double sugar = null;
        for (MealCoachStore.ItemLine i : items) {
            c += val(i.c());
            fiber += val(i.fiberG());
            p += val(i.p());
            f += val(i.f());
            if (i.sugarG() != null) {
                sugar = (sugar == null ? 0 : sugar) + i.sugarG().doubleValue();
            }
        }
        double s = sugar == null ? c * ASSUMED_SUGAR_SHARE.doubleValue() : sugar;
        double load = c * (0.6 + 0.4 * Math.min(1, s / Math.max(1, c)));
        double index = load - (fiber * 2 + p * 0.25 + f * 0.2);
        String level = index < 12 ? "alacsony" : index < 24 ? "közepes" : "magas";
        return sugar == null ? level + " (a cukor becsült)" : level;
    }

    private static double val(BigDecimal v) {
        return v == null ? 0 : v.doubleValue();
    }

    private static void appendMeal(StringBuilder sb, DailyTargets targets, MealBlock m, DayFuel fuel,
                                   SensitivityProfile sensitivity) {
        sb.append("\n=== ÉTKEZÉS mealId=").append(m.mealId()).append(" ===\n");
        sb.append("Név: ").append(m.name() == null ? "-" : m.name())
          .append(" | slot: ").append(m.slot() == null ? "-" : m.slot())
          .append(" | idő: ").append(m.loggedAt())
          .append(" | a nap ").append(m.indexInDay()).append(". étkezése\n");
        sb.append("Szerep: ").append(roleLabel(m.role())).append('\n');
        sb.append("A NAP ÁLLAPOTA EDDIG A PONTIG: ").append(plain(m.kcalBefore())).append(" kcal · P ")
          .append(plain(m.pBefore())).append("g · C ").append(plain(m.cBefore())).append("g · F ")
          .append(plain(m.fBefore())).append('g');
        if (fuel.mode() != RecoveryFuelMode.GUIDANCE) {
            sb.append(" (marad: ")
              .append(remaining(targets.kcal() - fuel.skippedKcal(), m.kcalBefore())).append(" kcal · P ")
              .append(remaining(targets.p(), m.pBefore())).append("g)");
        }
        sb.append('\n');

        appendShares(sb, targets, m, fuel);
        appendItems(sb, m.items());
        if (processedDominates(m.breakdown(), sensitivity)) {
            sb.append("FELDOLGOZOTTSÁG: ennél az étkezésnél a kalória nagyobb része NOVA 3-4 "
                + "(feldolgozott) tételekből jön — erről legfeljebb egy halk mondat.\n");
        }

        MealBreakdownJson b = m.breakdown();
        sb.append("DETERMINISZTIKUS BONTÁS (0-1, súlyozott) — érték ").append(b.value())
          .append(", megbízhatóság ").append(b.confidence()).append(":\n");
        for (Dimension d : b.dimensions()) {
            appendDimension(sb, d);
        }
        for (Dimension d : b.dimensions()) {
            String direction = "macro".equals(d.id()) ? MacroDirection.of(d.macro()) : null;
            if (direction != null) {
                sb.append("IRÁNY macro: ").append(direction).append('\n');
            }
        }
    }

    /**
     * One dimension line, saying what the numbers can carry (mezo-r36n9.573): an unmeasured dimension has no score,
     * the context sub-scores give way to the facts behind them, and no plant category among only some of the items
     * is unknown, not zero.
     */
    private static void appendDimension(StringBuilder sb, Dimension d) {
        sb.append("- ").append(d.id()).append(" (").append(d.label()).append("): ");
        if (d.weight() != null && d.weight().signum() == 0) {
            sb.append("nincs adat — ").append(d.detail()).append('\n');
            return;
        }
        if ("plant_diversity".equals(d.id()) && d.score() != null && d.score().signum() == 0
            && d.coverage() != null && d.coverage().compareTo(BigDecimal.ONE) < 0) {
            sb.append("nem tudni, van-e benne növény (a tételek egy részéről nincs kategória-adat)\n");
            return;
        }
        sb.append("score ").append(d.score()).append(", súly ").append(d.weight()).append(" — ");
        if ("context".equals(d.id()) && d.context() != null && !d.context().isEmpty()) {
            sb.append(d.context().stream().map(r -> r.label() + ": " + r.value())
                .collect(Collectors.joining("; ")));
        } else {
            sb.append(d.detail());
        }
        sb.append('\n');
    }

    /** This meal against the daily targets, computed here so no share is judged by eye (mezo-r36n9.573). */
    private static void appendShares(StringBuilder sb, DailyTargets targets, MealBlock m, DayFuel fuel) {
        List<MealCoachStore.ItemLine> items = m.items();
        if (fuel.mode() == RecoveryFuelMode.GUIDANCE || items == null || items.isEmpty()
            || targets.kcal() <= 0 || targets.p() <= 0
            || items.stream().anyMatch(i -> i.kcal() == null || i.p() == null)) {
            return;
        }
        double kcal = items.stream().mapToDouble(i -> i.kcal().doubleValue()).sum();
        double p = items.stream().mapToDouble(i -> i.p().doubleValue()).sum();
        sb.append("EZ AZ ÉTKEZÉS A NAPI CÉLBÓL: ").append(Math.round(kcal)).append(" kcal a napi ")
          .append(targets.kcal()).append(" kcal-ból: ").append(share(kcal, targets.kcal()))
          .append(" · fehérje ").append(Math.round(p)).append(" g a napi ").append(targets.p()).append(" g-ból: ")
          .append(share(p, targets.p())).append('\n');
        double dayKcal = kcal + val(m.kcalBefore());
        double dayP = p + val(m.pBefore());
        sb.append("A nap ezzel együtt: ").append(Math.round(dayKcal)).append(" kcal, a napi cél ")
          .append(pct(dayKcal, targets.kcal())).append("%-a; fehérje ").append(Math.round(dayP))
          .append(" g, a cél ").append(pct(dayP, targets.p())).append("%-a.\n");
    }

    private static long pct(double part, int whole) {
        return Math.round(part * 100 / whole);
    }

    private static String share(double part, int whole) {
        long pct = pct(part, whole);
        return pct + "% (" + (pct < 25 ? "kis rész" : pct <= 45 ? "közepes rész" : "nagy rész") + ")";
    }

    /**
     * The plate's own lines — what the glucose tips (owner, 2026-09-26) build on. Unknown sugar /
     * fiber print as "?" rather than 0, so the model never reads a data gap as "sugar-free".
     */
    private static void appendItems(StringBuilder sb, List<MealCoachStore.ItemLine> items) {
        if (items == null || items.isEmpty()) {
            return;
        }
        sb.append("VÉRCUKOR-SÁV (az app számolta, ezt látja a felhasználó): ").append(glucoseBand(items))
          .append('\n');
        sb.append("TÉTELEK (a vércukor-tippekhez):\n");
        for (MealCoachStore.ItemLine i : items) {
            sb.append("- ").append(i.name()).append(' ').append(plain(i.amount()))
              .append(i.unit() == null ? "" : " " + i.unit())
              .append(" · C ").append(plain(i.c())).append("g · ebből cukor ").append(gramOrUnknown(i.sugarG()))
              .append(" · rost ").append(gramOrUnknown(i.fiberG()))
              .append(" · P ").append(plain(i.p())).append('g');
            if (i.f() != null) {
                sb.append(" · F ").append(plain(i.f())).append('g');
            }
            if (i.saturatedFatG() != null) {
                sb.append(" · telített zsír ").append(gramOrUnknown(i.saturatedFatG()));
            }
            if (i.kcal() != null) {
                sb.append(" · ").append(plain(i.kcal())).append(" kcal");
            }
            if (i.nova() != null) {
                sb.append(" · NOVA ").append(i.nova());
            }
            if (i.source() != null) {
                sb.append(" · forrás ").append(i.source());
            }
            sb.append('\n');
        }
        if (items.size() == 1) {
            sb.append("Ez EGY rögzített tétel, bontás nincs: nem tudni, melyik részéből mennyi volt, ezért ne írd, "
                + "hogy a szénhidrát, a zsír vagy a kalória nagyobb része valamelyik részéből jön.\n");
        }
    }

    private static String gramOrUnknown(BigDecimal v) {
        return v == null ? "?" : v.setScale(0, java.math.RoundingMode.HALF_UP).toPlainString() + "g";
    }

    /** The role as the prompt names it — the same tokens the scoring rubric uses. */
    private static String roleLabel(MealRole role) {
        return switch (role) {
            case PRE_WORKOUT -> "pre_workout (edzés előtti üzemanyag-ablak)";
            case POST_WORKOUT -> "post_workout (regenerációs ablak, az edzés megvolt)";
            case STANDARD -> "standard (nincs edzés-kontextus)";
        };
    }

    private static String plain(BigDecimal v) {
        return v == null ? "0" : v.stripTrailingZeros().toPlainString();
    }

    private static String remaining(int target, BigDecimal consumed) {
        BigDecimal left = BigDecimal.valueOf(target)
            .subtract(consumed == null ? BigDecimal.ZERO : consumed).max(BigDecimal.ZERO);
        return left.stripTrailingZeros().toPlainString();
    }
}
