package io.mrkuhne.mezo.feature.companion.llm;

import io.mrkuhne.mezo.feature.companion.service.ContextSnapshotAssembler;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;

/**
 * What a planning helper is told besides its own question (mezo-r36n9.585, slice 7): how he stands today, from the
 * common source, under the helper's profile. A plan, a recipe or the place of a supplement is then proposed by somebody
 * who knows his days, and a kind he can log later reaches every helper by itself.
 *
 * <p>The question comes last, so it stays the last thing the model reads; the helper's own rules stand above the
 * picture. Both go in the user message: the system prompt is the same for every day and stays cacheable.
 *
 * <p>Call it outside a transaction that writes: a reader that fails would undo the caller's work too.
 */
@Component
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
class HelperContext {

    static final String HOW_TO_USE = """


        A fenti kép csak háttér: amelyik része számít a lenti feladatnál (terhelés, alvás, fájdalom, szokásos időpontok,
        amit Atlas megállapított), azt vedd figyelembe, a többit hagyd, és ne sorold vissza. A feladat szabályai és
        számai mindig erősebbek nála.

        FELADAT:
        """;

    private final ContextSnapshotAssembler snapshots;
    private final OwnerToday ownerToday;

    String before(AiFeature helper, UUID user, String task) {
        return snapshots.render(helper, user, ownerToday.today()).strip() + HOW_TO_USE + task;
    }
}
