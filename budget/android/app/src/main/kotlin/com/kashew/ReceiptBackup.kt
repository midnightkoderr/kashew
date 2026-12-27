package com.kashew

import android.content.Context
import android.net.Uri
import android.provider.DocumentsContract
import android.util.Base64
import android.util.Log
import java.io.File

/**
 * Keeps the receipt photos in the backup folder: as a copy, or as the only place (see [storage]).
 * The app's side is lib/struct/receiptStore.dart and lib/struct/receipts.dart
 */
object ReceiptBackup {
    private const val TAG = "KashewReceipts"
    private const val FOLDER = "imported-receipts"

    const val IN_APP = "app"
    const val IN_FOLDER = "folder"
    const val IN_BOTH = "both"

    /** Where the user wants the photos. New photos are always put in the app first, and moved from there */
    fun storage(context: Context): String = AutoBackup.prefs(context).getString("receiptStorage", null) ?: IN_BOTH

    fun setStorage(context: Context, storage: String) {
        require(storage in listOf(IN_APP, IN_FOLDER, IN_BOTH))
        AutoBackup.prefs(context).edit().putString("receiptStorage", storage).commit()
    }

    private fun photos(context: Context) = File(AppDatabase.file(context).parentFile, "receipts")

    private fun names(folder: File): Set<String> =
        folder.listFiles().orEmpty().filter { it.isFile && ReceiptSync.photoName(it.name) == it.name }
            .map { it.name }.toSet()

    private fun findFolder(context: Context, tree: Uri): Uri? =
        AutoBackup.children(context, tree, DocumentsContract.getTreeDocumentId(tree))
            .firstOrNull { it.first == FOLDER }
            ?.let { DocumentsContract.buildDocumentUriUsingTree(tree, it.second) }

    private fun filesIn(context: Context, tree: Uri, folder: Uri): Map<String, Uri> =
        AutoBackup.children(context, tree, DocumentsContract.getDocumentId(folder))
            .associate { it.first to DocumentsContract.buildDocumentUriUsingTree(tree, it.second) }

    private fun read(context: Context, uri: Uri): ByteArray =
        context.contentResolver.openInputStream(uri)?.use { it.readBytes() }
            ?: throw IllegalStateException("Could not read a receipt photo")

    /**
     * Brings the backup folder up to date. Does nothing without a folder, or when photos stay in the app.
     * Throws when it did not work. What is already copied is not copied again the next time.
     */
    @Synchronized
    fun sync(context: Context) {
        val tree = AutoBackup.treeUri(context) ?: return
        val storage = storage(context)
        if (storage == IN_APP) return
        val key = AutoBackup.encryptionKey(context)
        val local = names(photos(context))
        val deletedFolder = File(photos(context), "deleted")
        val deleted = names(deletedFolder) - local
        if (local.isEmpty() && deleted.isEmpty()) return

        val resolver = context.contentResolver
        val folder = findFolder(context, tree) ?: DocumentsContract.createDocument(
            resolver,
            DocumentsContract.buildDocumentUriUsingTree(tree, DocumentsContract.getTreeDocumentId(tree)),
            DocumentsContract.Document.MIME_TYPE_DIR, FOLDER,
        ) ?: throw IllegalStateException("Could not create the folder for receipt photos")

        // With another password, all copies have to be made again
        val prefs = AutoBackup.prefs(context)
        val salt = key?.let { Base64.encodeToString(it.salt, Base64.NO_WRAP) }
        val rewriteAll = salt != null && salt != prefs.getString("receiptsSalt", null)
        val files = filesIn(context, tree, folder)
        val plan = ReceiptSync.plan(local, files.keys, deleted, key != null, rewriteAll)

        for (name in plan.write) {
            val photo = File(photos(context), name)
            if (!photo.exists()) continue // deleted just now
            val data = photo.readBytes()
            val target = ReceiptSync.backupName(name, key != null)
            files[target]?.let { DocumentsContract.deleteDocument(resolver, it) }
            val created = DocumentsContract.createDocument(
                resolver, folder, if (key != null) "application/octet-stream" else "image/jpeg", target,
            ) ?: throw IllegalStateException("Could not create the copy of a receipt photo")
            try {
                val out = resolver.openOutputStream(created, "w")
                    ?: throw IllegalStateException("Could not write the copy of a receipt photo")
                out.use { it.write(if (key != null) BackupCrypto.encrypt(data, key) else data) }
            } catch (e: Exception) {
                // A half-written photo would count as copied
                try {
                    DocumentsContract.deleteDocument(resolver, created)
                } catch (e: Exception) {
                    Log.w(TAG, "Could not delete an incomplete photo", e)
                }
                throw e
            }
        }
        for (name in plan.remove) DocumentsContract.deleteDocument(resolver, files.getValue(name))
        for (name in deleted) File(deletedFolder, name).delete()
        prefs.edit().putString("receiptsSalt", salt).apply()
        if (storage == IN_FOLDER && local.isNotEmpty()) removeFromApp(context, tree, folder, local, key)
    }

