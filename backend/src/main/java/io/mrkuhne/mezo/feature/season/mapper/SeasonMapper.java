package io.mrkuhne.mezo.feature.season.mapper;

import io.mrkuhne.mezo.api.dto.SeasonAdherence;
import io.mrkuhne.mezo.api.dto.SeasonAdherenceDay;
import io.mrkuhne.mezo.api.dto.SeasonAdherenceSession;
import io.mrkuhne.mezo.api.dto.SeasonAdherenceResponse;
import io.mrkuhne.mezo.api.dto.SeasonBand;
import io.mrkuhne.mezo.api.dto.SeasonBlockChoice;
import io.mrkuhne.mezo.api.dto.SeasonDraft;
import io.mrkuhne.mezo.api.dto.SeasonExperiment;
import io.mrkuhne.mezo.api.dto.SeasonExperimentOverlap;
import io.mrkuhne.mezo.api.dto.SeasonExperimentResult;
import io.mrkuhne.mezo.api.dto.SeasonExperimentSignal;
import io.mrkuhne.mezo.api.dto.SeasonExperimentSignalKey;
import io.mrkuhne.mezo.api.dto.SeasonExperiments;
import io.mrkuhne.mezo.api.dto.SeasonNumbers;
import io.mrkuhne.mezo.api.dto.SeasonBlockDay;
import io.mrkuhne.mezo.api.dto.SeasonBlockWeek;
import io.mrkuhne.mezo.api.dto.SeasonPreview;
import io.mrkuhne.mezo.api.dto.SeasonResponse;
import io.mrkuhne.mezo.api.dto.SeasonRules;
import io.mrkuhne.mezo.api.dto.SeasonSleepAnchor;
import io.mrkuhne.mezo.api.dto.SeasonSportSlot;
import io.mrkuhne.mezo.api.dto.SeasonTodo;
import io.mrkuhne.mezo.api.dto.SeasonWarning;
import io.mrkuhne.mezo.api.dto.SeasonDayNumbers;
import io.mrkuhne.mezo.api.dto.SeasonRutin;
import io.mrkuhne.mezo.api.dto.SeasonMacro;
import io.mrkuhne.mezo.api.dto.SeasonMacroStyle;
import io.mrkuhne.mezo.api.dto.SeasonRutinGymTime;
import io.mrkuhne.mezo.api.dto.SeasonRutinSportDetail;
import io.mrkuhne.mezo.feature.season.entity.SeasonDraftJson;
import io.mrkuhne.mezo.feature.season.entity.SeasonEntity;
import io.mrkuhne.mezo.feature.season.entity.SeasonExperimentEntity;
import io.mrkuhne.mezo.feature.season.entity.SeasonExperimentResultJson;
import io.mrkuhne.mezo.feature.season.entity.SeasonNumbersJson;
import io.mrkuhne.mezo.feature.season.service.AdherenceService;
import io.mrkuhne.mezo.feature.season.service.ExperimentService;
import io.mrkuhne.mezo.feature.season.service.SeasonPreviewService;
import java.math.BigDecimal;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import org.springframework.stereotype.Component;

/** Contract DTO ↔ season domain records (hand-written: the draft is a jsonb record, not an entity). */
@Component
public class SeasonMapper {

    public SeasonDraftJson fromDto(SeasonDraft d) {
        return new SeasonDraftJson(d.getTitle(), d.getTrajectory().getValue(), d.getTargetWeightKg(),
            d.getRatePctPerWeek(), d.getKgPerWeek(), d.getStartDate(), d.getWeeks(),
            d.getGymDays() == null ? List.of() : d.getGymDays().stream().distinct().sorted().toList(),
            d.getGymTime(),
            d.getSport() == null ? List.of() : d.getSport().stream()
                .map(s -> new SeasonDraftJson.SportSlot(s.getDayOfWeek(), s.getTime(), s.getDurationMin(), s.getSport(),
                    s.getKind(), blankToNull(s.getLocation()), blankToNull(s.getIntensityLabel())))
                .toList(),
            d.getSleepAnchor() == null ? null
                : new SeasonDraftJson.SleepAnchor(d.getSleepAnchor().getAnchor().getValue(), d.getSleepAnchor().getTime()),
            d.getAllowedRecipeIds() == null ? List.of() : List.copyOf(d.getAllowedRecipeIds()),
            d.getBlock() == null ? null : new SeasonDraftJson.Block(d.getBlock().getSource().getValue(),
                d.getBlock().getMesocycleId(), d.getBlock().getTemplateId()),
            rutin(d.getRutin()));
    }

