package io.mrkuhne.mezo.feature.lifelog.controller;

import io.mrkuhne.mezo.api.controller.LifelogApi;
import io.mrkuhne.mezo.api.dto.DayVersion;
import io.mrkuhne.mezo.feature.lifelog.service.DayVersions;
import io.mrkuhne.mezo.techcore.security.CurrentUserId;
import java.time.LocalDate;
import java.util.List;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.RestController;

/** /api/lifelog (mezo-r36n9.585): thin delegation, ownership from the principal. */
@RestController
@RequiredArgsConstructor
public class LifelogController implements LifelogApi {

    private final DayVersions dayVersions;
    private final CurrentUserId currentUserId;

    @Override
    public List<DayVersion> getDayVersions(LocalDate from, LocalDate to) {
        return dayVersions.versions(currentUserId.get(), from, to).entrySet().stream()
            .map(day -> DayVersion.builder().date(day.getKey()).version(day.getValue()).build())
            .toList();
    }
}
