# companion_fact_merge/judge
Score (m1): facts 4.87 / rules 4.73 / useful 4.67 / hu 5.00; 30 answers, 3 with facts<5.

| Error type | Cases | itemIds |
|---|---|---|
| Verdict "same" where one sentence holds a detail the other lacks (should be "combine") | 3 | memory-merge-04, memory-merge-40 |

No invented facts, no false merges seen. The automatic check (merge yes/no) passes these.

Judge check (merge-04 opened): the judge is right: "este nyolc után" is lost if "késő este" survives.

Cause: model, following the prompt: `B/companion/service/merge/FactMergeJudge.java:41-44` defines "same" as saying THE SAME and "combine" as overlapping enough to read better together; a more precise restatement fits "same".

Proposed first change (instruction, appended to PROMPT):
> "same" csak akkor legyen, ha bármelyik mondatot törölve semmi nem vész el, mert "same" után az egyik eltűnik. Ha az egyikben pontosabb időpont, mennyiség, név vagy tünet van, az "combine", és a sentence ezt a részletet tartsa meg. Például: "Reggel kávézik." és "Hét körül iszik egy kávét." -> combine: "Reggel hét körül kávézik."
(B = backend/src/main/java/io/mrkuhne/mezo/feature)
