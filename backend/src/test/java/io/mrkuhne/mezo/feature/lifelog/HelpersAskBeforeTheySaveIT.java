package io.mrkuhne.mezo.feature.lifelog;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.when;

import io.mrkuhne.mezo.api.dto.ProtocolItemCreateRequest;
import io.mrkuhne.mezo.api.dto.ProtocolItemPatchRequest;
import io.mrkuhne.mezo.api.dto.ProtocolItemResponse;
import io.mrkuhne.mezo.api.dto.WorkshopTurnRequest;
import io.mrkuhne.mezo.feature.fuel.service.ProtocolService;
import io.mrkuhne.mezo.feature.fuel.service.StackPlacementLlm;
import io.mrkuhne.mezo.feature.recipe.service.RecipeWorkshopLlm;
import io.mrkuhne.mezo.feature.recipe.service.RecipeWorkshopService;
import io.mrkuhne.mezo.support.ApiIntegrationTest;
import io.mrkuhne.mezo.support.populator.PantryItemPopulator;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.annotation.Import;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.transaction.support.TransactionSynchronizationManager;

/**
 * A helper reads the common source and waits for the model before it opens its own save: a source that fails would
 * otherwise undo the save too, and a database connection would be held for the whole wait.
 */
@Import(PantryItemPopulator.class)
class HelpersAskBeforeTheySaveIT extends ApiIntegrationTest {

    private final List<Boolean> saving = new ArrayList<>();

    @MockitoBean private RecipeWorkshopLlm recipeModel;
    @MockitoBean private StackPlacementLlm placementModel;
    @Autowired private RecipeWorkshopService recipes;
    @Autowired private ProtocolService protocols;
    @Autowired private PantryItemPopulator pantry;

    @Test
    void aRecipeTurnAsksBeforeItSaves() {
        when(recipeModel.complete(any(), any(), any(), any())).thenAnswer(call -> {
            saving.add(TransactionSynchronizationManager.isActualTransactionActive());
            return "{\"reply\":\"kész\",\"draft\":{\"name\":\"Tál\",\"category\":\"dinner\",\"servings\":1,"
                + "\"steps\":[],\"lines\":[]}}";
        });

        assertThat(recipes.turn(owner(), new WorkshopTurnRequest().message("valami könnyűt")).getReply())
            .isEqualTo("kész");
        assertThat(saving).containsExactly(false);
    }

    @Test
    void aSupplementIsPlacedBeforeItIsSaved() {
        when(placementModel.complete(any(), any(), any())).thenAnswer(call -> {
            saving.add(TransactionSynchronizationManager.isActualTransactionActive());
            return "{\"slotKey\":\"evening\",\"reasonHu\":\"Este jó.\"}";
        });
        UUID owner = owner();
        UUID unknown = pantry.createSupplement(owner, "Rejtélyes gyógynövény X", null).getId();

        ProtocolItemResponse added = protocols.addItem(owner, new ProtocolItemCreateRequest().pantryItemId(unknown));
        protocols.patchItem(owner, added.getId(), new ProtocolItemPatchRequest().slotKey("lunch"));
        ProtocolItemResponse released =
            protocols.patchItem(owner, added.getId(), new ProtocolItemPatchRequest().pinned(false));

        assertThat(added.getSlotKey()).isEqualTo("evening");
        assertThat(released.getSlotKey()).isEqualTo("evening");
        assertThat(saving).containsExactly(false, false);
    }

    private UUID owner() {
        return registerUser("helper").id();
    }
}
