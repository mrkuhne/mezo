package io.mrkuhne.mezo.feature.companion.repository;

import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.jdbc.core.namedparam.MapSqlParameterSource;
import org.springframework.jdbc.core.namedparam.NamedParameterJdbcTemplate;
import org.springframework.stereotype.Repository;

/**
 * Atlas 4.1 (mezo-r36n9.485.12): forgetting in {@code ai_message.context_manifest}. The manifest holds no text, but a
 * forgotten row's id and hash go too. Runs whatever the switches say: a manifest may be left from when they were on.
 */
@Repository
@RequiredArgsConstructor
public class ContextManifestRepository {

    private static final String REMOVE = """
            update ai_message m set context_manifest = jsonb_set(m.context_manifest, '{items}',
                (select coalesce(jsonb_agg(t.i order by t.n), '[]'::jsonb)
                   from jsonb_array_elements(m.context_manifest -> 'items') with ordinality t(i, n) where not (%1$s)))
             where m.created_by = :owner and m.context_manifest is not null
               and exists (select 1 from jsonb_array_elements(m.context_manifest -> 'items') t(i) where %1$s)
            """;
    private static final String FACT = "t.i ->> 'kind' = 'knowledge_fact' and t.i ->> 'id' = :fact";
    /** Its row, or the memory made of it, is no longer there (a superseded one is only replaced, not forgotten). */
    private static final String GONE = """
            (t.i ->> 'kind' = 'knowledge_fact' and not exists (select 1 from knowledge_fact f
                where f.id = cast(t.i ->> 'id' as uuid) and not f.is_deleted))
            or (t.i ->> 'kind' = 'person' and not exists (select 1 from person p
                where p.id = cast(t.i ->> 'id' as uuid) and not p.is_deleted))
            or (t.i ->> 'memoryItemId' is not null and not exists (select 1 from memory_item mi
                where mi.id = cast(t.i ->> 'memoryItemId' as uuid) and mi.state <> 'suppressed'))
            """;

    private final NamedParameterJdbcTemplate jdbc;

    public int forgetFact(UUID owner, UUID factId) {
        return jdbc.update(REMOVE.formatted(FACT), new MapSqlParameterSource("owner", owner)
                .addValue("fact", factId.toString()));
    }

    public int removeGone(UUID owner) {
        return jdbc.update(REMOVE.formatted(GONE), new MapSqlParameterSource("owner", owner));
    }
}
