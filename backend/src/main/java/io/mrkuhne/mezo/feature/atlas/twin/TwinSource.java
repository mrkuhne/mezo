package io.mrkuhne.mezo.feature.atlas.twin;

import io.mrkuhne.mezo.api.dto.AtlasTwinEdge;
import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import org.springframework.http.HttpStatus;

/**
 * One existing knowledge store seen as twin nodes. A source reads its store and, for an owner action, calls the
 * service that owns the item — it never writes the store's table itself. {@code kind()} is the text before the
 * colon of the node id; two sources may share a kind when their ids cannot collide (a knowledge fact and a person
 * fact are both {@code fact:<uuid>}).
 */
public interface TwinSource {

    String kind();

    /** Every item of the owner this source knows, retired ones included, hidden or deleted ones never. */
    List<TwinItem> items(TwinContext ctx);

    /** One item by the part of its id after the colon. */
    default Optional<TwinItem> item(TwinContext ctx, String localId) {
        String id = kind() + ":" + localId;
        return items(ctx).stream().filter(i -> id.equals(i.node().getId())).findFirst();
    }

    default TwinDetailParts detail(TwinContext ctx, TwinItem item) {
        return TwinDetailParts.EMPTY;
    }

    /**
     * Carries out an action the node advertises (the caller checked) through the owning service and returns the item
     * as the store now holds it — empty when the store removed it.
     */
    default Optional<TwinItem> act(TwinContext ctx, TwinItem item, TwinAction action, String text) {
        throw unsupported();
    }

    /** Derived links already held in columns (promoted fact, source pattern, person), between the listed nodes only. */
    default List<AtlasTwinEdge> links(TwinContext ctx, Map<String, TwinItem> listed) {
        return List.of();
    }

    static SystemRuntimeErrorException unsupported() {
        return new SystemRuntimeErrorException(SystemMessage.error("ATLAS_TWIN_ACTION_UNSUPPORTED").build(), HttpStatus.CONFLICT);
    }

    static SystemRuntimeErrorException notFound() {
        return new SystemRuntimeErrorException(SystemMessage.error("ATLAS_TWIN_NODE_NOT_FOUND").build(), HttpStatus.NOT_FOUND);
    }
}
