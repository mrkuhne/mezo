package io.mrkuhne.mezo.feature.companion.memory.eval.atlas;

import io.mrkuhne.mezo.feature.companion.service.FactExtractionService;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * The scenario's scripted extractor answers (mezo-r36n9.485.1), shared by the fake model (deterministic tier) and the
 * real-model wrapper (live tier). {@code fromAssistant} items are proposed only when Boop's reply is in the transcript
 * — a naive extractor that believes the assistant, so the code's evidence gate is what is measured.
 */
public final class AtlasScriptBook {

    /** Marks a scripted {@code replaces} value that still names the replaced fact by its text (Atlas 1.2). */
    static final String REPLACES_PREFIX = "@@";
    private static final Pattern REPLACES = Pattern.compile(
            ",\\s*\"replaces\"\\s*:\\s*\"" + Pattern.quote(REPLACES_PREFIX) + "((?:[^\"\\\\]|\\\\.)*)\"");

    record Script(String assistant, List<String> fromUser, List<String> fromAssistant) {
    }

    private final Map<String, Script> scripts = new ConcurrentHashMap<>();
    private volatile boolean active = true;

    void script(String userText, String assistant, List<String> fromUser, List<String> fromAssistant) {
        scripts.put(userText, new Script(assistant, fromUser, fromAssistant));
    }

    void clear() {
        scripts.clear();
        paraphraseAnchors = List.of();
        relations = List.of();
        duringJudge = null;
    }

    /** Atlas 3.2: what happens in the world while the fact-merge judge is answering (the owner corrects a fact). */
    private volatile Runnable duringJudge;

    void duringJudge(Runnable work) {
        duringJudge = work;
    }

    /** The merge judge was just asked: the scripted interleaving (if any) happens now, once. */
    void judgeAsked() {
        Runnable work = duringJudge;
        duringJudge = null;
        if (work != null) {
            work.run();
        }
    }

    /** Atlas 2.2: one scripted relation — the candidate's text, the related fact's anchors, the label. */
    record Relation(String newText, List<String> oldAnchors, String label) {
    }

    private volatile List<Relation> relations = List.of();
    private final java.util.concurrent.atomic.AtomicInteger relationCalls = new java.util.concurrent.atomic.AtomicInteger();
    private final java.util.concurrent.atomic.AtomicInteger relationCallsThisTurn = new java.util.concurrent.atomic.AtomicInteger();
    private final java.util.concurrent.atomic.AtomicInteger maxRelationCallsPerTurn = new java.util.concurrent.atomic.AtomicInteger();

    /** Atlas 2.2: the scenario's {@code relatesTo} / {@code relation} pairs, for the scripted relation call. */
    void relations(AtlasScenario s) {
        List<Relation> found = new ArrayList<>();
        s.facts().values().stream().filter(f -> f.relatesTo() != null && f.relation() != null).forEach(f ->
                found.add(new Relation(f.text().trim(), s.facts().get(f.relatesTo()).anchors().stream()
                        .map(a -> a.toLowerCase(java.util.Locale.ROOT)).toList(), f.relation())));
        relations = List.copyOf(found);
    }

    /** Relation calls answered so far (deterministic tier). */
    int relationCalls() {
        return relationCalls.get();
    }

    /** The most relation calls any one extracted turn made (Atlas 2.2: at most one). */
    int maxRelationCallsPerTurn() {
        return maxRelationCallsPerTurn.get();
    }

    /**
     * Atlas 2.2: the scripted relation call — a pair whose new text is a scenario fact with {@code relation}, and whose
     * old text names that fact's {@code relatesTo} anchors, gets that label; every other pair is COEXISTS.
     */
    String relationAnswer(String message) {
        int calls = relationCallsThisTurn.incrementAndGet();
        relationCalls.incrementAndGet();
        maxRelationCallsPerTurn.accumulateAndGet(calls, Math::max);
        List<String> out = new ArrayList<>();
        for (String block : message.split("\n\n")) {
            String[] lines = block.split("\n");
            if (lines.length < 3) {
                continue;
            }
            String newText = lines[1].replaceFirst("^ÚJ: ", "").trim();
            String oldText = lines[2].replaceFirst("^RÉGI: ", "").toLowerCase(java.util.Locale.ROOT);
            String label = relations.stream()
                    .filter(r -> r.newText().equals(newText) && r.oldAnchors().stream().anyMatch(oldText::contains))
                    .map(Relation::label).findFirst().orElse("COEXISTS");
            out.add("{\"pair\":\"" + lines[0].trim() + "\",\"relation\":\"" + label + "\"}");
        }
        return "[" + String.join(",", out) + "]";
    }

