# train_meso_plan/generate
Score: facts mean 2.30, rules 3.00; 8 of 10 below 5 (facts 1: 6, 3: 1, 4: 1).

| Error type | Count | Examples (other-mesoplan-...) |
|---|---|---|
| APP drops the second exercise of a group; rationale then names exercises or pulls that are not in the plan | 6 | 05, 15, 16, 18, 20 |
| APP drops the pulldown, plan has no vertical pulling (blamed on the model) | several | 09, 13, 20 |
| MODEL: broken key " days" in the JSON, silent fallback ignoring the sore shoulder | 1 | 07 |
| MODEL: rationale longer than 2 sentences | about 6 | 02, 09, 13, 15, 16 |

Judge check: WRONG on 05, 15, 16, 18, 20: every exercise the rationale names IS in the raw answer. Raw vs stored: 16 lists 37 exercises, 27 are kept; 18 lists 30, 18 are kept. 07 is the model's fault (the answer has "rationale":"...", " days": ...), but the text the judge read is the app's fallback.

Cause: APP and prompt. The prompt allows "1–2 gyakorlatot" per group (`backend/src/main/java/io/mrkuhne/mezo/feature/companion/llm/MesoPlanLlmAdapter.java:38`), the merger keeps 2 only from 6 sets (`backend/src/main/java/io/mrkuhne/mezo/feature/train/service/MesoPlanMerger.java:64`) and treats both back zones as one group, so the model's pulldown after its row is thrown away while its rationale is shown unchanged. Product bug worth a ticket. The fallback (`backend/src/main/java/io/mrkuhne/mezo/feature/train/service/MesoPlanGeneratorService.java:69-90`) put Overhead Press and Weighted Dip into a plan for a sensitive shoulder: second product bug.

Rubric fix: dropped exercises are the app's doing.

## Proposed first change (instruction, Hungarian like the prompt)
"Az alkalmazás naponta izomcsoportonként 1 gyakorlatot tart meg, és csak 6 vagy több szettnél 2-t; a többit eldobja. A back-mid és back-wide egy csoport (ahogy a mell és a váll zónái is), ezért 6 szett alatt egyet válassz, és a két napon váltsd az evezést a lehúzással. A rationale legfeljebb két mondat, és csak olyan gyakorlatot vagy mozgásfajtát említ, ami a days listában ténylegesen benne van. A JSON kulcsai pontosan "rationale" és "days"."
