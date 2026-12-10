// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'shlok.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class ShlokAdapter extends TypeAdapter<Shlok> {
  @override
  final int typeId = 6;

  @override
  Shlok read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return Shlok(
      id: fields[0] as String,
      number: fields[1] as int,
      titleDevanagari: fields[2] as String,
      titleRoman: fields[3] as String,
      textDevanagari: fields[4] as String,
      textRoman: fields[5] as String,
      deity: fields[6] as String,
      genre: fields[7] as String,
      keywords: (fields[8] as List).cast<String>(),
      firstLineDevanagari: fields[9] as String,
      firstLineRoman: fields[10] as String,
      sourceBook: fields[11] as String?,
      sourceAuthor: fields[12] as String?,
      sourcePublisher: fields[13] as String?,
      sourceYear: fields[14] as String?,
      sourcePage: fields[15] as int?,
      updatedAt: fields[16] as int,
      meaningDevanagari: fields[17] as String?,
      youtubeUrl: fields[18] as String?,
      sourceUrl: fields[19] as String?,
      sourceLicense: fields[20] as String?,
      lang: fields[21] as String,
    );
  }

  @override
  void write(BinaryWriter writer, Shlok obj) {
    writer
      ..writeByte(22)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.number)
      ..writeByte(2)
      ..write(obj.titleDevanagari)
      ..writeByte(3)
      ..write(obj.titleRoman)
      ..writeByte(4)
      ..write(obj.textDevanagari)
      ..writeByte(5)
      ..write(obj.textRoman)
      ..writeByte(6)
      ..write(obj.deity)
      ..writeByte(7)
      ..write(obj.genre)
      ..writeByte(8)
      ..write(obj.keywords)
      ..writeByte(9)
      ..write(obj.firstLineDevanagari)
      ..writeByte(10)
      ..write(obj.firstLineRoman)
      ..writeByte(11)
      ..write(obj.sourceBook)
      ..writeByte(12)
      ..write(obj.sourceAuthor)
      ..writeByte(13)
      ..write(obj.sourcePublisher)
      ..writeByte(14)
      ..write(obj.sourceYear)
      ..writeByte(15)
      ..write(obj.sourcePage)
      ..writeByte(16)
      ..write(obj.updatedAt)
      ..writeByte(17)
      ..write(obj.meaningDevanagari)
      ..writeByte(18)
      ..write(obj.youtubeUrl)
      ..writeByte(19)
      ..write(obj.sourceUrl)
      ..writeByte(20)
      ..write(obj.sourceLicense)
      ..writeByte(21)
      ..write(obj.lang);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ShlokAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
