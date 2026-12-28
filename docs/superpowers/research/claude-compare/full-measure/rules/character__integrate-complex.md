# character/integrate-complex
Score (m1): facts 3.71 / rules 3.86 / useful 4.00 / hu 4.00; 7 answered of 20 (13 errored), 5 with facts<5. Too few for firm conclusions.

| Error type | Cases | itemIds |
|---|---|---|
| Wording: technical terms and English field names | 4 | anna-01, dora-01 |
| Unsupported generalisation from very few records | 1 | mate-02 |
| Invented dependency between proposals | 1 | ilona-01 |
| Misstated range | 1 | anna-01 |
| Repeats the skeptic's argument as its own check | 2 | mate-02, ilona-01 |

Judge check (mate-02 opened): the judge is right that "rendszeresen lezajlanak" is too much. The model had two completed workouts on one page of results, which the skeptic text itself calls partial.

Cause: model, on top of the same ambiguous input as the skeptic: each proposal shows the PROPOSED strength as "(biztonság x)" (`B/character/service/KonziliumVerdictRound.java:737`).

Proposed first change (instruction, appended to the integrator system text):
> A szakértők és a Szkeptikus állításai még nem ellenőrzött tények. Gyakoriságot ("rendszeresen", "hetente") csak akkor írj, ha legalább három külön napot látsz hozzá, különben nevezd meg a napokat. Például: két látott úszás alapján ezt írd: "a naplóban két úszás látszik, márc. 3-án és 10-én". Az indoklást hétköznapi magyarul add, mezőnevek nélkül.
Do the label fix of character/skeptic first; it covers this function too.
(B = backend/src/main/java/io/mrkuhne/mezo/feature)
