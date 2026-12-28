package io.mrkuhne.mezo.feature.proactive.service;

import static org.assertj.core.api.Assertions.assertThat;

import org.junit.jupiter.api.Test;

class WithoutGapsTest {

    @Test
    void of_shouldLeaveOutWhatWasNotLogged() {
        assertThat(WithoutGaps.of("""
            AKTUÁLIS ÁLLAPOT (pillanatkép — 2026-01-02):
            [Cél] nincs adat
            [Edzés] Ma (terv): pihenőnap (gym); Ma eddig naplózva: gym: nincs elvégzett edzés; sport: 0 alkalom; futás: 0 alkalom; Holnap (terv): pihenőnap (gym)
            [Napi gyakorlat] szokás-lánc: reggeli 0, esti 0; mai fókusz: nincs adat; napzárás: nyitva
            [Mai üzemanyag] 0/2000 kcal, víz 0/3000 ml; ma még nincs étel beírva
            [Regeneráció] alvás (2026-01-01): 7,0 h; check-in: MA MÉG NINCS (utolsó: 2025-12-20 10:00 — energia 5/10) (13 napja, nem friss)"""))
            .isEqualTo("""
            AKTUÁLIS ÁLLAPOT (pillanatkép — 2026-01-02):
            [Edzés] Ma (terv): pihenőnap (gym); Holnap (terv): pihenőnap (gym)
            [Regeneráció] alvás (2026-01-01): 7,0 h""");
    }

    @Test
    void of_shouldKeepWhatWasLogged() {
        String logged = """
            [Edzés] Ma eddig naplózva: gym: nincs elvégzett edzés; sport: 1 alkalom; futás: 0 alkalom
            [Mai üzemanyag] 900/2000 kcal, fehérje 40/120 g, víz 500/3000 ml
            [Regeneráció] alvás (2026-01-01): 7,0 h; check-in (2026-01-02 08:00): energia 5/10""";
        assertThat(WithoutGaps.of(logged)).isEqualTo(logged);
        assertThat(WithoutGaps.of("[Mai üzemanyag] 900/2000 kcal, víz 0/3000 ml; szöveg"))
            .isEqualTo("[Mai üzemanyag] 900/2000 kcal; szöveg");
        for (String line : new String[] {"[Mai üzemanyag] 0/2000 kcal, víz 500/3000 ml",
            "[Napi gyakorlat] hitvallás: nincs adat, mai fókusz: \"nyugalom\"; napzárás: nyitva"}) {
            assertThat(WithoutGaps.of(line)).isEqualTo(line);
        }
    }
}
