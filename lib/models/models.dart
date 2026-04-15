import 'package:flutter/material.dart';
import 'package:hive/hive.dart';

// ─── Enums ───────────────────────────────────────────────────────────────────

enum AiProvider {
  onDevice,
  claude,
  openai,
  gemini,
  moonshot,
  custom;

  String get displayName {
    switch (this) {
      case AiProvider.onDevice:
        return 'On-Device (Gemma 4)';
      case AiProvider.claude:
        return 'Claude (Anthropic)';
      case AiProvider.openai:
        return 'OpenAI GPT';
      case AiProvider.gemini:
        return 'Google Gemini';
      case AiProvider.moonshot:
        return 'Moonshot / Kimi';
      case AiProvider.custom:
        return 'Custom Endpoint';
    }
  }

  String get keyLabel {
    switch (this) {
      case AiProvider.onDevice:
        return 'No API key required';
      case AiProvider.claude:
        return 'Anthropic API Key (sk-ant-...)';
      case AiProvider.openai:
        return 'OpenAI API Key (sk-...)';
      case AiProvider.gemini:
        return 'Google AI API Key';
      case AiProvider.moonshot:
        return 'Moonshot API Key';
      case AiProvider.custom:
        return 'API Key (if required)';
    }
  }
}

enum MessageType {
  user,
  spirit,
  system,
}

enum EnergyReading {
  dormant,
  active,
  intense,
  overwhelming;

  Color get color {
    switch (this) {
      case EnergyReading.dormant:
        return const Color(0xFF4B5563);
      case EnergyReading.active:
        return const Color(0xFF065F46);
      case EnergyReading.intense:
        return const Color(0xFF92400E);
      case EnergyReading.overwhelming:
        return const Color(0xFF6B21A8);
    }
  }

  String get label {
    switch (this) {
      case EnergyReading.dormant:
        return 'Dormant';
      case EnergyReading.active:
        return 'Active';
      case EnergyReading.intense:
        return 'Intense';
      case EnergyReading.overwhelming:
        return 'Overwhelming';
    }
  }
}

// ─── PersonalizationContext ───────────────────────────────────────────────────

@HiveType(typeId: 0)
class PersonalizationContext {
  @HiveField(0)
  final String entityName;

  @HiveField(1)
  final String location;

  @HiveField(2)
  final String relationship;

  @HiveField(3)
  final String intent;

  const PersonalizationContext({
    required this.entityName,
    required this.location,
    required this.relationship,
    required this.intent,
  });

  PersonalizationContext copyWith({
    String? entityName,
    String? location,
    String? relationship,
    String? intent,
  }) {
    return PersonalizationContext(
      entityName: entityName ?? this.entityName,
      location: location ?? this.location,
      relationship: relationship ?? this.relationship,
      intent: intent ?? this.intent,
    );
  }

  Map<String, dynamic> toJson() => {
        'entityName': entityName,
        'location': location,
        'relationship': relationship,
        'intent': intent,
      };

  factory PersonalizationContext.fromJson(Map<String, dynamic> json) {
    return PersonalizationContext(
      entityName: json['entityName'] as String? ?? '',
      location: json['location'] as String? ?? '',
      relationship: json['relationship'] as String? ?? '',
      intent: json['intent'] as String? ?? '',
    );
  }

  factory PersonalizationContext.empty() {
    return const PersonalizationContext(
      entityName: '',
      location: '',
      relationship: '',
      intent: '',
    );
  }
}

// ─── AtmospherePreset ─────────────────────────────────────────────────────────

@HiveType(typeId: 1)
class AtmospherePreset {
  @HiveField(0)
  final String id;

  @HiveField(1)
  final String name;

  @HiveField(2)
  final String subtitle;

  @HiveField(3)
  final int iconCodePoint;

  @HiveField(4)
  final int accentColorValue;

  @HiveField(5)
  final int backgroundColorValue;

  @HiveField(6)
  final String audioTrack;

  @HiveField(7)
  final String atmosphericPromptHint;

  const AtmospherePreset({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.iconCodePoint,
    required this.accentColorValue,
    required this.backgroundColorValue,
    required this.audioTrack,
    required this.atmosphericPromptHint,
  });

  IconData get icon => IconData(iconCodePoint, fontFamily: 'MaterialIcons');
  Color get accentColor => Color(accentColorValue);
  Color get backgroundColor => Color(backgroundColorValue);

