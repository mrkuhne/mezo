package io.mrkuhne.mezo.feature.appnotification.domain;

import java.util.Arrays;
import java.util.Optional;

/**
 * The AI-brain notification kinds (bd mezo-gzhp, spec 2026-08-18 §2; {@code weekly_review_ready}
 * added mezo-p2tr; {@code life_goal_plan} added mezo-iizd.7; {@code goal_suggestion} added
 * mezo-ricj.4) — the single source of truth for
 * kind key, push family (slice F3 maps it to a {@link NotificationCategory}), and the deeplink
 * base. {@code familyKey} is null for feed-only kinds and for events an existing push category
 * already covers; this prevents double notification. Pattern-detail kinds interpolate
 * {@code {pairKey}} into the deeplink at emit time.
 */
public enum AppNotificationKind {

    PATTERN_INBOX("pattern_inbox", "pattern", "/insights/patterns/"),
    PATTERN_SIGNAL("pattern_signal", "pattern", "/insights/patterns/"),
    HYPOTHESIS_NEW("hypothesis_new", "pattern", "/insights"),
    FACT_CANDIDATE("fact_candidate", "knowledge", "/mezo/rolad"),
    FACT_REINFORCED("fact_reinforced", "knowledge", "/insights/knowledge"),
    MEMOIR_READY("memoir_ready", null, "/insights/memoir"),
    PREDICTION_NEW("prediction_new", "prediction", "/insights/predictions"),
    PREDICTION_OUTCOME("prediction_outcome", "prediction", "/insights/predictions"),
    EXPERIMENT_PROPOSED("experiment_proposed", "experiment", "/insights/experiments"),
    EXPERIMENT_CLOSED("experiment_closed", "experiment", "/insights/experiments"),
    CHALLENGE_EVENT("challenge_event", "challenge", "/train"),
    MEMORY_NOTE("memory_note", "memory", "/insights/memoria"),
    /** mezo-p2tr: familyKey null like {@code memoir_ready} — the Task 7 push category reads this
     *  row itself, so a second family here would double-notify. */
    WEEKLY_REVIEW_READY("weekly_review_ready", null, "/me/week"),
    /** mezo-iizd.7: a ha–akkor terv megszólalása. familyKey null (feed-only, spec D-3) — a
     *  {@code /me/goals} bázis mellé az emitter a konkrét cél id-jét teszi. */
    LIFE_GOAL_PLAN("life_goal_plan", null, "/me/goals"),
    /** mezo-ricj.4: feed-only; the concrete suggestion id is appended after commit. */
    GOAL_SUGGESTION("goal_suggestion", null, "/me/goals/weight/suggestions"),
    /* ── mezo-0cbh: the four kinds the last week's features were missing. ALL feed-only
     *  (familyKey null) BY REQUEST — these are things to find when you next open the app, not
     *  things worth a phone buzz. Each rides a decision queue or a rare, earned moment. */
    /** The nightly extraction pass proposed unknown names as candidates — a queue that waits for
     *  an accept/reject, and until now only the Emberek hub tile ever said so. */
    PERSON_CANDIDATE("person_candidate", null, "/me/people/jeloltek"),
    /** An undecided graph candidate: LIFE_EVENT from the nightly pass, SEASON from the quarterly
     *  deep read. Two producers, one kind — the {@code challenge_event} precedent. */
    GRAPH_CANDIDATE("graph_candidate", null, "/mezo/rolad"),
    /** A habit crossed the automaticity threshold. The deeplink base takes the habit key at emit
     *  time (the pattern kinds' idiom); once-ever per habit, enforced by the dedup key. */
    HABIT_FORMATION("habit_formation", null, "/nap/rutin/szokas"),
    /** The monthly deep-read konzílium wrote a new portrait — the {@code memoir_ready} /
     *  {@code weekly_review_ready} shape: "something about you is finished". */
    CHARACTER_PORTRAIT("character_portrait", null, "/me/karakter"),
    /** A heti konzílium ÉRDEMBEN változtatott a dossziédon (üres hét néma marad). Egy fejezet
     *  nyitása ugyanennek a futásnak a része, ezért NEM külön fajta — a sor szövegét vezeti. */
    KONZILIUM_VERDICT("konzilium_verdict", null, "/me/karakter/konzilium"),
    /** Reflexió S4 (mezo-eq85.4): Mezo észrevett valamit a mai szövegedben. A {@code pattern}
     *  családon utazik, mint a másik három minta-fajta — az észrevétel ugyanarról szól, csak a
     *  felülete más (az Észrevételek fül, nem a Minták lista). */
    OBSERVATION_NEW("observation_new", "pattern", "/nap/uzenetek?tab=eszrevetelek"),
    /** Csapatfal H2 (mezo-a9bo7.13): megjött a nap esti kiadása a csapat üzenőfalára. A
     *  {@code pattern} családon utazik — az {@link #OBSERVATION_NEW} precedense: ugyanazokról a
     *  napi észlelésekről szól, csak a felülete más (az üzenőfal, nem az Észrevételek fül). Csak
     *  publikált, legalább egy posztot hozó kiadás emitál; a csendes nap néma marad. */
    TEAM_EDITION("team_edition", "pattern", "/mezo"),
    /** Csapatfal Act III Task 10 (mezo-a9bo7.23): a team chat ügy phone push — at most
     *  {@code TeamChatProperties.maxPushesPerDay} per user per local day, the second only when its
     *  flag key outranks every ügy already pushed that day ({@code TeamChatPushPolicy}), never on a
     *  resolution. familyKey {@code intervention}: the generic feed-anchored path
     *  ({@code AnchorResolver.feedAnchors}) wake-defers it like every other feed family, riding the
     *  existing {@code intervention} push category rather than a new one. Deeplinks into the ügy's
     *  own chat surface, not the {@link #TEAM_EDITION} wall. */
    TEAM_CHAT("team_chat", "intervention", "/mezo/elo"),
    /** mezo-3n2so Task 6: the Monday adaptive-review run's own bell — a worth-saying learned week
     *  (the {@link io.mrkuhne.mezo.feature.goal.engine.service.WeeklyCardPolicy} the weekly-summary
     *  card already uses). Feed-only (familyKey null), like the other weekly summaries. */
    EXPENDITURE_WEEK("expenditure_week", null, "/fuel/tanulas"),
    /** mezo-rrjxe ("Most ne tanulj"): a timed learning pause ended by itself - "Újra figyelek". Feed-only
     *  (familyKey null): never a phone buzz, least of all at night. */
    LEARNING_RESUMED("learning_resumed", null, "/me/tanulas"),
    /** mezo-rrjxe: an open-ended pause is still on after 3 days - ONE gentle reminder, feed-only. */
    LEARNING_PAUSE_REMINDER("learning_pause_reminder", null, "/me/tanulas");

