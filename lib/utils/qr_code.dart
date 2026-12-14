/// Normgerechter QR-Code-Encoder (ISO/IEC 18004) in reinem Dart.
///
/// Byte-Modus, Fehlerkorrektur-Stufe M, Versionen 1–6 (bis 106 Bytes), mit
/// Finder-/Timing-/Alignment-Patterns, Reed-Solomon über GF(256), Format-Info
/// (BCH) und automatischer Maskenwahl nach den vier Strafregeln.
class QrCode {
  QrCode._(this.version, this.mask, this._modules);

  /// Kodiert [text] (UTF-8). Wirft [ArgumentError], wenn er zu lang ist.
  factory QrCode.encode(String text) {
    final data = _utf8(text);
    var version = 0;
    for (var v = 1; v <= _maxVersion; v++) {
      if (data.length + 2 <= _dataCapacity(v)) {
        version = v;
        break;
      }
    }
    if (version == 0) {
      throw ArgumentError('Text für QR-Version 1–$_maxVersion zu lang.');
    }
    final codewords = _interleave(_dataCodewords(data, version), version);
    return _build(version, codewords);
  }

  static const int _maxVersion = 6;
  static const List<int> _eccPerBlock = [0, 10, 16, 26, 18, 24, 16];
  static const List<int> _blocks = [0, 1, 1, 1, 2, 2, 4];

  final int version;
  final int mask;
  final List<List<bool>> _modules;

  int get size => version * 4 + 17;

  /// `true` = dunkles Modul (Spalte [x], Zeile [y]).
  bool isDark(int x, int y) =>
      x >= 0 && y >= 0 && x < size && y < size && _modules[y][x];

  static List<int> _utf8(String text) {
    final out = <int>[];
    for (final rune in text.runes) {
      if (rune < 0x80) {
        out.add(rune);
      } else if (rune < 0x800) {
        out
          ..add(0xC0 | (rune >> 6))
          ..add(0x80 | (rune & 0x3F));
      } else if (rune < 0x10000) {
        out
          ..add(0xE0 | (rune >> 12))
          ..add(0x80 | ((rune >> 6) & 0x3F))
          ..add(0x80 | (rune & 0x3F));
      } else {
        out
          ..add(0xF0 | (rune >> 18))
          ..add(0x80 | ((rune >> 12) & 0x3F))
          ..add(0x80 | ((rune >> 6) & 0x3F))
          ..add(0x80 | (rune & 0x3F));
      }
    }
    return out;
  }

  static int _rawModules(int v) {
    var result = (16 * v + 128) * v + 64;
    if (v >= 2) {
      final numAlign = v ~/ 7 + 2;
      result -= (25 * numAlign - 10) * numAlign - 55;
    }
    return result;
  }

  static int _dataCapacity(int v) =>
      _rawModules(v) ~/ 8 - _eccPerBlock[v] * _blocks[v];

  static List<int> _alignPositions(int v) {
    if (v == 1) return const <int>[];
    final numAlign = v ~/ 7 + 2;
    final step = (v * 8 + numAlign * 3 + 5) ~/ (numAlign * 4 - 4) * 2;
    final result = <int>[6];
    var pos = v * 4 + 10;
    while (result.length < numAlign) {
      result.insert(1, pos);
      pos -= step;
    }
    return result;
  }

  static List<int> _dataCodewords(List<int> data, int v) {
    final bits = <int>[];
    void put(int value, int count) {
      for (var i = count - 1; i >= 0; i--) {
        bits.add((value >> i) & 1);
      }
    }

    final capacityBits = _dataCapacity(v) * 8;
    put(0x4, 4); // Byte-Modus
    put(data.length, 8);
    for (final b in data) {
      put(b, 8);
    }
    final terminator = capacityBits - bits.length;
    put(0, terminator < 4 ? terminator : 4);
    while (bits.length % 8 != 0) {
      bits.add(0);
    }
    final codewords = <int>[];
    for (var i = 0; i < bits.length; i += 8) {
      var value = 0;
      for (var j = 0; j < 8; j++) {
        value = (value << 1) | bits[i + j];
      }
      codewords.add(value);
    }
    var pad = 0xEC;
    while (codewords.length < _dataCapacity(v)) {
      codewords.add(pad);
      pad ^= 0xEC ^ 0x11;
    }
    return codewords;
  }

