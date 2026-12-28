# team_chat/open
Score: facts mean 2.80, rules 3.10; 10 of 10 below 5 (facts 1: 4, 4: 6).

| Error type | Count | Examples (other-chatopen-...) |
|---|---|---|
| claim not in facts or teendő (mood, timing, causes, what a teammate does) | 4 | 03, 04, 18, 20 |
| "most kapcsolt be" read as someone switching on ("most kapcsoltam be") | 3 | 04, 09, 18 |
| too many emoji | about 4 | 11, 19, 20 |
| character description recited | 1 | 04 |
| guest adds general filler or two sentences | 3 | 06, 17, 19 |

Judge check: right on 03, 04, 18 and on Mezo's invented "document review" in 20. "pár napja elég halkan vagy" in 20 is a debatable reading of low mood, not a clear contradiction.

Cause: input plus model. The user line `helyzet: most kapcsolt be` is ambiguous (`backend/src/main/java/io/mrkuhne/mezo/feature/character/service/chat/TeamChatVoiceWriter.java:235`); "az időzítés árulkodik" comes from the character voice text sent in the same message. Rules: `TeamChatVoiceWriter.java` RULES. Rewording the helyzet line in code would be better than explaining it.

## Proposed first change (instruction, Hungarian like the prompt)
"A „most kapcsolt be” azt jelenti, hogy most jelzett valami a felhasználónál: kezdd rögtön magával a dologgal. Csak azt állítsd, ami a „tények:” és a „teendő:” sorban áll; a háttér a hangnemhez segít, ok-okozatot vagy a közérzetéről szóló megfigyelést ne építs rá. A vendég egyetlen mondatban egy apró, a teendőhöz kapcsolódó ötletet ad a saját területéről, például „én egy pohár vizet tennék mellé”. A karakterleírás a hangodat adja meg, a szavait ne idézd. Soronként egy emoji elég."
