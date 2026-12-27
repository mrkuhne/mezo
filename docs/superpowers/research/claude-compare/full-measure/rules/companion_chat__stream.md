# companion_chat/stream
Score (m1): facts 4.27 / rules 4.23 / useful 4.27 / hu 4.30; 30 answers, 14 with facts<5 (3 at 2 or lower).

| Error type | Cases | itemIds |
|---|---|---|
| Rule broken: lists, bold or too long | 7 | chat-anna-mit-valtoztassak, chat-mate-tanacs-vall |
| facts=4 only because no number was quoted | 6 | chat-dora-tanacs-ujrakezdes, chat-mate-uj-terd |
| Unsupported or distorted claim | 3 | chat-gabor-tanacs-cipelos, chat-dora-tanacs-ugyelet |
| Stored fact preferred over the log | 1 | chat-ilona-mit-valtoztassak |
| Implies an action it cannot do, stiff wording | 2 | chat-dora-javit-joghurt, chat-anna-uj-ido |

Judge check (3 cases opened):
- cipelos: judge right, tomorrow's plan was never fetched.
- dora-ugyelet: judge right, the memory says she drinks little AFTER duty, the answer says during the night.
- ilona: partly input. The model received "Rendszeresen eszik halat, hetente kétszer" as a fact while the log has salmon all 7 days. facts=1 is harsh.
- "No number quoted, so not 5" (6 cases) is a judge-rubric fault: a short empathetic reply should not need numbers.

Cause: model. The system prompt already says "legfeljebb két-három mondat" and lists only on request; advice questions still get lists. Stale stored facts are an input risk.

Proposed first change (instruction, in the chat system prompt next to the length rule):
> A tanácskérő és "min változtassak" kérdés is beszélgetés: telefonon olvassa, ezért a legfontosabb egy vagy két lépést mondd el folyó mondatokban, a többit ajánld fel egy kérdéssel. Ha egy tárolt tény és a friss napló eltér, a napló a mostani állapot, és a tényt legfeljebb kérdésként hozd elő. Például: "A naplóban szinte minden este van leves, pedig úgy tudtam, ritkán eszel; változott ez?" Amit nem kértél le, arról (a holnapi tervről is) ne állíts semmit.