    /** Only deletes a photo from the app when the one in the folder can be read back and is the same */
    private fun removeFromApp(context: Context, tree: Uri, folder: Uri, names: Set<String>, key: BackupCrypto.Key?) {
        val files = filesIn(context, tree, folder)
        for (name in names) {
            val photo = File(photos(context), name)
            if (!photo.exists()) continue
            val copy = files[ReceiptSync.backupName(name, key != null)]
                ?: throw IllegalStateException("A receipt photo is missing in the backup folder")
            val saved = read(context, copy)
            val same = try {
                (if (key != null) BackupCrypto.decrypt(saved, null, key) else saved).contentEquals(photo.readBytes())
            } catch (e: BackupCrypto.WrongPasswordException) {
                false
            }
            if (!same) {
                // The app was closed while it was written, for example. The next sync makes a new one
                DocumentsContract.deleteDocument(context.contentResolver, copy)
                throw IllegalStateException("A receipt photo in the backup folder is damaged")
            }
            photo.delete()
        }
    }

    /** Names of the photos of a transaction that are only in the folder. Empty unless that is where they are kept */
    @Synchronized
    fun list(context: Context, transactionPk: String): List<String> {
        if (storage(context) != IN_FOLDER) return emptyList()
        val tree = AutoBackup.treeUri(context) ?: return emptyList()
        val folder = findFolder(context, tree) ?: return emptyList()
        val skip = names(photos(context)) + names(File(photos(context), "deleted"))
        return filesIn(context, tree, folder).keys.mapNotNull { ReceiptSync.photoName(it) }.distinct()
            .filter { it !in skip && Uri.decode(ReceiptSync.transactionOf(it)) == transactionPk }.sorted()
    }

    /** A photo from the folder. Throws when it is gone or was made with another password */
    @Synchronized
    fun open(context: Context, name: String): ByteArray {
        val tree = AutoBackup.treeUri(context) ?: throw IllegalStateException("No backup folder selected")
        val folder = findFolder(context, tree) ?: throw IllegalStateException("No receipt photos in the backup folder")
        val files = filesIn(context, tree, folder)
        val uri = files[ReceiptSync.backupName(name, true)] ?: files[name]
            ?: throw IllegalStateException("The receipt photo is not in the backup folder")
        val data = read(context, uri)
        return if (BackupCrypto.isEncrypted(data)) BackupCrypto.decrypt(data, null, AutoBackup.encryptionKey(context)) else data
    }

    /**
     * Copies the photos of [transactionPks] that this phone doesn't have. Returns how many, and how many
     * could not be opened without (another) password.
     */
    @Synchronized
    fun restore(context: Context, transactionPks: Set<String>, password: String?): Map<String, Int> {
        val tree = AutoBackup.treeUri(context) ?: throw IllegalStateException("No backup folder selected")
        val folder = findFolder(context, tree) ?: return mapOf("restored" to 0, "locked" to 0)
        val target = photos(context).apply { mkdirs() }
        val present = names(target).toMutableSet()
        present += names(File(target, "trash"))
        present += names(File(target, "deleted"))
        val keys = listOfNotNull(AutoBackup.encryptionKey(context)).toMutableList()
        var restored = 0
        val locked = HashSet<String>()
        for ((name, uri) in filesIn(context, tree, folder)) {
            val photo = ReceiptSync.photoName(name) ?: continue
            if (photo in present || Uri.decode(ReceiptSync.transactionOf(photo)) !in transactionPks) continue
            var data = read(context, uri)
            if (BackupCrypto.isEncrypted(data)) {
                try {
                    // Making a key takes about a second, and most photos share one
                    var key = keys.firstOrNull { BackupCrypto.isMadeWith(data, it) }
                    if (key == null && password != null) {
                        key = BackupCrypto.keyFor(data, password)
                    }
                    data = BackupCrypto.decrypt(data, null, key)
                    if (key != null && key !in keys) keys += key
                } catch (e: BackupCrypto.WrongPasswordException) {
                    locked += photo
                    continue
                }
            }
            val partial = File(target, "$photo.part")
            partial.writeBytes(data)
            check(partial.renameTo(File(target, photo))) { "Could not save a receipt photo" }
            present += photo
            restored++
        }
        return mapOf("restored" to restored, "locked" to (locked - present).size)
    }
}
