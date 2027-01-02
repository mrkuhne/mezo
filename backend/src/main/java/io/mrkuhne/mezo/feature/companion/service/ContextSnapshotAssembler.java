package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.feature.companion.tools.ToolText;
import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import io.mrkuhne.mezo.feature.lifelog.context.ContextProfile;
import io.mrkuhne.mezo.feature.lifelog.context.RenderedContext;
import io.mrkuhne.mezo.feature.lifelog.fact.FactStatus;
import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.LifeFact;
import io.mrkuhne.mezo.feature.lifelog.fact.StandingType;
import io.mrkuhne.mezo.feature.lifelog.service.FindingShelf;
import io.mrkuhne.mezo.feature.lifelog.service.LifeContext;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.time.LocalDate;
import java.time.LocalTime;
import java.util.EnumSet;
import java.util.Set;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;

/**
 * How he stands on a day, for the texts Atlas writes (mezo-r36n9.585): the lines {@link WorkedOutState} works out, then
 * everything the common source holds under the profile of the calling feature. What a feature sees is decided in
 * {@link AiFeature} and nowhere here; a kind he can log later reaches every caller by itself.
 *
 * <p>The text is the day's, so it goes into the volatile part of a prompt, never into the cached one.
 */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class ContextSnapshotAssembler {

    static final String HEADER = "\n\nAKTUÁLIS ÁLLAPOT (pillanatkép — ";
    static final String NO_DATA = ToolText.NO_DATA;

    /** What a text that plans the week after a closed one may lean on; the capacity and the aims have their own part. */
    private static final Set<StandingType> STANDING = EnumSet.complementOf(
        EnumSet.of(StandingType.CAPACITY, StandingType.LIFE_GOALS));

    private final LifeContext lifeContext;
    private final WorkedOutState workedOut;
    private final FindingShelf shelf;
    private final SensitivityGate gate;

    /** For a text Atlas starts: of his own words only what may come up unasked, without a mark where something is closed. */
    public String render(AiFeature feature, UUID user, LocalDate day) {
        return render(profile(feature), user, day);
    }

    /** The same with a profile the caller has narrowed. */
    public String render(ContextProfile profile, UUID user, LocalDate day) {
        return text(profile, user, day, gate.proactive(), "");
    }

    /** For an answer to him: {@code areas} are the sensitive parts this conversation opened. */
    public String render(AiFeature feature, UUID user, LocalDate day, OpenAreas areas) {
        return text(profile(feature), user, day, areas, SensitivityGate.CLOSED_PART);
    }

    /**
     * For the morning message. It is written before the night and the weight of the day are logged, and a prohibition in
     * the prompt was not enough: what the model does not read it cannot tell.
     */
    public String renderWithoutBiometrics(UUID user, LocalDate day) {
        String reason = "the morning message is written before they are logged";
        return render(profile(AiFeature.MESSAGE).exclude(FactType.SLEEP, reason).exclude(FactType.WEIGHT, reason)
            .exclude(StandingType.WEIGHT_TREND, reason), user, day);
    }

    /** Only the worked-out lines, for the chat: it reads the day itself through {@link ChatDay}. */
    public String workedOut(AiFeature feature, UUID user, LocalDate day, OpenAreas areas) {
        return HEADER + day + "):\n" + workedOut.lines(user,
            profile(feature).exclude(FactType.HABIT, "the day block next to it tells the chain"), day, areas);
    }

    /**
     * What a stored text about finished days is written from, with the fingerprint it is followed by. The page it stands
     * on works out its own numbers, so there are no worked-out lines here. What Atlas concluded meanwhile is told after
     * the facts and is not in the fingerprint: a new conclusion never makes a text old.
     */
    public RenderedContext facts(AiFeature feature, UUID user, LocalDate lastDay, OpenAreas areas) {
        return facts(feature, user, lastDay, areas, null);
    }

    /** The same for a text about an hour of {@code lastDay}: what happened after {@code until} is not told. */
    public RenderedContext facts(AiFeature feature, UUID user, LocalDate lastDay, OpenAreas areas, LocalTime until) {
        OpenAreas notes = SensitivityGate.measurements(areas);
        return lifeContext.assemble(user, profile(feature), lastDay,
            fact -> until == null || !happenedAfter(fact, lastDay, until), facts -> gate.shown(user, notes, "", facts))
            .followedBy(findings(feature, user, lastDay, areas));
    }

    /**
     * What the other features concluded and what he has already read, as far as this one may tell it; "" when there is
     * nothing. For the chat, which reads the day itself; every other text gets it from {@code render} and {@code facts}.
     */
    public String findings(AiFeature feature, UUID user, LocalDate day, OpenAreas areas) {
        return findings(profile(feature), user, day, areas);
    }

    private String findings(ContextProfile profile, UUID user, LocalDate day, OpenAreas areas) {
        return shelf.render(user, profile, day, sentence -> areas.allowsObservation(null, sentence));
    }

    /** The water of a day is one sum without an hour: it says nothing of an hour of that day. */
    private static boolean happenedAfter(LifeFact fact, LocalDate day, LocalTime until) {
        return fact.status() != FactStatus.PLANNED && fact.day().equals(day)
            && (fact.type() == FactType.WATER || fact.at() != null && fact.at().isAfter(until));
    }

    /** What holds for longer than a day, and nothing of the diary or of today's plan. */
    public String standing(UUID user, LocalDate day) {
        return lifeContext.standing(user, STANDING, day);
    }

    private String text(ContextProfile profile, UUID user, LocalDate day, OpenAreas areas, String mark) {
        OpenAreas notes = SensitivityGate.measurements(areas);
        return HEADER + day + "):\n" + workedOut.lines(user, profile, day, areas)
            + workedOut.lastValues(user, profile, day)
            + lifeContext.assemble(user, profile, day, facts -> gate.shown(user, notes, mark, facts))
                .followedBy(findings(profile, user, day, areas)).text();
    }

    private static ContextProfile profile(AiFeature feature) {
        return feature.profile().orElseThrow();
    }
}
