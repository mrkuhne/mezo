package io.mrkuhne.mezo.feature.companion.usermodel.service;

import io.mrkuhne.mezo.feature.companion.service.SensitivityGate;
import io.mrkuhne.mezo.feature.companion.service.Sensitivity;
import io.mrkuhne.mezo.feature.companion.service.OpenAreas;
import io.mrkuhne.mezo.api.dto.CompanionUserModelLine;
import io.mrkuhne.mezo.api.dto.CompanionUserModelResponse;
import io.mrkuhne.mezo.api.dto.CompanionUserModelSource;
import io.mrkuhne.mezo.feature.auth.service.PromptPersona;
import io.mrkuhne.mezo.feature.companion.CharacterPromptSource;
import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import io.mrkuhne.mezo.feature.companion.memory.config.AtlasMemoryProperties;
import io.mrkuhne.mezo.feature.companion.service.KnowledgeFactService;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import io.mrkuhne.mezo.feature.companion.service.PersonalContextAssembler;
import io.mrkuhne.mezo.feature.companion.usermodel.UserModel;
import io.mrkuhne.mezo.feature.companion.usermodel.UserModel.Line;
import io.mrkuhne.mezo.feature.companion.usermodel.UserModel.Origin;
import io.mrkuhne.mezo.feature.companion.usermodel.UserModel.Section;
import io.mrkuhne.mezo.feature.companion.usermodel.UserModel.SourceRef;
import io.mrkuhne.mezo.feature.companion.usermodel.UserModelComposer;
import io.mrkuhne.mezo.feature.companion.usermodel.UserModelComposer.BlockLine;
import io.mrkuhne.mezo.feature.companion.usermodel.UserModelComposer.FactInput;
import io.mrkuhne.mezo.feature.companion.usermodel.UserModelDomains;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;

/**
 * Atlas 3.1 (mezo-r36n9.485.9): the one picture of the user, composed on every call from the canonical stores — the
 * current, prompt-enabled facts (ranked as the facts-always block ranked them), the personal background blocks and the
 * experts' dossier. Nothing is stored and no model is called, so a forgotten, paused, replaced or ended fact is gone
 * from the picture the moment its row says so.
 *
 * <p>The picture renders the facts: the compact part for the stable prompt prefix and, per question, the detail of the
 * question's domain. The personal background and the dossier keep rendering as their own blocks (the background
 * depends on today's date and is what the settings preview shows). The CHAT prompt carries the background next to the
 * facts, so there a fact the background already says is not sent twice; a prompt without the background (most
 * proactive generators) gets every fact — only a fact stored twice is merged.
 *
 * <p>Every source is optional and fail-open: a source that throws contributes nothing and is logged once per call.
 */
