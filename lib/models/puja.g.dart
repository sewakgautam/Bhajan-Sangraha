// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'puja.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class PujaAdapter extends TypeAdapter<Puja> {
  @override
  final int typeId = 4;

  @override
  Puja read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return Puja(
      id: fields[0] as String,
      order: fields[1] as int,
      nameDevanagari: fields[2] as String,
      subtitleDevanagari: fields[3] as String,
      icon: fields[4] as String,
      contentJson: fields[5] as String,
      updatedAt: fields[6] as int,
      audioJson: fields[7] as String?,
      category: fields[8] as String?,
      keywords: (fields[9] as List?)?.cast<String>(),
    );
  }

  @override
  void write(BinaryWriter writer, Puja obj) {
    writer
      ..writeByte(10)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.order)
      ..writeByte(2)
      ..write(obj.nameDevanagari)
      ..writeByte(3)
      ..write(obj.subtitleDevanagari)
      ..writeByte(4)
      ..write(obj.icon)
      ..writeByte(5)
      ..write(obj.contentJson)
      ..writeByte(6)
      ..write(obj.updatedAt)
      ..writeByte(7)
      ..write(obj.audioJson)
      ..writeByte(8)
      ..write(obj.category)
      ..writeByte(9)
      ..write(obj.keywords);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PujaAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
