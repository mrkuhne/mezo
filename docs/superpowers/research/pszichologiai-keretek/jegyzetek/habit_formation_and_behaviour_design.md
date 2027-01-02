# Habit formation and behaviour design models (state of knowledge, January 2027)

## 1. Habit science: how long habits take, what speeds them, cues, measurement, reward, friction

### Takeaway
"21 days" is unsupported. The best pooled picture is a median of about 2 months (59-66 days), means of 106-154 days and a personal range of 4-335 days, based on only four timing studies. Stable cues, early repetition, self-chosen and enjoyable behaviours, morning timing and preparation help; dopamine "hit" accounts are an oversimplification.

### Cited Findings
**Time to form a habit (peer-reviewed)**
- Singh et al. 2024 (Healthcare; systematic review and meta-analysis): 20 studies, 2,601 participants (per study 20-537, median 103); behaviours: physical activity 8, diet 8, flossing 3, water 2, other. [Singh et al., PMC](https://pmc.ncbi.nlm.nih.gov/articles/PMC11641623/)
- Only 4 studies measured time to habit: Keller median 59 days (range 4-335; only 23% reached the habit threshold); Lally 2010 median 66 days (18-254); Lally 2008 mean 91 days (SD 55); Fournier mean 106 days (morning stretching) and 154 days (evening stretching). Timing could not be meta-analysed. [same](https://pmc.ncbi.nlm.nih.gov/articles/PMC11641623/)
- Habit-strength gain after interventions: pooled SMD 0.69 (95% CI 0.49-0.88; 12 studies, 19 conditions; I² = 87%). By behaviour: flossing 1.11, physical activity 0.69, diet 0.57, diet+activity 0.64, sedentary behaviour 0.24 (not significant). [same](https://pmc.ncbi.nlm.nih.gov/articles/PMC11641623/)
- Quality caveats: about a third lacked control groups, most n < 100, self-report outcomes, publication bias not assessed; the paper has internal inconsistencies (SMD 0.69 vs 0.67; quality counts differ between text and table). [same](https://pmc.ncbi.nlm.nih.gov/articles/PMC11641623/)
- Lally 2010: 96 recruited, 82 completed; average 66 days to maximum automaticity, 18 to a predicted (extrapolated) 254; early repetitions give the biggest gains, then a plateau; one missed day had little effect, but many missed repeats cumulatively lowered the maximum reached; exercise took about 1.5 times as long as eating/drinking behaviours. [BPS Research Digest](https://bps.org.uk/research-digest/how-form-habit); range also in [Univ. of Surrey interview with Lally](https://www.surrey.ac.uk/news/does-it-really-take-66-days-form-habit-we-asked-expert-dr-pippa-lally). Note: sources call 66 either "median" or "average".
- The 21-day idea is traced to Maxwell Maltz's Psycho-Cybernetics, not habit research. [Singh et al.](https://pmc.ncbi.nlm.nih.gov/articles/PMC11641623/); [UCL blog, Gardner 2012](https://blogs.ucl.ac.uk/bsh/2012/06/29/busting-the-21-days-habit-formation-myth/)
- Buyalskaya et al. 2023 (PNAS; machine learning on field data): no magic number; gym habits take months (press: about six months on average), hospital handwashing weeks; people with more predictable (habitual) gym attendance responded less to an attendance incentive. [PMC10151500](https://pmc.ncbi.nlm.nih.gov/articles/PMC10151500); [ScienceDaily](https://sciencedaily.com/releases/2023/04/230417155750.htm)

**Determinants**
- Stronger habits with: morning practice (one stretching study), self-selected rather than assigned habits, frequent repetition (early ones count most), preparatory habits, enjoyment, planning of time and context, stable context and implementation intentions. Time-based vs routine-based cue made no significant difference. [Singh et al.](https://pmc.ncbi.nlm.nih.gov/articles/PMC11641623/)

**Context cues (Wood)**
- Habits are learned context-response links, triggered by cues (place, time of day, preceding action) relatively independently of current goals. [Wood & Rünger 2016](https://dornsife.usc.edu/wendy-wood/wp-content/uploads/sites/183/2023/10/wood.runger.2016.pdf)
- Changes in circumstances change cues and can disrupt habits. [APA Monitor 2026](https://www.apa.org/monitor/2026/01-02/wendy-wood-habits-behavior-change)
- Dissent: some commentators argue habit's role in real-world behaviour change is overstated, and habit formation may be neither necessary nor sufficient for sustained change. [Gardner et al. 2024 review](https://pure.uva.nl/ws/files/310367398/Social_Personality_Psych_-_2024_-_Gardner_-_What_is_habit_and_how_can_it_be_used_to_change_real_world_behaviour_.pdf)
- Habit literature distinguishes instigation (starting the behaviour automatically) from execution (performing it automatically); much work implicitly studies instigation. [Gardner, Rebar & Lally response to Hagger](https://discovery-pp.ucl.ac.uk/10075588/1/Lally_AAM_Gardner%20et%20al%20-%20Response%20to%20Hagger.pdf)

**Measurement**
- SRBAI: 4-item automaticity subscale of the 12-item Self-Report Habit Index; reliable and sensitive to habit effects. [Gardner et al. 2012, IJBNPA](https://pmc.ncbi.nlm.nih.gov/articles/PMC3552971)
- A 2024 analysis of 16 datasets found single items valid; the recommended one is "Behaviour X is something I do automatically". [Surrey open research](https://openresearch.surrey.ac.uk/permalink/44SUR_INST/15d8lgh/alma99920766302346) (link as returned in search; verify exact record)

**Reward and dopamine**
- A 2025 UCL-led mouse study found an "action prediction error" dopamine signal that strengthens repeated actions independently of reward value, besides classic reward prediction error. So "habits = dopamine reward hits" is too simple; the researchers are still testing its necessity for habits. [UCL news 2025](https://www.ucl.ac.uk/news/2025/may/how-brain-forms-habits-dual-learning-system)

### Inferences
- Atlas should not promise "a habit in 21/30/66 days". Better: show a personal automaticity trend (one SRBAI-style item every week or two per routine), and expect 2-5 months, longer for gym than for small routine steps.
- N-week "seasons" shorter than about 8-10 weeks will often end before a complex habit is automatic; a season end should lead into continuation, not a reset.
- For habit chains: fix the anchor (prior action or time), let the user pick the steps, suggest preparation steps (bag packed the night before), and treat a single miss as harmless in the UI.
- Do not market features as "dopamine loops"; the claim is not evidence-based.

### Gaps
- No meta-analytic pooled "days to habit" exists (too few studies).
- No quantitative evidence gathered on friction interventions for breaking habits.
- Keller 2021 was not retrieved directly; its numbers here come from Singh et al.
- The Lally 2010 original was not opened (secondary digest used).

## 2. Behaviour design models: Fogg B=MAP / Tiny Habits, COM-B / BCW, Hook, Clear, habit stacking

### Takeaway
The individual ingredients (if-then plans, self-monitoring, cues, feedback) are empirically supported; the branded packages (Tiny Habits, Hook model, four laws) are mostly design heuristics with little or no controlled testing found.

### Cited Findings
**Implementation intentions (strongest tested ingredient)**
- Sheeran et al. 2024 meta-analysis of 642 tests: if-then plans effective on cognitive, affective and behavioural outcomes (d = .27 to .66); larger with contingent if-then format, high motivation and rehearsal. [European Review of Social Psychology](https://informahealthcare.com/doi/full/10.1080/10463283.2024.2334563?src=exp-la)

**Fogg**
- Behaviour occurs when motivation, ability and a prompt converge. [The Behavioral Scientist](https://www.thebehavioralscientist.com/?p=3058)
- The headline Tiny Habits evidence is the program's own self-report data (around 80% reporting success, >40,000 participants, no control group), found only in secondary/promotional sources; a wellness-app evidence review states no controlled trial has tested Tiny Habits Practice directly. [Insight Timer evidence page](https://insighttimer.com/techniques/habit-building/tiny-habits-practice) (low-authority source)

**COM-B / Behaviour Change Wheel / behaviour change techniques (BCTs)**
- Common BCTs in health apps in one review: self-monitoring 86%, reward/incentive 82%, social support 75%, focus on past success 73%. [PMC5073629 search hit](https://pmc.ncbi.nlm.nih.gov/articles/PMC5073629) (attribution of figures to this exact URL from search summary; verify)
- Six BCTs repeatedly associated with app engagement: goal setting, self-monitoring, feedback, prompts/cues, rewards, social support. [Frontiers in Psychology 2023](https://www.frontiersin.org/articles/10.3389/fpsyg.2023.1227443)
- Counter-evidence: a meta-review of self-regulatory BCTs for diet, activity and weight found no BCT consistently linked to better outcomes. [PMC search hit](https://pmc.ncbi.nlm.nih.gov/articles/PMC7429262) (verify which record)

**Hook model (Eyal)**
- Built on Fogg's concepts and widely adopted in product design; no empirical test or systematic review of the model as a whole was found. Adoption description: [The Behavioral Scientist](https://www.thebehavioralscientist.com/?p=3058). The absence is a search result, not proof (see Gaps).

**Habit stacking / anchoring**
- Stecher et al. 2021 RCT (Calm meditation app) concluded that anchoring meditation to an existing daily routine can create persistent routines; background notes anchoring has mostly worked for highly intrinsically motivated participants. [JMIR mHealth 2021](https://mhealth.jmir.org/2021/12/e32794) (search summary only; full text not retrieved)
- In Singh et al., routine-based cues were not significantly better than time-based cues. [Singh et al.](https://pmc.ncbi.nlm.nih.gov/articles/PMC11641623/)

### Inferences
- Use Fogg/Hook/Clear as checklists for design ideas, not as evidence of effectiveness. The evidence-backed core for Atlas: if-then plan per routine, self-monitoring with feedback, a prompt at the planned moment, self-chosen goals.
- Habit stacking is reasonable, but offer a clock-time anchor as an equal option.
- The AI companion could elicit an if-then plan ("If I finish my coffee, then ...") and have the user restate it (rehearsal).
- Hook's "variable reward" and "investment" are the parts most tied to engagement rather than user benefit; apply cautiously.

### Gaps
- James Clear's "four laws": no source retrieved testing them; treat as popular heuristic (unverified).
- No independent test of the B=MAP model or of the Hook model located; behaviormodel.org and Michie's primary BCW paper were not opened.

## 3. Friction, defaults, logging effort and self-monitoring decay

### Takeaway
Self-monitoring decays fast (in small trials fewer than half still tracking after week 10), but evidence that making logging easier improves adherence or outcomes is weaker and more mixed than product lore suggests.

### Cited Findings
- Two 6-month weight-loss trials (total n = 81), seven adherence measures: adherence declined on all; fewer than half tracking after week 10; recommended marker: days with at least two tracked eating occasions. [Turner-McGrievy et al. 2019, PubMed 31155473](https://pubmed.ncbi.nlm.nih.gov/31155473/) (authorship not verified; figures from search summary)
- GoalTracker RCT (n = 105, 12 weeks, MyFitnessPal): median diet self-monitoring days/week 1.9 (sequential), 2.9 (app only), 5.3 (simultaneous arm). [PubMed 30816851](https://pubmed.ncbi.nlm.nih.gov/30816851/)
- The Eatery photo-journaling app, retrospective cohort n = 189,770: only 2.58% used it actively. Photo logging alone does not ensure retention. [PMC4004142](https://pmc.ncbi.nlm.nih.gov/articles/PMC4004142/)
- Three mobile food-image logging studies (intensive research protocols): significant but small decline in logged meals. [PMC7593856](https://pmc.ncbi.nlm.nih.gov/articles/PMC7593856)
- Simplified vs detailed calorie self-monitoring (pilot): similar 5% weight-loss rates at 6 months (43.2% vs 42.9%), no difference in number of tracking days. [PMC9469733](https://pmc.ncbi.nlm.nih.gov/articles/PMC9469733)
- Pilot: self-monitoring technology (with or without phone support) gave 44% achieving >=5% loss vs 15% with standard self-monitoring; calorie-logging adherence higher with phone support. [PubMed 27367614](https://pubmed.ncbi.nlm.nih.gov/27367614/)
- A factorial RCT of diet vs step vs weight tracking (Spark) was only found as a 2025 protocol. [JMIR Res Protoc 2025](https://www.researchprotocols.org/2025/1/e75629/XML)

**Harms of tracking**
- Review of 38 studies (Anderberg et al. 2025): higher disordered-eating symptoms in young adults using diet/fitness apps; guilt and goal pressure reported; no causal conclusion possible. [Flinders University](https://news.flinders.edu.au/blog/2025/02/22/fitness-apps-fuelling-disordered-eating/)
- Systematic review: cross-sectional association reasonably consistent but not replicated experimentally; direction unknown. [PMC12547374](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC12547374/)
- Third review: in two cross-sectional studies almost three quarters of women with eating disorders felt MyFitnessPal had contributed at least somewhat; an experiment found no causal effect. [Wallace et al. 2025](https://uhra.herts.ac.uk/id/eprint/27021/2/wallace-et-al-2025-a-systematic-search-and-review-focusing-on-the-influence-of-health-tracking-technologies-on-eating.pdf)
- Etkin 2016 (J Consumer Research, six experiments): measuring an enjoyable activity can make it feel like work and reduce enjoyment; framing matters (effect removed when a reading task's focus shifted to learning). [Duke Fuqua](https://www.fuqua.duke.edu/duke-fuqua-insights/etkin-counting-steps)

### Inferences
- Capture automatically from Watch/HealthKit wherever possible; reserve manual effort for what informs a decision.
- Plan for the week-10 cliff: offer a "light mode" of food logging (a few markers or photo) instead of letting the user drop to zero.
- Count "meaningful logged days", not perfect days.
- Failure modes: guilt messaging around food and weight; quantifying enjoyable sport so heavily that it becomes a chore. Let users hide numbers.

### Gaps
- No head-to-head trial found of passive capture vs manual food logging with both adherence and outcomes.
- No 2023-2026 RCT of AI photo food logging effect on adherence retrieved.
- No direct evidence on "one-tap" logging or default-setting effects in consumer health apps.

## 4. Engagement vs outcomes; retention benchmarks; high-retention apps

### Takeaway
Engagement correlates modestly with outcomes but causality and the needed "dose" are unclear. Typical health and fitness retention is low (day-1 about 20-28%, day-30 about 3-8%); standout figures for top apps are mostly company-reported and use non-comparable metrics.

### Cited Findings
**Engagement and outcomes (peer-reviewed)**
- Digital mental health interventions meta-analysis (2021): engagement correlated with improvement, pooled r = 0.24 (95% CI 0.17-0.32). [PMC search hit](https://pmc.ncbi.nlm.nih.gov/articles/PMC8599127) (verify record)
- Run4Love RCT secondary analysis (people with HIV and depressive symptoms): positive dose-response on three psychosocial outcomes over 9 months. [PMC8767469](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC8767469/)
- 2026 overview of reviews (long-term conditions): what type and amount of engagement is needed remains unsettled; definitions inconsistent. [JMIR mHealth 2026](https://mhealth.jmir.org/2026/1/e88382/PDF)
- Gamified vs non-gamified health apps, 2024 eClinicalMedicine meta-analysis (36 RCTs, n = 10,079): +489 steps/day (95% CI 64-914), BMI -0.28; rated trivial. [PubMed 39764571](https://pubmed.ncbi.nlm.nih.gov/39764571/)
- Gamification and physical activity (Mazeas 2022, 16 RCTs, n = 2,407): g = 0.42 during, g = 0.15 at follow-up (avg 14 weeks after). [JMIR 2022](https://www.jmir.org/2022/1/e26779)

**Retention (industry, not peer-reviewed)**
- Day 1: Adjust 27% [Adjust](https://www.adjust.com/blog/what-makes-a-good-retention-rate/); OneSignal-based: D1 28%, D7 18.13%, D30 8.48% [Stream](https://getstream.io/blog/user-retention/)
- Day 30: 3.9% iOS / 3.4% Android [Braze](https://www.braze.com/resources/articles/mobile-app-retention); median about 5%, top quartile 8-12% [UXCam](https://uxcam.com/es/blog/benchmarks-retencion-aplicaciones-moviles-industria-2026.md)
- Day 1 24% / D7 14% / D30 8% / D90 4% (good 7%, excellent 10%+) [Appalize 2026](https://www.appalize.com/blog/mobile-trends/app-retention-rate-benchmarks-by-category-in-2026) (secondary aggregator, methodology unclear)
- Mental-health apps (peer-reviewed, 93 Android apps with 10,000+ installs): median 15-day retention 3.9%, 30-day 3.3%. [Baumel et al. 2019, JMIR](https://www.jmir.org/2019/9/e14567)

**Specific apps (company-reported)**
- Duolingo Q3 2025: DAU 50.5M (+36% YoY), MAU 135.3M, paid subscribers 11.5M (DAU/MAU about 37%, computed). [SEC 8-K](https://www.sec.gov/Archives/edgar/data/1562088/000162828025049514/q3fy25duolingo9-30x25press.htm)
- Duolingo: 7-day streak learners 3.6x more likely to complete their course (correlational); a separate post: 2.4x more likely to return next day. [Duolingo blog](https://blog.duolingo.com/how-duolingo-streak-builds-habit); [streak research](https://blog.duolingo.com/duolingo-streak-research/)
- Oura: about 85% weighted-average 12-month paid-member retention (includes win-backs), from IPO filing as relayed by a secondary site. [Subscription Insider search result](https://www.subscriptioninsider.com/blog/oura-says-more-than-94-of-ring-activations-convert-to-paid-membership) (verify against filing)
- WHOOP: more than 50% of members use it daily, even 18+ months after purchase (company claim relayed by third party). [Contrary Research](https://research.contrary.com/report/whoop)
- Strava: a 2026 analysis reports club members retain 3.5x more at 12 months (relative, self-selection likely). [OneElevate article](https://www.oneelevate.com/article/the-churn-that-data-cannot-fix) (low-authority)

### Inferences
- For a single-user personal app, D1/D30 benchmarks are not a target; track "meaningful days per week", return after a lapse, and whether goals move (weight trend, training sessions, sleep regularity).
- What the high-retention examples share (interpretive): passive data capture plus daily personalised feedback (Oura, WHOOP), social ties (Strava), a tiny daily unit with streak protection (Duolingo). Hardware sunk cost and subscriber selection confound wearable retention.
- Optimising engagement is not the same as optimising health; give each Atlas feature a behaviour or outcome measure.

### Gaps
- No reliable retention figures for MyFitnessPal, Finch, Noom, Strava or WHOOP (cohort definition).
- AppsFlyer 2025 category figures not accessed (report only noted a +22% year-over-year gain for health and fitness: [AppsFlyer](https://appsflyer.com/?p=453529)).
- No randomised evidence found that raising engagement itself causes better outcomes in fitness/nutrition apps.

## 5. Streaks and goal design

### Takeaway
Visible intact streaks raise continued engagement; visibly broken ones demotivate, especially when the user blames themself. Repair, slack ("emergency reserves"), flexibility and a reward for coming back after a miss are the best-supported antidotes.

### Cited Findings
- Silverman & Barasch 2023 (J Consumer Research, 7 studies): highlighting intact vs broken streaks increases later engagement; stronger when the break is attributed to oneself, attenuated when the streak can be repaired. [Univ. of Colorado](https://www.colorado.edu/business/faculty-research/2023/04/19/or-track-how-broken-streaks-affect-consumer-decisions); [Psychology Today summary](https://www.psychologytoday.com/us/blog/ulterior-motives/202306/how-broken-streaks-sap-motivation)
- Sharif & Shu: goals with an "emergency reserve" (slack that has a felt cost) were preferred and improved persistence, including after subgoal failure (1 field + 4 lab studies). [OBHDP paper](https://anderson-review.ucla.edu/wp-content/uploads/2021/03/Sharif-Shu_EmergencyReserveFailure_OBHDP2019.pdf). A small student study in a diet context did not replicate. [Utrecht thesis](https://studenttheses.uu.nl/handle/20.500.12932/44466)
- Gym megastudy (Milkman et al. 2021, Nature; 61,293 members, 54 interventions): 45% of interventions raised weekly visits by 9-27%; the best one gave a small bonus (125 points, about $0.09) for returning after a missed workout (+27%). [Penn Today](https://penntoday.upenn.edu/news/wharton-study-best-ways-boost-workout-habits); [paper PDF](https://Www.Gwern.net/doc/statistics/prediction/2021-milkman.pdf)
- Beshears et al. 2021 (Management Science; n = 2,508): paying for gym visits at any time beat paying only within a chosen 2-hour window: +0.19 visits/week during, +0.10 in first 4 weeks after. Rigid routines built less lasting behaviour, contrary to the hypothesis. [Management Science](https://pubsonline.informs.org/doi/fpi/10.1287/mnsc.2020.3706)
- Company-reported (Duolingo): allowing two streak freezes raised daily active learners by +0.38% (relative); separating streak from daily goal raised day-14 retention 3.3%; a milestone animation +1.7 points in 7-day retention. [Duolingo: improving the streak](https://blog.duolingo.com/improving-the-streak); [how the streak builds habit](https://blog.duolingo.com/how-duolingo-streak-builds-habit)

### Inferences
- Prefer "x of 7 days" or weekly targets with 1-2 built-in spare days over perfect daily chains for gym and nutrition; daily can suit tiny routine steps.
- Never headline a broken streak; show cumulative counts ("34 mornings this season"), offer repair, and have the robot welcome the return ("never miss twice" is consistent with the megastudy, though that phrase itself was not tested).
- Do not penalise rest days, illness or travel; automatic pause protects against self-blame.
- Avoid forcing a fixed time window for training; flexible windows plus a preferred time.

### Gaps
- No controlled study of "streak anxiety" or long-term harm from streaks in health apps found.
- No quantified post-break drop-off curve in health apps.
- Effects of streak freezes outside company A/B tests are untested.

## 6. JITAI and micro-randomised trials

### Takeaway
Well-timed, context-tailored prompts can work in the short term, but effects are small on average and notification effects wear off.

### Cited Findings
- HeartSteps micro-randomised trial (Klasnja et al. 2019; 44 adults, 6 weeks): any activity suggestion vs none initially raised 30-minute step count by 66% (167 steps, p < .01), diminishing over time; anti-sedentary suggestions had no detectable effect. [PubMed 30192907](https://pubmed.ncbi.nlm.nih.gov/30192907/)
- 2025 meta-analysis of JITAIs/EMIs for mental health and well-being (23 studies, n = 2,563): g = 0.15 (95% CI 0.05-0.26). [search record, Univ. Bamberg](https://fis.uni-bamberg.de/bitstreams/44f2f62f-aff5-475b-817b-d8ac1b1ee091/download)
- Earlier meta-analysis on objectively measured behaviour: g = 0.77 (0.32-1.22), but only 592 participants, 21 effect sizes. [UvA repository](https://dare.uva.nl/id/4c8814cc-b448-46e0-87b1-30ef52385731)

### Inferences
- Send few prompts, only when actionable (user available, not already active), with concrete actions; vary content and reduce frequency as habituation sets in; let users mute categories.
- Atlas knows calendar of routines, Watch activity and sleep, so "prompt only if not yet done and a good moment" is feasible.
- Habit goal: the prompt should be a temporary scaffold that fades as the user's own cue takes over (inference from habit theory; not tested here).

### Gaps
- Exact day-by-day decay figures for HeartSteps not retrieved (PMC blocked).
- No MRT evidence found on notification frequency caps for nutrition or strength training, or on companion-character messaging.

## 7. Time of day, sleep, chronotype, fresh starts

### Takeaway
Consistent timing and a morning slot may help habit strength, and calendar landmarks raise motivation to start, but landmarks are not shown to sustain behaviour, and chronotype-specific routine advice has thin support.

### Cited Findings
- Fresh start effect (Dai, Milkman & Riis 2014; three archival datasets): aspirational behaviour (Google "diet" searches, gym visits, goal commitments) rises after temporal landmarks (new week, month, year, semester, birthday, except e.g. the 21st). [Paper PDF](https://faculty.wharton.upenn.edu/wp-content/uploads/2014/06/Dai_Fresh_Start_2014_Mgmt_Sci.pdf)
- Morning stretching reached habit faster than evening (106 vs 154 days) and morning practice yielded stronger habits (single study). [Singh et al.](https://pmc.ncbi.nlm.nih.gov/articles/PMC11641623/)
- Gym entrants: consistency was the strongest predictor of habit formation; authors suggest consistent practice can establish a habit in roughly 6 weeks (Kaushal & Rhodes 2015; observational). [PubMed 25851609](https://pubmed.ncbi.nlm.nih.gov/25851609/). This contrasts with the months-long estimate in [Buyalskaya et al.](https://pmc.ncbi.nlm.nih.gov/articles/PMC10151500).
- Observational: greater bedtime variability linked to higher waist circumference regardless of time in bed, chronotype and activity. [J Activity, Sedentary and Sleep Behaviors 2024](https://jassb.biomedcentral.com/counter/pdf/10.1186/s44167-023-00040-6.pdf)
- Observational wearable study (2025, PNAS; Monash/Harvard): earlier-than-usual bedtime with usual sleep amount associated with more next-day activity. [Harvard Gazette](https://news.harvard.edu/gazette/story/2025/07/going-to-bed-earlier-may-help-you-hit-fitness-goals/)

### Inferences
- Start seasons and restarts on Mondays, month starts or birthdays, and frame a lapse as a fresh page; do not rely on landmarks for persistence.
- The evening day-close can serve as the planning moment (if-then plan and preparation for tomorrow).
- Encourage regular bed/wake times as a gentle goal, but avoid sleep-score perfectionism.

### Gaps
- No direct replication of the fresh start effect retrieved; no RCT on whether bedtime/morning routines as packages form durable habits.
- Chronotype-matched exercise timing: only press coverage found, excluded as unverified.
- Orthosomnia (sleep-tracking anxiety) was not researched.
