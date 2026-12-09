package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.api.dto.CompanionPreferencesRequest;
import io.mrkuhne.mezo.api.dto.CompanionPreferencesResponse;
import io.mrkuhne.mezo.feature.companion.repository.CompanionPreferencesRepository;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
@RequiredArgsConstructor
public class CompanionPreferencesService {
    private final CompanionPreferencesRepository repository;

    public CompanionPreferencesResponse get(UUID userId) {
        return repository.findByCreatedByAndDeletedFalse(userId)
                .map(row -> response(row.getAboutMe(), row.getCustomInstructions(), row.getUseLearnedProfile(),
                        row.getPersonality(), row.getStepsOpen(), row.getFollowUps()))
                .orElseGet(() -> response("", "", true, "default", false, true));
    }

    /** mezo-r36n9.18: the three chat fields are optional on the wire — an absent one keeps the stored value, so
     *  an older client that sends only the first three never resets them. */
    @Transactional
    public CompanionPreferencesResponse update(UUID userId, CompanionPreferencesRequest request) {
        CompanionPreferencesResponse current = get(userId);
        String personality = request.getPersonality() != null ? request.getPersonality().getValue()
                : current.getPersonality().getValue();
        boolean stepsOpen = request.getStepsOpen() != null ? request.getStepsOpen() : current.getStepsOpen();
        boolean followUps = request.getFollowUps() != null ? request.getFollowUps() : current.getFollowUps();
        repository.upsert(userId, request.getAboutMe(), request.getCustomInstructions(), request.getUseLearnedProfile(),
                personality, stepsOpen, followUps);
        return response(request.getAboutMe(), request.getCustomInstructions(), request.getUseLearnedProfile(),
                personality, stepsOpen, followUps);
    }

    private static CompanionPreferencesResponse response(String aboutMe, String instructions, boolean learned,
            String personality, boolean stepsOpen, boolean followUps) {
        return CompanionPreferencesResponse.builder().aboutMe(aboutMe).customInstructions(instructions)
                .useLearnedProfile(learned)
                .personality(CompanionPreferencesResponse.PersonalityEnum.fromValue(personality))
                .stepsOpen(stepsOpen).followUps(followUps).build();
    }
}