  static List<AtmospherePreset> defaults() {
    return [
      const AtmospherePreset(
        id: 'asylum',
        name: 'Abandoned Asylum',
        subtitle: 'cold corridors',
        iconCodePoint: 0xe1b7,
        accentColorValue: 0xFF6B21A8,
        backgroundColorValue: 0xFF0A0A0F,
        audioTrack: 'assets/audio/asylum_loop.mp3',
        atmosphericPromptHint:
            'You are in a cold, abandoned psychiatric asylum. The air smells of rust and old paint.',
      ),
      const AtmospherePreset(
        id: 'forest',
        name: 'Deep Forest',
        subtitle: 'ancient trees',
        iconCodePoint: 0xe3a7,
        accentColorValue: 0xFF065F46,
        backgroundColorValue: 0xFF0A0F0A,
        audioTrack: 'assets/audio/forest_loop.mp3',
        atmosphericPromptHint:
            'You are deep in an ancient forest at night. Wind moves through the canopy above.',
      ),
      const AtmospherePreset(
        id: 'house',
        name: 'Old House',
        subtitle: 'settling walls',
        iconCodePoint: 0xe318,
        accentColorValue: 0xFF92400E,
        backgroundColorValue: 0xFF0F0A08,
        audioTrack: 'assets/audio/house_loop.mp3',
        atmosphericPromptHint:
            'You are in an old house. The floorboards creak. Shadows gather in the corners.',
      ),
      const AtmospherePreset(
        id: 'void',
        name: 'The Void',
        subtitle: 'no place at all',
        iconCodePoint: 0xe1b5,
        accentColorValue: 0xFF1F2937,
        backgroundColorValue: 0xFF000000,
        audioTrack: 'assets/audio/void_loop.mp3',
        atmosphericPromptHint:
            'There is no place here. Only silence and the space between.',
      ),
    ];
  }

  AtmospherePreset copyWith({
    String? id,
    String? name,
    String? subtitle,
    int? iconCodePoint,
    int? accentColorValue,
    int? backgroundColorValue,
    String? audioTrack,
    String? atmosphericPromptHint,
  }) {
    return AtmospherePreset(
      id: id ?? this.id,
      name: name ?? this.name,
      subtitle: subtitle ?? this.subtitle,
      iconCodePoint: iconCodePoint ?? this.iconCodePoint,
      accentColorValue: accentColorValue ?? this.accentColorValue,
      backgroundColorValue: backgroundColorValue ?? this.backgroundColorValue,
      audioTrack: audioTrack ?? this.audioTrack,
      atmosphericPromptHint:
          atmosphericPromptHint ?? this.atmosphericPromptHint,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'subtitle': subtitle,
        'iconCodePoint': iconCodePoint,
        'accentColorValue': accentColorValue,
        'backgroundColorValue': backgroundColorValue,
        'audioTrack': audioTrack,
        'atmosphericPromptHint': atmosphericPromptHint,
      };

  factory AtmospherePreset.fromJson(Map<String, dynamic> json) {
    return AtmospherePreset(
      id: json['id'] as String? ?? 'void',
      name: json['name'] as String? ?? 'Unknown',
      subtitle: json['subtitle'] as String? ?? '',
      iconCodePoint: json['iconCodePoint'] as int? ?? 0xe1b5,
      accentColorValue: json['accentColorValue'] as int? ?? 0xFF1F2937,
      backgroundColorValue:
          json['backgroundColorValue'] as int? ?? 0xFF000000,
      audioTrack: json['audioTrack'] as String? ?? '',
      atmosphericPromptHint:
          json['atmosphericPromptHint'] as String? ?? '',
    );
  }
}

// ─── SessionConfig ────────────────────────────────────────────────────────────

@HiveType(typeId: 2)
class SessionConfig {
  @HiveField(0)
  final String sessionId;

  @HiveField(1)
  final PersonalizationContext personalization;

  @HiveField(2)
  final AtmospherePreset preset;

  @HiveField(3)
  final double responseFrequency;

  @HiveField(4)
  final double audioVolume;

  @HiveField(5)
  final DateTime startedAt;

  const SessionConfig({
    required this.sessionId,
    required this.personalization,
    required this.preset,
    required this.responseFrequency,
    required this.audioVolume,
    required this.startedAt,
  });

