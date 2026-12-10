package io.mrkuhne.mezo.feature.auth.service;

/**
 * The batch half of "Most ne tanulj" (mezo-rrjxe): ONE SQL predicate that excludes paused
 * material, composed by every native look-back query - the
 * {@code MemorySourceVisibilitySql.forgottenTurn} idiom. Nobody re-derives the interval maths.
 */
public final class LearningPauseSql {

    private LearningPauseSql() {
    }

    /** True for rows of {@code table} (aliased {@code alias}; needs {@code id}, {@code created_by}, {@code created_at})
     *  that were neither created inside a pause interval of their owner NOR edited (text) during one - the edit
     *  marks live in {@code learning_pause_taint}, written by a database trigger. */
    public static String notPaused(String alias, String table) {
        return " not " + pausedOrTainted(alias, table, alias + ".created_at") + " ";
    }

    /** The positive form of {@link #notPaused}: {@code tsExpr} inside a pause, or the row is tainted. */
    public static String pausedOrTainted(String alias, String table, String tsExpr) {
        return "(" + paused(alias, tsExpr) + " or " + tainted(alias, table) + ")";
    }

    /** True when the row of {@code table} had its text written during a pause after it was created. */
    public static String tainted(String alias, String table) {
        return "exists (select 1 from learning_pause_taint lt where lt.source_kind = '" + table
                + "' and lt.source_id = " + alias + ".id)";
    }

    /** {@code ai_message} variant: the row itself OR the user message it answers falls inside a pause (a pause
     *  that ends while the answer is generated must not let the turn through). */
    public static String turnPaused(String alias) {
        return "(" + paused(alias, alias + ".created_at") + " or coalesce((select " + paused("pu", "pu.created_at")
                + " from ai_message pu where pu.created_by = " + alias + ".created_by and pu.conversation_id = "
                + alias + ".conversation_id and not pu.is_deleted and pu.role = 'user' and pu.created_at <= "
                + alias + ".created_at order by pu.created_at desc, pu.id limit 1), false))";
    }

    /** True when {@code tsExpr} of a row of {@code alias} (needs {@code created_by}) falls inside any pause
     *  interval of the row's owner. */
    public static String paused(String alias, String tsExpr) {
        return "exists (select 1 from learning_pause lp where lp.created_by = " + alias + ".created_by"
                + " and lp.is_deleted = false and " + tsExpr + " >= lp.started_at"
                + " and " + tsExpr + " < coalesce(lp.ended_at, lp.planned_end_at, 'infinity'::timestamptz))";
    }
}
