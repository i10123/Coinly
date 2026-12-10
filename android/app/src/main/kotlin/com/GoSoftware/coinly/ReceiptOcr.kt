package com.GoSoftware.coinly

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.ColorMatrixColorFilter
import android.graphics.ImageDecoder
import android.graphics.Paint
import android.graphics.Rect
import android.os.Build
import com.googlecode.tesseract.android.TessBaseAPI
import com.google.zxing.BinaryBitmap
import com.google.zxing.DecodeHintType
import com.google.zxing.MultiFormatReader
import com.google.zxing.RGBLuminanceSource
import com.google.zxing.ReaderException
import com.google.zxing.common.HybridBinarizer
import com.google.zxing.multi.qrcode.QRCodeMultiReader
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMethodCodec
import java.io.File

internal object ReceiptOcr {
    private val languages = listOf("rus", "bel", "eng")

    fun register(context: Context, messenger: BinaryMessenger) {
        MethodChannel(
            messenger,
            "coinly/receipt_ocr",
            StandardMethodCodec.INSTANCE,
            messenger.makeBackgroundTaskQueue(),
        ).setMethodCallHandler { call, result ->
            if (call.method !in listOf("recognize", "recognizeReceiptLayout", "detectCodes")) {
                result.notImplemented()
                return@setMethodCallHandler
            }
            val path = call.arguments as? String
            if (path.isNullOrBlank()) {
                result.error("receipt_ocr", "Missing image path", null)
                return@setMethodCallHandler
            }
            try {
                val bitmap = decode(File(path))
                try {
                    result.success(
                        if (call.method == "detectCodes") detectCodes(bitmap)
                        else recognize(context, bitmap, call.method == "recognizeReceiptLayout"),
                    )
                } finally {
                    bitmap.recycle()
                }
            } catch (_: Exception) {
                result.error("receipt_ocr", "Could not read receipt", null)
            }
        }
    }

    private fun decode(file: File): Bitmap =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            ImageDecoder.decodeBitmap(ImageDecoder.createSource(file)) { decoder, _, _ ->
                decoder.allocator = ImageDecoder.ALLOCATOR_SOFTWARE
            }
        } else {
            checkNotNull(BitmapFactory.decodeFile(file.path))
        }

    private fun detectCodes(bitmap: Bitmap): List<String> {
        val width = bitmap.width
        val height = bitmap.height
        val pixels = IntArray(width * height)
        bitmap.getPixels(pixels, 0, width, 0, 0, width, height)
        val image = BinaryBitmap(HybridBinarizer(RGBLuminanceSource(width, height, pixels)))
        try {
            val codes = QRCodeMultiReader().decodeMultiple(image).map { it.text }
            if (codes.isNotEmpty()) return codes
        } catch (_: ReaderException) {
            // Fall back to the single-code reader, which also handles product barcodes.
        }
        return try {
            listOf(MultiFormatReader().decode(image, mapOf(DecodeHintType.TRY_HARDER to true)).text)
        } catch (_: ReaderException) {
            emptyList()
        }
    }

    private fun recognize(context: Context, bitmap: Bitmap, enhance: Boolean): String {
        val directory = File(context.noBackupFilesDir, "receipt-ocr-4.1.0")
        val tessdata = File(directory, "tessdata")
        check(tessdata.isDirectory || tessdata.mkdirs())
        for (language in languages) {
            val model = File(tessdata, "$language.traineddata")
            if (model.isFile) continue
            val pending = File(tessdata, "$language.tmp")
            context.assets.open("tessdata/${model.name}").use { asset ->
                pending.outputStream().use { asset.copyTo(it) }
            }
            check(pending.renameTo(model))
        }

        val input = if (enhance) enhanceReceipt(bitmap) else bitmap
        val engine = TessBaseAPI()
        try {
            check(engine.init(directory.path, languages.joinToString("+")))
            if (enhance) engine.pageSegMode = TessBaseAPI.PageSegMode.PSM_SINGLE_BLOCK
            engine.setImage(input)
            return engine.utF8Text
        } finally {
            engine.recycle()
            if (enhance) input.recycle()
        }
    }

    private fun enhanceReceipt(bitmap: Bitmap): Bitmap {
        val scale = (1100f / bitmap.width).coerceIn(1f, 2f)
        val width = (bitmap.width * scale).toInt()
        val height = (bitmap.height * scale).toInt()
        val output = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
        val paint = Paint(Paint.FILTER_BITMAP_FLAG).apply {
            colorFilter = ColorMatrixColorFilter(floatArrayOf(
                .32f, .80f, .13f, 0f, -23f,
                .32f, .80f, .13f, 0f, -23f,
                .32f, .80f, .13f, 0f, -23f,
                0f, 0f, 0f, 1f, 0f,
            ))
        }
        Canvas(output).drawBitmap(bitmap, null, Rect(0, 0, width, height), paint)
        return output
    }
}
