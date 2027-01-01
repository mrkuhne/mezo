package io.mrkuhne.mezo.feature.proactive.service;

import static org.assertj.core.api.Assertions.assertThat;

import org.junit.jupiter.api.Test;

class WithoutGapsTest {

    @Test
    void of_shouldLeaveOutWhatWasNotLogged() {
        assertThat(WithoutGaps.of("""
            AKTUÁLIS ÁLLAPOT (pillanatkép — 2026-01-02):
            [Edzés] Ma eddig naplózva: gym: nincs elvégzett edzés; sport: 0 alkalom; futás: 0 alkalom; mára nincs gym-edzés a tervben
            [Mai üzemanyag] 0/2000 kcal, víz 0/3000 ml; ma még nincs étel beírva
            [Regeneráció] check-in: MA MÉG NINCS
            Utoljára: 2025-12-20: Bejelentkezés: energia 5/10
            Ami most érvényes:
            - alváscél: 7,5 óra

            Nincs bejegyzés ezeken a napokon: 2025-12-31, 2026-01-01."""))
            .isEqualTo("""
            AKTUÁLIS ÁLLAPOT (pillanatkép — 2026-01-02):
            [Edzés] mára nincs gym-edzés a tervben
            Ami most érvényes:
            - alváscél: 7,5 óra
            """);
        assertThat(WithoutGaps.of("Nincs ide tartozó bejegyzés erre a napra: 2026-01-02.")).isEmpty();
    }

    @Test
    void of_shouldKeepWhatWasLogged() {
        String logged = """
            [Edzés] Ma eddig naplózva: gym: nincs elvégzett edzés; sport: 1 alkalom; futás: 0 alkalom
            [Mai üzemanyag] 900/2000 kcal, fehérje 40/120 g, víz 500/3000 ml
            2026-01-02, péntek:
            - Bejelentkezés: energia 5/10; „Nincs bejegyzés a fejemben.”
            [Regeneráció] a ma reggel véget ért éjszaka alvása nem ismert (a korábbi napoknál álló alvás nem az)""";
        assertThat(WithoutGaps.of(logged)).isEqualTo(logged);
        assertThat(WithoutGaps.of("[Mai üzemanyag] 900/2000 kcal, víz 0/3000 ml; szöveg"))
            .isEqualTo("[Mai üzemanyag] 900/2000 kcal; szöveg");
        assertThat(WithoutGaps.of("[Mai üzemanyag] 0/2000 kcal, víz 500/3000 ml"))
            .isEqualTo("[Mai üzemanyag] 0/2000 kcal, víz 500/3000 ml");
    }
}
