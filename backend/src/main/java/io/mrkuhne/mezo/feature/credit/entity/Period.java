package io.mrkuhne.mezo.feature.credit.entity;

/**
 * mezo-r36n9.458: how often an allowance resets (spec §4.6). {@code MONTH} follows the subscription cycle, {@code WEEK}
 * is the ISO week (Monday, Europe/Budapest), {@code DAY} the calendar day.
 */
public enum Period { DAY, WEEK, MONTH }