    private static String blankToNull(String s) {
        return s == null || s.isBlank() ? null : s.strip();
    }

    private static SeasonDraftJson.Rutin rutin(SeasonRutin r) {
        if (r == null) {
            return null;
        }
        return new SeasonDraftJson.Rutin(r.getGoalKind() == null ? null : r.getGoalKind().getValue(),
            r.getNutritionMode() == null ? null : r.getNutritionMode().getValue(), r.getSleepMinutes(),
            r.getSessionMinutes(),
            r.getGymTimes() == null ? List.of() : r.getGymTimes().stream()
                .map(g -> new SeasonDraftJson.GymTime(g.getDayOfWeek(), g.getTime())).toList(),
            r.getSportDetails() == null ? List.of() : r.getSportDetails().stream()
                .map(x -> new SeasonDraftJson.SportDetail(x.getDayOfWeek(),
                    x.getIntensity() == null ? null : x.getIntensity().getValue(),
                    x.getKind() == null ? null : x.getKind().getValue())).toList(),
            r.getMacroStyle() == null ? null : r.getMacroStyle().getValue(), r.getProteinGkgX10(), r.getFatPctX10());
    }

    private static SeasonRutin rutin(SeasonDraftJson.Rutin r) {
        if (r == null) {
            return null;
        }
        return SeasonRutin.builder()
            .goalKind(r.goalKind() == null ? null : SeasonRutin.GoalKindEnum.fromValue(r.goalKind()))
            .nutritionMode(r.nutritionMode() == null ? null : SeasonRutin.NutritionModeEnum.fromValue(r.nutritionMode()))
            .sleepMinutes(r.sleepMinutes())
            .sessionMinutes(r.sessionMinutes())
            .gymTimes(new ArrayList<>((r.gymTimes() == null ? List.<SeasonDraftJson.GymTime>of() : r.gymTimes()).stream()
                .map(g -> SeasonRutinGymTime.builder().dayOfWeek(g.dayOfWeek()).time(g.time()).build()).toList()))
            .sportDetails(new ArrayList<>((r.sportDetails() == null ? List.<SeasonDraftJson.SportDetail>of()
                : r.sportDetails()).stream()
                .map(x -> SeasonRutinSportDetail.builder().dayOfWeek(x.dayOfWeek())
                    .intensity(x.intensity() == null ? null : SeasonRutinSportDetail.IntensityEnum.fromValue(x.intensity()))
                    .kind(x.kind() == null ? null : SeasonRutinSportDetail.KindEnum.fromValue(x.kind())).build()).toList()))
            .macroStyle(r.macroStyle() == null ? null : SeasonRutin.MacroStyleEnum.fromValue(r.macroStyle()))
            .proteinGkgX10(r.proteinGkgX10())
            .fatPctX10(r.fatPctX10())
            .build();
    }

    public SeasonDraft toDto(SeasonDraftJson j) {
        if (j == null) {
            return null;
        }
        return SeasonDraft.builder()
            .title(j.title())
            .trajectory(SeasonDraft.TrajectoryEnum.fromValue(j.trajectory()))
            .targetWeightKg(j.targetWeightKg())
            .ratePctPerWeek(j.ratePctPerWeek())
            .kgPerWeek(j.kgPerWeek())
            .startDate(j.startDate())
            .weeks(j.weeks())
            .gymDays(new ArrayList<>(j.gymDaysOrEmpty()))
            .gymTime(j.gymTime())
            .sport(new ArrayList<>(j.sportOrEmpty().stream().map(s -> SeasonSportSlot.builder()
                .dayOfWeek(s.dayOfWeek()).time(s.time()).durationMin(s.durationMin()).sport(s.sport())
                .kind(s.kind()).location(s.location()).intensityLabel(s.intensityLabel()).build()).toList()))
            .sleepAnchor(j.sleepAnchor() == null ? null : SeasonSleepAnchor.builder()
                .anchor(SeasonSleepAnchor.AnchorEnum.fromValue(j.sleepAnchor().anchor()))
                .time(j.sleepAnchor().time()).build())
            .allowedRecipeIds(new ArrayList<>(j.allowedOrEmpty()))
            .block(j.block() == null ? null : SeasonBlockChoice.builder()
                .source(SeasonBlockChoice.SourceEnum.fromValue(j.block().source()))
                .mesocycleId(j.block().mesocycleId()).templateId(j.block().templateId()).build())
            .rutin(rutin(j.rutin()))
            .build();
    }

