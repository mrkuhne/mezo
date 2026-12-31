package io.mrkuhne.mezo.feature.lifelog.port;

/**
 * Hears about every change of what the owner logs or plans, whichever way it was written (mezo-r36n9.585). A domain
 * that reacts implements this instead of keeping its own list of save events. The changes are already saved; one
 * change may be told twice, so reacting to it again must do no harm.
 */
public interface FactChangeListener {

    void onFactsChanged(FactsChangedEvent event);
}