    /** Final review I3 (mezo-a9bo7.25): the dedup-key suffix a producer appends when its row may
     *  ring inside the quiet window (a library entry's {@code quietHoursExempt}). The feed-anchored
     *  push path ({@code AnchorResolver.feedAnchors}) reads it back, so the quiet-window rule of
     *  the {@code intervention} / {@code challenge} families lets exactly those rows through. */
    public static final String QUIET_HOURS_EXEMPT_SUFFIX = ":quiet-exempt";

    /** Whether a row's dedup key marks it quiet-hours exempt ({@link #QUIET_HOURS_EXEMPT_SUFFIX}). */
    public static boolean quietHoursExempt(String dedupKey) {
        return dedupKey != null && dedupKey.endsWith(QUIET_HOURS_EXEMPT_SUFFIX);
    }

    private final String key;
    private final String familyKey;
    private final String deeplink;

    AppNotificationKind(String key, String familyKey, String deeplink) {
        this.key = key;
        this.familyKey = familyKey;
        this.deeplink = deeplink;
    }

    /** The stable wire key persisted in {@code app_notification.kind}. */
    public String key() {
        return key;
    }

    /** The push category key this kind rides in slice F3 — null = no feed-driven push. */
    public String familyKey() {
        return familyKey;
    }

    /** The deeplink base; the two pattern kinds append the pairKey at emit time. */
    public String deeplink() {
        return deeplink;
    }

    public static Optional<AppNotificationKind> fromKey(String key) {
        return Arrays.stream(values()).filter(k -> k.key.equals(key)).findFirst();
    }
}
