package io.mrkuhne.mezo.feature.companion.entity;

import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;

/**
 * Typed jsonb envelope for ai_message.recalled_memories (W3.1b, mezo-b3pp.28) — what the
 * [Emlékek] block carried into this answer's prompt, in prompt order. The RefsEnvelope precedent:
 * null when nothing was recalled; {@code label}/{@code gist} are snapshots of what was rendered.
 */
public record RecalledMemoriesEnvelope(List<Item> items, String attribution) {

    /** mezo-r36n9.371: the post-hoc check of what the answer built on ({@code attribution}). */
    public static final String ATTRIBUTION_PENDING = "pending";
    public static final String ATTRIBUTION_DONE = "done";
    public static final String ATTRIBUTION_FAILED = "failed";
    public static final String ATTRIBUTION_SKIPPED = "skipped";
    public static final String KIND_KNOWLEDGE_FACT = "knowledge_fact";

    /** Every pre-mezo-r36n9.371 caller: no attribution yet. */
    public RecalledMemoriesEnvelope(List<Item> items) {
        this(items, null);
    }


    public record Item(
            String kind,
            UUID refId,
            LocalDate occurredOn,
            String label,
            String gist,
            double similarity,
            UUID retrievalRunId,
            UUID retrievalResultId,
            UUID memoryItemId,
            String indicator,
            /** mezo-r36n9.371: the post-hoc check found the answer built on it (true), offered but unused (false),
             *  not checked (null). */
            Boolean used) {

        /** Legacy JSON and callers keep the exact pre-platform shape; new keys remain absent/null. */
        public Item(String kind, UUID refId, LocalDate occurredOn, String label, String gist, double similarity) {
            this(kind, refId, occurredOn, label, gist, similarity, null, null, null, null, null);
        }

        /** The platform shape before mezo-r36n9.371 (no used flag). */
        public Item(String kind, UUID refId, LocalDate occurredOn, String label, String gist, double similarity,
                UUID retrievalRunId, UUID retrievalResultId, UUID memoryItemId, String indicator) {
            this(kind, refId, occurredOn, label, gist, similarity, retrievalRunId, retrievalResultId, memoryItemId,
                    indicator, null);
        }

        /** The same item with its used flag set. */
        public Item withUsed(Boolean value) {
            return new Item(kind, refId, occurredOn, label, gist, similarity, retrievalRunId, retrievalResultId,
                    memoryItemId, indicator, value);
        }

        /** The key a used flag is matched by: the audit result, else the memory item, else kind + source row. */
        public String usageKey() {
            if (retrievalResultId != null) {
                return "result:" + retrievalResultId;
            }
            if (memoryItemId != null) {
                return "item:" + memoryItemId;
            }
            return kind + ":" + refId;
        }
    }

    /** S8 (mezo-d6ivw.12): the deterministic people recall's item kind ("Emlékszem"). */
    public static final String KIND_PERSON = "person";

    /** {@code base} plus {@code extra} items not already in it — null when both are empty. */
    public static RecalledMemoriesEnvelope withExtra(RecalledMemoriesEnvelope base, List<Item> extra) {
        List<Item> all = new ArrayList<>(base == null ? List.of() : base.items());
        extra.stream().filter(item -> !all.contains(item)).forEach(all::add);
        return ofOrNull(all);
    }

    /** S8: the {@code kind=person} items of an envelope — empty when none (or no envelope). */
    public static List<Item> personItems(RecalledMemoriesEnvelope envelope) {
        return envelope == null ? List.of()
                : envelope.items().stream().filter(item -> KIND_PERSON.equals(item.kind())).toList();
    }

    /** mezo-r36n9.18: the items a tool recall must not drop — people (S8) and the facts that bear on the
     *  question (the „Tudom rólad” disclosure). Empty when none (or no envelope). */
    public static List<Item> stickyItems(RecalledMemoriesEnvelope envelope) {
        return envelope == null ? List.of()
                : envelope.items().stream()
                        .filter(item -> KIND_PERSON.equals(item.kind()) || "knowledge_fact".equals(item.kind()))
                        .toList();
    }

    /** mezo-r36n9.371: the envelope with {@code status} as its attribution — kept even with no items, so a pending
     *  check is visible on an answer that recalled nothing. */
    public static RecalledMemoriesEnvelope withAttribution(RecalledMemoriesEnvelope base, String status) {
        return new RecalledMemoriesEnvelope(base == null || base.items() == null ? List.of() : base.items(), status);
    }

    /** Null (not an empty envelope) when nothing was recalled — a jsonb column is either a
     *  disclosure or absent, and every pre-W3.1b row is already null. */
    public static RecalledMemoriesEnvelope ofOrNull(List<Item> items) {
        return items == null || items.isEmpty() ? null : new RecalledMemoriesEnvelope(List.copyOf(items));
    }
}