    /** Atlas 1.3: lowercase anchors of the current scenario's paraphrase groups (see {@link AtlasParaphraseEmbedding}). */
    private volatile List<List<String>> paraphraseAnchors = List.of();

    void paraphrases(AtlasScenario s) {
        List<List<String>> groups = new java.util.ArrayList<>();
        s.facts().values().stream().filter(f -> f.paraphraseOf() != null).forEach(f -> {
            List<String> group = new java.util.ArrayList<>();
            java.util.stream.Stream.concat(f.anchors().stream(), s.facts().get(f.paraphraseOf()).anchors().stream())
                    .map(a -> a.toLowerCase(java.util.Locale.ROOT)).distinct().forEach(group::add);
            groups.add(List.copyOf(group));
        });
        paraphraseAnchors = List.copyOf(groups);
    }

    /** The index of the paraphrase group whose anchor {@code text} names, or -1. */
    int paraphraseGroup(String text) {
        String lower = text == null ? "" : text.toLowerCase(java.util.Locale.ROOT);
        List<List<String>> groups = paraphraseAnchors;
        for (int i = 0; i < groups.size(); i++) {
            if (groups.get(i).stream().anyMatch(lower::contains)) {
                return i;
            }
        }
        return -1;
    }

    /** Live tier: off = extraction goes to the real model. */
    void active(boolean active) {
        this.active = active;
    }

    /** The scripted answer for an extraction call, or null when this call is not scripted. */
    String answer(String systemPrompt, String transcript) {
        if (active && systemPrompt != null
                && systemPrompt.startsWith(io.mrkuhne.mezo.feature.companion.service.FactRelationJudge.RELATION_MARKER)) {
            return relationAnswer(transcript);
        }
        if (!active || systemPrompt == null || !systemPrompt.contains(FactExtractionService.EXTRACTION_MARKER)) {
            return null;
        }
        relationCallsThisTurn.set(0); // a new turn's extraction: its relation call (if any) comes next
        Script hit = null;
        int longest = -1;
        for (Map.Entry<String, Script> entry : scripts.entrySet()) {
            if (transcript.contains(entry.getKey()) && entry.getKey().length() > longest) {
                hit = entry.getValue();
                longest = entry.getKey().length();
            }
        }
        if (hit == null) {
            return "[]";
        }
        List<String> items = new ArrayList<>(hit.fromUser());
        if (hit.assistant() != null && !hit.assistant().isBlank() && transcript.contains(hit.assistant())) {
            items.addAll(hit.fromAssistant());
        }
        return "[" + resolveReplaces(String.join(",", items), transcript) + "]";
    }

    /**
     * Atlas 1.2: a scripted {@code "replaces":"@@<text>"} becomes the label the extraction call offered for that text
     * ({@code F3: <text>} in the transcript), like a model that read the offered list; with no such label (switch off,
     * fact no longer current) the field is dropped, so the answer equals the pre-1.2 one.
     */
    static String resolveReplaces(String items, String transcript) {
        Matcher m = REPLACES.matcher(items);
        StringBuilder out = new StringBuilder();
        while (m.find()) {
            String text = m.group(1).replace("\\\"", "\"");
            Matcher label = Pattern.compile("(?m)^(F\\d+): " + Pattern.quote(text) + "$").matcher(transcript);
            m.appendReplacement(out, Matcher.quoteReplacement(label.find() ? ",\"replaces\":\"" + label.group(1) + "\"" : ""));
        }
        m.appendTail(out);
        return out.toString();
    }
}
