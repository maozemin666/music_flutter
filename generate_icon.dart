/// 生成应用图标: 1024x1024 音乐主题 PNG, 纯 Dart 实现, 无外部依赖.
/// 运行: dart run generate_icon.dart
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'dart:convert';

const size = 1024;
final output = File('assets${Platform.pathSeparator}app_icon.png');

/// 简单的纯 Dart PNG 编码器 (只支持 RGBA → PNG).
class PngEncoder {
  static Uint8List encode(Uint8List rgba, int width, int height) {
    final buf = BytesBuilder();

    // PNG signature
    buf.add([137, 80, 78, 71, 13, 10, 26, 10]);

    // IHDR chunk
    final ihdrData = _writeIHDR(width, height);
    _writeChunk(buf, 'IHDR', ihdrData);

    // IDAT chunk (raw RGBA → zlib-compressed scanlines)
    final raw = _rgbaToPngRaw(rgba, width, height);
    final compressed = _zlibCompress(raw);
    _writeChunk(buf, 'IDAT', compressed);

    // IEND chunk
    _writeChunk(buf, 'IEND', Uint8List(0));

    return buf.takeBytes();
  }

  static Uint8List _writeIHDR(int w, int h) {
    final b = BytesBuilder();
    _writeUint32(b, w);
    _writeUint32(b, h);
    b.addByte(8);  // bit depth
    b.addByte(6);  // color type (RGBA)
    b.addByte(0);  // compression
    b.addByte(0);  // filter
    b.addByte(0);  // interlace
    return b.takeBytes();
  }

  static Uint8List _rgbaToPngRaw(Uint8List rgba, int w, int h) {
    final b = BytesBuilder();
    for (int y = 0; y < h; y++) {
      b.addByte(0); // filter: none
      final rowStart = y * w * 4;
      b.add(rgba.sublist(rowStart, rowStart + w * 4));
    }
    return b.takeBytes();
  }

  /// 极简 zlib 压缩 (无压缩存储, 带 zlib 头)
  static Uint8List _zlibCompress(Uint8List data) {
    // DEFLATE: 无压缩块
    final blocks = <int>[];
    int pos = 0;
    while (pos < data.length) {
      final chunkLen = min(65535, data.length - pos);
      final isLast = (pos + chunkLen >= data.length);
      blocks.add(isLast ? 1 : 0); // BFINAL
      // BTYPE=00 (no compression)
      blocks.addAll(_uint16le(chunkLen));
      blocks.addAll(_uint16le(chunkLen ^ 0xFFFF)); // ones' complement
      blocks.addAll(data.sublist(pos, pos + chunkLen));
      pos += chunkLen;
    }

    // zlib wrapper: CMF=0x78 FLG=0x01
    final compressed = Uint8List.fromList(blocks);
    final adler = _adler32(data);

    final out = BytesBuilder();
    out.addByte(0x78); // CMF: deflate, window=32K
    out.addByte(0x01); // FLG: check bits
    out.add(compressed);
    _writeUint32(out, adler); // Adler-32 big-endian
    return out.takeBytes();
  }

  static int _adler32(Uint8List data) {
    int a = 1, b = 0;
    for (int byte in data) {
      a = (a + byte) % 65521;
      b = (b + a) % 65521;
    }
    return (b << 16) | a;
  }

  static void _writeChunk(BytesBuilder buf, String type, Uint8List data) {
    _writeUint32(buf, data.length);
    buf.add(type.codeUnits);
    buf.add(data);
    final crc = _crc32(type.codeUnits + data);
    _writeUint32(buf, crc);
  }

  static int _crc32(List<int> data) {
    int crc = 0xFFFFFFFF;
    for (int byte in data) {
      crc ^= byte;
      for (int j = 0; j < 8; j++) {
        crc = (crc >> 1) ^ ((crc & 1) != 0 ? 0xEDB88320 : 0);
      }
    }
    return crc ^ 0xFFFFFFFF;
  }

  static void _writeUint32(BytesBuilder buf, int value) {
    buf.addByte((value >> 24) & 0xFF);
    buf.addByte((value >> 16) & 0xFF);
    buf.addByte((value >> 8) & 0xFF);
    buf.addByte(value & 0xFF);
  }

  static List<int> _uint16le(int value) {
    return [value & 0xFF, (value >> 8) & 0xFF];
  }
}

