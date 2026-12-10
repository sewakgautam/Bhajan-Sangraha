// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'mantra.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class MantraAdapter extends TypeAdapter<Mantra> {
  @override
  final int typeId = 5;

  @override
  Mantra read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return Mantra(
      id: fields[0] as String,
      order: fields[1] as int,
      deity: fields[2] as String,
      deityDevanagari: fields[3] as String,
      titleDevanagari: fields[4] as String,
      titleRoman: fields[5] as String,
      textDevanagari: fields[6] as String,
      textRoman: fields[7] as String,
      meaningDevanagari: fields[8] as String,
      japCount: fields[9] as int,
      bestTime: fields[10] as String,
      benefit: fields[11] as String,
      updatedAt: fields[12] as int,
      youtubeUrl: fields[13] as String,
    );
  }

  @override
  void write(BinaryWriter writer, Mantra obj) {
    writer
      ..writeByte(14)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.order)
      ..writeByte(2)
      ..write(obj.deity)
      ..writeByte(3)
      ..write(obj.deityDevanagari)
      ..writeByte(4)
      ..write(obj.titleDevanagari)
      ..writeByte(5)
      ..write(obj.titleRoman)
      ..writeByte(6)
      ..write(obj.textDevanagari)
      ..writeByte(7)
      ..write(obj.textRoman)
      ..writeByte(8)
      ..write(obj.meaningDevanagari)
      ..writeByte(9)
      ..write(obj.japCount)
      ..writeByte(10)
      ..write(obj.bestTime)
      ..writeByte(11)
      ..write(obj.benefit)
      ..writeByte(12)
      ..write(obj.updatedAt)
      ..writeByte(13)
      ..write(obj.youtubeUrl);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MantraAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
