// Copyright (c) 2021 - 2026 Buijs Software
//
// Licensed under the Apache License, Version 2.0 (the "License"); you may not use this file except in compliance with
// the License. You may obtain a copy of the License at
//
//     http://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software distributed under the License is distributed on
// an "AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied. See the License for the
// specific language governing permissions and limitations under the License.

import 'package:meta/meta.dart';

/// An exact number, kept as text: a number with a fraction or an exponent, such as `12.50` or `1e3`, or the bound of
/// a constraint, such as `minimum: 0`.
///
/// A `double` cannot hold every decimal exactly, and `int64` and `decimal` values must not pass through binary
/// floating point (K2.1). So a generator that writes a default or a bound into code should take [text] as it is,
/// and use [toDouble] only where an approximation does no harm.
///
/// The text is exact but not always the original spelling: a fraction or an exponent keeps the digits as written,
/// while a hexadecimal or octal integer such as `0x10` becomes its decimal digits, `16`. A `double` from a map made
/// in Dart becomes its shortest text.
final class DecimalNumber {
  static final _parts = RegExp(r'^([-+]?)(\d*)\.?(\d*)(?:[eE]([-+]?\d+))?$');
  static final _leadingZeros = RegExp(r'^0+');
  static final _trailingZeros = RegExp(r'0+$');

  /// The most digits an `int` can have.
  static const _intDigits = 19;

  /// The number as text, such as `12.50`.
  final String text;

  /// Internal: only this library makes a number, from the digits it read, so that [text] is always a valid number.
  @internal
  const DecimalNumber(this.text);

  /// The nearest `double`, for when an exact value does not matter.
  ///
  /// It is [double.nan] when [text] is not a number, which can only happen to a number this library did not make.
  double toDouble() => double.tryParse(text) ?? double.nan;

  /// The integer this number equals, such as 50 for `50.0` or `5e1`, or null when it has a fraction or does not fit
  /// an `int`.
  int? toInt() {
    final parts = _parts.firstMatch(text);
    if (parts == null) {
      return null;
    }

    final digits = '${parts.group(2)}${parts.group(3)}';
    final withoutTrailing = digits.replaceFirst(_trailingZeros, '');
    final significant = withoutTrailing.replaceFirst(_leadingZeros, '');
    if (significant.isEmpty) {
      return digits.isEmpty ? null : 0;
    }

    final exponent = int.tryParse(parts.group(4) ?? '0');
    if (exponent == null) {
      return null;
    }

    // Beyond this bound the number has more digits than an int can hold, or a fraction; within it, no sum below
    // overflows.
    final bound = text.length + _intDigits;
    if (exponent > bound || exponent < -bound) {
      return null;
    }

    // The number of zeros after the significant digits; when it is negative, some of those digits are a fraction.
    final zeros = exponent - parts.group(3)!.length + digits.length - withoutTrailing.length;
    if (zeros < 0) {
      return null;
    }

    if (significant.length + zeros > _intDigits) {
      return null;
    }

    return int.tryParse('${parts.group(1)}$significant${'0' * zeros}');
  }

  @override
  bool operator ==(Object other) => other is DecimalNumber && other.text == text;

  @override
  int get hashCode => text.hashCode;

  @override
  String toString() => text;
}
