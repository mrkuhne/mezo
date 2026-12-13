package io.mrkuhne.mezo.feature.atlas.view.service;

import io.mrkuhne.mezo.api.dto.AtlasViewKind;
import io.mrkuhne.mezo.api.dto.AtlasViewKindParam;
import io.mrkuhne.mezo.api.dto.AtlasViewMetric;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasBlockResolver;
import io.mrkuhne.mezo.feature.atlas.core.service.AtlasDataUseService;
import io.mrkuhne.mezo.feature.atlas.view.metric.MetricInfos;
import io.mrkuhne.mezo.feature.atlas.view.metric.ViewFormat;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.util.ArrayList;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;

/** The discoverable side of the view: which request kinds exist and which metrics the owner may ask for. */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.ATLAS_VIEW_SWITCH, havingValue = "true")
public class ViewCatalogService {

    private final AtlasDataUseService dataUse;
    private final ObjectProvider<AtlasBlockResolver> resolvers;

    public List<AtlasViewKind> kinds(String l) {
        List<AtlasViewKind> kinds = new ArrayList<>();
        kinds.add(kind("metric", "metric", true, l, "Egy szám (időszaki átlag vagy a nap értéke), változással és a saját megszokotthoz mérve.",
            "One number (period average or the day's value) with its change and against your own normal.",
            p("metric", "metric", true, l, "A mutató kulcsa.", "The metric key."), days(l, 7, 90)));
        kinds.add(kind("metric_group", "metric_group", true, l, "Néhány összetartozó szám egymás mellett.", "A few related numbers side by side.",
            p("metrics", "metric_list", true, l, "Legfeljebb 6 mutató.", "Up to 6 metrics."), days(l, 7, 90)));
        kinds.add(kind("time_series", "time_series", true, l, "Napról napra vonal; a hiányzó nap hiányzó marad.", "A day-by-day line; a missing day stays missing.",
            p("metric", "metric", true, l, "Az első mutató.", "The first metric."), p("metric2", "metric", false, l, "Opcionális második mutató.", "Optional second metric."),
            days(l, 14, 180), p("from", "date", false, l, "Kezdőnap (days helyett).", "First day (instead of days)."),
            p("to", "date", false, l, "Utolsó nap (alapértelmezés: ma).", "Last day (default today).")));
        kinds.add(kind("comparison", "comparison", true, l, "Ugyanaz a mutató két időszakban.", "The same metric in two periods.",
            p("metric", "metric", true, l, "A mutató kulcsa.", "The metric key."), days(l, 7, 90),
            p("compareDays", "integer", false, l, "Az összevetett, megelőző időszak hossza (alapértelmezés: days).", "Length of the earlier period compared with (default days)."),
            p("aFrom", "date", false, l, "Az A időszak kezdete (mind a négy dátummal együtt).", "Start of period A (with all four dates)."),
            p("aTo", "date", false, l, "Az A időszak vége.", "End of period A."),
            p("bFrom", "date", false, l, "A B időszak kezdete.", "Start of period B."), p("bTo", "date", false, l, "A B időszak vége.", "End of period B.")));
        kinds.add(kind("distribution", "distribution", true, l, "Hogyan oszlanak el egy mutató értékei.", "How the values of a metric spread.",
            p("metric", "metric", true, l, "A mutató kulcsa.", "The metric key."), days(l, 60, 180)));
        kinds.add(kind("relationship", "evidence", true, l, "Két mutató együttjárása a közös napokon; sosem ok-okozat.", "Two metrics moving together on shared days; never a cause.",
            p("metricX", "metric", true, l, "Az első mutató.", "The first metric."), p("metricY", "metric", true, l, "A második mutató.", "The second metric."), days(l, 60, 180)));
        kinds.add(kind("timeline", "timeline", true, l, "Mi történt, sorrendben.", "What happened, in order.", days(l, 7, 31),
            p("kinds", "text_list", false, l, "workout, sport, sleep, checkin, meal, habit (alapértelmezés: mind).", "workout, sport, sleep, checkin, meal, habit (default all).")));
        kinds.add(kind("daily_summary", "daily_summary", true, l, "Egy nap egy pillantásra, a hiányzó adatok listájával.", "One day at a glance with the list of what is missing.",
            p("date", "date", false, l, "A nap (alapértelmezés: ma).", "The day (default today).")));
        kinds.add(kind("routine_progress", "routine_progress", true, l, "Hogyan ment egy szokás (vagy az összes aktív).", "How a habit (or all active ones) went.",
            p("habit", "text", false, l, "A szokás neve vagy azonosítója; nélküle mind.", "The habit's name or id; without it all."), days(l, 14, 120)));
        kinds.add(kind("workout_summary", "workout_summary", true, l, "Egy befejezett edzés.", "One finished workout.",
            p("date", "date", false, l, "A nap; nélküle a legutóbbi.", "The day; without it the latest.")));
        kinds.add(kind("data_table", "data_table", true, l, "Napi sorok táblázata a kért mutatókkal.", "A table with a row per day for the metrics asked.",
            p("metrics", "metric_list", true, l, "Legfeljebb 6 mutató.", "Up to 6 metrics."), days(l, 7, 31)));
        kinds.add(kind("sources", "source_list", true, l, "A nézet többi blokkjának forrásai.", "The sources of the view's other blocks."));
        kinds.add(kind("action_preview", "action_preview", true, l, "Egy már létező műveleti kártya megmutatása.", "Shows an action card that already exists.",
            p("actionId", "uuid", true, l, "A kártya azonosítója; csak a sajátod.", "The card's id; only your own.")));
        kinds.add(kind("confirmation", "confirmation", true, l, "Igen/nem kérdés egy függő kártyán.", "A yes/no on a pending card.",
            p("actionId", "uuid", true, l, "A kártya azonosítója.", "The card's id."), p("text", "text", false, l, "A kérdés szövege.", "The question text.")));
        kinds.add(kind("insight", "insight", false, l, "Állítás az adatokról (csak a beszélgetésben).", "A statement about the data (chat only).",
            p("text", "text", true, l, "A szöveg; szám csak a nézet adataiból.", "The text; numbers only from the view's data."),
            p("basis", "text", false, l, "measured, statistical vagy model_text.", "measured, statistical or model_text.")));
        kinds.add(kind("recommendation", "recommendation", false, l, "Javaslat, amit figyelmen kívül lehet hagyni (csak a beszélgetésben).", "A suggestion that may be ignored (chat only).",
            p("text", "text", true, l, "A javaslat.", "The suggestion."), p("reason", "text", false, l, "Az indok.", "The reason."), p("caution", "text", false, l, "Óvatosság.", "A caution.")));
        kinds.add(kind("question", "question", false, l, "Kérdés a folytatás előtt (csak a beszélgetésben).", "A question before going on (chat only).",
            p("text", "text", true, l, "A kérdés.", "The question."), p("answerKind", "text", false, l, "free_text vagy yes_no.", "free_text or yes_no.")));
        kinds.add(kind("choice", "choice", false, l, "Kérdés kész válaszokkal (csak a beszélgetésben).", "A question with ready answers (chat only).",
            p("text", "text", true, l, "A kérdés.", "The question."), p("options", "text_list", true, l, "2–6 válasz.", "2 to 6 answers.")));
        kinds.addAll(capabilityKinds(l));
        return kinds;
    }