/// 渐变填充
void fillGradient(Uint8List pixels) {
  for (int y = 0; y < size; y++) {
    final ratio = y / size;
    final r = (41 + (103 - 41) * ratio).round();
    final g = (98 + (58 - 98) * ratio).round();
    final b = (255 + (180 - 255) * ratio).round();
    for (int x = 0; x < size; x++) {
      final i = (y * size + x) * 4;
      pixels[i] = r;
      pixels[i + 1] = g;
      pixels[i + 2] = b;
      pixels[i + 3] = 255;
    }
  }
}

/// 圆角遮罩
void applyRoundMask(Uint8List pixels, int radius) {
  for (int y = 0; y < size; y++) {
    for (int x = 0; x < size; x++) {
      double dx = 0, dy = 0;
      if (x < radius && y < radius) {
        dx = (radius - x - 0.5).toDouble();
        dy = (radius - y - 0.5).toDouble();
      } else if (x >= size - radius && y < radius) {
        dx = (x - (size - radius) + 0.5).toDouble();
        dy = (radius - y - 0.5).toDouble();
      } else if (x < radius && y >= size - radius) {
        dx = (radius - x - 0.5).toDouble();
        dy = (y - (size - radius) + 0.5).toDouble();
      } else if (x >= size - radius && y >= size - radius) {
        dx = (x - (size - radius) + 0.5).toDouble();
        dy = (y - (size - radius) + 0.5).toDouble();
      } else {
        continue;
      }
      final dist = sqrt(dx * dx + dy * dy);
      if (dist > radius) {
        final i = (y * size + x) * 4 + 3;
        pixels[i] = 0;
      } else if (dist > radius - 1.5) {
        // Anti-alias edge
        final alpha = ((radius - dist) * 255).clamp(0, 255).toInt();
        final i = (y * size + x) * 4 + 3;
        pixels[i] = alpha;
      }
    }
  }
}

/// 绘制半透明圆形装饰
void drawCircle(
    Uint8List pixels, double cx, double cy, double r, int ra, int ga, int ba,
    int alpha) {
  for (int y = max(0, (cy - r).ceil()); y < min(size, (cy + r).ceil()); y++) {
    for (int x = max(0, (cx - r).ceil()); x < min(size, (cx + r).ceil()); x++) {
      final dx = x - cx, dy = y - cy;
      if (dx * dx + dy * dy <= r * r) {
        final i = (y * size + x) * 4;
        // Alpha blend
        final a = alpha / 255.0;
        final ia = 1.0 - a;
        pixels[i] = (pixels[i] * ia + ra * a).round();
        pixels[i + 1] = (pixels[i + 1] * ia + ga * a).round();
        pixels[i + 2] = (pixels[i + 2] * ia + ba * a).round();
      }
    }
  }
}

/// 绘制实心椭圆
void fillEllipse(
    Uint8List pixels, double cx, double cy, double rx, double ry, int r,
    int g, int b, int a) {
  for (int py = max(0, (cy - ry).ceil());
      py < min(size, (cy + ry).ceil());
      py++) {
    for (int px = max(0, (cx - rx).ceil());
        px < min(size, (cx + rx).ceil());
        px++) {
      final dx = (px - cx) / rx, dy = (py - cy) / ry;
      if (dx * dx + dy * dy <= 1.0) {
        final i = (py * size + px) * 4;
        final fa = a / 255.0;
        final ia = 1.0 - fa;
        pixels[i] = (pixels[i] * ia + r * fa).round();
        pixels[i + 1] = (pixels[i + 1] * ia + g * fa).round();
        pixels[i + 2] = (pixels[i + 2] * ia + b * fa).round();
        pixels[i + 3] = min(255, pixels[i + 3] + a).clamp(0, 255);
      }
    }
  }
}

/// 绘制矩形
void fillRect(Uint8List pixels, double x1, double y1, double x2, double y2,
    int r, int g, int b, int a) {
  final ix1 = x1.round().clamp(0, size - 1);
  final iy1 = y1.round().clamp(0, size - 1);
  final ix2 = x2.round().clamp(0, size - 1);
  final iy2 = y2.round().clamp(0, size - 1);
  for (int py = iy1; py <= iy2; py++) {
    for (int px = ix1; px <= ix2; px++) {
      final i = (py * size + px) * 4;
      final fa = a / 255.0;
      final ia = 1.0 - fa;
      pixels[i] = (pixels[i] * ia + r * fa).round();
      pixels[i + 1] = (pixels[i + 1] * ia + g * fa).round();
      pixels[i + 2] = (pixels[i + 2] * ia + b * fa).round();
      pixels[i + 3] = min(255, pixels[i + 3] + a).clamp(0, 255);
    }
  }
}

