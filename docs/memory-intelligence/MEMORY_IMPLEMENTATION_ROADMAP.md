# ATLAS • Függőségek és kiadási feltételek

mezo-zj22n · [kutatási mátrix](MEMORY_RESEARCH_SYNTHESIS.md) · [mérés](MEMORY_EVALUATION_BASELINE.md)

~~~mermaid
flowchart TD
 B[0 Referencia] --> V[1 Forrás és olvasási határ]
 V --> W[2 Döntés és tartós munka]
 V --> T[1 Érvényesség]
 T --> W
 W --> U[3 Felhasználói nézet]
 U --> R[4 Keresés és keret]
 R --> O[5 Azonos korpusz, terhelés és visszaállás]
~~~

| Prioritás | Egység és felelős kód | Belépési feltétel → bizonyíték |
|---|---|---|
| 0 | MemoryRetrievalDeterministicEvalIT, ismert tesztcsomag | Audit diff → rögzített régi eredmény és reprodukálható hibák |
| 1 | CompanionController, ChatForgetService, ForgetIntent, PersonalRecordQuery, KnowledgeFactRepository, MemoryRetrievalRetentionJob | Alapmérés → F04–08 és F19 célzott negatív és pozitív próbák |
| 2 | FactExtractionService, PersonFactExtractionService, MessageExtractionGate, FactCandidateService | Biztonságos forrás → idézet, válaszból származó állítás és újrapróba nem hoz új tudást |
| 3 | KnowledgeFactService, ProfileAssembler, KnowledgePortraitService | Idő és forrás → a nézet újraépíthető és a régi tény nem jelenik meg jelenként |
| 4 | MemoryQueryAnalyzer, ChatMemoryContextAdapter, ChatService, ConversationTurnService | Ellenőrzött nézet → HU/EN felidézés, régi szál, kihagyás és korlát vizsgálata |
| 5 | Ugyanaz a PostgreSQL tesztút, kiadási döntés | Páros összehasonlítás → csak bizonyított ág nyitható meg |

Az állapotváltás előtt minden fázisban hibát bemutató próba, célzott javítás és azonos bemenetű újramérés szükséges. A valódi modell, a végleges törlés és a többhavi felhasználói minőség önálló kiadási feltétel. A jelen feladat nem ad élesítési engedélyt.
