package io.mrkuhne.mezo.feature.boop.service;

import io.mrkuhne.mezo.feature.boop.entity.BoopBriefEntity;
import io.mrkuhne.mezo.feature.boop.repository.BoopBriefRepository;
import io.mrkuhne.mezo.feature.lifelog.fact.Certainty;
import io.mrkuhne.mezo.feature.lifelog.fact.FindingType;
import io.mrkuhne.mezo.feature.lifelog.fact.LifeFinding;
import io.mrkuhne.mezo.feature.lifelog.port.FindingReader;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;

/** The words of the day's page, with its two tips, as he has read them (mezo-r36n9.585, spec §5.3). */
@Service
@RequiredArgsConstructor
public class DayBriefFindingReader implements FindingReader {

    private final BoopBriefRepository briefs;
    private final ObjectMapper mapper;

    @Override
    public FindingType type() {
        return FindingType.DAY_BRIEF;
    }

    @Override
    @Transactional(readOnly = true)
    public List<LifeFinding> read(UUID user, LocalDate from, LocalDate to) {
        return from.datesUntil(to.plusDays(1)).flatMap(day -> briefs.findByCreatedByAndDate(user, day).stream())
            .flatMap(brief -> lines(brief).stream()).toList();
    }

    private List<LifeFinding> lines(BoopBriefEntity brief) {
        List<LifeFinding> lines = new ArrayList<>();
        JsonNode page = mapper.readTree(brief.getPayload());
        page.path("brief").forEach(line -> add(lines, brief, "mai lap", line.path("text")));
        add(lines, brief, "tipp ma estére", page.path("tonightTip"));
        add(lines, brief, "tipp a következő étkezéshez", page.path("nextMealTip"));
        return lines;
    }

    private static void add(List<LifeFinding> lines, BoopBriefEntity brief, String source, JsonNode text) {
        if (!text.asText("").isBlank()) {
            lines.add(LifeFinding.of(FindingType.DAY_BRIEF, brief.getId(), text.asText(), source, brief.getDate(),
                brief.getDate(), Certainty.TOLD));
        }
    }
}
