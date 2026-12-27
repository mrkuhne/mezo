package io.mrkuhne.mezo.feature.companion.repository;

/** Renders a {@code float[]} as the pgvector text literal ({@code [0.1,0.2,...]}) native queries bind. */
public final class PgVectorLiteral {

    private PgVectorLiteral() {
    }

    public static String of(float[] vector) {
        StringBuilder literal = new StringBuilder("[");
        for (int i = 0; i < vector.length; i++) {
            if (i > 0) {
                literal.append(',');
            }
            literal.append(vector[i]);
        }
        return literal.append(']').toString();
    }
}
