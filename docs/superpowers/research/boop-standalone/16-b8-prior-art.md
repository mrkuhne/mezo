# 16 — B8 prior art (2026-12-01, `mezo-r36n9.18`)

Thin, mostly search-snippet sweep by the researcher agent. Only the WWDC26 page was opened directly (the WHOOP page
returned 403). Not found or not verified: Claude and Gemini memory, Bevel, Apple Health, any Apple guidance on
streaming chat, its performance or its accessibility.

**From sources (search summaries)**
- WHOOP "My Memory": categories (goals, identity, lifestyle, health history), view / edit / delete / turn off;
  temporary facts such as a past illness are not actively used — <https://www.whoop.com/ae/en/thelocker/my-memory-whoop/>
- Oura Advisor: saved memories are reviewable in Settings — <https://ouraring.com/blog/pl/oura-advisor/>
- ChatGPT: explicit saved memories + a synthesized history; deleting a chat does not delete the memory made from it
  — <https://help.openai.com/en/articles/11146739-how-does-reference-saved-memories-work>
- Complaints (anecdotal): stored but not used; deficit-focused; confident wrong inference ("you are sick") —
  <https://www.community.whoop.com/t/daily-outlook-coach-not-learning-from-my-preferences/15543>,
  <https://www.community.whoop.com/t/the-new-whoop-coach-feels-very-different-and-not-in-a-good-way/15960>,
  <https://www.gearpatrol.com/fitness/whoop-ai-reddit-user-feedback-pros-cons/>
- Single-person wearable data: autocorrelation, time trends, missing values —
  <https://arxiv.org/pdf/2208.00739v4>, <https://arxiv.org/pdf/2105.06811>
- Proactive: mistimed messages drive disengagement; no trial found sets an optimal frequency —
  <https://pmc.ncbi.nlm.nih.gov/articles/PMC9494762>, <https://arxiv.org/pdf/2603.06330>

**Agent's synthesis, NOT sourced (proposals only, including every threshold)**
- Embed free text; read numbers through tools plus a small fixed context block.
- Code computes correlations and triggers; the model only words them. Few fixed lags, own baseline, trend and
  autocorrelation handled, false-discovery control, visible n and dates, Right / Wrong feedback.
- Show in the answer which memory was used; link a fact to its source so that forgetting removes both; phrase health
  inferences as questions.
