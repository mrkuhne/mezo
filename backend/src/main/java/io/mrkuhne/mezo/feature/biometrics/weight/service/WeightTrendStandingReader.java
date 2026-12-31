package io.mrkuhne.mezo.feature.biometrics.weight.service;

import io.mrkuhne.mezo.api.dto.WeightTrendResponse;
import io.mrkuhne.mezo.api.dto.WeightTrendResponse.DataSufficiencyEnum;
import io.mrkuhne.mezo.feature.biometrics.weight.entity.WeightLogEntity;
import io.mrkuhne.mezo.feature.biometrics.weight.repository.WeightLogRepository;
import io.mrkuhne.mezo.feature.lifelog.fact.StandingFact;
import io.mrkuhne.mezo.feature.lifelog.fact.StandingType;
import io.mrkuhne.mezo.feature.lifelog.port.StandingReader;
import io.mrkuhne.mezo.techcore.text.HuText;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Where the body weight is heading, for {@link StandingType#WEIGHT_TREND} (mezo-r36n9.585). */
@Service
@RequiredArgsConstructor
public class WeightTrendStandingReader implements StandingReader {

    private static final int WEIGHT_DECIMALS = 1;
    /** A rate is finer than a weight: 0,24 is not 0,2. */
    private static final int RATE_DECIMALS = 2;

    private final WeightLogRepository weights;
    private final WeightTrendService trends;

    @Override
    public StandingType type() {
        return StandingType.WEIGHT_TREND;
    }

    @Override
    @Transactional(readOnly = true)
    public List<StandingFact> read(UUID user, LocalDate asOf) {
        WeightTrendResponse trend = trends.computeTrend(user, asOf);
        if (trend.getEwmaSeries().isEmpty()) {
            return List.of();
        }
        String last = weights
            .findFirstByCreatedByAndDeletedFalseAndDateLessThanEqualOrderByDateDescCreatedAtDesc(user, asOf)
            .map(WeightTrendStandingReader::weighIn).orElse("");
        String now = num(trend.getLatestTrendKg(), WEIGHT_DECIMALS) + " kg, ";
        // a pace needs two days at least; before that its zero would read as a measured standstill
        return List.of(trend.getDataSufficiency() == DataSufficiencyEnum.NONE
            ? new StandingFact(StandingType.WEIGHT_TREND, null, now + "ütem még nincs", last)
            : new StandingFact(StandingType.WEIGHT_TREND, null, now + "heti "
                + num(trend.getWeeklyRateKgPerWeek(), RATE_DECIMALS)
                + " kg (az összes eddigi mérésből számolt átlagos ütem, "
                + num(trend.getWeeklyRatePctPerWeek(), RATE_DECIMALS) + "%/hét)",
                "az utolsó 4 hétben heti " + num(trend.getLast4wRateKgPerWeek(), RATE_DECIMALS) + " kg; " + last));
    }

    private static String weighIn(WeightLogEntity w) {
        return "utolsó mérés " + w.getDate() + ": " + num(w.getWeightKg(), WEIGHT_DECIMALS) + " kg";
    }

    private static String num(BigDecimal value, int decimals) {
        return HuText.num(value.doubleValue(), decimals);
    }
}
