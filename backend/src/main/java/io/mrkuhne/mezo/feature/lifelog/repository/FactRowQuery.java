package io.mrkuhne.mezo.feature.lifelog.repository;

import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import java.util.UUID;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/**
 * Whether a fact somebody cited is still there (mezo-r36n9.585): the tables are the ones its kind names, so a new kind
 * of fact can be cited without a line here.
 */
@Repository
@RequiredArgsConstructor
public class FactRowQuery {

    private final JdbcClient jdbc;

    public boolean exists(UUID user, FactType type, UUID sourceId) {
        String rows = type.tables().stream()
            .map(table -> "select 1 from " + table + " where id = :id and created_by = :user and not is_deleted")
            .collect(Collectors.joining(" union all "));
        return jdbc.sql("select exists (" + rows + ")").param("id", sourceId).param("user", user)
            .query(Boolean.class).single();
    }
}
