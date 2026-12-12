package io.mrkuhne.mezo.feature.atlas.core.block;

import io.mrkuhne.mezo.api.dto.AtlasActionPreviewPayload;
import io.mrkuhne.mezo.api.dto.AtlasChoicePayload;
import io.mrkuhne.mezo.api.dto.AtlasComparisonPayload;
import io.mrkuhne.mezo.api.dto.AtlasConfirmationPayload;
import io.mrkuhne.mezo.api.dto.AtlasDailySummaryPayload;
import io.mrkuhne.mezo.api.dto.AtlasDataTablePayload;
import io.mrkuhne.mezo.api.dto.AtlasDistributionPayload;
import io.mrkuhne.mezo.api.dto.AtlasEvidencePayload;
import io.mrkuhne.mezo.api.dto.AtlasExperimentResultPayload;
import io.mrkuhne.mezo.api.dto.AtlasInsightPayload;
import io.mrkuhne.mezo.api.dto.AtlasMetricGroupPayload;
import io.mrkuhne.mezo.api.dto.AtlasMetricPayload;
import io.mrkuhne.mezo.api.dto.AtlasQuestionPayload;
import io.mrkuhne.mezo.api.dto.AtlasRecommendationPayload;
import io.mrkuhne.mezo.api.dto.AtlasRoutineProgressPayload;
import io.mrkuhne.mezo.api.dto.AtlasSourceListPayload;
import io.mrkuhne.mezo.api.dto.AtlasTimeSeriesPayload;
import io.mrkuhne.mezo.api.dto.AtlasTimelinePayload;
import io.mrkuhne.mezo.api.dto.AtlasWorkoutSummaryPayload;
import java.util.Map;
import org.springframework.stereotype.Component;

/**
 * The block types of the shared contract ({@code api/feature/atlas/atlas-blocks.yml}) and the generated class each
 * payload must convert into. One place, so every capability emits the same shapes; a capability that needs a type of
 * its own declares a second {@link AtlasBlockPayloads} bean.
 */
@Component
public class StandardBlockPayloads implements AtlasBlockPayloads {

    public static final String METRIC = "metric";
    public static final String METRIC_GROUP = "metric_group";
    public static final String TIME_SERIES = "time_series";
    public static final String COMPARISON = "comparison";
    public static final String DISTRIBUTION = "distribution";
    public static final String TIMELINE = "timeline";
    public static final String DAILY_SUMMARY = "daily_summary";
    public static final String INSIGHT = "insight";
    public static final String EVIDENCE = "evidence";
    public static final String RECOMMENDATION = "recommendation";
    public static final String EXPERIMENT_RESULT = "experiment_result";
    public static final String ROUTINE_PROGRESS = "routine_progress";
    public static final String WORKOUT_SUMMARY = "workout_summary";
    public static final String ACTION_PREVIEW = "action_preview";
    public static final String CONFIRMATION = "confirmation";
    public static final String QUESTION = "question";
    public static final String CHOICE = "choice";
    public static final String DATA_TABLE = "data_table";
    public static final String SOURCE_LIST = "source_list";

    private static final Map<String, Class<?>> TYPES = Map.ofEntries(
        Map.entry(METRIC, AtlasMetricPayload.class),
        Map.entry(METRIC_GROUP, AtlasMetricGroupPayload.class),
        Map.entry(TIME_SERIES, AtlasTimeSeriesPayload.class),
        Map.entry(COMPARISON, AtlasComparisonPayload.class),
        Map.entry(DISTRIBUTION, AtlasDistributionPayload.class),
        Map.entry(TIMELINE, AtlasTimelinePayload.class),
        Map.entry(DAILY_SUMMARY, AtlasDailySummaryPayload.class),
        Map.entry(INSIGHT, AtlasInsightPayload.class),
        Map.entry(EVIDENCE, AtlasEvidencePayload.class),
        Map.entry(RECOMMENDATION, AtlasRecommendationPayload.class),
        Map.entry(EXPERIMENT_RESULT, AtlasExperimentResultPayload.class),
        Map.entry(ROUTINE_PROGRESS, AtlasRoutineProgressPayload.class),
        Map.entry(WORKOUT_SUMMARY, AtlasWorkoutSummaryPayload.class),
        Map.entry(ACTION_PREVIEW, AtlasActionPreviewPayload.class),
        Map.entry(CONFIRMATION, AtlasConfirmationPayload.class),
        Map.entry(QUESTION, AtlasQuestionPayload.class),
        Map.entry(CHOICE, AtlasChoicePayload.class),
        Map.entry(DATA_TABLE, AtlasDataTablePayload.class),
        Map.entry(SOURCE_LIST, AtlasSourceListPayload.class));

    @Override
    public Map<String, Class<?>> payloadTypes() {
        return TYPES;
    }
}
