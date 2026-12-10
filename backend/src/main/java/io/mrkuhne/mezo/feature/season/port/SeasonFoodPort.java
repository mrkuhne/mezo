package io.mrkuhne.mezo.feature.season.port;

import io.mrkuhne.mezo.api.dto.SensitivityProfileRequest;
import java.math.BigDecimal;
import java.util.UUID;

/** The food settings a Rutin approve writes next to the season (mezo-r36n9.317): each joins the caller's transaction. */
public interface SeasonFoodPort {

    /** The meals a day the day plan places; the caffeine cut-off stays as it is. */
    void mealsPerDay(UUID owner, int meals);

    /** Replaces the sensitivity profile. */
    void sensitivity(UUID owner, SensitivityProfileRequest profile);

    /** The diet style the Rutin picked (mezo-r36n9.339): split preset, protein g/kg ×10, custom fat share ×10. */
    void dietStyle(UUID owner, String style, Integer proteinGkgX10, Integer fatPctX10);

    /** His own value of one Kaja goal; {@code null} = back to the reference value. */
    void goalOverride(UUID owner, String key, BigDecimal value);
}
