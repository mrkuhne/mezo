package io.mrkuhne.mezo.feature.credit.service;

import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import org.springframework.http.HttpStatus;

/**
 * mezo-r36n9.458: a gated action needs allowance or credit it does not have; {@code CreditExceptionHandler} answers
 * 402 with the typed {@link CreditDenial} body.
 */
public class CreditRequiredException extends SystemRuntimeErrorException {

    private final transient CreditDenial denial;

    public CreditRequiredException(CreditDenial denial) {
        super(SystemMessage.error("CREDIT_REQUIRED").build(), HttpStatus.PAYMENT_REQUIRED);
        this.denial = denial;
    }

    public CreditDenial denial() {
        return denial;
    }
}
