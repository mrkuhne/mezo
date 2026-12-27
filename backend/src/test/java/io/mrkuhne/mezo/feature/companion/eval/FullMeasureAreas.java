package io.mrkuhne.mezo.feature.companion.eval;

import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.ComponentScan;
import org.springframework.context.annotation.FilterType;

/**
 * Registers every {@link AreaCases} of the {@code area} package for the full measurement (mezo-r36n9.534). The area
 * classes carry no stereotype, so no other test context picks them up; a new area needs no change here or in
 * {@link FullMeasureEvalIT}.
 */
@TestConfiguration
@ComponentScan(basePackages = "io.mrkuhne.mezo.feature.companion.eval.area", useDefaultFilters = false,
    includeFilters = @ComponentScan.Filter(type = FilterType.ASSIGNABLE_TYPE, classes = AreaCases.class))
public class FullMeasureAreas {
}
