package io.mrkuhne.mezo;

import static org.assertj.core.api.Assertions.assertThat;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;
import java.util.Set;
import java.util.regex.Pattern;
import java.util.stream.Stream;
import org.junit.jupiter.api.Test;

/**
 * Atlas 5.2a (mezo-r36n9.485.17): one store answers. {@code ArchitectureTest} fences the legacy repository and
 * entity; this holds what ArchUnit cannot see — query text. Only the two files below may name the table (or, in JPQL, the
 * entity) after a {@code from} / {@code join}: the repository's own lookups, and the forget cleanup's delete.
 */
class LegacyMemoryTableSqlGuardTest {

    private static final Pattern READS_THE_TABLE =
            Pattern.compile("\\b(from|join)\\s+(?:public\\.)?(memory_embedding|MemoryEmbeddingEntity)\\b",
                    Pattern.CASE_INSENSITIVE);
    private static final Set<String> ALLOWED = Set.of("MemoryEmbeddingRepository.java", "ForgetPropagationQuery.java");

    @Test
    void testMainSources_shouldNotSelectFromTheLegacyMemoryTable_outsideItsKeepers() throws IOException {
        Path main = Path.of("src/main/java");
        assertThat(main).as("run from the backend module").isDirectory();
        List<String> offenders;
        try (Stream<Path> files = Files.walk(main)) {
            offenders = files.filter(path -> path.toString().endsWith(".java"))
                    .filter(path -> !ALLOWED.contains(path.getFileName().toString()))
                    .filter(LegacyMemoryTableSqlGuardTest::readsTheTable)
                    .map(path -> main.relativize(path).toString())
                    .sorted().toList();
        }
        assertThat(offenders).as("memory_embedding is written until Atlas 5.2c drops it, and read by no recall")
                .isEmpty();
    }

    private static boolean readsTheTable(Path file) {
        try {
            return READS_THE_TABLE.matcher(Files.readString(file)).find();
        } catch (IOException e) {
            throw new java.io.UncheckedIOException(e);
        }
    }
}
