package de.dukennstmich030.viceberry

import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioTrack
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Native Wiedergabe der im Speicher erzeugten Retro-Synth-WAV (PCM 16-Bit, Mono)
 * für das Vice-FM Radio. Gegenstück zu `lib/services/vice_synth_backend_stub.dart`.
 *
 * Methoden des MethodChannels `viceberry/synth`:
 *  - load {wav: ByteArray, sampleRate: Int}  lädt die Passage als Endlosschleife
 *  - play / pause / setVolume {volume: Double} / dispose
 */
class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null
    private var track: AudioTrack? = null
    private var volume = 0.7f

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).also {
            it.setMethodCallHandler(::onMethodCall)
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        channel?.setMethodCallHandler(null)
        channel = null
        releaseTrack()
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onPause() {
        // Hintergrund: Ton anhalten, der Nutzer startet Vice-FM bei Bedarf neu.
        track?.takeIf { it.playState == AudioTrack.PLAYSTATE_PLAYING }?.pause()
        super.onPause()
    }

    override fun onDestroy() {
        releaseTrack()
        super.onDestroy()
    }

    private fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "load" -> {
                    val wav = call.argument<ByteArray>("wav")
                    val sampleRate = call.argument<Int>("sampleRate") ?: DEFAULT_SAMPLE_RATE
                    if (wav == null) {
                        result.error("synth", "wav fehlt", null)
                        return
                    }
                    load(wav, sampleRate)
                    result.success(null)
                }
                "play" -> {
                    track?.play()
                    result.success(null)
                }
                "pause" -> {
                    track?.pause()
                    result.success(null)
                }
                "setVolume" -> {
                    volume = (call.argument<Double>("volume") ?: 0.7).toFloat().coerceIn(0f, 1f)
                    track?.setVolume(volume)
                    result.success(null)
                }
                "dispose" -> {
                    releaseTrack()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        } catch (e: Exception) {
            releaseTrack()
            result.error("synth", e.message, null)
        }
    }

    /** Sucht den `data`-Chunk der WAV-Datei (nach `RIFF`/`fmt `). */
    private fun findDataChunk(wav: ByteArray): Pair<Int, Int> {
        var pos = 12
        while (pos + 8 <= wav.size) {
            val size = (wav[pos + 4].toInt() and 0xFF) or
                ((wav[pos + 5].toInt() and 0xFF) shl 8) or
                ((wav[pos + 6].toInt() and 0xFF) shl 16) or
                ((wav[pos + 7].toInt() and 0xFF) shl 24)
            if (wav[pos] == 'd'.code.toByte() && wav[pos + 1] == 'a'.code.toByte() &&
                wav[pos + 2] == 't'.code.toByte() && wav[pos + 3] == 'a'.code.toByte()
            ) {
                val start = pos + 8
                return Pair(start, minOf(size, wav.size - start))
            }
            pos += 8 + size + (size and 1)
        }
        throw IllegalArgumentException("Kein data-Chunk in der WAV-Datei")
    }

    private fun load(wav: ByteArray, sampleRate: Int) {
        releaseTrack()
        val (offset, rawLength) = findDataChunk(wav)
        val length = rawLength - (rawLength % 2)
        require(length > 0) { "Leere WAV-Daten" }

        val newTrack = AudioTrack.Builder()
            .setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_MEDIA)
                    .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                    .build()
            )
            .setAudioFormat(
                AudioFormat.Builder()
                    .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                    .setSampleRate(sampleRate)
                    .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                    .build()
            )
            .setBufferSizeInBytes(length)
            .setTransferMode(AudioTrack.MODE_STATIC)
            .build()

        try {
            val written = newTrack.write(wav, offset, length)
            check(written == length) { "AudioTrack.write lieferte $written statt $length" }
            newTrack.setLoopPoints(0, length / 2, -1)
            newTrack.setVolume(volume)
        } catch (e: Exception) {
            newTrack.release()
            throw e
        }
        track = newTrack
    }

    private fun releaseTrack() {
        track?.let {
            try {
                it.stop()
            } catch (_: IllegalStateException) {
                // Track war nie gestartet – release genügt.
            }
            it.release()
        }
        track = null
    }

    companion object {
        private const val CHANNEL = "viceberry/synth"
        private const val DEFAULT_SAMPLE_RATE = 22050
    }
}
