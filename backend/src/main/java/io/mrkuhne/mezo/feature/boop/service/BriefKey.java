package io.mrkuhne.mezo.feature.boop.service;

/**
 * What a brief's words were written from, in the one column it is kept in: the first half of the page's own hash, and
 * the first half of the logged facts' fingerprint. A row without the second half (a past day, a row from before
 * mezo-r36n9.585) or a day whose facts could not be read says nothing about the facts, so it never asks for a rewrite.
 */
record BriefKey(String page, String facts) {

    private static final int PAGE_CHARS = 31;
    private static final int FACT_CHARS = 32;
    private static final char BETWEEN = ':';

    static BriefKey ofPage(String pageHash) {
        return new BriefKey(pageHash, null);
    }

    static BriefKey of(String pageHash, String fingerprint) {
        return fingerprint == null ? ofPage(pageHash)
            : new BriefKey(pageHash.substring(0, PAGE_CHARS), fingerprint.substring(0, FACT_CHARS));
    }

    static BriefKey stored(String column) {
        int at = column.indexOf(BETWEEN);
        return at < 0 ? ofPage(column) : new BriefKey(column.substring(0, at), column.substring(at + 1));
    }

    boolean sameShown(BriefKey other) {
        return start(page).equals(start(other.page));
    }

    boolean sameFacts(BriefKey other) {
        return facts == null || other.facts == null || facts.equals(other.facts);
    }

    private static String start(String pageHash) {
        return pageHash.length() <= PAGE_CHARS ? pageHash : pageHash.substring(0, PAGE_CHARS);
    }

    @Override
    public String toString() {
        return facts == null ? page : page + BETWEEN + facts;
    }
}