  SessionConfig copyWith({
    String? sessionId,
    PersonalizationContext? personalization,
    AtmospherePreset? preset,
    double? responseFrequency,
    double? audioVolume,
    DateTime? startedAt,
  }) {
    return SessionConfig(
      sessionId: sessionId ?? this.sessionId,
      personalization: personalization ?? this.personalization,
      preset: preset ?? this.preset,
      responseFrequency: responseFrequency ?? this.responseFrequency,
      audioVolume: audioVolume ?? this.audioVolume,
      startedAt: startedAt ?? this.startedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'sessionId': sessionId,
        'personalization': personalization.toJson(),
        'preset': preset.toJson(),
        'responseFrequency': responseFrequency,
        'audioVolume': audioVolume,
        'startedAt': startedAt.toIso8601String(),
      };

  factory SessionConfig.fromJson(Map<String, dynamic> json) {
    return SessionConfig(
      sessionId: json['sessionId'] as String? ?? '',
      personalization: PersonalizationContext.fromJson(
        (json['personalization'] as Map<String, dynamic>?) ?? {},
      ),
      preset: AtmospherePreset.fromJson(
        (json['preset'] as Map<String, dynamic>?) ?? {},
      ),
      responseFrequency:
          (json['responseFrequency'] as num?)?.toDouble() ?? 0.5,
      audioVolume: (json['audioVolume'] as num?)?.toDouble() ?? 0.7,
      startedAt: json['startedAt'] != null
          ? DateTime.parse(json['startedAt'] as String)
          : DateTime.now(),
    );
  }
}

// ─── SessionMessage ───────────────────────────────────────────────────────────

@HiveType(typeId: 3)
class SessionMessage {
  @HiveField(0)
  final String id;

  @HiveField(1)
  final MessageType type;

  @HiveField(2)
  final String content;

  @HiveField(3)
  final DateTime timestamp;

  @HiveField(4)
  final double sensorLevel;

  @HiveField(5)
  final bool isSignificant;

  const SessionMessage({
    required this.id,
    required this.type,
    required this.content,
    required this.timestamp,
    required this.sensorLevel,
    required this.isSignificant,
  });

  SessionMessage copyWith({
    String? id,
    MessageType? type,
    String? content,
    DateTime? timestamp,
    double? sensorLevel,
    bool? isSignificant,
  }) {
    return SessionMessage(
      id: id ?? this.id,
      type: type ?? this.type,
      content: content ?? this.content,
      timestamp: timestamp ?? this.timestamp,
      sensorLevel: sensorLevel ?? this.sensorLevel,
      isSignificant: isSignificant ?? this.isSignificant,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'content': content,
        'timestamp': timestamp.toIso8601String(),
        'sensorLevel': sensorLevel,
        'isSignificant': isSignificant,
      };

  factory SessionMessage.fromJson(Map<String, dynamic> json) {
    final typeName = json['type'] as String? ?? 'system';
    final messageType = MessageType.values.firstWhere(
      (e) => e.name == typeName,
      orElse: () => MessageType.system,
    );
    return SessionMessage(
      id: json['id'] as String? ?? '',
      type: messageType,
      content: json['content'] as String? ?? '',
      timestamp: json['timestamp'] != null
          ? DateTime.parse(json['timestamp'] as String)
          : DateTime.now(),
      sensorLevel: (json['sensorLevel'] as num?)?.toDouble() ?? 0.0,
      isSignificant: json['isSignificant'] as bool? ?? false,
    );
  }
}

// ─── SignificantMoment ────────────────────────────────────────────────────────

@HiveType(typeId: 6)
class SignificantMoment {
  @HiveField(0)
  final String messageId;

  @HiveField(1)
  final String quote;

  @HiveField(2)
  final DateTime timestamp;

  @HiveField(3)
  final String annotation;

  const SignificantMoment({
    required this.messageId,
    required this.quote,
    required this.timestamp,
    required this.annotation,
  });

  SignificantMoment copyWith({
    String? messageId,
    String? quote,
    DateTime? timestamp,
    String? annotation,
  }) {
    return SignificantMoment(
      messageId: messageId ?? this.messageId,
      quote: quote ?? this.quote,
      timestamp: timestamp ?? this.timestamp,
      annotation: annotation ?? this.annotation,
    );
  }

  Map<String, dynamic> toJson() => {
        'messageId': messageId,
        'quote': quote,
        'timestamp': timestamp.toIso8601String(),
        'annotation': annotation,
      };

