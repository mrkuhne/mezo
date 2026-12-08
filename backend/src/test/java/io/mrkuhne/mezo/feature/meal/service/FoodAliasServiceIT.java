package io.mrkuhne.mezo.feature.meal.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.MealItemRequest;
import io.mrkuhne.mezo.api.dto.MealRequest;
import io.mrkuhne.mezo.feature.meal.service.FoodAliasService.AliasHit;
import io.mrkuhne.mezo.feature.pantry.entity.PantryItemEntity;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.PantryItemPopulator;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.transaction.annotation.Transactional;

@Transactional
class FoodAliasServiceIT extends AbstractIntegrationTest {

    @Autowired private FoodAliasService aliases;
    @Autowired private MealService mealService;
    @Autowired private PantryItemPopulator pantryPopulator;
    @Autowired private DatabasePopulator databasePopulator;

    private UUID owner;
    private UUID other;

    @BeforeEach
    void setUpOwners() {
        owner = databasePopulator.populateUser("alias-a@test.local");
        other = databasePopulator.populateUser("alias-b@test.local");
    }

    @Test
    void learn_thenLookup_countsUses() {
        PantryItemEntity idared = pantryPopulator.createFood(owner, "Idared alma", LocalDate.of(2026, 12, 20));

        aliases.learn(owner, "alma", idared.getId(), null);
        aliases.learn(owner, "alma", idared.getId(), null);

        List<AliasHit> hits = aliases.lookup(owner, "Alma ");
        assertThat(hits).hasSize(1);
        assertThat(hits.get(0).pantryItemId()).isEqualTo(idared.getId());
        assertThat(hits.get(0).uses()).isEqualTo(2);
        assertThat(aliases.lookup(other, "alma")).isEmpty();
    }

    @Test
    void mealSave_withSaidName_learnsAlias() {
        PantryItemEntity bread = pantryPopulator.createFood(owner, "Rozskenyér", LocalDate.of(2026, 12, 20));
        MealItemRequest line = new MealItemRequest();
        line.setSource("pantry");
        line.setPantryItemId(bread.getId());
        line.setAmount(new BigDecimal("60"));
        line.setUnit("g");
        line.setSaidName("kenyér");
        MealRequest req = new MealRequest();
        req.setSlot("breakfast");
        req.setLoggedAt(OffsetDateTime.of(2026, 12, 8, 7, 30, 0, 0, ZoneOffset.UTC));
        req.setTitle("Reggeli");
        req.setItems(List.of(line));

        mealService.create(owner, req);

        assertThat(aliases.lookup(owner, "kenyér")).extracting(AliasHit::pantryItemId).containsExactly(bread.getId());
    }
}
