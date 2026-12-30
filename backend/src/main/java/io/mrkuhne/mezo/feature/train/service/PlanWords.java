package io.mrkuhne.mezo.feature.train.service;

import io.mrkuhne.mezo.feature.train.entity.PlannedSkipEntity.Kind;
import io.mrkuhne.mezo.feature.train.entity.PlannedSkipEntity.Reason;
import io.mrkuhne.mezo.feature.train.entity.RecoveryPeriodEntity.Estimate;

/** The Hungarian words of the plan's own states: what was skipped, why, and how long a recovery may take. */
public final class PlanWords {

    private PlanWords() {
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
