package io.mrkuhne.mezo.feature.credit.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.time.Instant;
import java.time.LocalDate;
import java.util.UUID;
import lombok.Getter;
import lombok.Setter;
import org.hibernate.annotations.UpdateTimestamp;

/** mezo-r36n9.458: an account's tier and credit balance — the row every spend locks. */
@Getter
@Setter
@Entity
@Table(name = "credit_account")
public class CreditAccountEntity {

    @Id
    @Column(name = "user_id", columnDefinition = "uuid")
    private UUID userId;

    /** The tier the account holds while its subscription runs (or for ever, when comped). */
    @Enumerated(EnumType.STRING)
    @Column(nullable = false, length = 8)
    private Tier tier;

    /** Given by the owner without payment (spec §4.6 Comped tiers). */
    @Column(name = "tier_comped", nullable = false)
    private boolean tierComped;

    /** The day the paid cycle counts from (renewal day of month). */
    @Column(name = "cycle_anchor", nullable = false)
    private LocalDate cycleAnchor;

    /** A downgrade waiting for the next renewal. */
    @Enumerated(EnumType.STRING)
    @Column(name = "pending_tier", length = 8)
    private Tier pendingTier;

    @Column(name = "subscription_product", length = 64)
    private String subscriptionProduct;

    @Column(name = "subscription_expires_at")
    private Instant subscriptionExpiresAt;

    @Column(name = "apple_original_transaction_id", length = 64)
    private String appleOriginalTransactionId;

    @Column(name = "balance_tenths", nullable = false)
    private int balanceTenths;

    /** What a refunded pack still owes; paid first from new credits. */
    @Column(name = "debt_tenths", nullable = false)
    private int debtTenths;

    @Column(name = "created_at", nullable = false, updatable = false)
    private Instant createdAt = Instant.now();

    @UpdateTimestamp
    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt;
}
