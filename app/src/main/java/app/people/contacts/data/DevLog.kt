package app.people.contacts.data

import java.time.LocalTime

/**
 * Dev builds only: a short in-memory log of account lookups and failed saves, so Settings can
 * copy it to the clipboard for pasting into a bug report. Nothing is written to disk, and the
 * release build never adds to it. Cleared when the app process stops.
 */
object DevLog {
    private const val MAX_LINES = 200
    private val lines = ArrayDeque<String>()

    /** Adds one entry, stamped with the time; the oldest entries are dropped past [MAX_LINES]. */
    @Synchronized
    fun add(entry: String) {
        lines.addLast("${LocalTime.now().withNano(0)}  $entry")
        while (lines.size > MAX_LINES) lines.removeFirst()
    }

    /** Every entry, oldest first, one block per entry. */
    @Synchronized
    fun text(): String = lines.joinToString("\n\n").ifEmpty { "No diagnostics yet." }
}