    public SeasonNumbers toDto(SeasonNumbersJson n) {
        if (n == null) {
            return null;
        }
        return SeasonNumbers.builder()
            .trainDayKcal(n.trainDayKcal())
            .restDayKcal(n.restDayKcal())
            .proteinG(n.proteinG())
            .carbsTrainG(n.carbsTrainG())
            .sleepNeedMin(n.sleepNeedMin())
            .bedtime(n.bedtime())
            .targetDate(n.targetDate())
            .weeksToTarget(n.weeksToTarget())
            .paceVerdict(n.paceVerdict() == null ? null : SeasonNumbers.PaceVerdictEnum.fromValue(n.paceVerdict()))
            .kgPerWeek(n.kgPerWeek())
            .band(band(n.bandLowKg(), n.bandHighKg()))
            .gymPerWeek(n.gymPerWeek())
            .sportPerWeek(n.sportPerWeek())
            .weekKcal(n.weekKcal())
            .trainSportDayKcal(n.trainSportDayKcal())
            .days(n.days() == null ? null : new ArrayList<>(n.days().stream().map(d -> SeasonDayNumbers.builder()
                .kcal(d.kcal()).proteinG(d.proteinG()).carbsG(d.carbsG()).fatG(d.fatG())
                .movementKcal(d.movementKcal()).build()).toList()))
            .macro(n.macro() == null ? null : SeasonMacro.builder()
                .recommended(SeasonMacro.RecommendedEnum.fromValue(n.macro().recommended()))
                .reasons(new ArrayList<>(n.macro().reasons()))
                .styles(new ArrayList<>(n.macro().styles().stream().map(x -> SeasonMacroStyle.builder()
                    .style(SeasonMacroStyle.StyleEnum.fromValue(x.style())).proteinG(x.proteinG()).carbsG(x.carbsG())
                    .fatG(x.fatG()).build()).toList()))
                .build())
            .build();
    }

    public SeasonPreview toDto(SeasonPreviewService.Preview p) {
        return SeasonPreview.builder()
            .before(toDto(p.before()))
            .after(toDto(p.after()))
            .todo(new ArrayList<>(p.todo().stream()
                .map(t -> SeasonTodo.builder().key(t.key()).title(t.title()).body(t.body()).build()).toList()))
            .warnings(new ArrayList<>(p.warnings().stream()
                .map(w -> SeasonWarning.builder().key(w.key()).text(w.text()).build()).toList()))
            .fingerprint(p.fingerprint())
            .block(p.block() == null ? null : SeasonBlockWeek.builder()
                .mesocycleId(p.block().mesocycleId())
                .title(p.block().title())
                .days(new ArrayList<>(p.block().days().stream().map(SeasonMapper::blockDay).toList()))
                .dropped(new ArrayList<>(p.block().dropped().stream().map(SeasonMapper::blockDay).toList()))
                .build())
            .build();
    }

    private static SeasonBlockDay blockDay(io.mrkuhne.mezo.feature.season.port.SeasonTrainPort.BlockDay d) {
        return SeasonBlockDay.builder().weekday(d.weekday()).title(d.title())
            .change(SeasonBlockDay.ChangeEnum.fromValue(d.change())).fromWeekday(d.fromWeekday()).build();
    }

    /** {@code current} = the season as it stands (live slots once active); {@code mesocycleId} = its block. */
    public SeasonResponse toResponse(SeasonEntity s, SeasonDraftJson current, UUID mesocycleId, boolean blockAlternates) {
        return SeasonResponse.builder()
            .id(s.getId())
            .title(s.getTitle())
            .status(SeasonResponse.StatusEnum.fromValue(s.getStatus()))
            .startDate(s.getStartDate())
            .endDate(s.endDate())
            .weeks(s.getWeeks())
            .goalId(s.getGoalId())
            .sleepNeedMin(s.getSleepNeedMin())
            .mesocycleId(mesocycleId)
            .blockAlternates(blockAlternates)
            .rules(SeasonRules.builder()
                .processedFoodMaxNova(s.getProcessedFoodMaxNova())
                .deloadMaintain(s.isDeloadMaintain())
                .useLearnedExpenditure(s.isUseLearnedExpenditure())
                .proposeExperiments(s.isProposeExperiments())
                .menuDay(s.getMenuDay())
                .menuTime(s.getMenuTime())
                .build())
            .draft(toDto(current))
            .build();
    }

