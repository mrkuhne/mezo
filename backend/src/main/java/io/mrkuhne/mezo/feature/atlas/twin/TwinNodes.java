package io.mrkuhne.mezo.feature.atlas.twin;

import io.mrkuhne.mezo.api.dto.AtlasEvidenceRef;
import io.mrkuhne.mezo.api.dto.AtlasProvenance;
import io.mrkuhne.mezo.api.dto.AtlasTwinNode;
import io.mrkuhne.mezo.api.dto.AtlasUncertainty;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.Instant;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.time.ZoneId;
import java.time.ZoneOffset;
import java.util.ArrayList;
import java.util.List;
import java.util.Set;

/** Small builders shared by the sources so every node is shaped the same way. */
public final class TwinNodes {

    public static final int MAX_LABEL = 300;
    public static final int MAX_DETAIL = 1000;

    private TwinNodes() {
    }

    public static OffsetDateTime at(Instant instant) {
        return instant == null ? null : instant.atOffset(ZoneOffset.UTC);
    }

    /** The first instant after a validity day, in the owner's zone — "valid until" for a date-valued store field. */
    public static Instant endOfDay(LocalDate day, ZoneId zone) {
        return day == null ? null : day.plusDays(1).atStartOfDay(zone).toInstant();
    }

    public static Instant latest(Instant... instants) {
        Instant best = null;
        for (Instant i : instants) {
            if (i != null && (best == null || i.isAfter(best))) {
                best = i;
            }
        }
        return best;
    }

    /** Only the fields the store really has are filled; {@code confidence} is a number 0..1 or null. */
    public static AtlasProvenance provenance(String source, String origin, Instant createdAt, Instant updatedAt,
                                             Instant validUntil, String confirmation, BigDecimal confidence) {
        return AtlasProvenance.builder().source(source).origin(origin).createdAt(at(createdAt)).updatedAt(at(updatedAt))
            .validUntil(at(validUntil)).confirmation(confirmation)
            .confidence(confidence == null ? null : confidence.setScale(2, RoundingMode.HALF_UP)).build();
    }

    public static String cut(String text, int max) {
        if (text == null) {
            return null;
        }
        String flat = text.strip().replaceAll("\\s+", " ");
        return flat.length() <= max ? flat : flat.substring(0, max - 1).stripTrailing() + "…";
    }

    /** Level word and reasons only: used where a store keeps a sample size but no coverage (never an invented coverage). */
    public static AtlasUncertainty withoutCoverage(AtlasUncertainty u) {
        return u == null ? null : AtlasUncertainty.builder().level(u.getLevel()).reasons(u.getReasons())
            .sampleSize(u.getSampleSize()).note(u.getNote()).build();
    }

    /** Builds a node; {@code actions} are the wire words the store supports for it right now. */
    public static Builder node(String kind, String localId, String category, String label, String sourceStore) {
        return new Builder(kind, localId, category, label, sourceStore);
    }

    /** Fluent node builder with the house defaults (no actions, not revocable, no evidence). */
    public static final class Builder {
        private final AtlasTwinNode.AtlasTwinNodeBuilder b = AtlasTwinNode.builder();
        private final List<TwinAction> actions = new ArrayList<>();
        private Set<String> domains = Set.of();

        private Builder(String kind, String localId, String category, String label, String sourceStore) {
            b.id(kind + ":" + localId).kind(kind).category(category).label(cut(label, MAX_LABEL)).sourceStore(sourceStore)
                .evidenceRefs(new ArrayList<>());
        }

        public Builder detail(String detail) {
            b.detail(cut(detail, MAX_DETAIL));
            return this;
        }

        public Builder status(String status) {
            b.status(status);
            return this;
        }

        public Builder retiredReason(String reason) {
            b.retiredReason(reason);
            return this;
        }

        public Builder confidenceLevel(String level) {
            b.confidenceLevel(level);
            return this;
        }

        public Builder provenance(AtlasProvenance provenance) {
            b.provenance(provenance);
            return this;
        }

        public Builder uncertainty(AtlasUncertainty uncertainty) {
            b.uncertainty(uncertainty);
            return this;
        }

        public Builder evidence(List<AtlasEvidenceRef> refs) {
            b.evidenceRefs(new ArrayList<>(refs));
            return this;
        }

        public Builder updatedAt(Instant updatedAt) {
            b.updatedAt(at(updatedAt));
            return this;
        }

        public Builder actions(TwinAction... allowed) {
            actions.addAll(List.of(allowed));
            return this;
        }

        public Builder domains(Set<String> domains) {
            this.domains = domains;
            return this;
        }

        public TwinItem build() {
            List<String> wire = actions.stream().map(TwinAction::wire).toList();
            boolean revocable = actions.contains(TwinAction.DELETE) || actions.contains(TwinAction.REJECT);
            if (!domains.isEmpty()) {
                b.domain(domains.iterator().next());
            }
            return new TwinItem(b.allowedActions(new ArrayList<>(wire)).revocable(revocable).build(), domains);
        }
    }
}
