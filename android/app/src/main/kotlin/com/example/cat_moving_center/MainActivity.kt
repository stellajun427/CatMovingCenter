package com.example.cat_moving_center

import android.media.AudioAttributes
import android.media.SoundPool
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var pool: SoundPool? = null
    private val sounds = HashMap<String, Int>()

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Tells the game where it may keep its save file.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "cat_moving_center/storage")
            .setMethodCallHandler { call, result ->
                if (call.method == "filesDir") {
                    result.success(filesDir.absolutePath)
                } else {
                    result.notImplemented()
                }
            }
        // Short sound effects (button clicks, meows...).
        loadSounds()
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "cat_moving_center/sound")
            .setMethodCallHandler { call, result ->
                if (call.method == "play") {
                    val name = call.argument<String>("name")
                    val volume = (call.argument<Double>("volume") ?: 1.0).toFloat()
                    val rate = (call.argument<Double>("rate") ?: 1.0).toFloat()
                    val id = sounds[name]
                    if (id != null) pool?.play(id, volume, volume, 1, 0, rate)
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }
    }

    private fun loadSounds() {
        if (pool != null) return
        val attrs = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_GAME)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()
        val p = SoundPool.Builder().setMaxStreams(6).setAudioAttributes(attrs).build()
        pool = p
        val files = mapOf(
            "click" to R.raw.sfx_click,
            "pop" to R.raw.sfx_pop,
            "coin" to R.raw.sfx_coin,
            "win" to R.raw.sfx_win,
            "fail" to R.raw.sfx_fail,
            "load" to R.raw.sfx_load,
            "meow1" to R.raw.sfx_meow1,
            "meow2" to R.raw.sfx_meow2,
            "meow3" to R.raw.sfx_meow3,
        )
        for ((name, res) in files) sounds[name] = p.load(this, res, 1)
    }

    override fun onDestroy() {
        pool?.release()
        pool = null
        sounds.clear()
        super.onDestroy()
    }
}
