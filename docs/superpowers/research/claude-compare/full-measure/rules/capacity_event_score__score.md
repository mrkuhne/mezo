# capacity_event_score/score
Score: facts mean 4.83; 5 of 30 below 5 (all facts 4). No invented or contradicting content.

| Error type | Count | Examples (decision-cap-...) |
|---|---|---|
| judge says confidence cannot be checked (not in stored output) | 5 | 44, 45 |
| debatable scoring (restores=false for a therapy session) | 1 | 44 |
| guessed mental load for an untitled event | 1 | 56 |

Judge: WRONG artifact in all 5. The model does return confidence (checked: `"confidence":0.85`), the app's output record
drops it (`"source":"llm"` instead), so the judge scored an incomplete answer (`EventScoringService.java` ~64 onward).

Cause: harness, not model.

## Proposed first change (input fix in the harness)
Show the judge the raw model response (or keep confidence in the stored eval output), then rejudge these 5. No prompt
change is justified by these notes.
