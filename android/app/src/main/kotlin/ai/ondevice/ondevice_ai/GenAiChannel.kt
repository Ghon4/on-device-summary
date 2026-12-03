package ai.ondevice.ondevice_ai

import android.content.Context
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import androidx.core.content.ContextCompat
import com.google.common.util.concurrent.ListenableFuture
import com.google.mlkit.genai.common.DownloadCallback
import com.google.mlkit.genai.common.FeatureStatus
import com.google.mlkit.genai.common.GenAiException
import com.google.mlkit.genai.prompt.Generation
import com.google.mlkit.genai.prompt.GenerativeModel
import com.google.mlkit.genai.prompt.java.GenerativeModelFutures
import com.google.mlkit.genai.summarization.Summarization
import com.google.mlkit.genai.summarization.SummarizationRequest
import com.google.mlkit.genai.summarization.Summarizer
import com.google.mlkit.genai.summarization.SummarizerOptions
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executor

/**
 * Platform side of the `ondevice_ai/genai` channel.
 *
 * `status` answers one of available, downloadable, downloading or
 * unavailable for the two ML Kit features the app needs.
 * `online` answers whether the phone has a network a download could use.
 * `download` starts the system download of both features through ML Kit and
 * answers when both have finished, or with a `download_failed` error. While
 * it runs, it sends `downloadProgress` (a fraction from 0 to 1, or null while
 * the size is unknown) back to Dart. The app opens no connection for this;
 * the download is done by the system.
 * `summarize` takes `{text}` and answers `{summary, category}`, where the
 * summary comes from the summarization feature and the category from the
 * prompt model. All inference runs on the phone.
 */
