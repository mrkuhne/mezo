# Reward psychology, "dopamine" and gamification in adult health and self-improvement apps (state as of January 2027)

Reading key used in the findings: [PR] = peer-reviewed; [CO] = company-reported, not independently verified; [SEC] = secondary or press summary. Several PubMed/PMC/JMIR pages could not be opened directly (bot check), so a number of peer-reviewed figures were taken from search-result extracts of the abstracts; check them against the paper before quoting them in anything public.

## 1. Neuroscience: what "dopamine" actually does, and what is myth

### Takeaway
Phasic dopamine is mainly a learning and prediction signal (better or worse than expected) and drives "wanting" more than "liking"; it is not a pleasure meter that an app can "fill", and it is not "drained" and restored by a detox. An app cannot measure or target a user's dopamine, so reward design should be argued from behavioural evidence, not from neurochemistry.

### Cited Findings
- [PR] Midbrain dopamine neurons code a reward prediction error: they are activated by unpredicted rewards, show no response to fully predicted rewards and are depressed when a predicted reward is omitted. — [Schultz 1998 review](https://journals.physiology.org/doi/pdf/10.1152/jn.1998.80.1.1)
- [PR] The phasic response has two components: a brief, unselective detection response to many kinds of stimuli, followed by the main component reflecting subjective reward value. — [Schultz 2016, Nature Reviews Neuroscience](https://www.nature.com/articles/nrn.2015.26)
- [PR] Berridge and Robinson: "wanting" (incentive salience) depends largely on mesolimbic dopamine; "liking" (hedonic impact) of the same reward does not. Dopamine-depleted rats still showed normal liking reactions to sweet taste. — [PMC5171207](https://pmc.ncbi.nlm.nih.gov/articles/PMC5171207); [Annual Review 2024, PMC11773642](https://pmc.ncbi.nlm.nih.gov/articles/PMC11773642)
- [PR] Incentive-sensitization theory: addiction involves excessive, cue-triggered amplification of "wanting" without necessarily more "liking". — [PubMed 27977239](https://pubmed.ncbi.nlm.nih.gov/27977239/)
- Physician Peter Grinspoon (Harvard Health, 2020): dopamine rises with rewards but does not fall when you avoid stimulating activities, so a "fast" does not lower it; the idea that a break makes later pleasure more intense "doesn't work that way at all"; the original Sepah protocol was a CBT-style behavioural method for compulsive habits; extreme versions (avoiding food, exercise, people) are harmful and based on faulty science. — [Harvard Health](https://www.harvardhealth.org/blog/dopamine-fasting-misunderstanding-science-spawns-a-maladaptive-fad-2020022618917)
- [PR] Behavioural (not neural) evidence for reward learning in social media: over 1 million posts from 4,000+ users, posting timing consistent with maximising the average rate of social reward; an online experiment (n=176) supported a causal effect of likes on posting. — [Lindström et al. 2021, Nature Communications](https://pmc.ncbi.nlm.nih.gov/articles/PMC7910435)
- Uncertainty: [PR] people invested more effort for an uncertain reward than for its best possible certain outcome, provided the uncertainty stayed unresolved until the goal was reached (motivating-uncertainty effect, Shen, Fishbach & Hsee 2015). — [CUHK record](https://research.cuhk.edu.hk/en/publications/the-motivating-uncertainty-effect-uncertainty-increases-resource--2/)
- [PR] Uncertain incentives increased repetition decisions in four experiments, only when the outcome was revealed immediately (Shen, Hsee & Talloen 2019, JCR). — [paper PDF](https://static1.squarespace.com/static/5466fcd7e4b0d83293697c8b/t/5b6a6539f950b70e700d7dd1/1533699387624/2018_ShenHseeTalloen_UncertaintyResolution_RepetitionDecision_JCR.pdf)
- Habit formation (a different system from "dopamine hits"): Lally 2010 median 66 days to peak automaticity, range 18 to 254. A 2024 meta-analysis (20 studies, N=2,601) found medians of 59 to 66 days and habit-strength gains (SMD 0.69), but only four studies gave direct formation-time estimates. — [Singh et al. 2024, Healthcare](https://www.newswise.com/pdf_docs/173752351874824_healthcare-12-02488.pdf)

### Inferences
- Myth vs accurate: "every notification is a dopamine hit of pleasure" is wrong in emphasis (the signal is about prediction and learning); "unpredictable cues and rewards can increase pursuit" is supported; "dopamine detox resets receptors" is not supported; "dopamine loop" is a metaphor, not a measured mechanism in consumer apps.
- A fully predictable celebration (same animation after every log) carries little prediction error, so its attention-grabbing value should be expected to fade. This is an extrapolation from animal neurophysiology to UI, not a tested app finding.
- The wanting/liking split implies that a mechanic can raise opens and logging (wanting, compulsion) without raising enjoyment or felt value; measure both.

### Gaps
- No peer-reviewed critique of the phrase "dopamine loop" in app design by a named neuroscientist was retrieved.
- No controlled study measuring dopamine in response to app rewards in health apps was found.
- Hedonic adaptation to in-app rewards specifically: no primary study retrieved.

## 2. Reinforcement schedules: variable vs fixed rewards, incentive trials, ethics

### Takeaway
Lottery-style (variable) incentives are not reliably better than fixed ones in health trials, and the one app RCT comparing schedules did not find variable ratio more engaging. Gamification built on loss framing, commitment and social competition has better trial support than randomness.

### Cited Findings
- [PR] Six-week three-arm mHealth RCT of monetary reinforcement schedules: variable-ratio participants were not necessarily more engaged, although the schedule had the lowest cost per participant. — [Electronics (MDPI) 2021](https://www.mdpi.com/2079-9292/10/23/2935)
- [PR] Lottery incentives for activity, 6-month trial, 209 overweight/obese employees: simple and jackpot lottery arms no different from control; the combined lottery reached the 7,000-step goal in 38% vs 26% of control. — [CHIBE / Am J Health Promot 2018](https://chibe.upenn.edu/publications/a-randomized-controlled-trial-of-lottery-based-financial-incentives-to-increase-physical-activity-among-overweight-and-obese-adults/)
- [PR] Framing trial: money allocated up front and then lost on missed days raised activity more than gain-framed or lottery designs (Patel et al. 2016). — [Annals of Internal Medicine](https://www.acpjournals.org/doi/abs/10.7326/M15-1635)
- [PR] STEP UP RCT (602 adults, BMI 25+, 40 US states, 24-week gamification + 12-week follow-up): vs control, competition +920 steps/day (95% CI 513-1328), support +689, collaboration +637; in follow-up only competition stayed significant (+569, 95% CI 142-996). — [Patel et al. 2019, JAMA Intern Med](https://pmc.ncbi.nlm.nih.gov/articles/PMC6735420)
- [PR] BE ACTIVE RCT (1,062 high cardiovascular-risk adults, 12-month intervention): gamification +538 steps/day vs control; financial incentives gave a similar gain. — [Fanaroff et al. 2024, Circulation](https://www.ahajournals.org/doi/10.1161/CIRCULATIONAHA.124.069531)
- [PR] Gym megastudy (about 61,000 members, 54 four-week interventions): 45% significantly raised weekly visits by 9% to 27%; the best was micro-rewards for returning after a missed workout (125 points, about $0.09); only 8% of interventions produced change still significant and measurable after the four weeks. — [Milkman et al. 2021, Nature](https://www.nature.com/articles/s41586-021-04128-4); bonus size via [SEC search of press coverage](https://penntoday.upenn.edu/news/wharton-study-best-ways-boost-workout-habits)
- Notifications habituate: HeartSteps micro-randomised trial (44 adults, 6 weeks) found activity suggestions raised 30-minute step count about 14% on average (p=.06). — [Klasnja et al. 2019](https://pubmed.ncbi.nlm.nih.gov/30192907/). A later methods paper reports that the suggestion effect declined over time. — [arXiv 2506.20027](https://arxiv.org/pdf/2506.20027)
- [CO] Duolingo found a daily reminder sent 23.5 hours after the previous practice beat fixed or user-chosen times (podcast, no lift figure). — [Lenny's Podcast transcript, third-party copy](https://github.com/ChatPRD/lennys-podcast-transcripts/blob/main/episodes/jackson-shuttleworth/transcript.md)

### Inferences
- For Atlas, variable "loot" or randomised XP is the weakest-evidenced and ethically most exposed option. A defensible "surprise-and-delight" is variation in the form of a response that is always earned and honest (different robot reactions, an occasional real insight), with nothing purchasable, no withheld result and no reason to re-open just to check.
- A practical ethical line (author's synthesis): compulsion loop = reward unpredictability detached from the user's goal, losses threatened to force return, no natural stopping point. Surprise-and-delight = unexpected but bounded, tied to a real accomplishment, no penalty for absence.
- A "comeback" reward has unusually strong support (megastudy winner) and fits a non-shaming design.

### Gaps
- No trial comparing variable vs fixed non-monetary rewards (animations, character reactions) in health apps was found.
- Medication-adherence lottery results: a warfarin lottery trial exists ([record](https://www.researchgate.net/publication/230644466_Randomized_Trial_of_Lottery-Based_Incentives_to_Improve_Warfarin_Adherence)) but its outcome figures were not retrieved.
- Slot-machine schedule literature (near misses, variable ratio resistance to extinction) was not retrieved; do not cite it from these notes.

## 3. Intrinsic vs extrinsic motivation, overjustification, reward removal

### Takeaway
Expected, contingent, tangible rewards can reduce intrinsic motivation for already-enjoyable tasks; the average effect is small and depends heavily on reward type, and for health behaviours the evidence for crowding out is weak, while the evidence that incentive effects fade after removal is clearer. Measurement itself (without any reward) can make enjoyable activities feel like work.

### Cited Findings
- [PR] Deci, Koestner & Ryan 1999 (128 studies): tangible rewards vs none composite d = -0.07 (CI -0.13 to -0.01); free-choice subset (16 studies) d = -0.50; expected performance-contingent subset d = -0.88 (largest). These subset figures come from different categories and should not be merged. — [meta-analysis PDF](https://home.ubalt.edu/tmitch/642/articles%20syllabus/Deci%20Koestner%20Ryan%20meta%20IM%20psy%20bull%2099.pdf)
- The 1999 analysis was published against Cameron & Pierce's 1994 conclusion of minimal undermining, and drew its own critical comment; the debate is long-standing. — [comment record](https://pubmed.ncbi.nlm.nih.gov/10589298)
- [PR] Cerasoli, Nicklin & Ford 2014 (k=183, N=212,468): intrinsic motivation predicted performance (rho .21-.45) with or without incentives; it mattered less when incentives were directly performance-tied; intrinsic motivation related more to quality, incentives more to quantity. — [PubMed](https://pubmed.ncbi.nlm.nih.gov/24491020/)
- [PR] A review of health behaviour concludes existing evidence does not warrant a priori predictions of undermining by health incentives. — [PMC3906839](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC3906839/)
- [PR] Mantzari et al. 2015 meta-analysis (34 studies): incentive effects persisted up to 18 months from baseline but not long after removal; after withdrawal, effects lasted at best about 3 months and only for smoking cessation (notably in pregnancy). — [paper](https://discovery-pp.ucl.ac.uk/1475804/1/Matzari_2015.pdf); [NIHR summary](https://evidence.nihr.ac.uk/alert/financial-incentives-change-health-related-behaviour-in-the-short-term-but-effects-may-not-be-sustained/)
- [PR] Etkin 2016, six experiments: measurement increased how much people walked or read but lowered enjoyment, and could reduce continued engagement and well-being, even with no external incentive; the proposed mechanism is the activity feeling like work. — [JCR 42(6):967-984](https://academic.oup.com/jcr/article-abstract/42/6/967/2358309)
- [PR] Feedback can harm: Kluger & DeNisi 1996 (607 effect sizes, 23,663 observations): mean d = .41, but over one third of feedback interventions lowered performance; effects weaken as attention shifts from the task to the self. — [paper PDF](https://ia803201.us.archive.org/31/items/organizational-psych-ch-3/Psych%20245%20Organizational%20Psych/Kluger%20and%20DeNisi%20(1996)%20The%20effects%20of%20feedback%20interventions%20on%20performance.%20.pdf)

### Inferences
- Informational rewards (showing what improved, what it means) fit SDT better than controlling ones ("do this to get that"). Atlas users who already love lifting are the group most exposed to contingent points turning training into bookkeeping; users struggling with food logging or sleep have less intrinsic motivation to lose.
- If points are ever removed (as happened between Atlas versions), expect the behaviour that depended on them to drop; behaviour that rode on mastery feedback and habit cues should be more robust.

### Gaps
- No post-2020 preregistered replication of the undermining effect in digital health apps was found.
- The informational-vs-controlling distinction (cognitive evaluation theory) was not separately sourced with its own effect size.

## 4. Gamification evidence: meta-analyses, elements, decay

### Takeaway
Gamification gives a small-to-medium short-term lift in physical activity (g about 0.4, about 0.2 against active comparators), shrinking to about 0.15 at follow-up; no meta-analysis cleanly ranks points vs badges vs leaderboards for adult health, and element effects depend on the person and design.

### Cited Findings
- [PR] Mazeas et al. 2022 (16 RCTs, N=2,407): PA g = 0.42 (95% CI 0.14-0.69); vs inactive control 0.58; vs active non-gamified intervention 0.23; follow-up (about 14 weeks post) 0.15 (0.07-0.23); steps 0.49 (0.05-0.93) after sensitivity analysis; interventions under 12 weeks 0.44 (0.19-0.69), 12 weeks or more 0.41 (-0.19 to 1.01, not significant). — [JMIR 24(1):e26779](https://www.jmir.org/2022/1/e26779)
- [PR] Sailer & Homner 2020 (education, not health): cognitive g = .49, motivational .36, behavioural .25; figures taken from a secondary summary. — [SEC](https://www.questworks.io/blog/does-gamification-actually-work.html)
- [PR] Koivisto & Hamari 2019 review of 819 studies: results lean positive but mixed results are common; theory and research models are inconsistent. — [paper](https://trepo.tuni.fi/bitstream/10024/115953/2/the_rise_of_motivational_2019.pdf)
- [PR] 2025 mHealth gamification meta-analysis in cardiovascular patients (5 RCTs pooled): PA effect significant during intervention, weaker at follow-up (mean 3.6 months); authors call for data beyond 6 months. — [JMIR Serious Games 2025](https://games.jmir.org/2025/1/e64410/PDF)
- [PR] Smoking cessation meta-analysis (2025): effect remained beyond six months, RR 1.37 (1.05-1.79), with decline attributed possibly to novelty. — [PMC12199787](https://pmc.ncbi.nlm.nih.gov/articles/PMC12199787/)
- [PR] Novelty curve (education, longitudinal with control group): gamification effect began falling after about 4 weeks, the dip lasting 2 to 6 weeks, then partial recovery (familiarisation). — [Rodrigues et al. 2022](https://link.springer.com/article/10.1186/s41239-021-00314-6)
- [PR] Element-specific effects, online RCT: badges, leaderboards and performance graphs raised competence need satisfaction and task meaningfulness; avatars, story and teammates affected relatedness-type needs; perceived decision freedom was not successfully manipulated. — [Sailer et al. 2017](https://opus.bibliothek.uni-augsburg.de/opus4/files/109059/109059.pdf)
- [PR] Counter-evidence: points, levels and leaderboards did not significantly change competence satisfaction or intrinsic motivation; they acted as extrinsic incentives raising quantity only. — [Mekler et al. 2017](https://glassmanlab.seas.harvard.edu/annotated_works/mekler17.pdf)
- [PR] Leaderboards in a Fitbit dataset had highly heterogeneous effects: very active people were harmed by small leaderboards and benefited only when ranking high on large ones. — [Health wearables, gamification and healthful activity](https://pmc.ncbi.nlm.nih.gov/articles/PMC10403254/)

### Inferences
- Element-to-need map (synthesis): competence = progress graphs, personal records, levels tied to real skill; autonomy = self-chosen goals and quests, opt-outs; relatedness = companion character, teammates, social recognition. The companion is the natural relatedness carrier for a single-user app, but no trial here tests that.
- Honest expectation for any gamification layer: a modest early lift that decays; it should not be the main reason to use the product.
- Periodic renewal (N-week "seasons") is a plausible answer to the novelty curve; not directly tested.

### Gaps
- No meta-analytic effect sizes isolating quests, narrative, avatars or levels in adult health apps were retrieved.
- The PENS model (Ryan, Rigby & Przybylski 2006) was not retrieved; cite it only after checking.
- No adult-health meta-analysis covering follow-up beyond 6 months was found.

## 5. Behavioural-economics effects and replication status

### Takeaway
Goal gradient, loss aversion (with debated size), peak-end and resumption of interrupted tasks are reasonably supported; the Zeigarnik memory effect is not; endowed progress, fresh start and temptation bundling rest on a few studies with small or context-bound effects.

### Cited Findings
- Goal gradient: [PR] attention to progress information rose steeply near a goal in eye-tracking work (Devine et al. 2025, lab). — [Psychonomic Bulletin & Review](https://otto.lab.mcgill.ca/papers/devine_et_al_2025.pdf). Kivetz et al. 2006 reported similar acceleration, including with illusory progress. — [SEC Wikipedia](https://en.wikipedia.org/wiki/Goal_pursuit)
- Endowed progress: [PR] car-wash field experiment, 300 cards: 34% completion with 10 stamps, 2 pre-filled vs 19% with 8 empty stamps. — [Nunes & Drèze 2006](https://www.researchgate.net/publication/23547282_The_Endowed_Progress_Effect_How_Artificial_Advancement_Increases_Effort). No registered replication was located; no failed replication located either.
- Loss aversion: [PR] meta-analysis of 607 estimates from 150 articles, mean lambda 1.955 (95% interval 1.820-2.102). — [Brown et al. 2024, J Econ Lit](https://www.aeaweb.org/doi/10.1257/jel.20221698). Disputed: Gal & Rucker argue it is less robust and universal ([Stanford commentary](https://www.gsb.stanford.edu/faculty-research/publications/bringing-contingent-loss-aversion-down-earth-comment-gal-ruckers)); a 2022 study found clear loss aversion only for large losses when items were presented symmetrically ([JDM](https://dlab.sauder.ubc.ca/sjdm/journal/22/220414/jdm220414.html)).
- Zeigarnik / Ovsiankina: [PR] 2025 meta-analysis: no general memory advantage for unfinished tasks; a general tendency to resume them (about 67% resumption). — [Ghibellini & Meier 2025](https://doi.org/10.1057/s41599-025-05000-w)
- Peak-end: [PR] meta-analysis, 174 effect sizes, r = .581 (95% CI .487-.661) with retrospective evaluations, duration near-irrelevant; the simple mean of the experience predicted about as well in secondary reading. — [Alaybek et al. 2022](https://ideas.repec.org/a/eee/jobhdp/v170y2022ics0749597822000334.html)
- Fresh start: [PR] Dai, Milkman & Riis 2014 used archival data (searches, gym attendance, commitment contracts) showing rises at the start of weeks, months and years; no direct replication was located. — [search-result copy; the file name points to another Milkman paper, so verify the link before quoting](https://www.researchgate.net/profile/Katherine-Milkman/publication/256040779_Holding_the_Hunger_Games_Hostage_at_the_Gym_An_Evaluation_of_Temptation_Bundling/links/02e7e526ff9254041e000000/Holding-the-Hunger-Games-Hostage-at-the-Gym-An-Evaluation-of-Temptation-Bundling.pdf)
- Temptation bundling: original 2014 study n=226 ([PubMed](https://pubmed.ncbi.nlm.nih.gov/25843979/)); 2020 field experiment N=6,792, audiobook plus encouragement raised probability of a weekly workout by 10-14% and weekly workouts 10-12% vs neither, with only a modest extra effect of encouragement over the free audiobook. — [Kirgios et al. 2020, OBHDP](https://econpapers.repec.org/RePEc:eee:jobhdp:v:161:y:2020:i:s:p:20-35)
- Commitment / slack: [PR] emergency reserves (a few allowed misses with a cost) in a 5-week step field experiment (240+ participants) gave up to 20% more steps and up to 40% more goal days. — [Sharif & Shu 2017, JMR](https://marketing.wharton.upenn.edu/wp-content/uploads/2016/10/Designing-More-Effective-Goals-by-Using-Emergency-Reserves-A-Field-Experiment.pdf). A small student-thesis dietary test (n=8-11 per group) did not find the persistence benefit. — [Utrecht thesis](https://studenttheses.uu.nl/handle/20.500.12932/44466)

### Inferences
- "Unfinished ring" mechanics can lean on resumption tendency and goal gradient, not on "you will remember it more".
- Endowed progress should be honest (count something the user really did, e.g. onboarding data), not fabricated.
- Peak-end suggests investing in the end of the workout and the evening day-close; effect was established for retrospective ratings, not for retention.

### Gaps
- Sunk cost as an app reward mechanic: no source retrieved.
- Gym commitment-contract trial (Royer et al.) was not retrieved.

## 6. Streaks, loss framing, personal records and scores

### Takeaway
Streaks motivate because keeping the log intact becomes its own goal; breaking them demotivates, especially when self-blamed, and repair/slack mechanisms reduce the damage. Company data support forgiveness features; harm (anxiety, guilt) is plausible but thinly quantified.

### Cited Findings
- [PR] Silverman & Barasch 2023 (seven studies): intact logged streaks raised later engagement vs broken ones, independent of actual past behaviour; the effect is stronger when the break is self-attributed and weaker when the streak can be repaired; in Study 7, 51% would watch an ad to keep and 46% to repair a streak. — [JCR 49(6):1095](https://www.insead.edu/faculty-research/publications/journal-articles/or-track-how-broken-streaks-affect-consumer)
- [CO] Duolingo Streak Wager A/B test: D1, D7, D14 retention up, D7 +14%. Weekend Amulet: +4% likely to return a week later, 5% less likely to lose streak. DAU drops 5-10% on weekends. No sample sizes published. — [Duolingo blog](https://blog.duolingo.com/how-streaks-keep-duolingo-learners-committed-to-their-language-goals/)
- [CO] Duolingo PM Jackson Shuttleworth: 600+ streak experiments in four years, about half lose; 9M+ users with year-plus streaks; retention climbs through day 7 then flattens; two streak freezes beat one on DAU, three no better than two; giving two freezes at streak start was a big win; haptics and milestone animations "won quite a lot" (no figures); a pre-selected harder goal lost significantly. — [transcript, third-party copy](https://github.com/ChatPRD/lennys-podcast-transcripts/blob/main/episodes/jackson-shuttleworth/transcript.md)
- [PR, observational] Strava: 329 runners in five clubs; receiving kudos was associated with running more often; authors treat it as not proven causal. — [Franken et al. 2023, Social Networks](https://www.sciencedirect.com/science/article/pii/S0378873322000909)
- [PR] Strava qualitative study: visual feedback and others' responses strengthen motivation and also create performance pressure. — [Hallgren et al. summary](https://idrottsforum.org/hallgrenetal260512/)
- [CO, observational] Apple Heart and Movement Study (140,000+ participants, 2025): people closing all rings at least 50% of days vs 10% or less were 48% less likely to have poor sleep quality and 57% less likely to report elevated stress. Not evidence that rings cause this. — [Apple Newsroom](https://www.apple.com/newsroom/2025/04/get-active-with-apple-watch/)
- [PR] Scores can bias experience: 63 people with insomnia given sham negative sleep feedback reported worse daytime function than those given positive sham feedback; no difference in psychomotor vigilance. — [Gavriloff et al. 2018](https://pubmed.ncbi.nlm.nih.gov/29989248/)
- [PR] A 2023 trial found wearable sleep monitoring with support for interpreting discrepancies improved insomnia symptoms. — [PMC10108650](https://pmc.ncbi.nlm.nih.gov/articles/PMC10108650)

### Inferences
- If Atlas uses any streak: count "weeks meeting your own plan" rather than consecutive days (training has rest days), include automatic free repairs, never foreground a broken streak, and distinguish illness/rest from failure (matches the self-attribution finding).
- Readiness/sleep scores should be framed with uncertainty and paired with what the user can do; a bad number delivered by a companion character may carry extra weight (untested).
- Personal records are the most meaningful "reward" for a gym app because they are earned and informational; no controlled study of PR celebrations was found.

### Gaps
- No quantified study of streak-induced anxiety or guilt, and no Snapchat streak study, was retrieved.
- No published efficacy data for Garmin badges, WHOOP or Oura score engagement, or Apple awards as causal mechanics.
- The often-quoted Duolingo streak-freeze churn percentages could not be traced to a primary Duolingo source; do not use them.

## 7. Celebration and feedback design

### Takeaway
Immediate, success-contingent feedback supports competence and curiosity, but more juice is not better: in large preregistered experiments, amplified feedback reduced felt effectance and competence and medium-high beat extreme. Feedback about the task beats praise about the person.

### Cited Findings
- [PR] Kao et al., CHI 2024, preregistered, n=1,699: manipulated feedback amplification, success-dependence and variability; amplified feedback negatively affected effectance and competence; success uncertainty and success-dependence supported curiosity and competence; enjoyment did not predict playtime. — [CHI '24](https://dl.acm.org/doi/fullHtml/10.1145/3613904.3642656)
- [PR] Earlier Kao study (n=3,018), as summarised in the CHI paper: medium and high juiciness outperformed none and extreme on competence, autonomy, immersion, enjoyment, playtime and performance. — [CHI '24 PDF](https://people.csail.mit.edu/dkao/pdf/3613904.3642656.pdf)
- [PR] Same literature review reports two within-person studies where haptic juice raised preference, enjoyment, appeal, immersion and meaning, but not mastery. — [CHI '24 PDF](https://people.csail.mit.edu/dkao/pdf/3613904.3642656.pdf)
- [PR, small, n=36, VR] Juiciness, unlike added gamification, improved competence, autonomy and relatedness satisfaction. — [Hicks et al.](https://lirias.kuleuven.be/retrieve/16b9b58b-222f-4a06-88dc-e97710fb184d)
- [PR] Kluger & DeNisi: feedback directing attention to the self (including praise) is less effective than task-focused feedback. — [paper PDF](https://ia803201.us.archive.org/31/items/organizational-psych-ch-3/Psych%20245%20Organizational%20Psych/Kluger%20and%20DeNisi%20(1996)%20The%20effects%20of%20feedback%20interventions%20on%20performance.%20.pdf)
- [CO] Duolingo reports repeated A/B wins from streak-milestone haptics and animations, without figures. — [transcript](https://github.com/ChatPRD/lennys-podcast-transcripts/blob/main/episodes/jackson-shuttleworth/transcript.md)

### Inferences
- A calm look with strong haptics is compatible with the evidence: tiered intensity (quiet tick for a log, medium for a completed session, rare full celebration for a PR or season end), success-contingent, and varied enough not to become wallpaper.
- Robot praise should name the specific action and change ("third week all sessions done", "+2.5 kg on the same reps") rather than "you're amazing".

### Gaps
- No study of confetti specifically, of Apple Watch haptics in health adherence, or of an adult process-vs-person praise experiment was retrieved (Brummelman's work is mainly with children and was not verified).

## 8. Meaningful rewards for adults that last months

### Takeaway
Direct long-horizon evidence is scarce. The best-supported durable sources are visible competence/progress, social recognition, comeback support and habit automaticity; cosmetic collectibles have no retrieved long-term health evidence.

### Cited Findings
- [PR] Badges, performance graphs and leaderboards raised competence satisfaction and meaningfulness in a short simulation (not months). — [Sailer et al. 2017](https://opus.bibliothek.uni-augsburg.de/opus4/files/109059/109059.pdf)
- [PR] Competition (but not support or collaboration) kept a significant step gain 12 weeks after gamification stopped. — [STEP UP](https://pmc.ncbi.nlm.nih.gov/articles/PMC6735420)
- [PR] Follow-up effects of gamification on PA are much smaller than during intervention (g 0.15). — [Mazeas 2022](https://www.jmir.org/2022/1/e26779)
- [PR] Success uncertainty and success-dependent feedback supported curiosity and competence. — [Kao CHI '24](https://dl.acm.org/doi/fullHtml/10.1145/3613904.3642656)

### Inferences
- Ranked candidate rewards for Atlas (synthesis, not tested): (1) honest progress/mastery views and PRs; (2) unlocked insight that only exists because enough data was logged (informational reward); (3) companion reactions that reference the user's real history; (4) season recap with a strong ending; (5) small repairable consistency counter; (6) collectibles/XP last.
- "Insight unlock" must not withhold health-relevant information as bait.

### Gaps
- No study of insight unlocks, character/companion reactions or collectibles as rewards over 3+ months in adult health apps was retrieved (companion-character research is presumably covered by another workstream).

## 9. Harms and boundary conditions

### Takeaway
The main risks are fatigue, overreliance on extrinsic motivators, demoralisation after broken streaks or negative feedback, performance pressure, and disordered eating in vulnerable users of calorie tracking; causality for the last is unresolved, and screening/opt-outs matter.

### Cited Findings
- [PR] Systematic review of adverse effects in gamified health and fitness-tracking apps offers an ethics framework. — [Arora & Razavian 2021](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC8583052/)
- [PR] Mixed literature review (37 studies) plus interviews: some users struggled with gamified elements, some used apps excessively because of them. — [Potential adverse effects of gamification in mHealth](https://www.researchgate.net/publication/386401290_Potential_Adverse_Effects_Caused_by_Gamification_Elements_in_mHealth_Apps)
- [PR] Gamified mental-health apps review flags fatigue, long-term engagement problems and extrinsic overreliance. — [Information 2026](https://doi.org/10.3390/info17020168)
- [PR] Levinson et al. 2017: 105 people with diagnosed eating disorders; about 75% used MyFitnessPal and 73% of those felt it contributed to the disorder (self-report, clinical sample). — [PubMed 28843591](https://pubmed.ncbi.nlm.nih.gov/28843591/)
- [PR] Experimental counter-evidence: one month of diet tracking did not raise eating-disorder risk in low-risk undergraduate women (Hahn et al. 2021); not applicable to people with an ED history. — [PMC8485346](https://pmc.ncbi.nlm.nih.gov/articles/PMC8485346)
- [SEC] 2025 Flinders review of 38 studies (Body Image): regular diet/fitness app use associated with more disordered eating and exercise concerns; correlational. — [ABC News](https://www.abc.net.au/news/2025-02-25/flinders-university-links-fitness-apps-to-disordered-eating/104974468)
- [PR] Self-attributed streak breaks reduce later engagement more. — [Silverman & Barasch](https://www.insead.edu/faculty-research/publications/journal-articles/or-track-how-broken-streaks-affect-consumer)
- [PR] Measurement can lower enjoyment and continued engagement. — [Etkin 2016](https://academic.oup.com/jcr/article-abstract/42/6/967/2358309)
- [PR] Negative sleep feedback can worsen perceived daytime functioning. — [Gavriloff 2018](https://pubmed.ncbi.nlm.nih.gov/29989248/)

### Inferences
- Guardrails implied: no points, streaks or celebrations for eating less, for a lower weight or for calorie deficit; no red "failed" states; reward logging honesty neutrally or not at all (points for logging invite junk entries); allow hiding numbers; let the user turn the game layer off; cap notifications and let them go quiet when ignored; success metric should include sleep/training outcomes and enjoyment, not only daily opens.
- Daily-use pressure conflicts with training physiology (rest days) and with a calm brand; "come back when it helps you" mechanics (comeback reward, weekly targets) fit better than daily-streak pressure.

### Gaps
- No quantitative study of cheating / logging-for-points in health apps, or of shame as a mechanism after app-signalled failure, was retrieved.
