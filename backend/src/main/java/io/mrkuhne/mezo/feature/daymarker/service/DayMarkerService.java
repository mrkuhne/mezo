package io.mrkuhne.mezo.feature.daymarker.service;

import io.mrkuhne.mezo.api.dto.DayMarkerList;
import io.mrkuhne.mezo.api.dto.DayMarkerResponse;
import io.mrkuhne.mezo.api.dto.SetDayMarkerRequest;
import io.mrkuhne.mezo.feature.biometrics.checkin.config.OwnerZoneProperties;
import io.mrkuhne.mezo.feature.daymarker.entity.DayMarkerEntity;
import io.mrkuhne.mezo.feature.daymarker.repository.DayMarkerRepository;
import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.time.Clock;
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.util.Set;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Napi jelölők (mezo-r36n9.288.5): the Napló tab's per-day counters. The phone always sends the whole count, so a
 * retried or reordered request is harmless (last write wins). A day never set is absent — never reported as zero.
 */
@Service
@RequiredArgsConstructor
public class DayMarkerService {

    static final Set<String> KINDS = Set.of("ALCOHOL", "CAFFEINE");
    static final int DAYS_BACK = 7;
    static final int MAX_RANGE_DAYS = 62;

    private final DayMarkerRepository repository;
    private final OwnerZoneProperties ownerZone;
    private final ObjectProvider<Clock> clock;

    public DayMarkerList list(UUID userId, LocalDate from, LocalDate to) {
        if (to.isBefore(from) || ChronoUnit.DAYS.between(from, to) >= MAX_RANGE_DAYS) {
            throw new SystemRuntimeErrorException(
                SystemMessage.field("VALIDATION_INVALID_VALUE", "to").build(), HttpStatus.BAD_REQUEST);
        }
        return DayMarkerList.builder()
            .items(repository.findByCreatedByAndMarkerDateBetweenAndDeletedFalseOrderByMarkerDateAscKindAsc(userId, from, to)
                .stream().map(DayMarkerService::toResponse).toList())
            .build();
    }

    @Transactional
    public DayMarkerResponse set(UUID userId, LocalDate date, String kind, SetDayMarkerRequest request) {
        if (!KINDS.contains(kind)) {
            throw new SystemRuntimeErrorException(
                SystemMessage.field("VALIDATION_INVALID_VALUE", "kind").build(), HttpStatus.BAD_REQUEST);
        }
        LocalDate today = LocalDate.now(clock.getIfAvailable(Clock::systemUTC).withZone(ownerZone.zoneId()));
        if (date.isBefore(today.minusDays(DAYS_BACK)) || date.isAfter(today.plusDays(1))) {
            throw new SystemRuntimeErrorException(
                SystemMessage.field("DAY_MARKER_DATE_OUT_OF_WINDOW", "date").build(), HttpStatus.BAD_REQUEST);
        }
        DayMarkerEntity row = repository.findByCreatedByAndMarkerDateAndKindAndDeletedFalse(userId, date, kind)
            .orElseGet(() -> {
                DayMarkerEntity e = new DayMarkerEntity();
                e.setCreatedBy(userId); // server-side from the principal, never from the client
                e.setMarkerDate(date);
                e.setKind(kind);
                return e;
            });
        row.setCount(request.getCount());
        return toResponse(repository.saveAndFlush(row));
    }

    private static DayMarkerResponse toResponse(DayMarkerEntity e) {
        return DayMarkerResponse.builder().date(e.getMarkerDate()).kind(e.getKind()).count(e.getCount()).build();
    }
}