  factory SignificantMoment.fromJson(Map<String, dynamic> json) {
    return SignificantMoment(
      messageId: json['messageId'] as String? ?? '',
      quote: json['quote'] as String? ?? '',
      timestamp: json['timestamp'] != null
          ? DateTime.parse(json['timestamp'] as String)
          : DateTime.now(),
      annotation: json['annotation'] as String? ?? '',
    );
  }
}

// ─── InvestigationReport ─────────────────────────────────────────────────────

@HiveType(typeId: 5)
class InvestigationReport {
  @HiveField(0)
  final String sessionId;

  @HiveField(1)
  final String narrativeSummary;

  @HiveField(2)
  final List<SignificantMoment> significantMoments;

  @HiveField(3)
  final EnergyReading energyReading;

  @HiveField(4)
  final DateTime generatedAt;

  const InvestigationReport({
    required this.sessionId,
    required this.narrativeSummary,
    required this.significantMoments,
    required this.energyReading,
    required this.generatedAt,
  });

  InvestigationReport copyWith({
    String? sessionId,
    String? narrativeSummary,
    List<SignificantMoment>? significantMoments,
    EnergyReading? energyReading,
    DateTime? generatedAt,
  }) {
    return InvestigationReport(
      sessionId: sessionId ?? this.sessionId,
      narrativeSummary: narrativeSummary ?? this.narrativeSummary,
      significantMoments: significantMoments ?? this.significantMoments,
      energyReading: energyReading ?? this.energyReading,
      generatedAt: generatedAt ?? this.generatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'sessionId': sessionId,
        'narrativeSummary': narrativeSummary,
        'significantMoments':
            significantMoments.map((m) => m.toJson()).toList(),
        'energyReading': energyReading.name,
        'generatedAt': generatedAt.toIso8601String(),
      };

  factory InvestigationReport.fromJson(Map<String, dynamic> json) {
    final energyName = json['energyReading'] as String? ?? 'dormant';
    final energy = EnergyReading.values.firstWhere(
      (e) => e.name == energyName,
      orElse: () => EnergyReading.dormant,
    );
    final momentsJson = (json['significantMoments'] as List<dynamic>?) ?? [];
    final List<SignificantMoment> moments = momentsJson
        .map((e) => SignificantMoment.fromJson(e as Map<String, dynamic>))
        .toList();
    return InvestigationReport(
      sessionId: json['sessionId'] as String? ?? '',
      narrativeSummary: json['narrativeSummary'] as String? ?? '',
      significantMoments: moments,
      energyReading: energy,
      generatedAt: json['generatedAt'] != null
          ? DateTime.parse(json['generatedAt'] as String)
          : DateTime.now(),
    );
  }
}

// ─── InvestigationSession ─────────────────────────────────────────────────────

@HiveType(typeId: 4)
class InvestigationSession {
  @HiveField(0)
  final String id;

  @HiveField(1)
  final SessionConfig config;

  @HiveField(2)
  final List<SessionMessage> messages;

  @HiveField(3)
  final DateTime endedAt;

  @HiveField(4)
  final InvestigationReport? report;

  const InvestigationSession({
    required this.id,
    required this.config,
    required this.messages,
    required this.endedAt,
    this.report,
  });

  Duration get duration => endedAt.difference(config.startedAt);

