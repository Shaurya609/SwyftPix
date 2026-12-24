package expo.modules.swyftpixmedia

import android.content.Intent
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.util.Base64
import androidx.core.content.FileProvider
import expo.modules.kotlin.modules.Module
import expo.modules.kotlin.modules.ModuleDefinition
import expo.modules.kotlin.functions.Queues
import org.json.JSONObject
import java.io.File
import java.net.URL
import java.net.HttpURLConnection
import java.security.KeyFactory
import java.security.MessageDigest
import java.security.Signature
import java.security.spec.X509EncodedKeySpec

class SwyftPixUpdateModule : Module() {
  private val context get() = requireNotNull(appContext.reactContext)
  private val base = "https://github.com/Shaurya609/SwyftPix/releases/"
  private val allowedHosts = setOf("github.com", "release-assets.githubusercontent.com", "objects.githubusercontent.com")
  private data class Release(val version: Long, val label: String, val bytes: Long, val sha: String, val tag: String)
  override fun definition() = ModuleDefinition {
    Name("SwyftPixUpdate")
    AsyncFunction("check") {
      val latest = loadRelease()
      mapOf("available" to (latest != null && latest.version > installedVersion()), "version" to latest?.label.orEmpty())
    }
    Function("canInstall") { canInstall() }
    Function("openInstallSettings") {
      val intent = Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:" + context.packageName))
        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
      context.startActivity(intent)
    }
    AsyncFunction("install") { selected: String -> installUpdate(selected) }.runOnQueue(Queues.DEFAULT)
  }

  private fun canInstall(): Boolean =
    Build.VERSION.SDK_INT < 26 || context.packageManager.canRequestPackageInstalls()

  private class AssetNotFound : java.io.IOException()

  private fun stream(url: String, block: (java.io.InputStream) -> Unit) {
    var current = URL(url)
    repeat(6) {
      require(current.protocol == "https" && current.host in allowedHosts && current.userInfo == null && current.port == -1)
      val c = current.openConnection() as HttpURLConnection
      try {
        c.instanceFollowRedirects = false
        c.connectTimeout = 10_000
        c.readTimeout = 30_000
        when (c.responseCode) {
          301, 302, 303, 307, 308 -> current = URL(current, requireNotNull(c.getHeaderField("Location")))
          200 -> { c.inputStream.use(block); return }
          404 -> throw AssetNotFound()
          else -> error("The GitHub update feed is unavailable.")
        }
      } finally { c.disconnect() }
    }
    error("Too many update redirects.")
  }

  private fun readLimited(url: String, limit: Int): ByteArray {
    val out = java.io.ByteArrayOutputStream()
    stream(url) { input ->
      val buf = ByteArray(4096)
      while (true) {
        val n = input.read(buf)
        if (n < 0) break
        require(out.size() + n <= limit) { "Update metadata is too large." }
        out.write(buf, 0, n)
      }
    }
    return out.toByteArray()
  }

  private fun loadRelease(): Release? {
    val keyText = try { context.assets.open("swyftpix-update-public-key.b64").bufferedReader().use { it.readText() } }
      catch (_: java.io.IOException) { error("The signed update channel is not configured in this build.") }
    val key = KeyFactory.getInstance("RSA").generatePublic(X509EncodedKeySpec(Base64.decode(keyText, Base64.DEFAULT)))
    val body = try { readLimited(base + "latest/download/update.json", 16384) }
      catch (_: AssetNotFound) { return null }
    val signature = Base64.decode(readLimited(base + "latest/download/update.sig", 4096), Base64.DEFAULT)
    require(Signature.getInstance("SHA256withRSA").apply { initVerify(key); update(body) }.verify(signature)) {
      "Update metadata failed signature verification."
    }
    val manifest = JSONObject(body.toString(Charsets.UTF_8))
    require(manifest.getString("packageName") == context.packageName)
    val release = Release(manifest.getLong("versionCode"), manifest.getString("versionName"),
      manifest.getLong("bytes"), manifest.getString("sha256"), manifest.getString("tag"))
    require(release.version > 0 && release.bytes in 1..536870912 &&
      release.sha.matches(Regex("[0-9a-f]{64}")) && release.tag.matches(Regex("v[0-9]+\\.[0-9]+\\.[0-9]+")) &&
      release.label.matches(Regex("[0-9]+\\.[0-9]+\\.[0-9]+")))
    return release
  }

  @Suppress("DEPRECATION")
  private fun version(info: PackageInfo): Long = if (Build.VERSION.SDK_INT >= 28) info.longVersionCode else info.versionCode.toLong()
  @Suppress("DEPRECATION")
  private fun installedVersion(): Long = version(context.packageManager.getPackageInfo(context.packageName, 0))

  @Synchronized
  @Suppress("DEPRECATION")
  private fun installUpdate(selected: String) {
    require(canInstall()) { "Allow installs from SwyftPix in Android Settings and try again." }
    val release = checkNotNull(loadRelease()) { "No update has been published." }
    require(release.label == selected) { "The release changed. Check for updates again." }
    require(release.version > installedVersion()) { "No newer update is available." }
    val dir = File(context.cacheDir, "swyft-updates").apply { mkdirs() }
    require(dir.usableSpace > release.bytes)
    val temp = File.createTempFile("pending-", ".apk", dir)
    var installerStarted = false
    try {
      val digest = MessageDigest.getInstance("SHA-256")
      var count = 0L
      temp.outputStream().use { out ->
        stream(base + "download/" + release.tag + "/SwyftPix.apk") { input ->
          val buf = ByteArray(65536)
          while (true) {
            val n = input.read(buf)
            if (n < 0) break
            count += n
            require(count <= release.bytes)
            digest.update(buf, 0, n)
            out.write(buf, 0, n)
          }
        }
      }
      val hash = digest.digest().joinToString("") { "%02x".format(it.toInt() and 255) }
      require(count == release.bytes && hash == release.sha) { "APK failed integrity verification." }
      val flags = if (Build.VERSION.SDK_INT >= 28) PackageManager.GET_SIGNING_CERTIFICATES else PackageManager.GET_SIGNATURES
      val pm = context.packageManager
      val apk = requireNotNull(pm.getPackageArchiveInfo(temp.absolutePath, flags))
      val installed = pm.getPackageInfo(context.packageName, flags)
      fun signers(info: PackageInfo): Set<String> =
        (if (Build.VERSION.SDK_INT >= 28) info.signingInfo?.apkContentsSigners else info.signatures)
          ?.map { Base64.encodeToString(it.toByteArray(), Base64.NO_WRAP) }?.toSet().orEmpty()
      val trusted = signers(installed)
      require(apk.packageName == context.packageName && version(apk) == release.version &&
        release.version > version(installed) && trusted.isNotEmpty() && signers(apk) == trusted) {
        "APK does not match the installed app or signing identity."
      }
      val uri = FileProvider.getUriForFile(context, context.packageName + ".swyftupdates", temp)
      val intent = Intent(Intent.ACTION_VIEW).setDataAndType(uri, "application/vnd.android.package-archive")
        .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
      context.startActivity(intent)
      installerStarted = true
      dir.listFiles()?.filter { it != temp && it.name.startsWith("pending-") && it.name.endsWith(".apk") }
        ?.forEach { it.delete() }
    } finally { if (!installerStarted) temp.delete() }
  }
}

class SwyftPixUpdateFileProvider : androidx.core.content.FileProvider()
