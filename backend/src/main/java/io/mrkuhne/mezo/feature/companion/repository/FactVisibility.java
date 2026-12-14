package io.mrkuhne.mezo.feature.companion.repository;

/** Inclusive effective dates. Callers must also restrict the owner. SQL fragments use internal aliases only. */
public final class FactVisibility {
    private FactVisibility() {}

    static final String CURRENT = " f.deleted = false and f.includeInPrompt = true and f.supersededBy is null"
            + " and (f.validFrom is null or f.validFrom <= :#{@ownerToday.today()})"
            + " and (f.validTo is null or f.validTo >= :#{@ownerToday.today()}) ";

    public static String eligible(String alias, String day) {
        return ("not @.is_deleted and @.include_in_prompt and @.superseded_by is null"
                + " and (@.valid_from is null or @.valid_from <= " + day + ")"
                + " and (@.valid_to is null or @.valid_to >= " + day + ")").replace("@", alias);
    }

    /** Re-check source state even before graph synchronisation has processed a change. */
    public static String node(String alias) {
        return ("(@.source_kind is distinct from 'knowledge_fact' or exists (select 1 from knowledge_fact k"
                + " where k.id = @.source_id and k.created_by = @.created_by and "
                + eligible("k", ":factDay") + "))").replace("@", alias);
    }
}
