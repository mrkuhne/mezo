# companion_chat/send
Score: facts mean 4.20, rules 4.00, hungarian 3.70; 3 of 10 noted below facts 5 (facts 1: 1, 3: 2); 4 weak answers in total.

| Error type | Count | Examples (other-send-...) |
|---|---|---|
| Hungarian: wrong verb person, ambiguous "rögzítsd" | 2 | 02, 04 |
| unsupported inference (rest day taken as a day at home) | 1 | 02 |
| off-topic data and a wrong suggestion that the check-in may hold blood pressure | 1 | 19 |
| paraphrase of a stored memory judged as distortion | 1 | 14 |

Judge check: too harsh on 14. The stored memory reads "Három hete lázas influenzából épült fel"; "három hete voltál lázas" is a fair short form, facts=1 is not justified. 02, 04 and 19 are right.

Cause: model, plus one input gap: nothing in the prompt says what the check-in can hold, so the model guessed (19). Call: `backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/ChatService.java:539`.

## Proposed first change (instruction, Hungarian like the prompt)
"Konkrét kérdésre először és főleg arra válaszolj. Ha az adatot az alkalmazás nem tárolja (például vércukrot), mondd ki egyszerűen, és ne küldd a bejelentkezésbe: az csak 1–10-es közérzetértékeket és jegyzetet rögzít. A „rögzítsd” itt naplózást jelent, előre tervezésre mondd azt, hogy „döntsd el előre”. A pihenőnap csak annyit jelent, hogy nincs edzés, arról nem, hogy otthon van-e. Rövid válasznál is ellenőrizd az igeragozást: „ha beszélnél még róla”."
