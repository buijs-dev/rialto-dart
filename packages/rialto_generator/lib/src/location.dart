/// Where an element of a contract or a source document is: a file, a position in it when known, and a JSON Pointer.
class Location {
  const Location(this.file, {this.line, this.column, this.pointer = ''});

  final String file;
  final int? line;
  final int? column;
  final String pointer;

  @override
  String toString() {
    final name = file.split('/').last;
    final position = line != null ? ':$line:${column ?? 1}' : '';
    final path = pointer.isNotEmpty ? ' #$pointer' : '';
    return '$name$position$path';
  }
}
