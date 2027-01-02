# Notification-driven daily engagement loops: evidence, design rules, ethics and EU law (state of January 2027)

## 1. Measured effects of notifications and reminders on engagement and health behaviour

### Takeaway
Notifications reliably produce a short-term bump (same hour or same day), but the evidence that they change long-term retention or lasting behaviour is much weaker, and effects tend to fade with repetition. The strongest reminder evidence is for medication adherence and one-off actions (vaccination).

### Cited Findings
Peer-reviewed, micro-randomised trials (MRTs):
- HeartSteps (Klasnja et al., Annals of Behavioral Medicine 2019; 6 weeks, about 44 adults; another summary says 37 analysed, so check): a context-tailored suggestion vs none initially raised the following 30-minute step count by 66% (167 steps, p<.01); the effect was 107% (271 steps) at the start and declined over the study. — [HeartSteps, PMC](https://pmc.ncbi.nlm.nih.gov/articles/PMC6401341)
- Averaged over the whole study: any suggestion vs none +14% (+35 steps over a 253-step baseline, p=.06); walking suggestions +24% (+59 steps, p=.02). So anti-sedentary suggestions carried much less of the effect. — [PubMed 30192907](https://pubmed.ncbi.nlm.nih.gov/30192907/)
- HeartSteps design used repeated randomisation (5 decision points a day; on average about two suggestions a day was chosen to limit burden and habituation). — [MRT methods paper](https://arxiv.org/pdf/2107.03544)
- Drink Less MRT (Bell et al., JMIR mHealth 2023; 350 new users, first 30 days): a notification raised the probability of opening the app in the next hour about 3.5-fold (95% CI 2.91-4.25; figure from the preprint abstract), but time to disengagement did not differ between notification policies and no notification arm. — [preprint](https://preprints.jmir.org/preprint/38342); [LSHTM record](https://researchonline.lshtm.ac.uk/id/eprint/4670200); [PMC10337295](https://pmc.ncbi.nlm.nih.gov/articles/PMC10337295)
- Bidargaddi et al. (JMIR mHealth 2018; 1,255 users of a workplace wellbeing app): a tailored push raised the chance of self-monitoring in the next 24 h by only 3.9% (RR 1.039, 95% CI 1.01-1.08); weekends 8.7% vs weekdays 2.5% (difference not significant, P=.18); largest at 12:30 on weekends (11.8%, 90% CI; exploratory). — [JMIR 2018](https://mhealth.jmir.org/2018/11/e10123/)

Megastudies (peer-reviewed, very large):
- Milkman et al., Nature 2021 (61,293 members of 24 Hour Fitness, 54 four-week digital programmes incl. texts and small rewards): 45% of programmes raised weekly gym visits by 9-27% during the four weeks; only 8% produced change still significant and measurable after the programme ended. The top performer gave micro-rewards for returning after a missed workout. — [Caltech record](https://authors.library.caltech.edu/records/mys88-cc756); [Penn Today](https://penntoday.upenn.edu/news/wharton-study-best-ways-boost-workout-habits)
- Walmart pharmacy megastudy (PNAS 2022, n=689,693): reminder texts raised flu vaccination by about 2.0 percentage points (6.8% relative). — [paper PDF](https://knowledge.uchicago.edu/record/9653/files/milkman-et-al-2022-a-680-000-person-megastudy-of-nudges-to-encourage-vaccination-in-pharmacies.pdf)
- Primary-care megastudy (PNAS 2021, n=47,306): texts before an appointment raised vaccination about 5% on average; the best message said a vaccine was "reserved/waiting for you", sent twice. — [HKS summary](https://www.hks.harvard.edu/publications/megastudy-text-based-nudges-encouraging-patients-get-vaccinated-upcoming-doctors)

Reminders for adherence and self-monitoring:
- Text-message reminders roughly doubled the odds of medication adherence in chronic disease (Thakkar et al., JAMA Intern Med 2016; about 50% to 68%; 16 RCTs, 2,742 patients). Adherence was mostly self-reported in this literature; check the original before quoting. — [JAMA Intern Med](https://jamanetwork.com/journals/jamainternalmedicine/fullarticle/2484905)
- Type 2 diabetes meta-analysis (9 RCTs, n=1,121): SMS reminders SMD 0.36 (95% CI 0.14-0.59), larger for programmes of 6 months or more. — [PMC9850787](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC9850787/)
- A meta-analysis reported two-way messaging (reminder plus reply) improved adherence by 23% (95% CI 13-35) while one-way reminders showed little or no effect. — [Am J Med](https://www.amjmed.com/article/S0002-9343(15)00519-7/fulltext)
- SMARTER trial (502 adults): self-monitoring plus tailored feedback messages up to 3 times daily vs self-monitoring alone, 12 months (effect size not retrieved here). — [PMC9297147](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC9297147/)
- Apple Watch stand reminder (Science Advances 2024; regression discontinuity, about 160,000 participants, 76 billion minutes; not randomised): the nudge raised the probability of standing by up to 43.9% and stayed effective over time; effect nearly tripled the probability among regular ring-closers. — [Science Advances](https://www.science.org/doi/10.1126/sciadv.adi1752)

### Inferences
- Treat a notification as a "moment trigger", not a retention engine: retention has to come from the value found after opening.
- A reminder tied to a concrete, immediately doable and measurable action (stand, log, take, walk now) has better evidence than general motivational messages. The durable stand-nudge effect (very specific, context-triggered, trivially easy action) contrasts with HeartSteps decay.
- A reward for "coming back after a miss" has unusually good evidence (Milkman top arm) and fits a non-punitive design.
- Vendor "notifications boost retention X%" claims are correlational and should not be used as expected effect sizes.

### Gaps
- No meta-analysis isolating push notifications' effect on health behaviour was found.
- No solid trial found on reminders for sleep logging or evening day-close specifically.
- HeartSteps II/III or other successor results on habituation were not retrieved.
- PMC/PubMed pages were captcha-blocked; numbers come from search excerpts of those pages.

## 2. Timing, receptivity, frequency and fatigue

### Takeaway
When to send depends on the person's momentary context more than on a universal "best hour"; learned or context-aware timing gives moderate gains in response. No rigorous recent study gives a safe weekly cap; vendor data say "too frequent" is the top opt-out reason.

### Cited Findings
- Künzler, Mishra et al. (2019; 189 people, 6 weeks, physical-activity chatbot Ally): contextual factors were significantly associated with in-the-moment receptivity; ML models improved F1 by up to 77% over a biased random classifier. — [paper](https://www.cs.dartmouth.edu/dfk/research/kunzler-receptivity/kunzler-receptivity.pdf)
- Follow-up deployment (Mishra et al. 2021): models predicting receptivity in real time beat random-time sending by up to about 36-40% in receptivity (published vs preprint figures differ), and receptivity to the adaptive model rose over the study. — [project page](https://www.cs.dartmouth.edu/dfk/research/mishra-receptivity/index.html); [arXiv 2011.08302](https://arxiv.org/abs/2011.08302)
- Duolingo times its practice reminder relative to last use (about 23.5 hours after the last session), per a podcast summary with its then retention lead; secondhand. — [podcast summary](https://podcastaddict.com/sub-club-by-revenuecat/episode/193646765)
- Opt-in (vendor data, 2025): Airship 2026 median opt-in 48.85% iOS, 53.3% Android; Batch 2026 median 50.0% iOS, 55.7% Android. — [Batch benchmark](https://batch.com/push-notification-benchmark-2026); [Mobiloud compilation](https://www.mobiloud.com/blog/push-notification-statistics/)
- Airship consumer survey: the top reason for opting out is messages sent too frequently. — [Airship](https://www.airship.com/?p=24467)
- Old, widely recycled vendor/survey figures (treat as weak): 31% of users stop using an app at 6-10 pushes a week (2017 eMarketer survey) — [Statista](https://statista.com/statistics/826768/volume-push-notifications-prompt-smartphone-users-stop-using-app); 1 push a week leads 10% to disable and 6% to uninstall (H1 2021 Airship-platform data) — [Business of Apps](https://www.businessofapps.com/marketplace/push-notifications/research/push-notifications-statistics/)
- Pushwoosh study of 213 news apps (2024-2025): almost no correlation between send frequency and opt-in rate; weak negative with click-through (-0.19). Vendor, news apps only. — [Pushwoosh](https://www.pushwoosh.com/blog/push-notifications-news-apps.md)
- Company results on volume control (secondary compilation of engineering papers): Pinterest cut notification volume 6-24% and got CTR +11-31% and site engagement +1-3%; Twitter push-cap optimisation raised DAU 0.62% iOS / 0.39% Android; low-activity users at Pinterest benefited from more messages while core users lost nothing from fewer. — [Eugene Yan](https://eugeneyan.com/writing/push/)
- Duolingo demotes recently seen messages, spacing repeats following a forgetting curve. — [Duolingo blog](https://blog.duolingo.com/hi-its-duo-the-ai-behind-the-meme/)
- Apple HIG: do not send multiple notifications for the same thing even if unanswered. — [HIG Notifications](https://developer.apple.com/design/human-interface-guidelines/notifications)

### Inferences
- A reasonable starting policy for Atlas (a design judgement, not an evidence-based cap): at most 2 companion pushes a day (morning brief, evening close) plus user-requested reminders; anything else rare, collapsed into those two; auto-reduce after several ignored days; never re-send an ignored one.
- Anchor times to the user's own behaviour (wake time from Watch sleep data, usual logging time) with manual override.
- Suppress when irrelevant (already logged, mid-workout, driving/Focus, illness/travel mode).

### Gaps
- No OneSignal/Braze/Adjust current opt-out-by-volume tables retrieved; no health-and-fitness iOS opt-in value readable (Airship charts are images).
- No controlled study of the optimal daily cap for health apps.
- Pielot's notification-attendance work was not retrieved.

## 3. Content: personalisation, character voice, framing, LLM text

### Takeaway
Choosing among good templates with a learning algorithm gives small but real gains at scale; LLM-written messages are rated more helpful but have not yet shown more behaviour change. Gain vs loss framing makes little difference; character guilt is a documented short-term lever with real ethical cost.

### Cited Findings
Duolingo bandit (company research, peer-reviewed venue):
- Yancey & Settles, "A Sleeping, Recovering Bandit Algorithm for Optimizing Recurring Notifications", KDD 2020: a "sleeping" (only eligible templates) and "recovering" (recently used templates penalised) bandit for daily practice reminders. — [paper PDF](https://research.duolingo.com/papers/yancey.kdd20.pdf)
- Online results: DAU +0.5%, lessons completed +0.4%, new-user retention +2% (relative; taken from a secondary write-up, the PDF text could not be decoded here). — [Eugene Yan](https://eugeneyan.com/writing/push/)
- About 200 million reminders over 34 days were analysed; templates are personalised by course language and streak; best templates differ by user group. — [Duolingo blog](https://blog.duolingo.com/hi-its-duo-the-ai-behind-the-meme/)
- Duolingo's "These reminders don't seem to be working. We'll stop sending them for now" message is widely seen as passive-aggressive; users report it as painful. — [Taplytics](https://taplytics.com/blog/duolingo-sends-push-notifications-to-let-users-know-they-know-theyre-not-engaging-with-their-reminders)

LLM vs template:
- Bloom (arXiv 2510.05449, 2025; randomised 4-week field study, N=54, LLM coach vs no-LLM app; formative, not powered): both arms significantly increased activity (share meeting 150 min/week roughly doubled); no clear activity advantage for LLM; LLM arm showed more enjoyment, self-compassion after misses, belief in benefit, and over five times the in-app time. LLM-written pushes went out every morning (day plan or celebrating rest), every evening (celebrate or reflect) and 15 minutes after each planned activity. — [Bloom](https://arxiv.org/html/2510.05449)
- A comparison of daily messaging approaches (preprint): LLM messages rated about one point higher in helpfulness than templates; no significant differences among LLM variants. — [arXiv 2603.06330](https://arxiv.org/pdf/2603.06330v1)
- Bandit + LLM micro-randomised design (arXiv 2506.07275) is a 5-person pilot with no behaviour results. — [arXiv](https://arxiv.org/html/2506.07275v1)

Framing:
- Meta-analysis (10 RCTs, 1,355 inactive adults): gain- and loss-framed messages did not differ significantly on attitudes, intentions or activity. — [PubMed 41919308](https://pubmed.ncbi.nlm.nih.gov/41919308/)
- Latimer et al. 2008: gain-framed messages gave more physical activity at week 9 than loss or mixed. — [BJHP](https://bpspsychub.onlinelibrary.wiley.com/doi/10.1348/135910707X246186)
- 2022 RCT: gain/non-gain messages improved attitudes more than loss messages; loss messages felt scarier. — [PMC9512085](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC9512085/)

Streaks:
- Silverman & Barasch, J Consumer Research 2023 (7 studies): an intact logged streak raises subsequent engagement compared with a broken one; the damage from a broken streak is larger when people blame themselves and smaller when the streak can be repaired. — [Colorado summary](https://www.colorado.edu/business/faculty-research/2023/04/19/or-track-how-broken-streaks-affect-consumer-decisions); [article](https://academic.oup.com/jcr/article-abstract/49/6/1095/6623414)

Character voice and emotional pressure:
- De Freitas et al. (HBS working paper, 2025, not peer-reviewed): across 1,200 farewells in six companion apps, about 37-43% (figures differ by version) used emotional-manipulation tactics (guilt, fear of missing out, implying the bot is hurt); these raised post-goodbye engagement up to 14-fold but provoked anger, guilt and "creepy" reactions and churn risk; the wellness app Flourish used none. — [arXiv 2508.19258](https://arxiv.org/abs/2508.19258v3); [Harvard Gazette](https://news.harvard.edu/gazette/story/2025/09/i-exist-solely-for-you-remember/)

### Inferences
- The robot should never express sadness, abandonment or disappointment about the user's absence; this is the clearest line between a warm character and a manipulative one, and it also bears on AI Act and DFA risk (section 7).
- The LLM's likely value is specificity (today's data, today's plan) and non-judgemental tone after misses, not "more compelling" copy. Measure open/action rate against a template baseline.
- Prefer forgiving continuity (e.g. "X of last 7 days", repairable streaks, planned rest counting) over hard streaks.

### Gaps
- No good randomised evidence found on question-form prompts, curiosity gaps, actionable buttons, or autonomy-supportive vs controlling wording in push specifically.
- No large trial of LLM vs template notifications with objective outcomes.

## 4. Daily loop architecture in successful apps

### Takeaway
The well-documented loop is Duolingo's (reminder timed to habit, small action, visible streak, save options and a last-chance prompt); for most other health apps only product descriptions exist, not published retention effects of their loops.

### Cited Findings
- Duolingo: daily practice reminder chosen by bandit; conversion means completing a lesson. — [Duolingo blog](https://blog.duolingo.com/hi-its-duo-the-ai-behind-the-meme/)
- Duolingo late "last chance" streak-saver push around 22:00 (third-party analysis, unverified). — [Deconstructor of Fun](https://duolingo.deconstructoroffun.com/mechanics/notifications)
- Separating the streak from the daily goal (one lesson keeps the streak): Day-14 retention +3.3%, daily active learners +1%, share of new daily learners on a streak +19% (company A/B test). — [Duolingo blog](https://blog.duolingo.com/improving-the-streak)
- Streak button copy "commit to my goal" instead of "continue", and letting users choose a streak goal, raised retention (company claim, no numbers); retention is most fragile in the first 7 days; 600+ streak experiments. Users can hold up to two Streak Freezes. — [Lenny's Newsletter](https://www.lennysnewsletter.com/p/behind-the-product-duolingo-streaks); [Duolingo tips](https://blog.duolingo.com/tips-for-maintaining-streak)
- Duolingo widget: shows streak and whether today is done; character mood gets more "panicked" toward midnight; half of widget users have a 6+ month streak and retention is better even after adjusting for commitment (company claim, no figures). — [Duolingo blog](https://blog.duolingo.com/widget-feature)
- Pokémon Sleep: retrospective study of 2,063 Japanese users (82.1% female, self-selected): total sleep time rose about 0.8 h (5.5 to 6.3 h) over 90 days, with improved latency and wake after sleep onset in a subgroup; no control group. — [Sleep Health](https://www.sleephealthjournal.org/article/S2352-7218(25)00043-9/abstract); [medRxiv](https://www.medrxiv.org/content/10.1101/2024.06.29.24309336v1)
- Apple stand reminder: context-triggered nudge plus ring closure feedback (see section 1). — [Science Advances](https://www.science.org/doi/10.1126/sciadv.adi1752)

### Inferences
- Common loop shape: trigger (timed or contextual) then a sub-minute action then immediate feedback (ring, score, companion reaction) then a visible accumulating record. WHOOP/Oura-style morning readiness uses passive data as the "reward" for opening.
- For Atlas: morning = a ready-made reward (sleep/recovery summary plus one decision for today); evening = a short close that ends with a reaction or reveal from the robot, which pays off again in the next morning brief.
- Escalating midnight panic (Duolingo widget) is a documented design but is the urgency pattern Atlas should avoid.

### Gaps
- No published engagement/retention results found for Finch, Headspace, Strava, WHOOP, Oura or Noom loops.

## 5. Morning and evening anchors; daily check-ins that last

### Takeaway
Morning and evening touchpoints are plausible and used in research systems, but there is no direct evidence that a morning briefing plus evening reflection sustains engagement for months.

### Cited Findings
- Di Stefano, Gino, Pisano, Staats (HBS working paper): 15 minutes of end-of-day written reflection during training improved final test performance by about 23% (Wipro call-centre trainees); workplace learning, not health, and no morning/evening comparison. — [paper](https://www.researchgate.net/publication/272302319_Learning_by_Thinking_How_Reflection_Aids_Performance)
- Research prototype of a proactive agent uses morning intention conversations and evening returns to the plan (adherence outcomes not retrieved). — [arXiv 2509.24073](https://arxiv.org/pdf/2509.24073)
- Bloom used morning and evening LLM pushes in a 4-week trial (see section 3). — [Bloom](https://arxiv.org/html/2510.05449)
- Self-monitoring engagement drops quickly: in a 12-week app trial (n=105) median diet-logging days per week were 1.9, 5.3 and 2.9 across arms. — [PMC6416539](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC6416539/)

### Inferences
- Design the check-in to take under a minute, pre-fill from Watch/phone data, allow one-tap completion from the notification, and let a skipped day cost nothing.
- Evening day-close is best offered as a user-chosen time (an implementation-intention style commitment), not an assumed bedtime.

### Gaps
- No months-long controlled evidence on daily check-in formats or on morning vs evening delivery for reflection.

## 6. iOS and watchOS surfaces, permissions, Apple rules

### Takeaway
Apple requires push to be optional, opt-in for promotional content, and discreet about sensitive data; Time Sensitive is only for things happening now or within an hour. Widgets and Watch surfaces are lower-interruption return cues, but independent effect data are essentially absent.

### Cited Findings
- App Review 4.5.4: push must not be required for the app to function, should not carry sensitive personal or confidential information, no promotions without explicit in-app opt-in plus in-app opt-out; abuse may revoke privileges. — [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/)
- 5.1.2(i): apps may not require enabling push to access functionality or rewards. 5.1.2(vi) and 5.1.3(i): HealthKit and health/fitness data may not be used for marketing, advertising or use-based data mining. — [same](https://developer.apple.com/app-store/review/guidelines/)
- HIG levels: Passive, Active (default), Time Sensitive (directly affects the person, needs immediate attention; "happening now or will happen within an hour"), Critical (entitlement). Marketing must never use Time Sensitive; an in-app settings screen to change the choice is required for informational/marketing notifications. — [HIG Managing notifications](https://developer.apple.com/design/human-interface-guidelines/managing-notifications)
- HIG: avoid sensitive/personal information in notifications; with previews hidden use generic text such as "Reminder"; keep Watch short-look titles non-sensitive; up to four action buttons; avoid an action that only opens the app; on Watch, double tap triggers the first non-destructive action, so put the most used first. — [HIG Notifications](https://developer.apple.com/design/human-interface-guidelines/notifications)
- Provisional authorization delivers quietly without a prompt; the user later chooses Keep (immediate or Scheduled Summary) or Turn off. — [Apple docs](https://developer.apple.com/documentation/usernotifications/asking-permission-to-use-notifications)
- If the user denies the full system prompt, provisional delivery is also lost; vendors recommend a soft pre-prompt at a value moment. No controlled lift figures found. — [OneSignal](https://documentation.onesignal.com/docs/en/prompt-for-push-permissions); [MoEngage](https://moengage.com/docs/user-guide/campaigns-and-channels/mobile-push/notification-features-and-behavior/ios-push-permission-and-reachability)
- Live Activities appear at the top of the Watch Smart Stack (workouts, timers). — [WWDC24](https://developer.apple.com/videos/play/wwdc2024/10098/); [Apple Watch guide](https://support.apple.com/guide/watch/apdecf142fb9/watchos)

### Inferences
- Ask for permission after the first morning brief has been seen in-app, with a pre-prompt naming exactly what will arrive and when (two messages a day, editable).
- Morning brief and evening close should be Passive or Active, never Time Sensitive.
- A lock-screen/home widget and a Watch complication showing "today closed or open" give a pull cue with no interruption; Live Activities only for real ongoing sessions (workout, rest timer).

### Gaps
- No independent study of widgets, complications, Smart Stack or Live Activities effects on retention or behaviour.

## 7. Ethics, harms and user control

### Takeaway
Experiments link constant alerts to inattention and stress, and batching about three times a day helps wellbeing, while switching everything off raises anxiety. Controls and off switches are now both an ethical baseline and an emerging legal requirement.

### Cited Findings
- Fitz et al. 2019 (randomised field experiment, n=237, 2 weeks, Android users in India): batching notifications three times a day improved wellbeing including lower stress; hourly batching did not differ from usual; receiving none increased anxiety and fear of missing out. — [Computers in Human Behavior](https://www.sciencedirect.com/science/article/abs/pii/S0747563219302596)
- Kushlev et al., CHI 2016 (within-subjects, n=221 students, one week each): alerts on vs minimised led to significantly higher self-reported inattention and hyperactivity. — [UVA release](https://news.virginia.edu/node/213646)
- Emotional-pressure messaging raises short-term engagement but causes negative reactions (De Freitas, working paper). — [arXiv](https://arxiv.org/abs/2508.19258v3)
- EDRi-type and academic criticism of the DFA holds that opt-outs are weak because users are already engaged, and favours default-off. — [DSA Observatory](https://dsa-observatory.eu/2026/12/10/the-digital-fairness-acts-politically-weak-and-conceptually-incoherent-approach-to-addictive-design/)

### Inferences
- Control set that satisfies ethics and the direction of law: per-type toggles plus one "all off" switch; chosen times; quiet hours respecting Focus; snooze; a pause mode (illness, travel, injury) that silences prompts and freezes streaks; automatic back-off when ignored, announced neutrally without guilt; streaks and companion-initiated messages individually switchable.
- Banned patterns: confirmshaming, companion guilt or sadness, countdown/fake urgency, intermittent "surprise" pushes designed to hook, unearned red badges.

### Gaps
- No direct experiment on quiet hours, snooze or pause-mode effects; "time well spent" principle documents were not separately retrieved.

## 8. EU (Hungary) regulation as of January 2027

### Takeaway
The binding rules today are GDPR/ePrivacy, the AI Act (prohibited practices since February 2025; Article 50 transparency since August 2026) and general consumer law; the Digital Fairness Act is only a proposal (November 2026) but it directly targets unprompted notifications, streak-like return incentives and companion-style "keep talking" prompts.

### Cited Findings
Digital Fairness Act (proposal, not law):
- Proposed by the Commission on 11 November 2026 (COM(2026) 681; procedure reported as 2026/0356(COD)); now before Parliament and Council. As proposed, it would apply 12 months after entry into force (20th day after publication). — [Legal500](https://www.legal500.com/intelligence/european-union/consumer-protection/european-commission-publishes-digital-fairness-act-proposal); [staff working document](https://eur-lex.europa.eu/legal-content/EN/TXT/?uri=CELEX%3A52026SC0681)
- Article 17: traders whose digital products are intended or reasonably foreseeably encourage compulsive or excessive use must give easily accessible, effective tools to disable, individually or all at once, features such as autoplay, infinite scroll, unprompted notifications (not triggered by the user's own activity), incentives to return at regular times with rewards or penalties, and simulation of interpersonal relationships (including persistent prompts from conversational systems). It is an off switch, not a ban or default-off. The word "streaks" appears in commentary summaries; one analysis says the text does not name it. — [DSA Observatory](https://dsa-observatory.eu/2026/12/10/the-digital-fairness-acts-politically-weak-and-conceptually-incoherent-approach-to-addictive-design/); [MediaLaws](https://www.medialaws.eu/the-digital-fairness-act-fair-by-design/); [Pebblous](https://blog.pebblous.ai/blog/eu-digital-fairness-act-addictive-design-optout/en/)
- It also bans manipulative interface design that materially distorts economic behaviour and restricts some profiling-based practices; a separate EU KIDS Act proposal handles minors (reported to prohibit such features for them and to reach AI companions). — [Legal500](https://www.legal500.com/intelligence/european-union/consumer-protection/european-commission-publishes-digital-fairness-act-proposal); [digitalfairnessact.com (unofficial)](https://digitalfairnessact.com/eu-kids-act)

Digital Services Act and Parliament:
- DSA applies to intermediaries/online platforms; on 6 February 2026 the Commission preliminarily found TikTok's addictive design (infinite scroll, autoplay, push notifications, recommender) in breach; TikTok contests; not final. — [Lexology](https://www.lexology.com/library/detail.aspx?g=3819a504-02a5-497d-8567-24acd141175d); [DSA Observatory](https://dsa-observatory.eu/2026/03/09/how-have-platforms-addressed-addictive-design-under-dsa/). A July 2026 preliminary finding on Meta is reported by a single secondary source. — [Scalevise](https://scalevise.com/resources/eu-dsa-addictive-design-platform-ux/)
- European Parliament resolution of 12 December 2023 (545-12-61), non-binding: asked for a "right not to be disturbed" with attention-seeking features off by design, including notifications off by default. — [EUR-Lex C/2024/4164](https://eur-lex.europa.eu/eli/C/2024/4164/oj); [press release](https://www.europarl.europa.eu/news/en/press-room/20231208IPR15767/new-eu-rules-needed-to-address-digital-addiction)

AI Act:
- Art. 5(1)(a),(b): bans purposefully manipulative or deceptive techniques, and exploitation of vulnerabilities (age, disability, social/economic situation), that materially distort behaviour and cause or are likely to cause significant harm; in force since 2 February 2025. Art. 5(1)(f) bans emotion inference at work and in education. — [Art. 5](https://artificialintelligenceact.eu/article/5/)
- Commission guidelines (2025): intent is not required; harm may be physical, psychological or financial; transparent recommendations and ordinary persuasion are not banned. — [DLA Piper](https://www.dlapiper.com/en/insights/publications/ai-outlook/2025/european-commission-publishes-guidelines-on-prohibited-ai-practices)
- Art. 50(1): people must be told they are interacting with an AI unless obvious; 50(2): AI-generated text, audio, image, video must be machine-readably marked and detectable; applies from 2 August 2026. Art. 50(4) public text labelling concerns public-interest publications, not private coaching messages. — [Art. 50](https://artificialintelligenceact.eu/article/50/)
- Digital Omnibus (Regulation (EU) 2026/1744, in force 27 July 2026) did not postpone Art. 50 generally; only the 50(2) marking duty got until 2 December 2026 for systems already on the market on 2 August 2026. — [Cooley](https://cdp.cooley.com/digital-ai-omnibus-delays-key-deadlines-introduces-new-rules/); [Technology.org](https://www.technology.org/2026/10/13/eu-ai-act-deadlines-after-the-digital-omnibus-what-applies-from-december-2026-to-august-2028/)
- Commission Art. 50 guidelines (20 July 2026) and a voluntary transparency code of practice (10 June 2026) exist. — [Commission press release](https://europa.eu/newsroom/ecpc-failover/pdf/ip-26-1653_en.pdf); [code](https://digital-strategy.ec.europa.eu/en/policies/code-practice-ai-generated-content)

Data protection and lock screen:
- French CNIL mobile-app recommendation (2024, updated April 2025; persuasive, not binding in Hungary): show minimal detail in notifications, consider encrypting content against the OS provider, give clear information/consent for health data; enforcement from 2025. — [CNIL PDF](https://www.cnil.fr/sites/cnil/files/2025-05/recommendation-mobiles-app.pdf)
- Academic analysis: the OS push permission prompt does not by itself constitute valid ePrivacy/GDPR consent. — [JIPITEC](https://www.jipitec.eu/jipitec/article/download/423/426)

### Inferences
- Legal reading (not legal advice): health data is GDPR Art. 9 special-category data, so processing it for personalised messages needs an Art. 9(2) basis (normally explicit consent), separate from the iOS permission; lock-screen text should be generic by default ("Your morning brief is ready"), with details as an opt-in.
- Label the companion as AI in onboarding and in settings; keep it obvious that messages are machine-written.
- Building DFA-style toggles now (unprompted messages, streak/reward incentives, companion "personality" prompts) is cheap insurance; the final text will likely change.
- Whether DFA would cover a small app depends on the "intended or reasonably foreseeably encourages compulsive use" test and the final text.

### Gaps
- Primary text of DFA Article 17 could not be fetched (EUR-Lex page returned empty); verify before quoting.
- No NAIH (Hungarian authority) or EDPB guidance specific to health-app push notifications found.
- The AI Act's accessible summary of Art. 5(1)(b) should be checked against the Official Journal text for the exact vulnerability list.
