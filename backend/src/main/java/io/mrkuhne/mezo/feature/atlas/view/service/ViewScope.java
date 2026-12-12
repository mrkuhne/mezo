package io.mrkuhne.mezo.feature.atlas.view.service;

import io.mrkuhne.mezo.api.dto.AtlasEvidenceRef;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasBlockResult;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.TreeMap;
import org.springframework.stereotype.Component;

/**
 * What the blocks of the view being composed have shown so far: their digests (the numbers a text block may quote)
 * and their evidence (what a source list lists). One scope per composing thread; closed in a finally.
 */
@Component
public class ViewScope {

    private static final ThreadLocal<State> CURRENT = new ThreadLocal<>();

    private static final class State {
        final List<String> prior = new ArrayList<>();
        final Map<Integer, String> digests = new TreeMap<>();
        final List<AtlasEvidenceRef> evidence = new ArrayList<>();
        boolean statistical;
    }

    public void open(List<String> priorDigests) {
        State state = new State();
        if (priorDigests != null) {
            state.prior.addAll(priorDigests);
        }
        CURRENT.set(state);
    }

    public void close() {
        CURRENT.remove();
    }

    /** Called by the data resolvers after they produced a block. */
    public void record(int slot, AtlasBlockResult result) {
        State state = CURRENT.get();
        if (state == null || result == null || result.block() == null) {
            return;
        }
        if (result.digest() != null && !result.digest().isBlank()) {
            state.digests.put(slot, result.digest());
        }
        state.evidence.addAll(result.evidence());
        if ("evidence".equals(result.block().getType())) {
            state.statistical = true;
        }
    }

    /** True once the view holds a relationship block: what the text says about it is an association, never a cause. */
    public boolean statistical() {
        State state = CURRENT.get();
        return state != null && state.statistical;
    }

    /** The digests of earlier calls of the same turn and of this view so far. */
    public List<String> digests() {
        State state = CURRENT.get();
        if (state == null) {
            return List.of();
        }
        List<String> all = new ArrayList<>(state.prior);
        all.addAll(state.digests.values());
        return all;
    }

    /** This view's digests only, in request order. */
    public List<String> ownDigests() {
        State state = CURRENT.get();
        return state == null ? List.of() : List.copyOf(state.digests.values());
    }

    public List<AtlasEvidenceRef> evidence() {
        State state = CURRENT.get();
        return state == null ? List.of() : List.copyOf(state.evidence);
    }
}
