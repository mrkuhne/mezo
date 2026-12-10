package io.mrkuhne.mezo.feature.auth.service;

/**
 * The batch half of "Most ne tanulj" (mezo-rrjxe): ONE SQL predicate that excludes paused
 * material, composed by every native look-back query - the
 * {@code MemorySourceVisibilitySql.forgottenTurn} idiom. Nobody re-derives the interval maths.
 */
public final class LearningPauseSql {

    private LearningPauseSql() {
    }

    /** True for rows of {@code alias} (needs {@code created_by}, {@code created_at}) that were NOT
     *  created inside any pause interval of their owner. */
    public static String notPaused(String alias) {
        return " not " + paused(alias, alias + ".created_at") + " ";
    }

    /** True when {@code tsExpr} of a row of {@code alias} (needs {@code created_by}) falls inside any pause
     *  interval of the row's owner. */
    public static String paused(String alias, String tsExpr) {
        return "exists (select 1 from learning_pause lp where lp.created_by = " + alias + ".created_by"
                + " and lp.is_deleted = false and " + tsExpr + " >= lp.started_at"
                + " and " + tsExpr + " < coalesce(lp.ended_at, lp.planned_end_at, 'infinity'::timestamptz))";
    }
}