    public SeasonAdherenceResponse toDto(AdherenceService.Result r) {
        return SeasonAdherenceResponse.builder()
            .days(new ArrayList<>(r.days().stream().map(SeasonMapper::day).toList()))
            .summary(toDto(r.summary()))
            .build();
    }

    public SeasonAdherence toDto(AdherenceService.Summary s) {
        return SeasonAdherence.builder()
            .foodInBand(s.foodInBand()).foodJudged(s.foodJudged())
            .sessionsDone(s.sessionsDone()).sessionsPlanned(s.sessionsPlanned())
            .nightsOk(s.nightsOk()).nightsJudged(s.nightsJudged())
            .excusedDays(s.excusedDays())
            .trainingDone(s.trainingDone()).trainingPlanned(s.trainingPlanned())
            .sportDone(s.sportDone()).sportPlanned(s.sportPlanned())
            .build();
    }

    private static SeasonAdherenceDay day(AdherenceService.AdherenceDay d) {
        return SeasonAdherenceDay.builder()
            .date(d.date()).judged(d.judged()).excused(d.excused()).excuse(d.excuse())
            .kcal(d.kcal()).targetKcal(d.targetKcal()).proteinG(d.proteinG()).targetProteinG(d.targetProteinG())
            .foodInBand(d.foodInBand()).sessionPlanned(d.sessionPlanned()).sessionDone(d.sessionDone())
            .sleepMin(d.sleepMin()).needMin(d.needMin()).sleepOk(d.sleepOk())
            .dayKind(d.dayKind())
            .sessions(new ArrayList<>(d.sessions().stream().map(x -> SeasonAdherenceSession.builder()
                .kind(x.kind()).excused(x.excused()).done(x.done()).build()).toList()))
            .build();
    }

    public static SeasonBand band(BigDecimal low, BigDecimal high) {
        return low == null || high == null ? null : SeasonBand.builder().lowKg(low).highKg(high).build();
    }

    // --- S4: experiments ---

    public SeasonExperiments toDto(ExperimentService.Listing l) {
        return SeasonExperiments.builder()
            .proposal(l.proposal() == null ? null : toDto(l.proposal()))
            .running(l.running() == null ? null : toDto(l.running()))
            .past(new ArrayList<>(l.past().stream().map(this::toDto).toList()))
            .proposeOn(l.proposeOn())
            .build();
    }

    public SeasonExperiment toDto(ExperimentService.View v) {
        SeasonExperimentEntity e = v.experiment();
        SeasonExperimentResultJson r = e.getResult();
        return SeasonExperiment.builder()
            .id(e.getId())
            .subjectKind(SeasonExperiment.SubjectKindEnum.fromValue(e.getSubjectKind()))
            .subjectRef(e.getSubjectRef())
            .title(e.getTitle())
            .reason(e.getReason())
            .startDate(e.getStartDate())
            .endDate(e.endDate())
            .lengthDays(e.getLengthDays())
            .status(SeasonExperiment.StatusEnum.fromValue(e.getStatus()))
            .dayIndex(v.dayIndex())
            .markedDays(new ArrayList<>(e.getMarkedDays() == null ? List.of() : e.getMarkedDays()))
            .needDays(v.needDays())
            .watched(new ArrayList<>(v.watched().stream().map(SeasonExperimentSignalKey::fromValue).toList()))
            .overlaps(new ArrayList<>(v.overlaps().stream().map(o -> SeasonExperimentOverlap.builder()
                .kind(SeasonExperimentOverlap.KindEnum.fromValue(o.kind())).date(o.date()).text(o.text()).build())
                .toList()))
            .result(r == null ? null : SeasonExperimentResult.builder()
                .verdict(SeasonExperimentResult.VerdictEnum.fromValue(r.verdict()))
                .signals(new ArrayList<>(r.signalsOrEmpty().stream().map(x -> SeasonExperimentSignal.builder()
                    .key(SeasonExperimentSignalKey.fromValue(x.key()))
                    .before(x.before()).after(x.after()).nBefore(x.nBefore()).nAfter(x.nAfter())
                    .cliffsDelta(x.cliffsDelta()).clear(x.clear()).better(x.better()).build()).toList()))
                .baselineFrom(r.baselineFrom())
                .baselineTo(r.baselineTo())
                .markedCount(r.markedCount())
                .build())
            .finishedOn(e.getFinishedOn())
            .kept(e.isKept())
            .build();
    }
}
