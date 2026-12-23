package io.mrkuhne.mezo.feature.companion.context;

import io.mrkuhne.mezo.feature.companion.llm.AnswerMode;
import io.mrkuhne.mezo.feature.companion.memory.service.MemoryQueryAnalyzer;
import io.mrkuhne.mezo.feature.companion.service.PastRecall;
import io.mrkuhne.mezo.feature.companion.tools.ToolText;
import java.util.regex.Pattern;

/**
 * Atlas 4.1 (mezo-r36n9.485.12): code decides how deep a question reaches, from its words and the answer mode — no
 * model call. A wrong WIDE costs characters (it is what every question got before 4.1); a wrong NORMAL still has the
 * best memories and the search tool. So the patterns lean wide, except for the listed false friends.
 */
public final class ContextPlan {

    /** Matched on the folded sentence (lower case, no accents). */
    private static final Pattern BROAD = Pattern.compile(String.join("|",
            // a summary or everything about him
            "foglald ossze|osszefoglal|osszegez|osszegzes|attekint|visszatekint|tekints vissza|nezzunk vissza",
            "\\bmit tudsz rolam|\\bmindent? rolam|\\bmilyennek (latsz|ismersz)",
            "\\bsummar(y|i[sz]e)|\\boverview\\b|\\brecap\\b|\\blook(ing)? back\\b",
            "\\bknow about me\\b|\\beverything about me\\b",
            // a longer period behind him
            "(?<!jovo )(?<!kovetkezo )\\bhonap|\\biden\\b|\\btavaly|\\belmult\\b|\\butobbi\\b",
            "\\b(last|past|previous|this) ((few|couple of|several|many|\\d{1,3}|two|three|four|five|six|seven|eight|nine|ten|twelve) )?"
                    + "(weeks|months?|years?)\\b",
            // an earlier talk, in English (Hungarian: PastRecall)
            "\\b(we|did we) (talk|talked|discuss|discussed)\\b|\\bdo you (still )?(remember|recall)\\b",
            "\\b(did|have) i (say|tell|told|mention|mentioned)\\b|\\bi (told|mentioned to) you\\b|\\blast time\\b"));

    /** Greetings and thanks the memory search does not know (its own list also serves the turns without a budget). */
    private static final Pattern GREETING = Pattern.compile("(hi|hey|hello|hi there|hey there|hello there|thanks"
            + "|thanks a lot|thank you|thank you so much|good (morning|afternoon|evening|night)|jo napot|jo ejszakat"
            + "|szep napot|sziasztok|koszonom szepen|nagyon koszonom|koszi szepen)[\\p{Punct}\\s]*");

    private ContextPlan() {
    }

    public static ContextDepth depth(String question, AnswerMode mode) {
        if (question == null || question.isBlank()) {
            return ContextDepth.NORMAL;
        }
        if (MemoryQueryAnalyzer.isSmallTalk(question)
                || GREETING.matcher(ToolText.fold(question).trim()).matches()) {
            return ContextDepth.NONE;
        }
        return mode == AnswerMode.THINKING || PastRecall.asksAboutPast(question)
                || BROAD.matcher(ToolText.fold(question)).find() ? ContextDepth.WIDE : ContextDepth.NORMAL;
    }
}
