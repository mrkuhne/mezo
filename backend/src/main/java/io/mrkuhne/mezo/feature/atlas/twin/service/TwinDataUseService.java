package io.mrkuhne.mezo.feature.atlas.twin.service;

import io.mrkuhne.mezo.api.dto.AtlasTwinDataUse;
import io.mrkuhne.mezo.api.dto.AtlasTwinDataUseDomain;
import io.mrkuhne.mezo.api.dto.AtlasTwinDataUseUpdate;
import io.mrkuhne.mezo.api.dto.AtlasTwinDataUseUpdateDomainsInner;
import io.mrkuhne.mezo.feature.atlas.core.service.AtlasDataUseService;
import io.mrkuhne.mezo.feature.atlas.core.service.AtlasLanguage;
import io.mrkuhne.mezo.feature.atlas.twin.TwinDomains;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** The owner's per-domain switches (preference key {@code data_use}) as the twin shows them, with what each one feeds. */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = {FeaturesConfiguration.ATLAS_TWIN_SWITCH, FeaturesConfiguration.COMPANION_SWITCH}, havingValue = "true")
public class TwinDataUseService {

    private final AtlasDataUseService dataUse;
    private final AtlasLanguage language;

    @Transactional(readOnly = true)
    public AtlasTwinDataUse get(UUID owner) {
        boolean hu = !"en".equals(language.of(owner));
        List<AtlasTwinDataUseDomain> domains = new ArrayList<>();
        dataUse.all(owner).forEach((domain, allowed) -> domains.add(AtlasTwinDataUseDomain.builder().domain(domain)
            .label(TwinDomains.label(domain, hu)).allowed(allowed).affects(new ArrayList<>(TwinDomains.affects(domain))).build()));
        return AtlasTwinDataUse.builder().domains(domains).build();
    }

    /** Changes only the named domains; an unknown one rejects the whole request with 400 (the core service decides). */
    @Transactional
    public AtlasTwinDataUse put(UUID owner, AtlasTwinDataUseUpdate update) {
        Map<String, Boolean> changes = new LinkedHashMap<>();
        for (AtlasTwinDataUseUpdateDomainsInner d : update.getDomains()) {
            changes.put(d.getDomain(), d.getAllowed());
        }
        dataUse.set(owner, changes);
        return get(owner);
    }
}