    /**
     * The kinds other capabilities serve through the same block SPI. Each is listed only while a resolver for it
     * exists, so a switched-off capability is not advertised.
     */
    private List<AtlasViewKind> capabilityKinds(String l) {
        Set<String> served = resolvers.stream().flatMap(r -> r.kinds().stream()).collect(Collectors.toSet());
        List<AtlasViewKind> kinds = new ArrayList<>();
        if (served.contains("discovery")) {
            kinds.add(kind("discovery", "insight", true, l, "Egy felfedezés a mögötte álló napokkal; megfigyelés, sosem ok-okozat.",
                "One discovery with the days behind it; an observation, never a cause.",
                p("id", "uuid", true, l, "A felfedezés azonosítója; csak a sajátod.", "The discovery's id; only your own.")));
        }
        if (served.contains("experiment_result")) {
            kinds.add(kind("experiment_result", "experiment_result", true, l, "Egy személyes kísérlet eredménye a saját alapidőszakodhoz mérve.",
                "The result of a personal experiment against your own baseline.",
                p("experimentId", "uuid", true, l, "A kísérlet azonosítója; csak a sajátod.", "The experiment's id; only your own.")));
        }
        if (served.contains("review_summary")) {
            kinds.add(kind("review_summary", "metric_group", true, l, "Egy időszak áttekintőjének fő számai.", "The key numbers of a period's review.",
                p("kind", "text", false, l, "week, month vagy year (alapértelmezés: week).", "week, month or year (default week)."),
                p("from", "date", false, l, "Az időszak első napja (alapértelmezés: a legutóbbi lezárt).", "The period's first day (default: the latest completed).")));
        }
        if (served.contains("twin_node")) {
            kinds.add(kind("twin_node", "insight", true, l, "Egy elem abból, amit Atlas rólad tud, a forrásával.", "One item of what Atlas knows about you, with its source.",
                p("kind", "text", true, l, "Az elem fajtája (az azonosító kettőspont előtti része, pl. fact).", "The item's kind (the id's part before the colon, e.g. fact)."),
                p("id", "text", true, l, "Az elem azonosítója a kettőspont után.", "The item's id after the colon.")));
        }
        if (served.contains("import_preview")) {
            kinds.add(kind("import_preview", "data_table", true, l, "Egy beolvasott dokumentum javasolt mezői, megerősítés előtt.",
                "The proposed fields of an imported document, before confirmation.",
                p("id", "uuid", true, l, "Az import-javaslat azonosítója; csak a sajátod.", "The import proposal's id; only your own.")));
        }
        return kinds;
    }

    public List<AtlasViewMetric> metrics(UUID owner, String l) {
        var allowed = dataUse.all(owner);
        return MetricInfos.all().stream().map(m -> AtlasViewMetric.builder().key(m.key().name()).label(m.label(l)).unit(m.unit())
            .domain(m.domain()).allowed(Boolean.TRUE.equals(allowed.get(m.domain()))).build()).toList();
    }

    private static AtlasViewKind kind(String kind, String block, boolean data, String l, String hu, String en, AtlasViewKindParam... params) {
        return AtlasViewKind.builder().kind(kind).blockType(block).dataKind(data).description(ViewFormat.pick(l, hu, en))
            .params(new ArrayList<>(List.of(params))).build();
    }

    private static AtlasViewKindParam p(String name, String type, boolean required, String l, String hu, String en) {
        return AtlasViewKindParam.builder().name(name).type(type).required(required).description(ViewFormat.pick(l, hu, en)).build();
    }

    private static AtlasViewKindParam days(String l, int def, int max) {
        return p("days", "integer", false, l, "Napok száma ma-ig visszafelé (alapértelmezés " + def + ", legfeljebb " + max + ").",
            "Days back from today (default " + def + ", at most " + max + ").");
    }
}
