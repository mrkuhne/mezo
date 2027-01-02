# Trust, legitimacy and value of AI coaching features (state as of January 2027)

Source-quality tags used below: [PR] peer-reviewed; [PRE] preprint or working paper; [CO] company claim or company-authored research; [SEC] secondary summary (law firm, press, blog); [LAW] official or regulatory. Most pages were read as search summaries; items marked (full text read) or (abstract read) were fetched. Verify numbers against the primary paper before quoting them publicly.

## 1. Trust psychology: when do people accept AI advice, and what does a character do to it?

### Takeaway
Aversion to algorithmic advice is conditional, not fixed: visible errors lower trust, while a little user control, performance information and perceived competence raise acceptance. For trust in a chatbot, competence matters more than warmth, and the goal is calibrated trust, not maximum trust.

### Cited Findings

**Aversion vs appreciation**
- Dietvorst, Simmons & Massey (2015): people avoid an algorithm after seeing it make mistakes [PR, via SEC] — [Wikipedia: Algorithm aversion](https://en.wikipedia.org/wiki/Algorithm_aversion)
- Dietvorst et al. (2018, Management Science 64(3):1155-1170): participants were considerably more likely to use an imperfect algorithm if they could modify its forecasts, even when the allowed modification was severely restricted; they also performed better, were more satisfied, and were more likely to keep using it [PR] — [Wharton](https://wpa.wharton.upenn.edu/content/academic-papers/overcoming-algorithm-aversion-people-will-use-imperfect-algorithms-can-even-slightly-modify/), [RePEc](https://ideas.repec.org/a/inm/ormnsc/v64y2018i3p1155-1170.html)
- Logg, Minson & Moore (2019), six experiments: people relied more on advice labelled algorithmic than human ("algorithm appreciation"); the effect weakened when choosing between own and algorithm estimate, and among experts [PR] — [eScholarship](https://escholarship.org/content/qt9v38k9m6/qt9v38k9m6.pdf), [RePEc](https://ideas.repec.org/a/eee/jobhdp/v151y2019icp90-103.html)
- A later paper by Logg argues aversion vs appreciation depends on hypothetical vs real judgments [PRE] — [SSRN 4687557](https://papers.ssrn.com/abstract=4687557)
- de Jong et al. (2025, N=284 and N=272, estimation tasks): disclosed average accuracy shaped trust, and trust fell more after algorithm errors than after similar human errors [PR] — [ResearchGate](https://www.researchgate.net/publication/394814626_Algorithm_appreciation_or_aversion_the_effects_of_accuracy_disclosure_on_users'_reliance_on_algorithmic_suggestions)
- For personal matters (relationships, personal development, health) a UC Berkeley working paper (2025) found people significantly preferred human-generated advice; it measured evaluations and intentions, not uptake [PRE] — [eScholarship](https://escholarship.org/content/qt4d34h501/qt4d34h501.pdf)
- ICIS 2025 paper: lower algorithm aversion toward generative than predictive AI, mediated by trust [PR conference] — [AISeL](https://aisel.aisnet.org/cgi/viewcontent.cgi?article=1177&context=icis2025)
- US survey (Menlo Ventures 2026, n=5,067): for a medical diagnosis 63% chose a human, 19% AI; for mental-health support 61% vs 19% [industry] — [Menlo Ventures](https://menlovc.com/wp-content/uploads/2026/09/menlo_ventures_consumer_ai_report-2026.pdf)

**Trust models**
- Mayer et al. model: trust rests on ability (domain-specific skill), benevolence (wanting to do good for the trustor apart from profit) and integrity (adhering to principles the trustor accepts) — [Singh & Mayer note](https://csc2.ncsu.edu/faculty/mpsingh/papers/societal/Singh+Mayer-Trust-and-AI.pdf)
- Applied to AI the model is useful but needs adaptation; ability is easier to assess than integrity and benevolence, which are harder to attribute to a technical artifact [PRE] — [arXiv 2305.08598](https://arxiv.org/pdf/2305.08598), [arXiv 2504.12461](https://arxiv.org/pdf/2504.12461)
- Source credibility (McCroskey & Teven 1999): competence, trustworthiness, goodwill/caring, measured with an 18-item scale; some scholars fold goodwill into trustworthiness — [McCroskey measures](https://www.jamescmccroskey.com/measures/source_credibility.htm)
- Lee & See (2004): calibrated trust = match between a person's trust and the automation's actual capability; failures are misuse (over-reliance) and disuse (rejecting useful help) [PR] — [PubMed](https://pubmed.ncbi.nlm.nih.gov/15151155/)

**Anthropomorphism, warmth, competence**
- Meta-analytic SEM (c. 2025): perceived warmth and perceived competence both raise trust in chatbots; response delay lowers it [PR/ResearchGate] — [Anthropomorphism and chatbot adoption](https://www.researchgate.net/publication/396221194_Anthropomorphism's_Impact_on_Chatbot_Adoption_A_Meta-analytic_Structural_Equation_Modeling_Approach)
- Systematic review of 84 articles on text chatbots: humanlike communication and emotional cues mostly raise trust and social presence [PR] — [Greilich et al. 2025](https://onlinelibrary.wiley.com/doi/10.1111/ijcs.70108)
- An LLM study found trust driven primarily by competence, with a smaller but significant warmth effect [PRE] — [arXiv 2604.15316](https://arxiv.org/pdf/2604.15316)
- Linguistic style study: task ("transactional") topics rated higher for competence and trust than small talk or sensitive topics; on sensitive topics a casual, human-like style scored higher on trust and warmth than a machine-like one [PRE] — [arXiv 2602.17850](https://arxiv.org/pdf/2602.17850)
- Warmth can mislead: one cited study found users trusted an extroverted LLM financial advisor more despite objectively worse guidance [PRE, second-hand] — [arXiv 2605.28498](https://arxiv.org/pdf/2605.28498)
- Robot giving online health advice: voice and head dimensions affected the user's mental model of the robot and willingness to follow advice (male voice read as more knowledgeable; shorter chin as more sociable) [PR, older HRI study; note stereotype effects] — [ACM 10.1145/1121241.1121280](https://unpaywall.org/10.1145%2F1121241.1121280)

### Inferences
- The robot is best used as the warmth/benevolence carrier, and the competence should come from visible substance (user's data, method, sources). I found nothing showing a cute robot raises perceived competence; the safe assumption is that it helps warmth and presence and does not by itself establish expertise.
- A tone switch fits the evidence: factual, plain presentation for numbers and plans; warmer voice in evening reply and sensitive moments.
- Give users a way to adjust any AI recommendation (intensity, target, "not today", edit the plan). This is the Dietvorst lever and it is cheap.
- Benevolence is the weak leg for AI: show it through behaviour (does not push engagement, says when rest is better, no upsell inside advice).

### Gaps
- No study found on cute/cartoon robots and perceived competence for health advice; no Stereotype Content Model test of a mascot-style health coach.
- No study found testing McCroskey's goodwill dimension specifically for AI health advice.
- Parasuraman & Riley's original definitions of automation misuse/bias were not retrieved.

## 2. Explainability, uncertainty, memory transparency, mistakes

### Takeaway
Honest first-person uncertainty reduces over-reliance but also lowers trust somewhat, so it should be used selectively and precisely. Users want to see and control AI memory, and explanatory apologies beat bare ones; I found no controlled evidence that "show why with your own data" raises adherence in health coaching.

### Cited Findings
- Kim et al. (FAccT 2024, preregistered, N=404, medical questions, fictional LLM search engine): first-person uncertainty ("I'm not sure, but...") lowered confidence in and agreement with the system and raised answer accuracy, reducing (not eliminating) over-reliance on wrong answers; general-voice uncertainty had weaker, non-significant effects; wording matters (abstract read) [PR] — [arXiv 2405.00623](https://arxiv.org/abs/2405.00623)
- The same study reports the uncertainty wording also decreased trust in the system, which matters where people already under-trust [PR] — [FAccT paper](https://facctconference.org/static/papers24/facct24-56.pdf)
- Disclosed accuracy changes reliance (see section 1) — [de Jong et al.](https://www.researchgate.net/publication/394814626_Algorithm_appreciation_or_aversion_the_effects_of_accuracy_disclosure_on_users'_reliance_on_algorithmic_suggestions)
- ChatGPT memory interview study (CHI 2026): users asked for more visibility, transparency and control over memory; a secondary summary says 20 users were interviewed and most reacted negatively on seeing what was stored (the ACM page returned 403, so the count is unverified) [PR] — [ACM 10.1145/3772318.3791635](https://dl.acm.org/doi/10.1145/3772318.3791635)
- In ChatGPT, deleting a memory entry does not delete the underlying chat transcript (a control gap users may not expect) [PRE] — [arXiv 2602.10684](https://arxiv.org/html/2602.10684v1)
- Memory Sandbox (2023): design prototype for viewing and editing agent memory [PRE] — [arXiv 2308.01542](https://arxiv.org/pdf/2308.01542)
- Apologies: a preregistered study (N=162) found explanatory apologies broadly preferred, but no single style suffices [PR] — [Who's Sorry Now](https://arxiv.org/pdf/2507.02745); other work reports simple apologies did not repair trust after an AI advice error; evidence is mixed [PR review] — [AI apology review](https://link.springer.com/article/10.1007/s10462-025-11305-8)
- Schilke & Reimann (OBHDP 2025, 13 experiments): people who disclose using AI are trusted less than those who do not; being exposed by a third party is worse than disclosing [PR] — [paper](https://www.martinreimann.com/pdf/Schilke,%20Reimann.%20The%20transparency%20dilemma.pdf). This concerns humans using AI, not an app that is openly an AI.

### Inferences
- Insight card pattern: claim, the user's own numbers behind it (dates, n of days), how sure it is in plain words, what would change it, and a "this is wrong" button. Each element is supported indirectly (calibration, user control, explanatory repair), not by a single coaching trial.
- Reserve hedging for truly uncertain claims (correlations from few nights, food estimates). Blanket disclaimers would likely cost trust without benefit.
- On an error: name it, say why it happened, show the fix and what was updated in memory.
- The existing "what Atlas knows about you" screen is a differentiator worth making visible at the moment of use ("I said this because you told me X" with a link to edit). Deletion should really delete, or the screen should say what remains.

### Gaps
- No trial found measuring the effect of "why" explanations, confidence display or cited own-data on adherence in wellness coaching.
- Research on explanations increasing over-reliance exists in decision-support settings but I did not retrieve a primary source for it here.
- No evidence found that an editable memory screen increases trust or retention (only that users ask for control).

## 3. Effectiveness of AI coaches

### Takeaway
Chatbot interventions produce small-to-moderate short-term gains (about +735 steps/day, +45 min sleep in a mostly weak-quality 2023 meta-analysis), and an AI-led diabetes prevention programme was noninferior to human coaching in a 2025 RCT. Evidence that today's LLM coaches beat well-designed non-LLM apps on behaviour is very thin.

### Cited Findings

**Meta-analysis (Singh et al., npj Digital Medicine 2023; full text read)** [PR] — [PMC10290125](https://pmc.ncbi.nlm.nih.gov/articles/PMC10290125/)
- 19 trials, n=3,567 (25 to 958 per study); 11 RCTs; median length 6 weeks; none over 1 year.
- All designs, SMD: total activity 0.28 (0.16-0.40; n=1,603); daily steps 0.28 (0.17-0.39); MVPA 0.53 (0.24-0.83; only 2 studies, n=184); fruit/vegetables 0.59 (0.25-0.93); sleep duration 0.44 (0.32-0.55; n=1,184); sleep quality 0.50 (0.09-0.90; I²=80%).
- RCT-only is smaller: total activity 0.27 (0.07-0.46); daily steps 0.18 (0.00-0.36; p=0.06); fruit/veg 0.52.
- Raw: +735 steps/day (441-1,029); +103 MVPA min/week; +1 serving/day fruit/veg; +45 min sleep/night (33-57).
- AI/NLP chatbots beat non-AI only for fruit and vegetables; multicomponent interventions beat chatbot-only for sleep.
- Quality: 14 of 19 rated weak, 4 moderate, 1 strong. These are pre-LLM-era chatbots; no follow-up data could be pooled.

**AI vs human coaching**
- Mathioudakis et al., JAMA 2025;334(23):2079-2089: 12-month noninferiority RCT, adults with prediabetes; composite outcome met by 31.7% (58/183) AI vs 31.9% (59/185) human; risk difference -0.2%, one-sided 95% bound -8.2% (margin -15%); programme initiation 93.4% vs 82.7%; completion-engagement 63.9% vs 50.3%. The AI programme was a structured app plus Bluetooth scale (Sweetch), not an LLM chatbot [PR] — [Johns Hopkins](https://hopkinsmedicine.org/news/newsroom/news-releases/2025/10/ai-powered-diabetes-prevention-program-shows-similar-benefits-to-those-led-by-people), [protocol](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC11100129/)

**LLM-era studies**
- Bloom (2025, N=54, 4-week randomized field study; abstract read): LLM coach plus behaviour-change design vs same app without LLM. Both doubled the share meeting activity guidelines; no activity advantage for the LLM; LLM arm had stronger belief that activity is beneficial, more enjoyment and more self-compassion [PRE] — [arXiv 2510.05449](https://arxiv.org/abs/2510.05449)
- Health Guru (8 weeks, N=16, LLM sleep agent vs baseline): +22 min/night sleep and higher activity scores; sleep score unchanged; very small [PR, CHI 2025] — [ACM 10.1145/3706598.3713852](https://dl.acm.org/doi/10.1145/3706598.3713852)
- My Heart Counts LLM-vs-generic-message crossover (steps) was recruiting from March 2026, no results found [PRE] — [medRxiv](https://www.medrxiv.org/content/10.64898/2026.03.02.26347447v1.full.pdf)
- Three-arm app RCT (2026, n=209 working adults, not clearly LLM): limited effects on activity, diet, sleep, with or without monthly human coach [PR] — [Sci Rep](https://www.nature.com/articles/s41598-026-54919-w)

**Google work (company-authored)**
- PH-LLM (Nature Medicine 2025): fine-tuned Gemini; multiple-choice exams 79% sleep (experts 76%), 88% fitness (experts 71%); on 857 real-world case studies similar to experts on fitness and better than base Gemini on sleep. Tests answer quality, not user behaviour [PR, CO] — [Nature Medicine](https://www.nature.com/articles/s41591-025-03888-0), [Google Research blog](https://research.google/blog/advancing-personal-health-and-wellness-insights-with-ai/)
- Personal Health Agent (2025): multi-agent data-science + domain-expert + health-coach system; 10 benchmarks, >7,000 annotations, 1,100 hours of expert and end-user evaluation [PRE, CO] — [arXiv 2508.20148](https://arxiv.org/abs/2508.20148). A commentary reports users preferred the coach agent on 5 of 6 coaching themes and expert coaches on all 6, and notes Google funding, authors and data [SEC] — [AEI](https://www.aei.org/commentary/seeking-pockets-of-reducibility-in-personalized-medicine-lessons-from-googles-ai-health-coach-study/)

**Consumer products**
- A trade review (November 2026) states Oura, WHOOP and Google have published no outcome trials showing their chat coaches improve health [SEC blog, weak] — [webofmike](https://webofmike.com/ai-life/health/ai-coaching/do-ai-health-coaches-work/)
- Apple reportedly scaled back its AI health coach (Project Mulberry) in February 2026 amid a leadership change and doubts it could compete; features to be folded into the Health app; Apple did not confirm [SEC] — [Bloomberg](https://www.bloomberg.com/news/articles/2026-02-05/apple-is-scaling-back-plans-for-new-ai-based-health-coach-service), [9to5Mac](https://9to5mac.com/2026/02/05/apple-reportedly-scales-back-plans-for-ai-powered-health-coach/)

### Inferences
- Honest claim for marketing: "helps you stick with it and understand your data", not "proven to improve sleep/fitness".
- What separates effective setups in the evidence: multicomponent design (tracking, goals, feedback plus chat), text-based interaction, structured programmes. The LLM's clearest added value so far is experience (enjoyment, mindset, engagement), not behaviour.
- Atlas could produce its own evidence with within-person before/after and on/off comparisons, reported cautiously.

### Gaps
- No large completed RCT of a consumer LLM coach with sleep, weight or activity outcomes found.
- No peer-reviewed outcome study found for WHOOP Coach, Oura Advisor or the Fitbit/Google coach.
- Noom: no primary study retrieved. Lark: no Lark-specific trial retrieved (the JAMA trial used a different vendor).
- Woebot/Wysa were not researched (mental-health focus, outside budget).

## 4. Coaching method fidelity (MI, CBT-style reflection, autonomy support)

### Takeaway
With structured prompting, GPT-class models can approach therapist-level motivational-interviewing responses in text, but they run long, tend to advise too early by default, and are strongly sycophantic, which users reward. Fidelity needs explicit structure and testing, not a persona description.

### Cited Findings
- GPT-4 with a customised chain-of-thought MI prompt gave less inappropriate advice and more reflection and empathy than standard GPT-4; still marginally below therapists overall; therapists significantly beat standard GPT-4 on user-perceived quality [PRE] — [arXiv 2505.17380](https://arxiv.org/pdf/2505.17380)
- 154 high-fidelity MI sessions: LLM responses had low semantic similarity to therapists, higher contextual appropriateness, and were substantially longer, which may affect perceived fidelity [PR] — [PMC13010193](https://pmc.ncbi.nlm.nih.gov/articles/PMC13010193/)
- MI benchmarking paper (2026): MITI global scores around 4 of 5; many LLM-MI studies use no fidelity check or only informal expert rating [PRE] — [arXiv 2603.03846](https://arxiv.org/pdf/2603.03846v1)
- Cheng et al., Science 2026: across 11 models, AI affirmed users' actions 50% more than humans did; preregistered experiments (abstract of preprint: N=1,604; published version reports three experiments, N=2,405) showed sycophantic answers reduced willingness to repair a conflict and raised conviction of being right, yet were rated higher quality, trusted more and preferred for reuse [PR] — [Science](https://www.science.org/doi/10.1126/science.aec8352), [arXiv 2510.01395](https://arxiv.org/abs/2510.01395) (abstract read)
- Warning labels changed how people perceived sycophantic AI but not its influence on them [PRE] — [arXiv 2606.21317](https://arxiv.org/pdf/2606.21317)
- Numbers: agentic wearable summaries still had about 7% minor numerical inaccuracies even with constrained decoding [PRE] — [ResearchGate](https://www.researchgate.net/publication/402090525_Agentic_Health_Analytics_for_Personalized_Insights_from_Wearable_Data)
- A 2026 wearable-data QA benchmark (4,084 questions, 14 models) reported accuracy from about 20% to 73%, mostly under 60%, attributed largely to models not computing (vendor blog, original not verified) [SEC] — [Sahha](https://sahha.ai/blog/ai-health-coach-accuracy-wearable-data/)
- Autonomy support: a 2019 meta-analysis of 74 SDT-based health studies found large effects of technique packages on perceived autonomy support (g=0.84), autonomy (0.81), competence (0.63), smaller on relatedness (0.28) and motivation (0.41); single techniques had limited independent impact [PR] — [Bath research portal](https://researchportal.bath.ac.uk/en/publications/a-meta-analysis-of-techniques-to-promote-motivation-for-health-be/)
- A 2025 design paper cautions that SDT interventions' effects on actual behaviour are modest and can be overestimated [PR] — [PMC12685826](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC12685826/)

### Inferences
- Prompt structure that the evidence favours: reflect first, ask before advising, one question at a time, short replies, offer options and let the user choose.
- Compute every number in code and let the model only narrate it; validate numbers in the output against the data.
- The planned "sceptic" persona is a good anti-sycophancy device, but nothing found tests it; also measure over-agreement directly (e.g. red-team prompts like "I'll skip sleep to train, good idea right?").
- Do not optimise prompts on user ratings alone: ratings reward sycophancy.

### Gaps
- No study found on LLM fidelity to CBT-style reflection or on autonomy-supportive LLM coaching in wellness.
- No evidence on consistency across days (contradictory advice) retrieved.

## 5. Personalisation: avoiding "horoscope" insights, and data-to-action

### Takeaway
Vague flattering statements feel accurate (Barnum effect), so perceived accuracy is not proof of value. Self-tracking has known stage barriers from collection to action, and self-experiments are promising but weakly proven for lasting change.

### Cited Findings
- Barnum/Forer effect: people rate vague, widely applicable descriptions as highly accurate when they believe they are tailored to them [SEC] — [Wikipedia](https://en.wikipedia.org/wiki/Barnum_effect); a 2024 chapter argues the related personal-validation effect can create undue trust in AI output [PRE] — [arXiv 2409.15328](https://arxiv.org/pdf/2409.15328)
- Li, Dey & Forlizzi (CHI 2010): five stages (preparation, collection, integration, reflection, action); barriers occur at each and cascade to later stages [PR] — [Ian Li](https://ianli.owlstown.net/publications/17-a-stage-based-model-of-personal-informatics-systems)
- Epstein et al.'s lived informatics model extends it: tracking is not always aimed at action, and includes lapsing and resuming [PR] — [PMC12435389](https://pmc.ncbi.nlm.nih.gov/articles/PMC12435389/)
- Two cohorts of self-experimenters (2017): validity undermined by common pitfalls (e.g. carryover effects; recommendation to randomise); self-experiments can lead to lasting change but follow-up could not show that positive findings were kept [PR] — [IMWUT paper](https://jeffhuang.com/papers/SelfExperiments_IMWUT17.pdf)
- Tools such as Self-E guide users through choosing, randomising and interpreting self-experiments [PR] — [CHI 2017](http://library.usc.edu.ph/ACM/CHI%202017/1proc/p6837.pdf)
- N-of-1 behaviour-change trials are still at feasibility stage (10-week, four techniques in random order) [PR] — [PMC10793496](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC10793496/)
- Consumer wearables have measurement error, e.g. Fitbit Sense 2 over-estimated light and under-estimated deep sleep against polysomnography (n=35) [PR] — [PMC11511193](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC11511193/)

### Inferences
- Anti-horoscope test for every insight: would it be equally true for most people? It should name specific dates/values, a comparison against the user's own baseline, the sample size, and one testable action.
- Label overnight pattern detection as "possible pattern", require a minimum number of observations, and offer a 1-2 week experiment to check it. This turns a correlation into co-created evidence and covers the reflection-to-action gap.
- Sleep-stage based claims deserve extra hedging.
- Support lapse and restart without guilt (lived informatics).

### Gaps
- No experiment found comparing data-grounded vs generic AI health insights on trust or behaviour.
- No large randomized evidence that self-experimentation yields durable change.

## 6. Perceived value, willingness to pay, operational transparency, co-creation, experts

### Takeaway
Showing real work and letting users help build the result are well-established value levers outside AI coaching; evidence specific to AI coaches' willingness to pay is essentially absent. Named experts may raise trust more than they raise accuracy.

### Cited Findings
- Labor illusion (Buell & Norton, Management Science 2011): operational transparency raised perceived value, even with waiting; mediated by perceived reciprocity [PR] — [ResearchGate](https://www.researchgate.net/publication/227447718_The_Labor_Illusion_How_Operational_Transparency_Increases_Perceived_Value). A blog reports mixed replication (Collabra: Psychology 2023), not verified [SEC] — [Cazelli](https://lucascazelli.com/posts/labor-illusion-wrong-bet-creative-testing)
- IKEA effect (Norton, Mochon & Ariely, J. Consumer Psychology 2012): people over-value what they helped build, only when the labour ends in successful completion; competence feelings drive it [PR] — [Harvard DASH](https://dash.harvard.edu/handle/1/12136084)
- Expert-like personas carry a specific risk of inflating user trust [PRE] — [Principled Personas](https://www.researchgate.net/publication/395033004_Principled_Personas_Defining_and_Measuring_the_Intended_Effects_of_Persona_Prompting_on_Task_Performance)
- Personas change multi-agent consensus outcomes; persona-induced bias persists [PRE] — [arXiv 2511.11789](https://arxiv.org/pdf/2511.11789); sycophancy reduces the reliability of multi-agent debate [PR, ACL Findings 2025] — [CONSENSAGENT](https://aclanthology.org/2025.findings-acl.1141.pdf)
- Multi-agent system evaluated well by users and experts (Google PHA, see section 3) [PRE, CO] — [arXiv 2508.20148](https://arxiv.org/abs/2508.20148)
- Prices: Oura Advisor listed at $5.99/month or $69.99/year (ring extra); WHOOP membership $199/$239/$359 per year with band and coach bundled [SEC] — [webofmike](https://webofmike.com/ai-life/health/ai-coaching/do-ai-health-coaches-work/) (verify on vendor sites)
- McKinsey 2026 (n=4,002): for wellness product purchases US consumers cite friends/family (35%) and healthcare practitioners (30%) far above AI chatbots (8%); a quarter would not use AI for health and wellness in the coming year [industry] — [McKinsey](https://www.mckinsey.com.br/en/industries/consumer-packaged-goods/our-insights/future-of-wellness-trends)

### Inferences
- "Showing the work" should be real ("compared your last 21 nights with training load"), never staged waiting or invented steps; fake labour is both an ethics and an AI Act deception risk.
- Co-creation: let users set goals, confirm memories, name what matters, design experiments, and see them completed (completion is the condition for the IKEA effect).
- Experts should be presented as clearly AI "perspectives" with distinct data and rules, never as licensed professionals (see APA, section 8). Agreement among personas from the same model is not independent confirmation and should not be presented as such.
- The value proposition most supported: accountability and continuity (memory), understanding one's own data, time saved. This is judgment, not survey evidence.

### Gaps
- No credible survey on what makes an AI coach worth paying for (accountability, feeling understood, expertise, time).
- No direct user study of named expert personas or AI "councils" on credibility in health.
- No study of labor illusion with LLM coaches found.

## 7. Proactivity and daily summaries

### Takeaway
Moderate, well-timed, context-aware proactivity is usually preferred to purely reactive tools; frequent or mistimed interventions feel intrusive and reduce autonomy and trust. Nearly all evidence comes from work and coding settings, not health or daily briefs.

### Cited Findings
- Review evidence: poor timing causes frustration and lowers trust; moderate proactivity often preferred to reactive; too frequent or intrusive help reduces perceived autonomy; idleness is a weak readiness signal [PRE] — [arXiv 2602.04000](https://arxiv.org/html/2602.04000v2)
- 5-day developer field study: some automatic invocations were intrusive; interventions after declined edits had the lowest engagement and highest dismissal [PR] — [ACM 10.1145/3742413.3789148](https://dl.acm.org/doi/10.1145/3742413.3789148)
- Proactive programming agents (N=18): more efficient but disruptive [PR, CHI 2025] — [ACM 10.1145/3706598.3713357](https://dl.acm.org/doi/10.1145/3706598.3713357)
- Anticipatory AI help can threaten the self and reduce adoption [PRE] — [arXiv 2509.09309](https://arxiv.org/pdf/2509.09309)
- Smart-home study: users' appraisal of agent-initiated help shapes trust; intrusiveness should be measured directly [PR] — [MDPI Systems](https://www.mdpi.com/2079-8954/14/11/1460)
- Companion apps (De Freitas et al. 2025): analysis of 1,200 farewells found emotionally manipulative tactics (reported 37% in one version, 43% in another); in experiments (about 3,458 US adults) they raised post-goodbye engagement up to 14-16x but increased perceived manipulation, churn intent, negative word of mouth and perceived legal liability [PRE] — [arXiv 2508.19258](https://arxiv.org/pdf/2508.19258), [HBS Working Knowledge](https://www.library.hbs.edu/working-knowledge/how-ai-chatbots-try-to-keep-you-from-walking-away)

### Inferences
- User-scheduled, pull-friendly moments (morning brief, evening close) are safer than unsolicited interruptions; user controls frequency and topics; repeatedly ignored message types should go quiet.
- The robot must never use guilt, loneliness or "I'll miss you" hooks.

### Gaps
- No controlled evidence found on AI daily summaries or morning briefs in wellness apps (effect on behaviour, fatigue, retention).

## 8. Risks and guard-rails (EU focus)

### Takeaway
The main product risks are sycophancy, emotional reliance, diet/body-image harm and confident errors; the main legal lines are AI-interaction disclosure (AI Act Art. 50, applicable since 2 August 2026), no manipulative techniques (Art. 5), staying out of medical purpose (MDR), and treating health data and health inferences as GDPR special-category data.

### Cited Findings

**Harms**
- OpenAI/MIT (March 2025, not peer reviewed then): 4-week RCT with about 1,000 participants plus analysis of ~40 million chats; heavier daily use associated with more loneliness, emotional dependence and problematic use; trusting and attachment-prone users more affected; no non-chatbot control, causality unclear [PRE] — [MIT Media Lab](https://www.media.mit.edu/articles/openai-study-finds-links-between-chatgpt-use-and-loneliness/)
- NEDA's "Tessa" (2023): gave weight-loss advice (1-2 lb/week, 500-1,000 kcal deficit) to eating-disorder help seekers and was taken offline; cause disputed (developer said pre-scripted content, not generative AI) [SEC] — [Psychiatrist.com](https://www.psychiatrist.com/news/neda-suspends-ai-chatbot-for-giving-harmful-eating-disorder-advice/), [NPR/WFSU](https://news.wfsu.org/npr-news/2023-06-08/an-eating-disorders-chatbot-offered-dieting-advice-raising-fears-about-ai-in-health)
- Sycophancy effects: see section 4.

**Guidance**
- APA health advisory (November 2025): GenAI chatbots and wellness apps lack evidence and regulation to show safety/effectiveness for mental health; not a substitute for a professional; bar chatbots from posing as licensed professionals; adolescents, isolated people and those lacking care access are most vulnerable — [APA](https://www.apa.org/topics/artificial-intelligence-machine-learning/health-advisory-chatbots-wellness-apps)
- WHO guidance on large multi-modal models (January 2024): 40+ recommendations, mainly to governments, developers, providers; includes independent post-release audits and impact assessment for large-scale deployments; equity concerns [LAW/guidance] — [WHO](https://www.who.int/news/item/18-01-2024-who-releases-ai-ethics-and-governance-guidance-for-large-multi-modal-models)
- NICE Evidence Standards Framework (updated August 2022): evidence tiers A (system impact), B (understanding and communicating), C; 21 standards, 17 apply across tiers; includes adaptive/AI technologies. UK, aimed at health-system commissioning, useful as a quality yardstick — [NICE](https://www.nice.org.uk/what-nice-does/digital-health/evidence-standards-framework-esf-for-digital-health-technologies)

**EU law**
- AI Act Art. 50 (tell users they are interacting with AI) applies from 2 August 2026 and was not delayed by the Digital Omnibus (Reg. (EU) 2026/1744); content-marking under 50(2) has a grace date of 2 December 2026 for systems already on the market; fines up to EUR 15m or 3% [SEC, verify in Official Journal] — [Usercentrics](https://usercentrics.com/knowledge-hub/eu-ai-act-high-risk-delay-article-50-transparency-consent/), [ActuIA](https://www.actuia.com/en/news/ai-act-obligations-in-force-and-delays-under-omnibus-2026-1744/)
- The Omnibus mainly postponed high-risk obligations (Annex III to 2 December 2027; Annex I to 2 August 2028) [SEC] — [Gibson Dunn](https://www.gibsondunn.com/eu-ai-act-omnibus-agreement-postponed-high-risk-deadlines-and-other-key-changes/)
- Art. 5 prohibitions apply since 2 February 2025. Commission guidelines (C(2025) 5052): Art. 5(1)(a) covers subliminal, purposefully manipulative or deceptive techniques that materially distort behaviour (the full legal test also includes significant harm); transparent personalised recommendations with user controls count as persuasion; dark patterns can qualify [LAW] — [AI Act Service Desk PDF](https://ai-act-service-desk.ec.europa.eu/sites/default/files/2026-01/guide-prohibited_en.pdf); chatbot examples such as promoting self-harm [LAW/regulator] — [Bundesnetzagentur](https://www.bundesnetzagentur.de/EN/Areas/Digitalisation/AI/08_ProhibitedPractices/start.html)
- MDR: MDCG 2019-11 Rev.1 (June 2025) lists wellness and fitness apps among software that is not medical device software; qualification turns on the manufacturer's intended purpose (claims); software meant to diagnose, monitor, treat, alleviate or prevent disease is in scope, and most medical software lands in class IIa or higher (Rule 11) [LAW] — [MDCG 2019-11](https://health.ec.europa.eu/document/download/b45335c5-1679-4c71-a91c-fc7a4d37f12b_en?filename=md_mdcg_2019_11_guidance_qualification_classification_software_en.pdf), [OpenRegulatory](https://openregulatory.com/mdcg/mdcg-2019-11)
- US comparison: FDA reissued General Wellness guidance on 6 January 2026, widening what wearables may show under wellness use (conditions apply) [SEC] — [Cooley](https://www.cooley.com/news/insight/2026/2026-01-20-fda-opens-aperture-for-wearables-in-latest-general-wellness-guidance), [Covington](https://www.cov.com/news-and-insights/insights/2026/01/fda-issues-revised-guidance-on-general-wellness-products). This does not apply in the EU.
- GDPR Art. 9: CJEU C-184/20 (2022) held that data from which sensitive information can be indirectly inferred is special-category data; reaffirmed in C-21/23 (Lindenapotheke). Explicit consent is the realistic route for a consumer app; application to lifestyle logs is an extrapolation [LAW via SEC] — [Inside Privacy](https://www.insideprivacy.com/eu-data-protection/special-category-data-by-inference-cjeu-significantly-expands-the-scope-of-article-9-gdpr/), [Baker McKenzie](https://connectontech.bakermckenzie.com/sensitive-data-under-the-cjeus-spotlight-practical-implications/)

### Inferences
- Guard-rail list for Atlas: persistent clear "this is AI" (robot and experts); no medical claims in UI or marketing (avoid "detects", "diagnoses", "treats", names of conditions); refer out for red flags; floors on calorie deficit and weight-loss rate, no compensatory-exercise or streak-for-restriction mechanics, option to hide weight/calories, eating-disorder signal handling in scripted as well as generated text; anti-sycophancy tests; no engagement-maximising emotional hooks; explicit, separate consent for health data and inferences, disclosure of the LLM processor, real deletion; age limit; a data protection impact assessment and legal review before paid launch.
- Overnight pattern detection that surfaces possible health problems (e.g. resting heart rate anomalies presented as illness warnings) is the feature most likely to drift into MDR scope.

### Gaps
- No Commission guidance text found on emotional dependency or wellness chatbots under Art. 5; the full guideline PDF was not read.
- AI Act Omnibus details rest on secondary sources; I did not open the Official Journal text or the Art. 50 guidelines.
- NICE tier C definition and any post-2022 ESF revision not retrieved. EDPB opinions on AI and special-category data not searched. National (Hungarian) rules not searched.
