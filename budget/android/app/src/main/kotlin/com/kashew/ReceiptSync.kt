package com.kashew

/**
 * Works out what has to change in the backup folder. Every photo is there once, not once per backup.
 * Has no Android imports, so it can be tested on its own (ReceiptSyncTest).
 */
object ReceiptSync {
    const val ENCRYPTED_SUFFIX = ".enc"
    private val NAME = Regex("[A-Za-z0-9_.!~*'()%-]+__[0-9]+\\.jpg")

    /** [write] are names of photos, [remove] are names of files in the backup folder */
    data class Plan(val write: List<String>, val remove: List<String>)

    /** The photo a file in the backup folder is a copy of, or null when it is something else */
    fun photoName(backupName: String): String? =
        backupName.removeSuffix(ENCRYPTED_SUFFIX).takeIf { NAME.matches(it) }

    /** The transaction, still URL-encoded, a photo belongs to */
    fun transactionOf(photoName: String) = photoName.substringBeforeLast("__")

    fun backupName(photoName: String, encrypted: Boolean) =
        if (encrypted) photoName + ENCRYPTED_SUFFIX else photoName

    /**
     * A photo that is only in the backup folder is never removed: the app may have just been installed
     * again. Only those in [deleted] are.
     */
    fun plan(
        local: Set<String>, backedUp: Set<String>, deleted: Set<String>, encrypted: Boolean, rewriteAll: Boolean,
    ): Plan {
        val write = local.filter { rewriteAll || backupName(it, encrypted) !in backedUp }.sorted()
        val remove = backedUp.filter {
            val photo = photoName(it)
            // Also the copy from before a password was set or removed
            photo != null && (photo in deleted || (photo in local && it != backupName(photo, encrypted)))
        }.sorted()
        return Plan(write, remove)
    }
}
