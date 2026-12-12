package io.mrkuhne.mezo.feature.atlas.core.text;

import static org.assertj.core.api.Assertions.assertThat;

import org.junit.jupiter.api.Test;

class AtlasTextGuardTest {

    @Test
    void testViolations_shouldAcceptPlainProse_withPunctuationAndComparisons() {
        assertThat(AtlasTextGuard.violations("Az alvásod 7,4 óra volt; 5 < 7 és 8 > 7. Szép munka!\nHolnap is.\tÉs data: 5", 1200)).isEmpty();
        assertThat(AtlasTextGuard.violations(null, 10)).isEmpty();
    }

    @Test
    void testViolations_shouldRejectMarkup() {
        assertThat(AtlasTextGuard.violations("hello <script>alert(1)</script>", 1200)).contains("markup");
        assertThat(AtlasTextGuard.violations("a </b> z", 1200)).contains("markup");
        assertThat(AtlasTextGuard.violations("<!-- x -->", 1200)).contains("markup");
        assertThat(AtlasTextGuard.violations("<img src=x>", 1200)).contains("markup");
    }

    @Test
    void testViolations_shouldRejectScriptAndDataUrls() {
        assertThat(AtlasTextGuard.violations("katt: javascript:alert(1)", 1200)).contains("script_url");
        assertThat(AtlasTextGuard.violations("JaVaScRiPt :x", 1200)).contains("script_url");
        assertThat(AtlasTextGuard.violations("src data:text/html;base64,AAAA", 1200)).contains("script_url");
    }

    @Test
    void testViolations_shouldRejectControlCharacters_butAllowNewlineAndTab() {
        assertThat(AtlasTextGuard.violations("a\u0007b", 1200)).contains("control_char");
        assertThat(AtlasTextGuard.violations("a\u0000b", 1200)).contains("control_char");
        assertThat(AtlasTextGuard.violations("a\r\nb", 1200)).contains("control_char");
        assertThat(AtlasTextGuard.violations("a\nb\tc", 1200)).isEmpty();
    }

    @Test
    void testViolations_shouldRejectCodeFencesAndOverlongText() {
        assertThat(AtlasTextGuard.violations("x ```js\ncode\n``` y", 1200)).contains("code_fence");
        assertThat(AtlasTextGuard.violations("x".repeat(11), 10)).containsExactly("too_long");
        assertThat(AtlasTextGuard.violations("x".repeat(10), 10)).isEmpty();
    }
}
