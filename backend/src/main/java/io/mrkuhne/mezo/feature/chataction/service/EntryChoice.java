package io.mrkuhne.mezo.feature.chataction.service;

import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.util.List;
import lombok.Getter;
import org.springframework.http.HttpStatus;

/** No single entry fits what was said: no card, and Boop asks (or tells) with these names in hand. */
@Getter
public class EntryChoice extends SystemRuntimeErrorException {

    public static final String SEVERAL = "CHAT_ACTION_SEVERAL_ENTRIES";
    public static final String NONE = "CHAT_ACTION_NO_ENTRY";
    private static final int MAX = 12;

    private final transient List<String> options;

    private EntryChoice(String code, List<String> options) {
        super(SystemMessage.error(code).build(), HttpStatus.CONFLICT);
        this.options = options.stream().distinct().limit(MAX).toList();
    }

    public static EntryChoice several(List<String> options) {
        return new EntryChoice(SEVERAL, options);
    }

    /** The food is kept in another unit: the same correction is possible with this one. */
    public static EntryChoice otherUnit(String line) {
        return new EntryChoice("CHAT_ACTION_OTHER_UNIT", List.of(line));
    }

    /** {@code existing}: what there is instead, so that Boop does not have to guess. */
    public static EntryChoice none(List<String> existing) {
        return new EntryChoice(NONE, existing);
    }
}
