package ai.ondevice.ondevice_ai

import android.content.Context
import androidx.core.content.ContextCompat
import com.google.common.util.concurrent.ListenableFuture
import com.google.mlkit.genai.common.FeatureStatus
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
 * `summarize` takes `{text}` and answers `{summary, category}`, where the
 * summary comes from the summarization feature and the category from the
 * prompt model. All inference runs on the phone.
 */
class GenAiChannel(
    private val context: Context,
    messenger: BinaryMessenger,
) : MethodChannel.MethodCallHandler {

    private val executor: Executor = ContextCompat.getMainExecutor(context)

    init {
        MethodChannel(messenger, CHANNEL).setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "status" -> status(result)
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