class GenAiChannel(
    private val context: Context,
    messenger: BinaryMessenger,
) : MethodChannel.MethodCallHandler {

    private val executor: Executor = ContextCompat.getMainExecutor(context)
    private val channel = MethodChannel(messenger, CHANNEL)
    private var downloadRunning = false

    init {
        channel.setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "status" -> status(result)
            "online" -> result.success(isOnline())
            "download" -> download(result)
            "summarize" -> {
                val text = call.argument<String>("text")
                if (text.isNullOrBlank()) {
                    result.error("failed", "No text to summarize.", null)
                } else {
                    summarize(text, result)
                }
            }
            else -> result.notImplemented()
        }
    }

    private fun newSummarizer(): Summarizer {
        val options = SummarizerOptions.builder(context)
            .setInputType(SummarizerOptions.InputType.ARTICLE)
            .setOutputType(SummarizerOptions.OutputType.ONE_BULLET)
            .setLanguage(SummarizerOptions.Language.ENGLISH)
            .build()
        return Summarization.getClient(options)
    }

    private fun status(result: MethodChannel.Result) {
        val summarizer: Summarizer
        val model: GenerativeModel
        try {
            summarizer = newSummarizer()
            model = Generation.getClient()
        } catch (e: Exception) {
            result.success("unavailable")
            return
        }
        val prompt = GenerativeModelFutures.from(model)

        whenDone(summarizer.checkFeatureStatus(), onError = {
            close(summarizer, model)
            result.success("unavailable")
        }) { summaryStatus ->
            whenDone(prompt.checkStatus(), onError = {
                close(summarizer, model)
                result.success("unavailable")
            }) { promptStatus ->
                close(summarizer, model)
                result.success(combine(summaryStatus, promptStatus))
            }
        }
    }

    private fun combine(a: Int, b: Int): String {
        val all = listOf(a, b)
        return when {
            all.any { it == FeatureStatus.UNAVAILABLE } -> "unavailable"
            all.any { it == FeatureStatus.DOWNLOADING } -> "downloading"
            all.any { it == FeatureStatus.DOWNLOADABLE } -> "downloadable"
            all.all { it == FeatureStatus.AVAILABLE } -> "available"
            else -> "unavailable"
        }
    }

    private fun isOnline(): Boolean {
        val manager = context.getSystemService(Context.CONNECTIVITY_SERVICE)
            as? ConnectivityManager ?: return true
        val network = manager.activeNetwork ?: return false
        val capabilities = manager.getNetworkCapabilities(network) ?: return false
        return capabilities.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)
    }

    /**
     * Starts the download of every feature that is not ready yet and replies
     * once all of them have finished. Called from one tap, runs once, and
     * never retries on its own.
     */
    private fun download(result: MethodChannel.Result) {
        if (downloadRunning) {
            result.error("download_failed", "A download is already running.", null)
            return
        }
        val summarizer: Summarizer
        val model: GenerativeModel
        try {
            summarizer = newSummarizer()
            model = Generation.getClient()
        } catch (e: Exception) {
            result.error("download_failed", "On-device model is not available.", null)
            return
        }
        val prompt = GenerativeModelFutures.from(model)
        downloadRunning = true

        fun fail() {
            downloadRunning = false
            close(summarizer, model)
            result.error("download_failed", "The model download did not finish.", null)
        }

        whenDone(summarizer.checkFeatureStatus(), onError = { fail() }) { summaryStatus ->
            whenDone(prompt.checkStatus(), onError = { fail() }) { promptStatus ->
                val needed = mutableListOf<(DownloadCallback) -> Unit>()
                for ((status, start) in listOf<Pair<Int, (DownloadCallback) -> Unit>>(
                    summaryStatus to { cb -> summarizer.downloadFeature(cb) },
                    promptStatus to { cb -> prompt.download(cb) },
                )) {
                    if (status == FeatureStatus.UNAVAILABLE) {
                        fail()
                        return@whenDone
                    }
                    if (status != FeatureStatus.AVAILABLE) needed.add(start)
                }
                if (needed.isEmpty()) {
                    downloadRunning = false
                    close(summarizer, model)
                    result.success(null)
                    return@whenDone
                }
                val tracker = DownloadTracker(
                    count = needed.size,
                    onProgress = { fraction -> channel.invokeMethod("downloadProgress", fraction) },
                    onFinished = { failed ->
                        if (failed) {
                            fail()
                        } else {
                            downloadRunning = false
                            close(summarizer, model)
                            result.success(null)
                        }
                    },
                )
                needed.forEachIndexed { index, start -> start(tracker.callback(index)) }
            }
        }
    }

    /**
     * Folds the callbacks of several downloads into one fraction and one
     * finish. Every event is moved to the main thread first, so this class
     * needs no locking.
     */
    private inner class DownloadTracker(
        count: Int,
        private val onProgress: (Double?) -> Unit,
        private val onFinished: (failed: Boolean) -> Unit,
    ) {
        private val total = LongArray(count)
        private val received = LongArray(count)
        private var remaining = count
        private var anyFailed = false

        fun callback(index: Int): DownloadCallback = object : DownloadCallback {
            override fun onDownloadStarted(bytesToDownload: Long) {
                executor.execute {
                    total[index] = bytesToDownload
                    report()
                }
            }

            override fun onDownloadProgress(totalBytesDownloaded: Long) {
                executor.execute {
                    received[index] = totalBytesDownloaded
                    report()
                }
            }

            override fun onDownloadCompleted() {
                executor.execute { finish(failed = false) }
            }

            override fun onDownloadFailed(e: GenAiException) {
                executor.execute { finish(failed = true) }
            }
        }

        private fun report() {
            val sum = total.sum()
            if (total.all { it > 0 } && sum > 0) {
                onProgress((received.sum().toDouble() / sum).coerceIn(0.0, 1.0))
            } else {
                onProgress(null)
            }
        }

        private fun finish(failed: Boolean) {
            if (failed) anyFailed = true
            remaining -= 1
            if (remaining == 0) onFinished(anyFailed)
        }
    }

    private fun summarize(text: String, result: MethodChannel.Result) {
        val summarizer: Summarizer
        val model: GenerativeModel
        try {
            summarizer = newSummarizer()
            model = Generation.getClient()
        } catch (e: Exception) {
            result.error("unavailable", "On-device model is not available.", null)
            return
        }
        val prompt = GenerativeModelFutures.from(model)

        fun fail(e: Throwable) {
            close(summarizer, model)
            result.error("failed", "On-device inference failed.", null)
        }

        whenDone(summarizer.checkFeatureStatus(), onError = ::fail) { status ->
            if (status != FeatureStatus.AVAILABLE) {
                close(summarizer, model)
                result.error("unavailable", "On-device model is not ready.", null)
                return@whenDone
            }
            val request = SummarizationRequest.builder(text).build()
            whenDone(summarizer.runInference(request), onError = ::fail) { summaryResult ->
                val summary = cleanBullet(summaryResult.summary)
                // The category is secondary. If the prompt model fails, the
                // summary is still returned and the category parses to other.
                whenDone(
                    prompt.generateContent(categoryPrompt(text)),
                    onError = {
                        close(summarizer, model)
                        result.success(mapOf("summary" to summary, "category" to null))
                    },
                ) { response ->
                    val category = response.candidates.firstOrNull()?.text
                    close(summarizer, model)
                    result.success(mapOf("summary" to summary, "category" to category))
                }
            }
        }
    }

    private fun categoryPrompt(text: String): String =
        "Classify the note below into exactly one category from this list: " +
            "work, personal, idea, other. Answer with that single word only.\n\n" +
            "Note:\n$text"

    private fun cleanBullet(raw: String): String =
        raw.trim().trimStart('•', '-', '*', ' ').trim()

    private fun close(summarizer: Summarizer, model: GenerativeModel) {
        try {
            summarizer.close()
        } catch (_: Exception) {
        }
        try {
            model.close()
        } catch (_: Exception) {
        }
    }

    private fun <T> whenDone(
        future: ListenableFuture<T>,
        onError: (Throwable) -> Unit,
        onSuccess: (T) -> Unit,
    ) {
        future.addListener({
            val value = try {
                future.get()
            } catch (e: Throwable) {
                onError(e)
                return@addListener
            }
            onSuccess(value)
        }, executor)
    }

    companion object {
        const val CHANNEL = "ondevice_ai/genai"
    }
}