  static int _gfMul(int x, int y) {
    var z = 0;
    for (var i = 7; i >= 0; i--) {
      z = (z << 1) ^ ((z >> 7) * 0x11D);
      z ^= ((y >> i) & 1) * x;
    }
    return z & 0xFF;
  }

  static List<int> _divisor(int degree) {
    final result = List<int>.filled(degree, 0);
    result[degree - 1] = 1;
    var root = 1;
    for (var i = 0; i < degree; i++) {
      for (var j = 0; j < degree; j++) {
        result[j] = _gfMul(result[j], root);
        if (j + 1 < degree) result[j] ^= result[j + 1];
      }
      root = _gfMul(root, 0x02);
    }
    return result;
  }

  static List<int> _remainder(List<int> data, List<int> divisor) {
    final result = List<int>.filled(divisor.length, 0);
    for (final b in data) {
      final factor = b ^ result[0];
      for (var i = 0; i < result.length - 1; i++) {
        result[i] = result[i + 1];
      }
      result[result.length - 1] = 0;
      for (var i = 0; i < divisor.length; i++) {
        result[i] ^= _gfMul(divisor[i], factor);
      }
    }
    return result;
  }

  /// Teilt in Blöcke, ergänzt Reed-Solomon-Bytes und verschränkt die Blöcke.
  static List<int> _interleave(List<int> data, int v) {
    final numBlocks = _blocks[v];
    final eccLen = _eccPerBlock[v];
    final rawCodewords = _rawModules(v) ~/ 8;
    final numShort = numBlocks - rawCodewords % numBlocks;
    final shortLen = rawCodewords ~/ numBlocks;
    final divisor = _divisor(eccLen);
    final blocks = <List<int>>[];
    var k = 0;
    for (var i = 0; i < numBlocks; i++) {
      final len = shortLen - eccLen + (i < numShort ? 0 : 1);
      final dat = List<int>.of(data.sublist(k, k + len));
      k += len;
      final ecc = _remainder(dat, divisor);
      if (i < numShort) dat.add(0); // Platzhalter, wird beim Verschränken übersprungen
      blocks.add(<int>[...dat, ...ecc]);
    }
    final result = <int>[];
    for (var i = 0; i < blocks[0].length; i++) {
      for (var j = 0; j < numBlocks; j++) {
        if (i != shortLen - eccLen || j >= numShort) result.add(blocks[j][i]);
      }
    }
    return result;
  }

