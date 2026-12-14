package io.mrkuhne.mezo.feature.credit.config;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.credit.entity.CreditFeature;
import io.mrkuhne.mezo.feature.credit.entity.Period;
import io.mrkuhne.mezo.feature.credit.entity.Tier;
import java.io.IOException;
import java.time.DayOfWeek;
import java.util.List;
import org.junit.jupiter.api.Test;
import org.springframework.boot.context.properties.bind.Binder;
import org.springframework.boot.context.properties.bind.PropertySourcesPlaceholdersResolver;
import org.springframework.boot.context.properties.source.ConfigurationPropertySources;
import org.springframework.boot.env.YamlPropertySourceLoader;
import org.springframework.core.env.PropertySource;
import org.springframework.core.env.StandardEnvironment;
import org.springframework.core.io.ClassPathResource;

/** mezo-r36n9.458: the tier policy is spec §4.1/§4.3/§4.4 verbatim, bound from application.yml. */
class CreditPropertiesTest {

    private CreditProperties bind() throws IOException {
        StandardEnvironment env = new StandardEnvironment();
        List<PropertySource<?>> sources =
                new YamlPropertySourceLoader().load("application.yml", new ClassPathResource("application.yml"));
        sources.forEach(env.getPropertySources()::addFirst);
        return new Binder(ConfigurationPropertySources.get(env), new PropertySourcesPlaceholdersResolver(env)).bind("mezo.credit", CreditProperties.class).get();
    }

    @Test
    void tiersMatchTheSpec() throws IOException {
        CreditProperties p = bind();
        CreditProperties.TierRule plus = p.tiers().get(Tier.PLUS);
        CreditProperties.TierRule pro = p.tiers().get(Tier.PRO);
        CreditProperties.TierRule free = p.tiers().get(Tier.FREE);
        assertThat(plus.priceHuf()).isEqualTo(6990);
        assertThat(plus.grantTenths()).isEqualTo(150);
        assertThat(plus.ceilingTenths()).isEqualTo(300);
        assertThat(plus.allowanceOf(CreditFeature.DEEP_ANSWER)).isEqualTo(60);
        assertThat(plus.allowanceOf(CreditFeature.QUICK_ANSWER)).isEqualTo(-1);
        assertThat(plus.councilDays()).containsExactlyInAnyOrder(DayOfWeek.WEDNESDAY, DayOfWeek.SUNDAY);
        assertThat(pro.priceHuf()).isEqualTo(16990);
        assertThat(pro.grantTenths()).isEqualTo(500);
        assertThat(pro.ceilingTenths()).isEqualTo(1000);
        assertThat(pro.allowanceOf(CreditFeature.DEEP_ANSWER)).isEqualTo(250);
        assertThat(pro.councilDays()).hasSize(7);
        assertThat(free.allowanceOf(CreditFeature.DEEP_ANSWER)).isZero();
        assertThat(free.allowanceOf(CreditFeature.MA_REFRESH)).isEqualTo(1);
        assertThat(free.periodOf(CreditFeature.MA_REFRESH)).isEqualTo(Period.WEEK);
        assertThat(plus.periodOf(CreditFeature.MA_REFRESH)).isEqualTo(Period.DAY);
        assertThat(plus.periodOf(CreditFeature.DEEP_ANSWER)).isEqualTo(Period.MONTH);
    }

    @Test
    void pricesEarnAndSwitches() throws IOException {
        CreditProperties p = bind();
        assertThat(p.priceOf(CreditFeature.DEEP_ANSWER)).isEqualTo(10);
        assertThat(p.priceOf(CreditFeature.QUICK_ANSWER)).isEqualTo(2);
        assertThat(p.priceOf(CreditFeature.COUNCIL)).isEqualTo(5);
        assertThat(p.priceOf(CreditFeature.WEEKLY_REVIEW)).isEqualTo(15);
        assertThat(p.earn().dailyCeilingTenths()).isEqualTo(10);
        assertThat(p.earn().tenths()).containsEntry("meal", 2).containsEntry("workout-or-sport", 3);
        assertThat(p.earn().maxPerDay()).containsEntry("meal", 4);
        assertThat(p.packTenths()).isEqualTo(400);
        assertThat(p.gatingEnabled()).isFalse();
        assertThat(p.storeEnabled()).isFalse();
        assertThat(p.defaultTier()).isEqualTo(Tier.PRO);
        assertThat(p.fuseUsd().get(Tier.PRO)).isEqualByComparingTo("60");
    }
}
