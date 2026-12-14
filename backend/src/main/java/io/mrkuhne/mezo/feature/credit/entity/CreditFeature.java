package io.mrkuhne.mezo.feature.credit.entity;

/**
 * mezo-r36n9.458: everything a tier limits (spec §4.1) with its default reset period; a tier may override the period
 * ({@code period-override}, Free's weekly Ma evaluation).
 */
public enum CreditFeature {
    /** A chat answer on the smart model. */
    DEEP_ANSWER(Period.MONTH),
    /** A chat answer on the quick model. */
    QUICK_ANSWER(Period.MONTH),
    /** Every other on-demand AI use: meal recognition, recipe import, day review, … */
    BASE_AI(Period.MONTH),
    /** A refresh of Boop's Ma evaluation (Free: the weekly evaluation itself). */
    MA_REFRESH(Period.DAY),
    /** The Szakértők evening council (a background job). */
    COUNCIL(Period.DAY),
    /** The night insight search (a background job). */
    NIGHT_SEARCH(Period.DAY),
    /** The full weekly review (Free gets the short one). */
    WEEKLY_REVIEW(Period.WEEK),
    /** The fact consolidation run (a background job on the tier's cadence). */
    FACT_MERGE(Period.WEEK),
    /** The weekly predictions (a background job). */
    PREDICTION(Period.WEEK),
    /** One mail classified by the AI. */
    MAIL_ITEM(Period.DAY);

    private final Period defaultPeriod;

    CreditFeature(Period defaultPeriod) {
        this.defaultPeriod = defaultPeriod;
    }

    public Period defaultPeriod() {
        return defaultPeriod;
    }
}