@Slf4j
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class UserModelService {

    /** The compact block's header — the facts-always header's wording, for the picture. */
    public static final String HEADER =
            "\n\nKÉP {{NÉV}} személyéről (ezt tudod róla korábbról):\n"
            + "Használd természetesen, amikor releváns — ne sorold fel. "
            + "Ritkán, ha illik, egy félmondatban jelezheted, hogy tudod („ahogy mondtad…\").\n";

    /** The per-question detail block's header. */
    public static final String DETAIL_HEADER =
            "\n\n[Kép róla — további megfigyelések a kérdés területéhez; nyersanyag, nem felolvasandó lista]\n";

    /** The personal-background sections the picture reads for duplicates (custom instructions and tone are not memory). */
    private static final Set<String> BACKGROUND_SECTIONS = Set.of("core", "about", "learned");

    private final AtlasMemoryProperties atlas;
    private final KnowledgeFactService facts;
    private final PersonalContextAssembler personal;
    private final ObjectProvider<CharacterPromptSource> character;
    private final OwnerToday ownerToday;
    private final PromptPersona persona;
    /** Atlas 4.2 (sensitivity-gate): what the shared part and what the question's detail may carry. */
    private final SensitivityGate gate;
    private final io.mrkuhne.mezo.feature.companion.repository.PatternRepository patterns;
    /** Atlas 3.3: the „Nemrég változott” lines (only while change-history is on). */
    private final io.mrkuhne.mezo.feature.companion.service.history.FactHistoryService factHistory;

    /** The header of the recent-changes part of the compact picture. */
    public static final String RECENT_HEADER =
            "[Nemrég változott — a „Korábban” érték már NEM igaz, a „Most” az érvényes; csak akkor említsd, ha a változásról van szó]\n";

    public boolean on() {
        return atlas.userModel();
    }

    /** The whole picture as the chat sees it: compact facts, the reserve, and the lines the sibling blocks carry. */
    public UserModel of(UUID userId) {
        return of(userId, always(facts.rankedPromptFacts(userId)), true);
    }

    /** Atlas 4.2 (sensitivity-gate): the facts the part every question shares may carry; all of them while it is off. */
    private List<KnowledgeFactEntity> always(List<KnowledgeFactEntity> ranked) {
        return allowed(ranked, gate.always());
    }

    private static List<KnowledgeFactEntity> allowed(List<KnowledgeFactEntity> ranked, OpenAreas areas) {
        return areas.all() ? ranked : ranked.stream().filter(areas::allows).toList();
    }

    /**
     * Atlas 4.2: the facts the question's areas open beyond the shared part, those whose own words name the area (an
     * injury, an allergy, a medication) first.
     */
    private List<KnowledgeFactEntity> opened(List<KnowledgeFactEntity> ranked, OpenAreas areas) {
        OpenAreas always = gate.always();
        if (always.all()) {
            return List.of();
        }
        return ranked.stream().filter(fact -> !always.allows(fact) && areas.allows(fact))
                .sorted(java.util.Comparator.comparing(fact -> !namesArea(fact))).toList();
    }

    private static boolean namesArea(KnowledgeFactEntity fact) {
        return !Sensitivity.NONE.equals(Sensitivity.floor(fact.getFactText()));
    }

    /** {@code siblings} false: the facts alone — for a prompt that does not carry the background next to them. */
    private UserModel of(UUID userId, List<KnowledgeFactEntity> rankedFacts, boolean siblings) {
        LocalDate today = ownerToday.today();
        Set<UUID> older = olderObservations(userId, rankedFacts, today);
        List<FactInput> ranked = new ArrayList<>();
        // Atlas 3.2: an observation Atlas has not seen again for a long time keeps its uncertainty — it goes to the
        // end of the rank (so it leaves the compact picture first) and says so; it stays in Tudás and in recall
        rankedFacts.stream().filter(fact -> !older.contains(fact.getId())).forEach(fact -> ranked.add(input(fact, today)));
        rankedFacts.stream().filter(fact -> older.contains(fact.getId())).forEach(fact -> ranked.add(older(input(fact, today))));
        List<BlockLine> blocks = new ArrayList<>();
        if (siblings) {
            blocks.addAll(backgroundLines(userId, today));
            blocks.addAll(characterLines(userId));
        }
        return UserModelComposer.compose(ranked, blocks, atlas.userModelBudget());
    }

    /** The picture for inspection ({@code GET /api/companion/user-model}): every line with its source records. */
    public CompanionUserModelResponse view(UUID userId) {
        UserModel model = of(userId);
        String body = UserModelComposer.renderCompact(model);
        if (!body.isEmpty()) {
            body += recentChanges(userId, always(facts.rankedPromptFacts(userId)), gate.always());
        }
        return CompanionUserModelResponse.builder()
                .enabled(on())
                .compactText(body.isEmpty() ? "" : persona.render(userId, HEADER) + body)
                .droppedDuplicates(model.droppedDuplicates())
                .lines(model.lines().stream().map(line -> CompanionUserModelLine.builder()
                        .section(lower(line.section())).origin(lower(line.origin())).placement(lower(line.placement()))
                        .domain(line.domain()).text(line.text())
                        .sources(line.sources().stream().map(source -> CompanionUserModelSource.builder()
                                .kind(source.kind()).id(source.id()).build()).toList())
                        .build()).toList())
                .build();
    }

    private static String lower(Enum<?> value) {
        return value.name().toLowerCase(java.util.Locale.ROOT);
    }

    /**
     * The compact fact block for a stable prompt prefix — "" when the picture has no fact. {@code chat}: the prompt
     * carries the personal background next to it (the chat), so a fact the background already says is left out; any
     * other prompt gets every fact.
     */
    public String compactBlock(UUID userId, boolean chat) {
        return compactBlock(userId, chat, gate.always());
    }

    /** The same with the areas a channel may carry. */
    public String compactBlock(UUID userId, boolean chat, OpenAreas areas) {
        List<KnowledgeFactEntity> ranked = allowed(facts.rankedPromptFacts(userId), areas);
        return compactBlock(userId, ranked, of(userId, ranked, chat), areas);
    }

    /**
     * Everything one chat turn needs from the picture, composed ONCE (mezo-r36n9.485.27): the fact read, the
     * composition and (with {@code change-history}) the history index run a single time per turn, on the turn's
     * own thread — so the turn's own writes (a fact forgotten in it) are already in it.
     *
     * @param compactBlock      the stable prefix's fact block ({@link #compactBlock}, chat form)
     * @param detailBlock       the question's domain detail ({@link #detailBlock})
     * @param promptFactIds     the facts those two carry
     * @param recallableFactIds the facts the recall may bring back: the reserve outside the detail. Composed WITH
     *                          the sibling blocks, so a fact the prompt carries is never recallable
     */
    public record TurnPicture(String compactBlock, String detailBlock, Set<UUID> promptFactIds,
                              Set<UUID> recallableFactIds,
                              /** Atlas 4.1: the prompt facts with the text the blocks carry, for the manifest. */
                              java.util.Map<UUID, String> promptFacts,
                              /** Atlas 4.1: what the sibling blocks (background, dossier) say, sentence by sentence. */
                              List<String> siblingTexts) {

        /** Atlas 4.1: with only {@code keptDetail} of the detail in the prompt, the facts cut from it may come back too. */
        public Set<UUID> recallableFactIds(String keptDetail) {
            if (keptDetail.equals(detailBlock)) {
                return recallableFactIds;
            }
            Set<UUID> ids = new LinkedHashSet<>(recallableFactIds);
            promptFacts.forEach((id, text) -> {
                if (!compactBlock.contains(text) && !keptDetail.contains(text)) {
                    ids.add(id);
                }
            });
            return ids;
        }
    }

    public TurnPicture forTurn(UUID userId, String question) {
        return forTurn(userId, question, gate.forQuestion(userId, null, question));
    }

    public TurnPicture forTurn(UUID userId, String question, OpenAreas areas) {
        String asked = question == null ? "" : question;
        List<KnowledgeFactEntity> all = facts.rankedPromptFacts(userId);
        List<KnowledgeFactEntity> ranked = always(all);
        UserModel model = of(userId, ranked, true);
        List<KnowledgeFactEntity> opened = opened(all, areas);
        List<Line> detail = detail(model, asked, opened);
        Set<UUID> prompt = new LinkedHashSet<>();
        model.compactFacts().forEach(line -> prompt.add(line.factId()));
        detail.forEach(line -> prompt.add(line.factId()));
        java.util.Map<UUID, String> texts = new java.util.LinkedHashMap<>();
        model.compactFacts().forEach(line -> texts.put(line.factId(), line.text()));
        detail.forEach(line -> texts.putIfAbsent(line.factId(), line.text()));
        Set<UUID> recallable = new LinkedHashSet<>();
        model.reserve().forEach(line -> recallable.add(line.factId()));
        opened.forEach(fact -> recallable.add(fact.getId()));
        recallable.removeAll(prompt);
        return new TurnPicture(compactBlock(userId, ranked, model, gate.always()), detailBlock(detail),
                java.util.Collections.unmodifiableSet(prompt), java.util.Collections.unmodifiableSet(recallable),
                java.util.Collections.unmodifiableMap(texts),
                model.lines().stream().filter(line -> line.placement() == UserModel.Placement.OWN_BLOCK)
                        .map(Line::text).toList());
    }

    private String compactBlock(UUID userId, List<KnowledgeFactEntity> ranked, UserModel model, OpenAreas areas) {
        String body = UserModelComposer.renderCompact(model);
        if (!body.isEmpty()) {
            body += recentChanges(userId, ranked, areas);
        }
        if (body.length() > atlas.userModelBudget().compactChars()) {
            // only what he said (and pinned / confirmed observations) is left, and that is never trimmed; the
            // recent-changes lines (Atlas 3.3, at most history-budget.recent-lines) count here too
            log.warn("User model: the compact picture of user {} is {} chars, over its budget of {}", userId,
                    body.length(), atlas.userModelBudget().compactChars());
        }
        return body.isEmpty() ? "" : persona.render(userId, HEADER) + body;
    }

    /**
     * Atlas 3.3 (switch {@code change-history}): what changed lately, as „Korábban … Most …” pairs — only a real
     * change of the world (a newer fact replaced an older one), never a corrected wording (that was never true), at
     * most {@code history-budget.recent-lines} from the last {@code recent-days}, newest first. "" while the switch
     * is off or nothing changed. Older history is the history tool's. The text depends only on the facts and the
     * day, so the cached prompt prefix stays stable between two changes.
     */
    String recentChanges(UUID userId, List<KnowledgeFactEntity> rankedFacts, OpenAreas areas) {
        if (!atlas.changeHistory() || rankedFacts.isEmpty()) {
            return "";
        }
        LocalDate since = ownerToday.today().minusDays(atlas.historyBudget().recentDays());
        var histories = factHistory.historiesOf(userId, rankedFacts);
        record Change(LocalDate until, String before, String now) {}
        List<Change> changes = new ArrayList<>();
        for (KnowledgeFactEntity fact : rankedFacts) {
            var history = histories.get(fact.getId());
            if (history == null || history.ended()) {
                continue;
            }
            history.earlier().stream()
                    .filter(v -> io.mrkuhne.mezo.feature.companion.service.history.FactHistoryService.HOW_REPLACED
                            .equals(v.how()) && v.until() != null && !v.until().isBefore(since))
                    .filter(v -> areas.allows(null, v.text())) // Atlas 4.2: an earlier wording has no label of its own
                    .findFirst()
                    .ifPresent(v -> changes.add(new Change(v.until(), v.text(), fact.getFactText())));
        }
        if (changes.isEmpty()) {
            return "";
        }
        changes.sort(java.util.Comparator.comparing(Change::until).reversed().thenComparing(Change::now));
        StringBuilder block = new StringBuilder(RECENT_HEADER);
        changes.stream().limit(Math.max(0, atlas.historyBudget().recentLines())).forEach(change -> block
                .append("- Korábban: ").append(sentence(change.before()))
                .append(" (").append(java.time.YearMonth.from(change.until())).append("-ig). Most: ")
                .append(oneLine(change.now())).append('\n'));
        return block.toString();
    }

    /** A wording on one line: a line break inside a fact must not start a line of its own in the prompt. */
    private static String oneLine(String text) {
        return text.replaceAll("\\s+", " ").strip();
    }

    /** A wording without its closing full stop (the date follows in brackets). */
    private static String sentence(String text) {
        String trimmed = oneLine(text);
        return trimmed.endsWith(".") ? trimmed.substring(0, trimmed.length() - 1) : trimmed;
    }

    /** The facts of the question's domain that did not fit the compact picture — "" when there is none. */
    public String detailBlock(UUID userId, String question) {
        if (UserModelDomains.of(question).isEmpty() && !gate.on()) {
            return ""; // small talk: nothing to compose
        }
        return forTurn(userId, question).detailBlock();
    }

    private static String detailBlock(List<Line> lines) {
        if (lines.isEmpty()) {
            return "";
        }
        StringBuilder block = new StringBuilder(DETAIL_HEADER);
        lines.forEach(line -> block.append(line.rendered()));
        return block.toString();
    }

    /** The facts the chat prompt carries for this question: the compact picture and the question's detail. */
    public Set<UUID> promptFactIds(UUID userId, String question) {
        return promptFactIds(userId, facts.rankedPromptFacts(userId), question, gate.forQuestion(userId, null, question));
    }

    private Set<UUID> promptFactIds(UUID userId, List<KnowledgeFactEntity> all, String question, OpenAreas areas) {
        UserModel model = of(userId, always(all), true);
        Set<UUID> ids = new LinkedHashSet<>();
        model.compactFacts().forEach(line -> ids.add(line.factId()));
        detail(model, question, opened(all, areas)).forEach(line -> ids.add(line.factId()));
        return ids;
    }

    /**
     * The facts a chat answer to {@code question} was given, strongest first (answer attribution): the compact
     * picture, the question's detail, and the facts the recall brought back ({@code recalled}).
     */
    public List<KnowledgeFactEntity> offeredFacts(UUID userId, String question, Set<UUID> recalled, OpenAreas areas) {
        List<KnowledgeFactEntity> ranked = facts.rankedPromptFacts(userId);
        Set<UUID> offered = promptFactIds(userId, ranked, question == null ? "" : question, areas);
        return ranked.stream().filter(fact -> offered.contains(fact.getId()) || recalled.contains(fact.getId()))
                .toList();
    }

    /**
     * The facts the chat recall may bring back for this question: those outside the compact picture and outside the
     * question's detail. Composed from the facts alone (two queries) — the recall runs under a deadline; a fact a
     * sibling block already carries is at worst recalled once more. With {@code context-budget} on the detail may have
     * been cut from the prompt, and this caller (the search tool) cannot know: the whole reserve may come back.
     */
    public Set<UUID> recallableFactIds(UUID userId, String question) {
        List<KnowledgeFactEntity> all = facts.rankedPromptFacts(userId);
        List<KnowledgeFactEntity> ranked = always(all);
        UserModel model = of(userId, ranked, false);
        Set<UUID> ids = new LinkedHashSet<>();
        if (ranked.size() < all.size()) {
            // Atlas 4.2: what the shared part leaves out may come back; the recall checks its area by itself
            all.forEach(fact -> ids.add(fact.getId()));
            ranked.forEach(fact -> ids.remove(fact.getId()));
        }
        model.reserve().forEach(line -> ids.add(line.factId()));
        if (!atlas.contextBudget()) {
            detail(model, question, List.of()).forEach(line -> ids.remove(line.factId()));
        }
        return ids;
    }

    /**
     * The question's detail: what its areas open first (one that names an injury, an allergy or a medication always, the
     * others within the budget), then the domain's facts in the rest of it.
     */
    private List<Line> detail(UserModel model, String question, List<KnowledgeFactEntity> opened) {
        int budget = atlas.userModelBudget().detailChars();
        if (opened.isEmpty()) {
            return UserModelComposer.detail(model, UserModelDomains.of(question), budget);
        }
        LocalDate today = ownerToday.today();
        List<Line> lines = new ArrayList<>();
        int chars = 0;
        for (KnowledgeFactEntity fact : opened) {
            Line line = UserModelComposer.reserved(input(fact, today));
            int size = line.rendered().length();
            if (chars + size > (namesArea(fact) ? 2 * budget : budget)) {
                continue;
            }
            lines.add(line);
            chars += size;
        }
        lines.addAll(UserModelComposer.detail(model, UserModelDomains.of(question), Math.max(0, budget - chars)));
        return lines;
    }

    /** What an older observation's suffix says. */
    static final String OLDER_OBSERVATION = "régebbi megfigyelés";

    /**
     * Atlas 3.2 ({@code background-synthesis}): the pattern-sourced facts that showed no sign of life for more than
     * {@code synthesis-budget.observation-stale-days} before the owner's today. A sign of life is the newest of: the
     * pattern's last detection (frozen once the pattern is confirmed), its last re-check, the fact's last
     * reinforcement (how a confirmed pattern that keeps recurring shows) and the owner's confirmation. Empty while the
     * switch is off. Day precision on purpose: the cached prompt prefix must not change from turn to turn.
     */
    private Set<UUID> olderObservations(UUID userId, List<KnowledgeFactEntity> rankedFacts, LocalDate today) {
        if (!atlas.backgroundSynthesis() || rankedFacts.stream()
                .noneMatch(fact -> KnowledgeFactEntity.SOURCE_PATTERN.equals(fact.getSource()))) {
            return Set.of();
        }
        java.time.Instant horizon = today.minusDays(atlas.synthesisBudget().observationStaleDays())
                .atStartOfDay(ownerToday.zone()).toInstant();
        java.util.Map<UUID, KnowledgeFactEntity> patternFacts = rankedFacts.stream()
                .filter(fact -> KnowledgeFactEntity.SOURCE_PATTERN.equals(fact.getSource()))
                .collect(java.util.stream.Collectors.toMap(KnowledgeFactEntity::getId, fact -> fact, (a, b) -> a));
        return patterns.findByCreatedByAndPromotedFactIdIsNotNullAndDeletedFalse(userId).stream()
                .filter(pattern -> patternFacts.containsKey(pattern.getPromotedFactId()))
                .filter(pattern -> {
                    java.time.Instant seen = lastSeen(pattern, patternFacts.get(pattern.getPromotedFactId()));
                    return seen != null && seen.isBefore(horizon);
                })
                .map(io.mrkuhne.mezo.feature.companion.entity.PatternEntity::getPromotedFactId)
                .collect(java.util.stream.Collectors.toSet());
    }

    private static java.time.Instant lastSeen(io.mrkuhne.mezo.feature.companion.entity.PatternEntity pattern,
                                              KnowledgeFactEntity fact) {
        return java.util.stream.Stream.of(pattern.getLastDetectedAt(), pattern.getRecheckedAt(),
                        fact.getLastReinforcedAt(), fact.getOwnerConfirmedAt())
                .filter(java.util.Objects::nonNull).max(java.util.Comparator.naturalOrder()).orElse(null);
    }

    private static FactInput older(FactInput fact) {
        if (fact.suffix().isEmpty()) {
            return fact; // provenance labels are off: nothing is appended to any line
        }
        String suffix = fact.suffix().endsWith(")")
                ? fact.suffix().substring(0, fact.suffix().length() - 1) + " · " + OLDER_OBSERVATION + ")"
                : fact.suffix() + " (" + OLDER_OBSERVATION + ")";
        return new FactInput(fact.id(), fact.category(), fact.label(), fact.text(), suffix, fact.origin(),
                fact.temporary(), fact.keep());
    }

    private FactInput input(KnowledgeFactEntity fact, LocalDate today) {
        boolean provenance = atlas.structuredExtraction() && atlas.trustFence();
        return new FactInput(fact.getId(), fact.getCategory(), KnowledgeFactService.categoryLabel(fact.getCategory()),
                fact.getFactText(), provenance ? KnowledgeFactService.provenanceSuffix(fact) : "", origin(fact.getCreatedBy(), fact),
                fact.getValidTo() != null && !fact.getValidTo().isBefore(today),
                fact.isPinned() || fact.getOwnerConfirmedAt() != null);
    }

    /**
     * Where a fact comes from. A merged fact's sentence is the model's, so its originals decide (mezo-r36n9.485.28): it
     * stands under his own words only when he said, wrote or answered every one of them.
     */
    private Origin origin(UUID userId, KnowledgeFactEntity fact) {
        Origin own = origin(fact);
        if (!KnowledgeFactEntity.SOURCE_MERGE.equals(fact.getSource()) || own == Origin.INFERRED) {
            return own;
        }
        List<Origin> originals = facts.mergedInto(userId, fact.getId()).stream()
                .map(original -> origin(userId, original)).toList();
        return originals.contains(Origin.INFERRED) ? Origin.INFERRED
                : originals.contains(Origin.OBSERVED) ? Origin.OBSERVED : own;
    }

    static Origin origin(KnowledgeFactEntity fact) {
        if ("inferred".equals(fact.getExplicitness())) {
            return Origin.INFERRED;
        }
        return switch (fact.getSource() == null ? "" : fact.getSource()) {
            case KnowledgeFactEntity.SOURCE_PATTERN, KnowledgeFactEntity.SOURCE_WEEKLY_REVIEW -> Origin.OBSERVED;
            case KnowledgeFactEntity.SOURCE_MANUAL -> Origin.WRITTEN;
            case KnowledgeFactEntity.SOURCE_QUESTION -> Origin.ANSWERED;
            default -> Origin.SAID;
        };
    }

    private List<BlockLine> backgroundLines(UUID userId, LocalDate today) {
        try {
            List<BlockLine> lines = new ArrayList<>();
            for (var section : personal.assemble(userId, today).getSections()) {
                if (!Boolean.TRUE.equals(section.getIncluded()) || !BACKGROUND_SECTIONS.contains(section.getId())) {
                    continue;
                }
                SourceRef source = new SourceRef("personal_context:" + section.getId(), userId.toString());
                // the learned profile is derived text: it may stand in for an observation, never for his own words
                boolean own = !"learned".equals(section.getId());
                for (String text : sentences(section.getText())) {
                    lines.add(new BlockLine(Section.PROFILE, text, source, own));
                }
            }
            return lines;
        } catch (RuntimeException e) {
            log.warn("User model: the personal background was skipped for user {}", userId, e);
            return List.of();
        }
    }

    private List<BlockLine> characterLines(UUID userId) {
        try {
            CharacterPromptSource source = character.getIfAvailable();
            return source == null ? List.of() : source.claims(userId, gate.always()).stream()
                    .map(claim -> new BlockLine(Section.CHARACTER, claim.text(),
                            new SourceRef("character_claim", claim.id().toString()), false))
                    .toList();
        } catch (RuntimeException e) {
            log.warn("User model: the character dossier was skipped for user {}", userId, e);
            return List.of();
        }
    }

    /** A block's text as sentences: section titles and blank lines out, the JSON quoting of user text removed. */
    static List<String> sentences(String block) {
        List<String> found = new ArrayList<>();
        for (String raw : block.split("\\R")) {
            String line = raw.strip();
            if (line.isEmpty() || line.startsWith("[")) {
                continue;
            }
            if (line.length() >= 2 && line.startsWith("\"") && line.endsWith("\"")) {
                line = line.substring(1, line.length() - 1).replace("\\n", "\n").replace("\\\"", "\"");
            }
            for (String sentence : line.split("(?<=[.!?])\\s+|\\R")) {
                if (!sentence.isBlank()) {
                    found.add(sentence.strip());
                }
            }
        }
        return found;
    }
}
