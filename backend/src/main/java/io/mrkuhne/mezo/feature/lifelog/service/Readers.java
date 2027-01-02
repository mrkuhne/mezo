package io.mrkuhne.mezo.feature.lifelog.service;

import java.util.List;
import java.util.Map;
import java.util.TreeMap;
import java.util.function.Function;
import java.util.stream.Collectors;
import org.springframework.beans.factory.BeanCreationException;

final class Readers {

    private Readers() {}

    /** Two readers of one kind would tell the same thing twice: the server must not start with that. */
    static <T extends Enum<T>, R> Map<T, R> byType(List<R> readers, Function<R, T> type) {
        return readers.stream().collect(Collectors.toMap(type, Function.identity(), (a, b) -> {
            throw new BeanCreationException("Two readers of " + type.apply(a));
        }, TreeMap::new));
    }
}
