# Motivation and self-development frameworks for a health-and-life app (state of knowledge, January 2027)

Reading note for the report writer: "[secondary]" means the figure was seen only in a search summary, blog, press piece or abstract, not in the full primary paper. Only the Ntoumanis SDT meta-analysis was read from its full text. Several publisher sites refused automated fetching (tandfonline, kops.uni-konstanz, PMC captcha, Nature redirect).

## 1. Self-Determination Theory (autonomy, competence, relatedness)

### Takeaway
SDT is one of the best-supported frames for *how* an app and its AI should talk and design choices, but its behavioural effects are modest and heterogeneous (about g = 0.45 at end of intervention, 0.28 at follow-up). Gamification's SDT effects are small, and "autonomy-supportive wording" alone has mixed digital evidence.

### Cited Findings
- Meta-analysis of SDT-informed health interventions, 73 experimental studies (published 2020/2021). End of intervention: need support g = 0.64 (k = 21), competence g = 0.31, autonomy g = 0.37, combined need satisfaction g = 0.37, autonomous motivation g = 0.30; relatedness (g = 0.20), controlled motivation (0.07) and amotivation (-0.07) showed no effect. Health behaviour g = 0.45 at end (k = 49), g = 0.28 at follow-up (k = 28), both heterogeneous; Egger test suggested possible small-study bias for health behaviour. Physical health g = 0.04 at end, 0.28 at follow-up; psychological health g = 0.29 at end, 0.14 (ns) at follow-up. — [Ntoumanis et al., Health Psychology Review, full PDF](https://selfdeterminationtheory.org/wp-content/uploads/2020/05/2020_NtoumanisEtAl_MetaAnalysisHealth.pdf)
- In the same paper, increases in need support and autonomous motivation (not controlled motivation or amotivation) were associated with health-behaviour change; "being positive that a person can succeed" went with larger behaviour effects at follow-up; "using non-controlling language" and "providing a meaningful rationale" went with larger psychological-health effects. — [Ntoumanis et al.](https://selfdeterminationtheory.org/wp-content/uploads/2020/05/2020_NtoumanisEtAl_MetaAnalysisHealth.pdf)
- A separate meta-analysis of 65 randomized tests found d = .23 (95% CI .16-.29) on health behaviour, similar for physical activity, diet and smoking [secondary; authors not confirmed] — [UNC repository copy](https://cdr.lib.unc.edu/downloads/j098zs579?locale=en)
- A diabetes meta-analysis with trial sequential analysis found no effect of SDT-based interventions versus usual care on primary or secondary outcomes (clinical population). — [Diabetes SDT review](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC10483731/)
- Gamification meta-analysis (35 interventions, students, 2023): small overall effect; raises intrinsic motivation, perceived autonomy and relatedness; minimal effect on perceived competence. [secondary] — [Educational Technology Research and Development](https://link.springer.com/article/10.1007/s11423-023-10337-7)
- Gamified vs non-gamified digital health apps, 36 RCTs (2024): "trivial" gain of 489 steps/day (95% CI 64-914, high certainty) plus reductions in BMI and weight. [secondary] — [eClinicalMedicine 2024](https://www.thelancet.com/journals/eclinm/article/PIIS2589-5370(24)00377-8/fulltext)
- Earlier gamification meta-analysis (16 RCTs, 2,407 people, 2022): g = 0.42 for physical activity; step estimates differ by analysis version and certainty was rated low to moderate. [secondary] — [Mazeas et al.](https://pmc.ncbi.nlm.nih.gov/articles/PMC8767479/)
- Wording experiment, online tailored alcohol-reduction messages (N = 521): neither autonomy-supportive nor controlling framing changed perceived autonomy support or reactance. — [2x2 experiment](https://pmc.ncbi.nlm.nih.gov/articles/PMC6914245/)
- Autonomy-supportive wording lowered reactance in cancer-prevention messages, more so in people with high need for autonomy. [secondary] — [Hogrefe, choice and autonomy-supportive language](https://econtent.hogrefe.com/doi/10.1027/2512-8442/a000159)
- In a depression-messaging study, highly depressed participants reported as much or more reactance to an autonomy-supportive ad than controls [secondary, study not identified by name in the summary] — [search context](https://pure.uva.nl/ws/files/200459879/The_effects_of_choice_and_autonomy-supportive_language.pdf)

### Inferences
- What it looks like in the app. Autonomy: the user picks the season goal, the companion offers 2-3 options, every suggestion carries a one-line "why", and "skip / not today" is a legitimate answer. Competence: optimally challenging targets, visible progress against the user's own past. Relatedness: the companion remembers and refers back to what the user said (note that relatedness was the weakest SDT effect, so do not claim the robot satisfies it).
- Controlling vs supportive wording (illustrative, derived from the technique names above): "You must log dinner" / "You broke your streak" versus "Want to note dinner? It helps tonight's summary" / "Yesterday was a rest day for the log. Pick up where it suits you."
- Backfire: points and badges that become the reason for acting are controlled motivation, which in the meta-analysis was not what predicted behaviour change. Competence-eroding feedback (red, failed, "behind") risks the need gamification already fails to feed.

### Gaps
- No SDT meta-analysis specific to health *apps* or to LLM coaches was found; none from 2024-2026 in the health domain.
- The Gillison 2019 technique meta-analysis was seen only as cited inside Ntoumanis.

## 2. Goal-setting, implementation intentions, mental contrasting / WOOP

### Takeaway
All three work on average with small-to-medium effects; newer, larger syntheses give much smaller numbers than the classic ones (if-then plans: d = 0.36, possibly about 0.15 after bias correction, vs 0.65 in 2006). Self-guided delivery is weaker than person-delivered.

### Cited Findings
- Goal setting, unique effect across behaviours: d = .34 (95% CI .28-.41), 384 effect sizes, N = 16,523 (2017). — [Epton, Currie & Armitage](https://pubmed.ncbi.nlm.nih.gov/29189034/)
- Multi-component goal setting increases physical activity; effective whether goals were specific or vague. Daily goals and daily+weekly goals worked, weekly goals alone did not (McEwan 2016). The samples were mostly insufficiently active, which may explain why vague goals worked. [secondary] — [McEwan et al. record](https://researchportal.bath.ac.uk/en/publications/the-effectiveness-of-multi-component-goal-setting-interventions-f/); [ESSA expert statement](https://pmc.ncbi.nlm.nih.gov/articles/PMC13018065/)
- A narrative critique argues SMART goals are over-used for physical activity promotion. — [(Over)use of SMART goals](https://www.tandfonline.com/doi/full/10.1080/17437199.2021.2023608)
- Implementation intentions, 642 tests (Sheeran, Listrom & Gollwitzer 2024): d = 0.36 (95% CI .33-.40). Substantial publication bias reported; trim-and-fill 0.35 but robust Bayesian estimate 0.15, high heterogeneity. Range d = .27-.66 by outcome; contingent "if-then" format and stronger motivation and rehearsal go with larger effects (format figures about 0.43 vs 0.29 for schedule-style). [secondary summaries; verify] — [paper record](https://informahealthcare.com/doi/full/10.1080/10463283.2024.2334563); [blog summary with figures](https://goalsandprogress.com/implementation-intentions-research/)
- Older benchmark, superseded in magnitude: d = 0.65 across 94 tests (Gollwitzer & Sheeran 2006). — [publication record](https://www.socmot.uni-konstanz.de/publications/implementation-intentions-and-goal-achievement-meta-analysis-effects-and-processes)
- Mental contrasting with implementation intentions (MCII/WOOP), 21 studies, 24 effects, about 15,900 people: g = 0.34; experimenter-delivered g = 0.47 vs document-delivered g = 0.28; some publication bias, true effect may be smaller. — [Wang, Wang & Gai 2021](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC8149892/)
- Emergency reserves (built-in slack, e.g. "6 of 7 days, 1 spare usable at a small psychological cost") increased persistence after both success and failure in field experiments (Sharif & Shu). — [field experiment PDF](https://marketing.wharton.upenn.edu/wp-content/uploads/2016/10/Designing-More-Effective-Goals-by-Using-Emergency-Reserves-A-Field-Experiment.pdf); [OBHDP record](https://ideas.repec.org/a/eee/jobhdp/v163y2021icp17-29.html)
- Fresh start effect: searches for "diet", gym visits and goal commitments rise after a new week, month, year or personally meaningful landmark (three archival studies, 2014). This is about initiation, not maintenance. — [Dai, Milkman & Riis](https://pubsonline.informs.org/doi/10.1287/mnsc.2014.1901)

### Inferences
- Feature shapes: a season goal with daily and weekly sub-targets; an "if [cue], then [action]" field on each habit-chain link; a 60-second WOOP (wish, outcome, obstacle, plan) at season start, with the companion conducting it conversationally (dialogue delivery may recover part of the person-delivered advantage; untested for AI).
- "Reserve days" per season is a direct implementation of emergency reserves and doubles as a missed-day policy.
- Season starts, birthdays and Mondays are natural re-entry points after a lapse.
- Backfires: auto-generated plans the user never adopted (motivation moderates the effect); many simultaneous plans; hard specific targets for a novice; WOOP on goals the person believes unreachable (mental contrasting is designed to reduce commitment when expectation of success is low; this is theory, not a finding retrieved here).

### Gaps
- A health-focused MCII meta-analysis (Cross & Sheffield, g = 0.28, 95% CI .14-.42) appeared in a search summary without an identifiable source link; verify before citing.
- No clean digital-only estimate for implementation intentions; Sheeran's physical-activity subgroup and moderator values could not be read from the primary paper (403).
- Open / "do your best" goal literature (Swann et al.) not retrieved.

## 3. Self-efficacy, mastery, self-monitoring and feedback (BCTs, Control Theory)

### Takeaway
"Set a goal, monitor it, get feedback, review the goal" is the most consistently supported cluster; progress monitoring raises goal attainment (d = 0.40). Self-efficacy is a real but small lever in trials, and tracking has identifiable harm risks for some people.

### Cited Findings
- Prompting progress monitoring, 138 randomized experiments: goal attainment d+ = 0.40 (95% CI .32-.48), mediated by more frequent monitoring; larger when progress was physically recorded and when reported or made public. — [Harkin et al., Psychological Bulletin 2016](https://eprints.whiterose.ac.uk/id/eprint/87431/)
- Meta-regression, adults with overweight/obesity: self-monitoring of behaviour combined with goal setting, performance feedback and review of goals was linked to effects on activity and diet (2017). — [IJBNPA](https://link.springer.com/article/10.1186/s12966-017-0494-y)
- A 2021 meta-analysis in the same population was mixed: goal setting and graded tasks were positive moderators, self-monitoring was a negative moderator in the digitally delivered subset. [secondary] — [PMC8365685](https://pmc.ncbi.nlm.nih.gov/articles/PMC8365685/)
- Standalone digital physical-activity interventions (18 studies, 1,674 people, 2025): goal setting present in all; most promising ones combine self-monitoring, feedback, goals, personalisation and support. — [npj Digital Medicine 2025](https://www.nature.com/articles/s41746-025-01827-4)
- Diet apps average 18.3 (SD 5.8) BCTs; goal setting, feedback and self-monitoring of behaviour appear in all coded apps, so presence of these does not discriminate good apps. [secondary] — [diet app review](https://pmc.ncbi.nlm.nih.gov/articles/PMC12127858/)
- Self-efficacy and activity, 27 studies in healthy adults: interventions changed self-efficacy d = 0.16 and activity d = 0.21; the two changes covaried (rs = .69). "Action planning", "provide instruction" and "reinforcing effort towards behaviour" did better on both. — [Williams & French 2011](https://pubmed.ncbi.nlm.nih.gov/21321008/)
- In obese adults a different set ranked for self-efficacy (action planning, time management, self-monitoring of outcome, social support); in older adults interventions raised self-efficacy d = 0.37 but activity only d = 0.14. [secondary] — [older adults review](https://openaccess.city.ac.uk/id/eprint/4248/1/Which_behavior_change_techniques_are_most_effective_at_increasing_older_adults%E2%80%99_selfefficacy.pdf)
- Calorie tracking: in 1,357 adults, those tracking for weight/shape reasons more often reported the app contributing to eating-disorder symptoms; in 105 eating-disorder patients 73% of MyFitnessPal users said it contributed. Correlational/self-report. — [motives study](https://www.sciencedirect.com/science/article/abs/pii/S1471015321000957); [ED sample](https://www.sciencedirect.com/science/article/abs/pii/S1471015317301484)
- A 2024 longitudinal food-tracking study found emotional/external eating and anxiety fell while general disordered-eating symptoms rose. [secondary] — [PMC11556259](https://pmc.ncbi.nlm.nih.gov/articles/PMC11556259/)
- Sleep trackers: orthosomnia prevalence estimated at 3.0-14.0% depending on threshold (523 people, 2024, cross-sectional); sleep anxiety higher among perfectionist tracker users than perfectionist non-users (survey, n = 1,050). [secondary] — [PMC11592250](https://pmc.ncbi.nlm.nih.gov/articles/PMC11592250/); [survey coverage](https://www.mindbodygreen.com/articles/using-sleep-tracker-may-increase-anxiety-for-people-with-this-common-trait)

### Inferences
- The core Atlas loop (goal, log or watch data, feedback, weekly review) is the defensible "scientific backbone" claim. The AI's value lies in feedback quality and goal review, not in more charts.
- Mastery experiences: graded tasks, "you did X that you couldn't 6 weeks ago" comparisons from memory, praise of effort and strategy tied to facts.
- Reduce monitoring burden (passive watch data, quick logging); keep calorie numbers and sleep scores hideable, and avoid judgemental colour on them.

### Gaps
- No experimental 2024-2026 evidence on sleep-score harms was found; causal harm from calorie apps is contested (a null experiment by Jospe 2017 was cited secondhand and not verified).
- Michie BCT Taxonomy and Carver & Scheier Control Theory definitional sources not fetched.

## 4. Identity, growth mindset, self-compassion, lapses and missed days

### Takeaway
A lapse policy is where evidence gives the clearest product guidance: broken streaks demotivate, repair options and slack help, self-compassion supports perseverance, and one missed day does little to habit formation. Growth mindset effects are near zero to very small and disputed; identity is promising but mostly correlational.

### Cited Findings
- Broken streaks (7 studies incl. step-app field data): seeing a broken streak reduced continuation versus an intact one; a chance to repair it helped, not fully. — [Silverman & Barasch, JCR 2023](https://academic.oup.com/jcr/article/49/6/1095/6623414?guestAccessKey=1bb91501-7f0d-4dcc-806d-8124e533be13)
- Interviews with 17 runners on 100+ day streaks: some ran through injury to keep the streak; endings brought anger, grief, sometimes relief. [secondary] — [National Geographic](https://www.nationalgeographic.com/health/article/streaks-motivation-habit-formation)
- Ecological momentary assessment review: abstinence-violation effects mostly follow actual lapses (not temptations) and damage dieting self-efficacy. — [Randle et al. 2023](https://pmc.ncbi.nlm.nih.gov/articles/PMC10909537/)
- Diary study of adults dieting: self-compassion predicted day-to-day goal perseverance via lower guilt, but not weight loss. — [PMC8451927](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC8451927/)
- Self-compassion and health, 94 studies, N = 29,588: r = .26 with health behaviour, r = .18 with physical health (correlational); multi-session inductions increased health behaviour/health, single-session ones did not. [secondary] — [Phillips & Hine](https://pubmed.ncbi.nlm.nih.gov/31842689/)
- A 14-day mobile self-compassion RCT (n = 65, waitlist control) improved stress, mediated by self-compassion; small, needs replication. — [PMC7581850](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC7581850/)
- Growth mindset: Macnamara & Burgoyne (2023) found a small effect on academic achievement that vanished after bias correction; high-quality subset d = 0.02 (95% CI -.06 to .10). Tipton et al. reanalysis: 0.09 overall, 0.15 in at-risk groups, prediction interval -0.22 to 0.40; Macnamara & Burgoyne dispute the recoding. All academic, not health. — [Macnamara & Burgoyne](https://artscimedia.case.edu/wp-content/uploads/sites/141/2020/06/26110416/Macnamara-Burgoyne-2023.pdf); [Tipton commentary](https://progressiegerichtwerken.nl/wp-content/uploads/2022/11/TiptonGMCommentary2022.pdf); [reply](https://hhs.purdue.edu/skill-learning-and-performance-lab/wp-content/uploads/sites/43/2024/08/2023-90931-004.pdf)
- Exercise identity correlates with physical activity r = .44 (Rhodes et al. 2016, cited secondhand). — [PMC8114372](https://pmc.ncbi.nlm.nih.gov/articles/PMC8114372)
- Interventions changed physical-activity identity only g = 0.18 (2024 meta-analysis), with g = 0.61 for behaviour in the subsample measuring both. [secondary] — [UVic summary](https://onlineacademiccommunity.uvic.ca/ialh/?p=4918)
- Self-affirmation before health messages: behaviour d = .32 (95% CI .19-.44), intentions d = .14, acceptance d = .17 (2015). — [Epton et al.](https://pubmed.ncbi.nlm.nih.gov/25133846/)

### Inferences
- Missed-day design: no zeroing; show "18 of last 21" rather than a fragile streak; reserve/rest days; one-tap repair or "planned skip / sick" states; a no-blame return message ("welcome back, here is the smallest next step"); never guilt from the robot.
- Reward the return after a miss (see megastudy in section 7).
- Identity reflections should be evidence-based and offered, not imposed ("you trained 3x a week for 5 weeks; does 'someone who trains' fit?").
- Do not market "growth mindset". Process-focused language is harmless but should not be a headline feature.
- Backfire risk of self-compassion copy: generic "it's okay!" after every miss may read as hollow (no evidence retrieved either way).

### Gaps
- No app-based experiment testing compassionate vs neutral vs critical lapse messages was found.
- "What-the-hell effect" primary studies (Polivy & Herman) not retrieved.

## 5. Positive psychology: PERMA, gratitude, reflection, three good things, savoring

### Takeaway
Effects on well-being are real but small (gratitude about g = 0.19; reanalysed positive-psychology interventions about r = .10); "three good things" alone is weak, and PERMA is a useful checklist rather than a distinct validated construct.

### Cited Findings
- Reanalysis of two big positive-psychology meta-analyses: after small-sample-bias correction, well-being effect about r = .10; depression effects variable, outlier-dependent, mostly non-significant. — [White, Uttl & Holder 2019](https://pmc.ncbi.nlm.nih.gov/articles/PMC6541265/)
- Gratitude interventions, 145 papers, 727 effects, about 24,800 people, cross-cultural synthesis (2025): g = 0.19 (95% CI .15-.22), similar after bias adjustment; expressing gratitude g = 0.15. — [PNAS 2025](https://www.pnas.org/doi/10.1073/pnas.2425193122); [PMC copy](https://pmc.ncbi.nlm.nih.gov/articles/PMC12280877/)
- Gratitude, 25 RCTs (2023): g = 0.22 vs neutral controls, g = 0.12 (ns) vs active comparators. [secondary] — [copy](https://www.scribd.com/document/941268778/s41042-023-00086-6)
- Network meta-analysis of 183 trials of well-being interventions (2025): mindfulness, yoga, compassion, exercise and positive psychology improved adult well-being; exercise combined with psychological approaches largest; single positive-psychology exercises including "three good things" ranked low; multicomponent programmes higher. [secondary; exact SMDs not retrieved] — [Nature Human Behaviour 2025](https://www.nature.com/articles/s41562-025-02369-1); [Nautilus coverage](https://nautil.us/new-evidence-that-therapy-can-make-you-happier-238241)
- Positive expressive writing in non-clinical adults (2025 systematic review): mixed results for three good things; longer writing (essays, letters) tended to beat lists. — [PMC12094736](https://pmc.ncbi.nlm.nih.gov/articles/PMC12094736/)
- Savoring review (adult clinical populations, 2024): small-to-medium post-test well-being effect (d = 0.48); outside the non-clinical scope. [secondary] — [review](https://link.springer.com/article/10.1007/s41042-024-00182-1)
- PERMA correlates about r = .98 (latent) with ordinary subjective well-being (Goodman et al. 2018) [seen only through a blog] — [summary](https://yukaichou.com/behavioral-analysis/perma-model-seligman-flourishing-positive-psychology/)

### Inferences
- Evening close: a light, rotating, optional reflection (one good moment, one thing learned, tomorrow's if-then) is defensible as a small well-being nudge plus planning step. Do not claim it treats low mood.
- Variation and depth over a daily forced "3 things" form, which is likely to become a chore (inference, not tested here).
- Combining movement with reflective practice matches the network meta-analysis direction and Atlas already holds both.

### Gaps
- No pooled adult estimate for three good things or reflective journaling for goal progress; no app-specific gratitude meta-analysis retrieved.

## 6. Stage models and coaching methods: TTM, MI, ACT/values, HAPA, AI coaching

### Takeaway
HAPA (planning and phase-specific self-efficacy bridging intention and action), MI style and light values work are usable by an AI coach; TTM stage-matching has weak support. Chatbot effects on activity are small to moderate with risk-of-bias concerns.

### Cited Findings
- TTM: 71-study physical activity meta-analysis could not confirm qualitatively distinct stages and found no clear stage-by-process interactions (2001). — [Marshall & Biddle](https://pubmed.ncbi.nlm.nih.gov/11761340/)
- TTM stage-tailoring showed at best very slight benefit over other interventions in smoking reviews; stage criteria criticised as arbitrary. [secondary] — [overview](https://en.wikipedia.org/wiki/Transtheoretical_model)
- HAPA meta-analysis, 95 studies, 108 samples (2019): action and maintenance self-efficacy and outcome expectancies had small-to-medium effects on health behaviour, partly via intentions and action/coping planning; past behaviour weakened the intention-behaviour link; self-efficacy effects differ between activity and diet. Largely correlational. — [Zhang et al., accepted manuscript](https://jyx.jyu.fi/bitstream/123456789/65763/2/Zhang%2520et%2520al.%2520%282019%29%2520author%2520accepted%2520version.pdf)
- ACT for physical activity: SMD = 0.32 (95% CI .07-.57), only 6 RCTs. — [Pears & Sutton 2020](https://www.tandfonline.com/doi/full/10.1080/17437199.2020.1727759)
- Chatbot lifestyle interventions: efficacious for physical activity, fruit/vegetable intake, sleep duration and quality (2023 meta-analysis). — [chatbot meta-analysis](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC10290125/)
- A November 2026 preprint (not peer reviewed) reports daily steps g = 0.23 (95% CI .13-.32, n = 11), total activity g = 0.44 (.06-.82, n = 5), non-significant small MVPA effect, most studies with risk-of-bias concerns. A 2026 review instead reports SMD about 0.28 total activity/steps and 0.53 MVPA across 19 trials; the two disagree on MVPA. [secondary] — [medRxiv](https://www.medrxiv.org/content/medrxiv/early/2026/11/16/2026.11.13.26358176.source.xml); [SAGE review](https://journals.sagepub.com/doi/10.1177/15598276261520259)
- AI-delivered motivational interviewing: 2025 scoping review finds wide variation in evaluation quality; a 2026 pragmatic RCT reports an MI chatbot improving lifestyle in primary care (effect sizes not retrieved). — [JMIR scoping review](https://www.jmir.org/2025/1/e78417); [npj Digital Medicine 2026](https://www.nature.com/articles/s41746-026-02728-w)

### Inferences
- AI coach script that is defensible: open questions and reflections (MI), ask permission before advice, elicit the user's own reason ("why does this season matter to you?"), tie it to a value (ACT), then action plan and coping plan (HAPA).
- Use intent/action/maintenance phase (HAPA) to choose the message type; do not build five-stage TTM gating.
- Wording for legitimacy: "uses motivational-interviewing style", not "is an MI therapist". LLM MI fidelity and health outcomes are not established.

### Gaps
- No meta-analysis of LLM-based (generative) coaches with long follow-up; no MI general effect size retrieved; HAPA coefficient values not retrieved; HAPA-based *intervention* effects not retrieved.

## 7. Weak or contested ideas, and what works at scale

### Takeaway
Do not build on ego depletion, learning styles, the 21-day habit rule, grit as a separate trait, TTM stage-matching, or large expectations from nudges. At scale, small reward-for-returning and social-norm messages moved gym visits, but only for the programme's duration in most cases.

### Cited Findings
- Habit formation (2024 review, 20 studies, 2,601 people): median 59-66 days, mean 106-154, individual range 4-335 days; only 4 studies measured time directly. — [Singh et al.](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC11641623/)
- Lally et al. (96 people, 12 weeks): median 66 days, range 18-254; missing a single opportunity did not materially affect habit formation. [secondary] — [summary](https://getfitcraft.com/science/how-long-does-it-take-to-form-a-habit-research)
- Ego depletion: preregistered 36-lab test (N = 3,531) found no effect in primary analyses; a 12-lab study (N = 1,775) found d = 0.10. — [Vohs et al. 2021](https://carlsonschool.umn.edu/sites/carlsonschool.umn.edu/files/2026-01/vohs-et-al-2021-psci-ego-depletion.pdf); [Dang et al. 2021](https://pubmed.ncbi.nlm.nih.gov/34113424/)
- Grit (88 samples, 66,807 people): overall grit correlates rho = .84 with conscientiousness and adds little; only the perseverance facet adds meaningfully. — [Credé et al.](https://gwern.net/doc/psychology/personality/conscientiousness/2016-crede.pdf)
- Learning-styles matching: g = 0.31 (21 studies, 1,712 people, 2024) but the required crossover pattern appeared in only 26% of measures, authors advise against adoption; a 2025 synthesis reports d = .04 in matching-hypothesis tests. — [Clinton-Lisell & Litzinger](https://www.frontiersin.org/articles/10.3389/fpsyg.2024.1428732/full); [Educ Psychol Review 2025](https://link.springer.com/article/10.1007/s10648-025-10002-w)
- Nudges: after publication-bias correction, no evidence of an average effect remained (2022 reanalysis); a newer unreviewed preprint argues p-hacking may complicate that conclusion. — [Maier et al., PNAS 2022](https://pmc.ncbi.nlm.nih.gov/articles/PMC9351501/); [arXiv](https://arxiv.org/pdf/2609.05372)
- Gym megastudy (Milkman et al. 2021; 60,000+ 24 Hour Fitness members, 53-54 four-week programmes): 45% significantly raised weekly visits, by 9-27%; best was about $0.09 bonus for returning after a missed workout (+27%); "exercise is trending up" norm message +24%. Only about 8% had measurable effects after the programme ended [persistence figure from a blog-level summary]. — [Penn Today](https://penntoday.upenn.edu/news/wharton-study-best-ways-boost-workout-habits); [Stats Made Easy](https://www.statsmadeeasy.net/2022/01/megastudy-uncovers-secret-to-motivation-for-exercise/)
- Notifications: HeartSteps contextual walking suggestions raised 30-minute step counts with an effect that shrank over the study; a 2025 re-analysis on an engagement outcome found no significant change over time. [secondary] — [longitudinal modelling paper](https://www.researchgate.net/publication/395158323_Modeling_time-varying_effects_of_mobile_health_interventions_using_longitudinal_functional_data_from_HeartSteps_micro-randomized_trial); [Frontiers 2025](https://www.frontiersin.org/journals/digital-health/articles/10.3389/fdgth.2025.1460167/full)

### Inferences
- Never say "21 days to a habit". Say it often takes two to several months and varies a lot; an 8-12 week season fits that range.
- Do not build "willpower battery" features.
- Suggested ranking for the product report (judgement, not a published ranking). Strong backbone: goals + monitoring + feedback + review; if-then / coping planning; SDT-style autonomy-supportive communication; lapse-forgiving design. Useful, modest: WOOP, values, MI style, self-compassion, gratitude/reflection, fresh starts, reminders/rewards (short-term). Weak/avoid as claims: growth mindset, identity as a mechanism claim, PERMA as a measured score, TTM stages, ego depletion, learning styles, 21 days, grit.
- Because effects are small and heterogeneous, Atlas (a one-person app) can legitimately say features are "based on" these methods, not that they are proven to work in Atlas. Within-person checks (does this help *me*?) are the honest validation route.

### Gaps
- Milkman Nature paper not read (redirect), so persistence and exact condition count rest on press/secondary sources.
- No evidence retrieved on long-term (over 6 months) app-based effects for any of these frameworks.
- Companion/character attachment and reward/dopamine mechanisms are outside this note's scope.