  static QrCode _build(int v, List<int> codewords) {
    final size = v * 4 + 17;
    final modules = List.generate(size, (_) => List<bool>.filled(size, false));
    final isFunction =
        List.generate(size, (_) => List<bool>.filled(size, false));

    void setFunction(int x, int y, bool dark) {
      modules[y][x] = dark;
      isFunction[y][x] = true;
    }

    for (var i = 0; i < size; i++) {
      setFunction(6, i, i.isEven);
      setFunction(i, 6, i.isEven);
    }
    for (final c in <List<int>>[
      [3, 3],
      [size - 4, 3],
      [3, size - 4],
    ]) {
      for (var dy = -4; dy <= 4; dy++) {
        for (var dx = -4; dx <= 4; dx++) {
          final dist = dx.abs() > dy.abs() ? dx.abs() : dy.abs();
          final x = c[0] + dx;
          final y = c[1] + dy;
          if (x >= 0 && x < size && y >= 0 && y < size) {
            setFunction(x, y, dist != 2 && dist != 4);
          }
        }
      }
    }
    final align = _alignPositions(v);
    final last = align.length - 1;
    for (var i = 0; i < align.length; i++) {
      for (var j = 0; j < align.length; j++) {
        if ((i == 0 && j == 0) || (i == 0 && j == last) || (i == last && j == 0)) {
          continue;
        }
        for (var dy = -2; dy <= 2; dy++) {
          for (var dx = -2; dx <= 2; dx++) {
            final dist = dx.abs() > dy.abs() ? dx.abs() : dy.abs();
            setFunction(align[i] + dx, align[j] + dy, dist != 1);
          }
        }
      }
    }

    // Format-Info (ECC M = 0b00) für die gewählte Maske.
    void drawFormat(int maskId) {
      var rem = maskId;
      for (var i = 0; i < 10; i++) {
        rem = (rem << 1) ^ ((rem >> 9) * 0x537);
      }
      final bits = ((maskId << 10) | rem) ^ 0x5412;
      bool bit(int i) => ((bits >> i) & 1) != 0;
      for (var i = 0; i <= 5; i++) {
        setFunction(8, i, bit(i));
      }
      setFunction(8, 7, bit(6));
      setFunction(8, 8, bit(7));
      setFunction(7, 8, bit(8));
      for (var i = 9; i < 15; i++) {
        setFunction(14 - i, 8, bit(i));
      }
      for (var i = 0; i < 8; i++) {
        setFunction(size - 1 - i, 8, bit(i));
      }
      for (var i = 8; i < 15; i++) {
        setFunction(8, size - 15 + i, bit(i));
      }
      setFunction(8, size - 8, true);
    }

    drawFormat(0);

    var bitIndex = 0;
    for (var right = size - 1; right >= 1; right -= 2) {
      if (right == 6) right = 5;
      for (var vert = 0; vert < size; vert++) {
        for (var j = 0; j < 2; j++) {
          final x = right - j;
          final upward = ((right + 1) & 2) == 0;
          final y = upward ? size - 1 - vert : vert;
          if (!isFunction[y][x] && bitIndex < codewords.length * 8) {
            modules[y][x] =
                ((codewords[bitIndex >> 3] >> (7 - (bitIndex & 7))) & 1) != 0;
            bitIndex++;
          }
        }
      }
    }

    bool invert(int maskId, int x, int y) {
      switch (maskId) {
        case 0:
          return (x + y) % 2 == 0;
        case 1:
          return y % 2 == 0;
        case 2:
          return x % 3 == 0;
        case 3:
          return (x + y) % 3 == 0;
        case 4:
          return (x ~/ 3 + y ~/ 2) % 2 == 0;
        case 5:
          return x * y % 2 + x * y % 3 == 0;
        case 6:
          return (x * y % 2 + x * y % 3) % 2 == 0;
        default:
          return ((x + y) % 2 + x * y % 3) % 2 == 0;
      }
    }

    void applyMask(int maskId) {
      for (var y = 0; y < size; y++) {
        for (var x = 0; x < size; x++) {
          if (!isFunction[y][x] && invert(maskId, x, y)) {
            modules[y][x] = !modules[y][x];
          }
        }
      }
    }

    int penalty() {
      var result = 0;
      const finderA = '10111010000';
      const finderB = '00001011101';
      for (var pass = 0; pass < 2; pass++) {
        for (var a = 0; a < size; a++) {
          final line = StringBuffer();
          var run = 1;
          for (var b = 0; b < size; b++) {
            final cur = pass == 0 ? modules[a][b] : modules[b][a];
            line.write(cur ? '1' : '0');
            if (b > 0) {
              final prev = pass == 0 ? modules[a][b - 1] : modules[b - 1][a];
              if (cur == prev) {
                run++;
                if (run == 5) {
                  result += 3;
                } else if (run > 5) {
                  result++;
                }
              } else {
                run = 1;
              }
            }
          }
          final text = line.toString();
          for (var q = 0; q + 11 <= size; q++) {
            final part = text.substring(q, q + 11);
            if (part == finderA || part == finderB) result += 40;
          }
        }
      }
      for (var y = 0; y < size - 1; y++) {
        for (var x = 0; x < size - 1; x++) {
          final c = modules[y][x];
          if (c == modules[y][x + 1] &&
              c == modules[y + 1][x] &&
              c == modules[y + 1][x + 1]) {
            result += 3;
          }
        }
      }
      var dark = 0;
      for (final row in modules) {
        for (final cell in row) {
          if (cell) dark++;
        }
      }
      final total = size * size;
      final k = ((dark * 20 - total * 10).abs() + total - 1) ~/ total - 1;
      return result + k * 10;
    }

    var bestMask = 0;
    var bestPenalty = 1 << 30;
    for (var m = 0; m < 8; m++) {
      applyMask(m);
      drawFormat(m);
      final p = penalty();
      if (p < bestPenalty) {
        bestPenalty = p;
        bestMask = m;
      }
      applyMask(m);
    }
    applyMask(bestMask);
    drawFormat(bestMask);
    return QrCode._(v, bestMask, modules);
  }
}
