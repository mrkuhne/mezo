package io.mrkuhne.mezo.feature.needs.service;

import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.LifeFact;
import io.mrkuhne.mezo.feature.lifelog.fact.Measure;
import io.mrkuhne.mezo.feature.lifelog.port.FactReader;
import io.mrkuhne.mezo.feature.needs.entity.NeedsDayEntity;
import io.mrkuhne.mezo.feature.needs.repository.NeedsDayRepository;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import java.util.stream.IntStream;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** The six rings of a day as one fact (mezo-r36n9.585). */
@Service
@RequiredArgsConstructor
public class NeedsFactReader implements FactReader {

    private final NeedsDayRepository days;

    @Override
    public FactType type() {
        return FactType.NEEDS;
    }

    @Override
    @Transactional(readOnly = true)
    public List<LifeFact> read(UUID user, LocalDate from, LocalDate to) {
        return days.findByCreatedByAndNeedsDateBetweenAndDeletedFalseOrderByNeedsDateAsc(user, from, to).stream()
            .map(NeedsFactReader::fact).toList();
    }

    private static LifeFact fact(NeedsDayEntity n) {
        return LifeFact.of(FactType.NEEDS, n.getId(), n.getNeedsDate())
            .headline("Életjelek: energia " + n.getEnergia() + "%, hidratáció " + n.getHidratacio() + "%, pihenés "
                + n.getPihenes() + "%, mozgás " + n.getMozgas() + "%, lélek " + n.getLelek() + "%, rend "
                + n.getRend() + "%")
            .measure(Measure.NEED_LEVEL, IntStream.of(n.getEnergia(), n.getHidratacio(), n.getPihenes(),
                n.getMozgas(), n.getLelek(), n.getRend()).average().orElseThrow())
            .recordedAt(n.getCreatedAt())
            .build();
    }
}
