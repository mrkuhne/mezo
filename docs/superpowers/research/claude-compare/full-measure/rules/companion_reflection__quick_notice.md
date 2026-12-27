# companion_reflection/quick_notice
Score (m1): facts 2.93 / rules 2.97 / useful 2.83 / hu 3.37; 30 answers, 29 with facts<5 (11 at 2 or lower).

| Error type (a case can have several) | Cases | itemIds |
|---|---|---|
| Cause or link claimed without data | 13 | decision-notice-21, decision-notice-51 |
| Machine phrasing: "a memóriádban/memóriád szerint" | 14 (script) | decision-notice-18, decision-notice-48 |
| Three sentences instead of one or two | 7 (script) | decision-notice-08, decision-notice-50 |
| Invented count or history | 3 | decision-notice-36, decision-notice-39 |
| Contradicts stored facts | 2 | decision-notice-60, decision-notice-25 |

Judge check (21, 60, 51 opened): the judge is right on all three. But 60 and 48 get contradicting input: "Reggeli műszakban dolgozik, ötkor kel" next to "Két hete délutáni műszakra váltott", both dated 2026-12-02. 51 is pushed by an open hypothesis supplied in the input. Partly input.

Cause: model for the links; input for the phrasing and contradictions.
- The memory block header "[Hosszú távú memória]" (`B/companion/memory/service/MemoryContextRenderer.java:23`) is quoted back to the user.
- `B/companion/reflection/service/QuickNoticeService.java:90-99` asks to notice a thread and offer a testable guess, and says nothing against asserting a link in "text".

Proposed first change (instruction, appended to NOTICE_PROMPT):
> A "text" azt mondja ki, amit látsz, a "question" pedig azt, amit még nem tudsz. Két dolgot csak akkor köss össze kijelentésben, ha a mai szöveg maga köti össze; minden más kapcsolat a kérdésbe való. Például a "Ma megint Pali hívott este" bejegyzésre: "Ma este megint Pali hívott." és "Ilyenkor nehezebben teszed le a napot?" A háttérből úgy beszélj, ahogy egy ismerős emlékszik ("tudom, hogy reggel szeretsz úszni"), memóriát, feljegyzést ne emlegess. A "text" legfeljebb két mondat.
(B = backend/src/main/java/io/mrkuhne/mezo/feature)
