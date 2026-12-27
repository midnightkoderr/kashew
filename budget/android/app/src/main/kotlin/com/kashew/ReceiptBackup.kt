package com.kashew

import android.content.Context
import android.net.Uri
import android.provider.DocumentsContract
import android.util.Base64
import android.util.Log
import java.io.File

/** Keeps a copy of the receipt photos in the backup folder. The app's side is lib/struct/receiptStore.dart */
object ReceiptBackup {
    private const val TAG = "KashewReceipts"
    private const val FOLDER = "imported-receipts"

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

    /** Throws when it did not work. What is already copied is not copied again the next time */
    @Synchronized
    fun sync(context: Context, tree: Uri, key: BackupCrypto.Key?) {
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
            var data = context.contentResolver.openInputStream(uri)?.use { it.readBytes() } ?: continue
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