  InvestigationSession copyWith({
    String? id,
    SessionConfig? config,
    List<SessionMessage>? messages,
    DateTime? endedAt,
    InvestigationReport? report,
    bool clearReport = false,
  }) {
    return InvestigationSession(
      id: id ?? this.id,
      config: config ?? this.config,
      messages: messages ?? this.messages,
      endedAt: endedAt ?? this.endedAt,
      report: clearReport ? null : (report ?? this.report),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'config': config.toJson(),
        'messages': messages.map((m) => m.toJson()).toList(),
        'endedAt': endedAt.toIso8601String(),
        'report': report?.toJson(),
      };

  factory InvestigationSession.fromJson(Map<String, dynamic> json) {
    final messagesJson = (json['messages'] as List<dynamic>?) ?? [];
    final List<SessionMessage> msgs = messagesJson
        .map((e) => SessionMessage.fromJson(e as Map<String, dynamic>))
        .toList();
    return InvestigationSession(
      id: json['id'] as String? ?? '',
      config: SessionConfig.fromJson(
        (json['config'] as Map<String, dynamic>?) ?? {},
      ),
      messages: msgs,
      endedAt: json['endedAt'] != null
          ? DateTime.parse(json['endedAt'] as String)
          : DateTime.now(),
      report: json['report'] != null
          ? InvestigationReport.fromJson(
              json['report'] as Map<String, dynamic>)
          : null,
    );
  }
}

// ─── Hive TypeAdapters (hand-written — no build_runner) ───────────────────────

class PersonalizationContextAdapter
    extends TypeAdapter<PersonalizationContext> {
  @override
  final int typeId = 0;

  @override
  PersonalizationContext read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (var i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return PersonalizationContext(
      entityName: fields[0] as String? ?? '',
      location: fields[1] as String? ?? '',
      relationship: fields[2] as String? ?? '',
      intent: fields[3] as String? ?? '',
    );
  }

  @override
  void write(BinaryWriter writer, PersonalizationContext obj) {
    writer.writeByte(4);
    writer.writeByte(0);
    writer.write(obj.entityName);
    writer.writeByte(1);
    writer.write(obj.location);
    writer.writeByte(2);
    writer.write(obj.relationship);
    writer.writeByte(3);
    writer.write(obj.intent);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PersonalizationContextAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}

class AtmospherePresetAdapter extends TypeAdapter<AtmospherePreset> {
  @override
  final int typeId = 1;

  @override
  AtmospherePreset read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (var i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return AtmospherePreset(
      id: fields[0] as String? ?? '',
      name: fields[1] as String? ?? '',
      subtitle: fields[2] as String? ?? '',
      iconCodePoint: fields[3] as int? ?? 0xe1b5,
      accentColorValue: fields[4] as int? ?? 0xFF1F2937,
      backgroundColorValue: fields[5] as int? ?? 0xFF000000,
      audioTrack: fields[6] as String? ?? '',
      atmosphericPromptHint: fields[7] as String? ?? '',
    );
  }

  @override
  void write(BinaryWriter writer, AtmospherePreset obj) {
    writer.writeByte(8);
    writer.writeByte(0);
    writer.write(obj.id);
    writer.writeByte(1);
    writer.write(obj.name);
    writer.writeByte(2);
    writer.write(obj.subtitle);
    writer.writeByte(3);
    writer.write(obj.iconCodePoint);
    writer.writeByte(4);
    writer.write(obj.accentColorValue);
    writer.writeByte(5);
    writer.write(obj.backgroundColorValue);
    writer.writeByte(6);
    writer.write(obj.audioTrack);
    writer.writeByte(7);
    writer.write(obj.atmosphericPromptHint);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AtmospherePresetAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}

class SessionConfigAdapter extends TypeAdapter<SessionConfig> {
  @override
  final int typeId = 2;

  @override
  SessionConfig read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (var i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return SessionConfig(
      sessionId: fields[0] as String? ?? '',
      personalization: fields[1] as PersonalizationContext? ??
          PersonalizationContext.empty(),
      preset:
          fields[2] as AtmospherePreset? ?? AtmospherePreset.defaults().last,
      responseFrequency: fields[3] as double? ?? 0.5,
      audioVolume: fields[4] as double? ?? 0.7,
      startedAt: fields[5] as DateTime? ?? DateTime.now(),
    );
  }

  @override
  void write(BinaryWriter writer, SessionConfig obj) {
    writer.writeByte(6);
    writer.writeByte(0);
    writer.write(obj.sessionId);
    writer.writeByte(1);
    writer.write(obj.personalization);
    writer.writeByte(2);
    writer.write(obj.preset);
    writer.writeByte(3);
    writer.write(obj.responseFrequency);
    writer.writeByte(4);
    writer.write(obj.audioVolume);
    writer.writeByte(5);
    writer.write(obj.startedAt);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SessionConfigAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}

class MessageTypeAdapter extends TypeAdapter<MessageType> {
  @override
  final int typeId = 8;

  @override
  MessageType read(BinaryReader reader) {
    final index = reader.readByte();
    return MessageType.values[index.clamp(0, MessageType.values.length - 1)];
  }

  @override
  void write(BinaryWriter writer, MessageType obj) {
    writer.writeByte(obj.index);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MessageTypeAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}

class SessionMessageAdapter extends TypeAdapter<SessionMessage> {
  @override
  final int typeId = 3;

  @override
  SessionMessage read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (var i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return SessionMessage(
      id: fields[0] as String? ?? '',
      type: fields[1] as MessageType? ?? MessageType.system,
      content: fields[2] as String? ?? '',
      timestamp: fields[3] as DateTime? ?? DateTime.now(),
      sensorLevel: fields[4] as double? ?? 0.0,
      isSignificant: fields[5] as bool? ?? false,
    );
  }

  @override
  void write(BinaryWriter writer, SessionMessage obj) {
    writer.writeByte(6);
    writer.writeByte(0);
    writer.write(obj.id);
    writer.writeByte(1);
    writer.write(obj.type);
    writer.writeByte(2);
    writer.write(obj.content);
    writer.writeByte(3);
    writer.write(obj.timestamp);
    writer.writeByte(4);
    writer.write(obj.sensorLevel);
    writer.writeByte(5);
    writer.write(obj.isSignificant);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SessionMessageAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}

class SignificantMomentAdapter extends TypeAdapter<SignificantMoment> {
  @override
  final int typeId = 6;

  @override
  SignificantMoment read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (var i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return SignificantMoment(
      messageId: fields[0] as String? ?? '',
      quote: fields[1] as String? ?? '',
      timestamp: fields[2] as DateTime? ?? DateTime.now(),
      annotation: fields[3] as String? ?? '',
    );
  }

  @override
  void write(BinaryWriter writer, SignificantMoment obj) {
    writer.writeByte(4);
    writer.writeByte(0);
    writer.write(obj.messageId);
    writer.writeByte(1);
    writer.write(obj.quote);
    writer.writeByte(2);
    writer.write(obj.timestamp);
    writer.writeByte(3);
    writer.write(obj.annotation);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SignificantMomentAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}

class EnergyReadingAdapter extends TypeAdapter<EnergyReading> {
  @override
  final int typeId = 9;

  @override
  EnergyReading read(BinaryReader reader) {
    final index = reader.readByte();
    return EnergyReading.values[
        index.clamp(0, EnergyReading.values.length - 1)];
  }

  @override
  void write(BinaryWriter writer, EnergyReading obj) {
    writer.writeByte(obj.index);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is EnergyReadingAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}

class InvestigationReportAdapter extends TypeAdapter<InvestigationReport> {
  @override
  final int typeId = 5;

  @override
  InvestigationReport read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (var i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return InvestigationReport(
      sessionId: fields[0] as String? ?? '',
      narrativeSummary: fields[1] as String? ?? '',
      significantMoments:
          (fields[2] as List<dynamic>?)?.cast<SignificantMoment>() ?? [],
      energyReading:
          fields[3] as EnergyReading? ?? EnergyReading.dormant,
      generatedAt: fields[4] as DateTime? ?? DateTime.now(),
    );
  }

  @override
  void write(BinaryWriter writer, InvestigationReport obj) {
    writer.writeByte(5);
    writer.writeByte(0);
    writer.write(obj.sessionId);
    writer.writeByte(1);
    writer.write(obj.narrativeSummary);
    writer.writeByte(2);
    writer.write(obj.significantMoments);
    writer.writeByte(3);
    writer.write(obj.energyReading);
    writer.writeByte(4);
    writer.write(obj.generatedAt);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is InvestigationReportAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}

class InvestigationSessionAdapter extends TypeAdapter<InvestigationSession> {
  @override
  final int typeId = 4;

  @override
  InvestigationSession read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (var i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return InvestigationSession(
      id: fields[0] as String? ?? '',
      config: fields[1] as SessionConfig? ??
          SessionConfig(
            sessionId: '',
            personalization: PersonalizationContext.empty(),
            preset: AtmospherePreset.defaults().last,
            responseFrequency: 0.5,
            audioVolume: 0.7,
            startedAt: DateTime.now(),
          ),
      messages:
          (fields[2] as List<dynamic>?)?.cast<SessionMessage>() ?? [],
      endedAt: fields[3] as DateTime? ?? DateTime.now(),
      report: fields[4] as InvestigationReport?,
    );
  }

  @override
  void write(BinaryWriter writer, InvestigationSession obj) {
    writer.writeByte(5);
    writer.writeByte(0);
    writer.write(obj.id);
    writer.writeByte(1);
    writer.write(obj.config);
    writer.writeByte(2);
    writer.write(obj.messages);
    writer.writeByte(3);
    writer.write(obj.endedAt);
    writer.writeByte(4);
    writer.write(obj.report);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is InvestigationSessionAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}