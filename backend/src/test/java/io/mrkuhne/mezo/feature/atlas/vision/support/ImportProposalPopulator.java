package io.mrkuhne.mezo.feature.atlas.vision.support;

import io.mrkuhne.mezo.feature.atlas.vision.entity.ImportProposalEntity;
import io.mrkuhne.mezo.feature.atlas.vision.model.HistoryEntry;
import io.mrkuhne.mezo.feature.atlas.vision.model.ProposalCodec;
import io.mrkuhne.mezo.feature.atlas.vision.model.ProposalField;
import io.mrkuhne.mezo.feature.atlas.vision.model.ProposalSource;
import io.mrkuhne.mezo.feature.atlas.vision.repository.ImportProposalRepository;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.test.context.TestComponent;

/** Test data factory for the import proposal aggregate (one populator per aggregate). */
@TestComponent
@RequiredArgsConstructor
public class ImportProposalPopulator {

    private final ImportProposalRepository repository;
    private final ProposalCodec codec;

    /** A draft with one writable weight field, expiring at {@code expiresAt}. */
    public ImportProposalEntity createDraftWeight(UUID owner, LocalDate on, double kg, Instant expiresAt) {
        ProposalField f = new ProposalField("f1", "weight", "Weight", 1, String.valueOf(kg), "kg", kg, "kg", on, false, false,
            true, "parsed_table", 0.9, 0.9, "parsed_table", false, null, null, true, false, true, null);
        ImportProposalEntity e = new ImportProposalEntity();
        e.setCreatedBy(owner);
        e.setKind("measurement_table");
        e.setStatus("draft");
        e.setSource(codec.write(new ProposalSource("seed.csv", "text/csv", 10, "a".repeat(64), Instant.parse("2026-12-01T08:00:00Z"))));
        e.setSourceSha256("a".repeat(64));
        e.setFields(codec.write(List.of(f)));
        e.setDuplicates("[]");
        e.setWarnings("[]");
        e.setTarget("weight_log");
        e.setHistory(codec.write(List.of(new HistoryEntry("draft", Instant.parse("2026-12-01T08:00:00Z")))));
        e.setExpiresAt(expiresAt);
        e.setUpdatedAt(Instant.parse("2026-12-01T08:00:00Z"));
        return repository.saveAndFlush(e);
    }
}
