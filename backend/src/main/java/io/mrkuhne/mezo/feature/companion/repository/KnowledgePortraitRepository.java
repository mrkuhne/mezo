package io.mrkuhne.mezo.feature.companion.repository;

import io.mrkuhne.mezo.feature.companion.entity.KnowledgePortraitEntity;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.UUID;

/** One portrait row per user — the id IS the user id. */
public interface KnowledgePortraitRepository extends JpaRepository<KnowledgePortraitEntity, UUID> {}