/// 绘制三角形
void fillTriangle(Uint8List pixels, List<double> pts, int r, int g, int b,
    int a) {
  // Bounding box
  double minX = pts[0], maxX = pts[0], minY = pts[1], maxY = pts[1];
  for (int i = 0; i < pts.length; i += 2) {
    if (pts[i] < minX) minX = pts[i];
    if (pts[i] > maxX) maxX = pts[i];
    if (pts[i + 1] < minY) minY = pts[i + 1];
    if (pts[i + 1] > maxY) maxY = pts[i + 1];
  }
  for (int py = max(0, minY.floor()); py < min(size, maxY.ceil()); py++) {
    for (int px = max(0, minX.floor()); px < min(size, maxX.ceil()); px++) {
      if (_pointInTriangle(px.toDouble(), py.toDouble(), pts)) {
        final i = (py * size + px) * 4;
        final fa = a / 255.0;
        final ia = 1.0 - fa;
        pixels[i] = (pixels[i] * ia + r * fa).round();
        pixels[i + 1] = (pixels[i + 1] * ia + g * fa).round();
        pixels[i + 2] = (pixels[i + 2] * ia + b * fa).round();
        pixels[i + 3] = min(255, pixels[i + 3] + a).clamp(0, 255);
      }
    }
  }
}

bool _pointInTriangle(double px, double py, List<double> pts) {
  final x1 = pts[0], y1 = pts[1];
  final x2 = pts[2], y2 = pts[3];
  final x3 = pts[4], y3 = pts[5];
  final d1 = (px - x2) * (y1 - y2) - (x1 - x2) * (py - y2);
  final d2 = (px - x3) * (y2 - y3) - (x2 - x3) * (py - y3);
  final d3 = (px - x1) * (y3 - y1) - (x3 - x1) * (py - y1);
  return (d1 >= 0 && d2 >= 0 && d3 >= 0) || (d1 <= 0 && d2 <= 0 && d3 <= 0);
}

/// 绘制单个八分音符
void drawNote(Uint8List pixels, double x, double y, double scale, int r, int g,
    int b, int a) {
  // 符头
  fillEllipse(pixels, x, y, scale * 0.52, scale * 0.5, r, g, b, a);
  // 符干
  fillRect(pixels, x + scale * 0.2, y - scale * 2.0, x + scale * 0.45, y, r, g,
      b, a);
  // 旗子
  fillTriangle(pixels, [
    x + scale * 0.45, y - scale * 2.0,
    x + scale * 0.45 + scale * 0.9, y - scale * 2.0 + scale * 0.7,
    x + scale * 0.45, y - scale * 2.0 + scale * 0.4,
  ], r, g, b, a);
  // 高光
  fillEllipse(pixels, x - scale * 0.05, y - scale * 0.2, scale * 0.25,
      scale * 0.2, 255, 255, 255, 60);
}

void main() {
  final pixels = Uint8List(size * size * 4);

  // 1. 蓝紫渐变背景
  fillGradient(pixels);

  // 2. 圆角
  applyRoundMask(pixels, 180);

  // 3. 装饰圆
  drawCircle(pixels, size * 0.8, size * 0.05, size * 0.28, 255, 255, 255, 25);
  drawCircle(pixels, size * 0.1, size * 0.9, size * 0.28, 255, 255, 255, 20);

  // 4. 音符
  final noteScale = size * 0.16;
  final cx = size * 0.42;
  final cy = size * 0.55;
  drawNote(pixels, cx - noteScale * 0.15, cy + noteScale * 0.15, noteScale, 255,
      255, 255, 240);
  drawNote(pixels, cx + noteScale * 1.0, cy + noteScale * 0.15, noteScale * 0.9,
      255, 255, 255, 150);

  // 5. 底部文字 "QQ 音乐" — 用像素绘制简单文字 (太大太复杂, 保持简洁)
  // 这里简化: 仅保留音符作为主视觉, 不强制加文字

  // 编码为 PNG 并保存
  Directory(output.parent.path).createSync(recursive: true);
  final png = PngEncoder.encode(pixels, size, size);
  output.writeAsBytesSync(png);
  print('Icon saved to: ${output.absolute.path}');
}
