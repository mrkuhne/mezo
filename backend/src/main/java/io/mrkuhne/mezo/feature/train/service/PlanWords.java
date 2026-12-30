package io.mrkuhne.mezo.feature.train.service;

import io.mrkuhne.mezo.feature.train.entity.PlannedSkipEntity.Kind;
import io.mrkuhne.mezo.feature.train.entity.PlannedSkipEntity.Reason;
import io.mrkuhne.mezo.feature.train.entity.RecoveryPeriodEntity.Estimate;
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;

/** The Hungarian words of the plan's own states: what was skipped, why, and how long a recovery may take. */
public final class PlanWords {

    private static final int WEEK_DAYS = 7;

    private PlanWords() {
    }

    /** "P1 meso, 3/6. hét": counted from the start day, because the stored week number can lag behind. */
    static String blockWeek(String title, LocalDate start, Integer weeks, LocalDate asOf) {
        if (start == null || weeks == null || weeks <= 0) {
            return title;
        }
        long week = Math.clamp(ChronoUnit.DAYS.between(start, asOf) / WEEK_DAYS + 1, 1, weeks);
        return title + ", " + week + "/" + weeks + ". hét";
    }

    public static String kind(Kind kind) {
        return switch (kind) {
            case GYM -> "edzés";
            case SPORT -> "sport";
            case RUN -> "futás";
            case MEAL -> "étkezés";
        };
    }

    /** Null when the owner gave no reason. */
    public static String reason(Reason reason) {
        return reason == null ? null : switch (reason) {
            case ILLNESS -> "beteg";
            case STOMACH -> "gyomorrontás";
            case INJURY -> "sérülés";
            case TRAVEL -> "úton van";
            case TIRED -> "fáradt";
            case NO_TIME -> "nincs ideje";
            case NO_MOOD -> "nincs kedve";
            case NOT_HUNGRY -> "nem éhes";
            case OTHER -> "egyéb";
            case KAPACITAS -> "kevés kapacitás";
            case NONE -> null;
        };
    }

    public static String estimate(Estimate estimate) {
        return estimate == null ? null : switch (estimate) {
            case TODAY -> "csak ma";
            case FEW_DAYS -> "2–3 nap";
            case WEEK -> "kb. egy hét";
            case UNKNOWN -> "nem tudni, meddig";
        };
    }
}
