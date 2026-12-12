package com.GoSoftware.coinly

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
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
            if (call.method !in listOf("recognize", "recognizeBlock", "recognizeReceiptLayout", "detectCodes")) {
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
                        else recognize(context, bitmap, call.method),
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

    private fun recognize(context: Context, bitmap: Bitmap, method: String): String {
        val enhance = method == "recognizeReceiptLayout"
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
            if (method != "recognize") engine.pageSegMode = TessBaseAPI.PageSegMode.PSM_SINGLE_BLOCK
            engine.setImage(input)
            return engine.utF8Text
        } finally {
            engine.recycle()
            if (enhance) input.recycle()
        }
    }

    private fun enhanceReceipt(bitmap: Bitmap): Bitmap {
        val scale = minOf((1400f / bitmap.width).coerceIn(1f, 2.5f),
            3400f / maxOf(bitmap.width, bitmap.height))
        val width = (bitmap.width * scale).toInt().coerceAtLeast(1)
        val height = (bitmap.height * scale).toInt().coerceAtLeast(1)
        val output = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
        Canvas(output).drawBitmap(bitmap, null, Rect(0, 0, width, height),
            Paint(Paint.FILTER_BITMAP_FLAG))

        // Keep only luminance and a rolling window of column sums. A full
        // integral image would require another 32 MB on a 2400 x 3400 photo.
        val gray = ByteArray(width * height)
        val row = IntArray(width)
        for (y in 0 until height) {
            output.getPixels(row, 0, width, 0, y, width, 1)
            for (x in row.indices) {
                val c = row[x]
                gray[y * width + x] = ((77 * (c shr 16 and 255) +
                    150 * (c shr 8 and 255) + 29 * (c and 255)) shr 8).toByte()
            }
        }
        fun lum(i: Int) = gray[i].toInt() and 255
        val radius = (width / 32).coerceIn(18, 72)
        val columns = IntArray(width)
        fun addRow(y: Int, sign: Int) {
            for (x in row.indices) columns[x] += sign * lum(y * width + x)
        }
        for (y in 0 until minOf(radius, height)) addRow(y, 1)
        for (y in 0 until height) {
            if (y + radius < height) addRow(y + radius, 1)
            if (y > radius) addRow(y - radius - 1, -1)
            val rows = minOf(height, y + radius + 1) - maxOf(0, y - radius)
            var sum = 0
            for (x in 0 until minOf(radius, width)) sum += columns[x]
            for (x in row.indices) {
                if (x + radius < width) sum += columns[x + radius]
                if (x > radius) sum -= columns[x - radius - 1]
                val count = minOf(width, x + radius + 1) - maxOf(0, x - radius)
                val background = sum / (rows * count)
                val i = y * width + x
                val ink = lum(i)
                val edge = if (x in 1 until width - 1 && y in 1 until height - 1)
                    ink - (lum(i - 1) + lum(i + 1) + lum(i - width) + lum(i + width)) / 4
                else 0
                val value = (250 + 4 * (ink - background) + 2 * edge).coerceIn(0, 255)
                row[x] = -0x1000000 or (value * 0x010101)
            }
            output.setPixels(row, 0, width, 0, y, width, 1)
        }
        return output
    }
}
