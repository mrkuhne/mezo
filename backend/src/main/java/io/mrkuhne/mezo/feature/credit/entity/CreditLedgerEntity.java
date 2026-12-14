package io.mrkuhne.mezo.feature.credit.entity;

import io.mrkuhne.mezo.techcore.credit.CreditFeature;
import io.mrkuhne.mezo.techcore.persistence.OwnedEntity;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.util.UUID;
import lombok.Getter;
import lombok.Setter;
import org.hibernate.annotations.SQLRestriction;

/** mezo-r36n9.458: one balance change. Append-only; {@code sourceKey} makes every post idempotent per account. */
@Getter
@Setter
@Entity
@Table(name = "credit_ledger")
@SQLRestriction("is_deleted = false")
public class CreditLedgerEntity extends OwnedEntity {

    @Id
    @GeneratedValue
    @Column(columnDefinition = "uuid")
    private UUID id;

    /** Signed: positive adds, negative takes. */
    @Column(name = "amount_tenths", nullable = false)
    private int amountTenths;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false, length = 16)
    private CreditKind kind;

    @Enumerated(EnumType.STRING)
    @Column(length = 32)
    private CreditFeature feature;

    /** What caused it, e.g. {@code earn:meal:<id>}, {@code deepen:<messageId>}, {@code buy:<transactionId>}. */
    @Column(name = "source_key", nullable = false, length = 128)
    private String sourceKey;

    @Column(name = "balance_after", nullable = false)
    private int balanceAfter;
}
