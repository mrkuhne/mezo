package io.mrkuhne.mezo.feature.credit.controller;

import io.mrkuhne.mezo.feature.credit.service.CreditDenial;
import io.mrkuhne.mezo.feature.credit.service.CreditRequiredException;
import org.springframework.core.Ordered;
import org.springframework.core.annotation.Order;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;

/**
 * mezo-r36n9.458 spec §4.6: a refused gated action is HTTP 402 with the typed {@link CreditDenial} body, ahead of the
 * global handler's catch-all.
 */
@RestControllerAdvice
@Order(Ordered.HIGHEST_PRECEDENCE)
public class CreditExceptionHandler {

    @ExceptionHandler(CreditRequiredException.class)
    public ResponseEntity<CreditDenial> handle(CreditRequiredException e) {
        return ResponseEntity.status(HttpStatus.PAYMENT_REQUIRED).body(e.denial());
    }
}
