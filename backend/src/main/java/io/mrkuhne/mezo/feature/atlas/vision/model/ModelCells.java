package io.mrkuhne.mezo.feature.atlas.vision.model;

import java.util.List;

/**
 * The strict answer of the extraction call: a list of read cells and nothing else. There is deliberately no action,
 * command, confirm or write field: a document cannot ask for anything through this schema, and an answer that carries
 * an unknown property fails the strict parse.
 */
public record ModelCells(List<Cell> cells) {

    /** One cell as the document shows it; {@code quote} is the literal text the value was read from. */
    public record Cell(String label, String value, String unit, String date, String quote) {
    }
}
