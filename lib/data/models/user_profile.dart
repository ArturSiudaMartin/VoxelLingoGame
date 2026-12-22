import 'avatar.dart';

/// Which language the learner is studying. Adding a language means adding a
/// value here plus a content folder under `assets/content/<code>/`.
enum LearningLanguage {
  spanish('es', 'Spanish', 'es-ES', 'Spain'),
  swedish('sv', 'Swedish', 'sv-SE', 'Sweden'),
  german('de', 'German', 'de-DE', 'Germany', isAvailable: false);

  const LearningLanguage(
    this.code,
    this.englishName,
    this.bcp47,
    this.countryName, {
    this.isAvailable = true,
  });

  /// Short code used for content folder names: `assets/content/es/...`
  final String code;
  final String englishName;

  /// Locale tag handed to the TTS/STT providers.
  final String bcp47;
  final String countryName;

  /// False until the language's content folder is authored. Shown in the
  /// pickers as "Coming soon" rather than hidden, so learners can see what's
  /// on the way.
  final bool isAvailable;

  /// Key used by the flag and map code, e.g. 'spain'.
  String get countryId => countryName.toLowerCase();

  static LearningLanguage fromCode(String code) => values.firstWhere(
    (l) => l.code == code,
    orElse: () => LearningLanguage.spanish,
  );
}

/// The learner's level, set by the placement exam and used to pace
/// conversations. Follows the official six-band CEFR scale, plus one bucket
/// below it: `beginner` is for someone who skips the exam outright and has
/// never studied the language, which A1 (a real, if small, foothold) doesn't
/// cover. `label` is what we show the user; `cefrHint` is the scale's own
/// name for the band.
enum ProficiencyLevel {
  beginner('beginner', 'Beginner', 'below A1'),
  a1('a1', 'A1', 'Breakthrough'),
  a2('a2', 'A2', 'Waystage'),
  b1('b1', 'B1', 'Threshold'),
  b2('b2', 'B2', 'Vantage'),
  c1('c1', 'C1', 'Advanced'),
  c2('c2', 'C2', 'Mastery');

  const ProficiencyLevel(this.id, this.label, this.cefrHint);

  final String id;
  final String label;
  final String cefrHint;

  /// Beginner and A1 both get the walked-through intro and the simplified
  /// phrasing variant; A2 and above have already got the basics, per the
  /// same forgiving cutoff the placement exam used to draw at a single line.
  bool get isBeginnerPaced => this == beginner || this == a1;

  /// Starting pace for the speaking-speed setting, as a multiple of natural
  /// speech. Beginners hear things a little slower, never so slow the voice
  /// turns robotic: below about 0.8x the platform voices start stretching
  /// vowels and lose their intonation, which is worse for listening than a
  /// natural pace with a replay button. The learner can still move it.
  double get defaultSpeechPace => switch (this) {
    beginner => 0.84,
    a1 => 0.88,
    a2 => 0.93,
    b1 => 0.97,
    b2 => 1.0,
    c1 => 1.04,
    c2 => 1.08,
  };

  static ProficiencyLevel fromId(String? id) => values.firstWhere(
    (l) => l.id == id,
    orElse: () => ProficiencyLevel.beginner,
  );
}

/// Everything the learner can toggle. Text is off by default — the brief wants
/// an audio-first app, with written support strictly opt-in.
class AppSettings {
  const AppSettings({
    this.showSubtitles = false,
    this.showMotherTongueClues = false,
    this.speechPace = 0.9,
    this.autoListen = true,
  });

  /// Captions in the target language.
  final bool showSubtitles;

  /// English glosses under the captions.
  final bool showMotherTongueClues;

  /// How fast avatars talk, as a multiple of natural speed (0.75..1.15).
  /// Applied on top of each character's own pace.
  final double speechPace;

  static const double minPace = 0.75;
  static const double maxPace = 1.15;

  /// Open the mic automatically once the avatar stops talking.
  final bool autoListen;

  AppSettings copyWith({
    bool? showSubtitles,
    bool? showMotherTongueClues,
    double? speechPace,
    bool? autoListen,
  }) {
    return AppSettings(
      showSubtitles: showSubtitles ?? this.showSubtitles,
      showMotherTongueClues:
          showMotherTongueClues ?? this.showMotherTongueClues,
      speechPace: speechPace ?? this.speechPace,
      autoListen: autoListen ?? this.autoListen,
    );
  }

  Map<String, dynamic> toJson() => {
    'showSubtitles': showSubtitles,
    'showMotherTongueClues': showMotherTongueClues,
    'speechPace': speechPace,
    'autoListen': autoListen,
  };

  factory AppSettings.fromJson(Map<String, dynamic> j) => AppSettings(
    showSubtitles: j['showSubtitles'] as bool? ?? false,
    showMotherTongueClues: j['showMotherTongueClues'] as bool? ?? false,
    speechPace: _readPace(j),
    autoListen: j['autoListen'] as bool? ?? true,
  );

  /// Reads the pace, migrating the old setting. Before 1.1 the slider stored
  /// the raw engine rate (0.25..0.7, with 0.45 meant as "natural"), which is
  /// why beginners heard speech at about 60% speed. Those values are mapped
  /// onto the new pace scale so nobody's preference is lost.
  static double _readPace(Map<String, dynamic> j) {
    final pace = (j['speechPace'] as num?)?.toDouble();
    if (pace != null) return pace.clamp(minPace, maxPace);
    final legacy = (j['speechRate'] as num?)?.toDouble();
    if (legacy == null) return 0.9;
    return (0.78 + (legacy - 0.25) / 0.45 * 0.32).clamp(minPace, maxPace);
  }
}

/// How the account was created. Apple isn't connected yet; its value exists
/// so the storage format won't change when it is.
enum AuthProvider { email, google, apple }

class UserProfile {
  const UserProfile({
    required this.id,
    required this.email,
    required this.displayName,
    required this.provider,
    required this.language,
    required this.level,
    required this.createdAt,
    this.cloudUid,
    this.settings = const AppSettings(),
    this.avatar = const AvatarConfig(),
    this.placementTaken = false,
    this.introCompleted = false,
    this.avatarChosen = false,
  });

  final String id;
  final String email;
  final String displayName;
  final AuthProvider provider;
  final LearningLanguage language;
  final ProficiencyLevel level;
  final DateTime createdAt;

  /// The Google account this one is saved online under, or null if it only
  /// lives on this phone.
  final String? cloudUid;
  final AppSettings settings;

  /// The character the player built. Applies everywhere they appear.
  final AvatarConfig avatar;

  /// True once the exam has been either completed or explicitly skipped, so
  /// we don't ask twice.
  final bool placementTaken;

  /// True once the "hello / goodbye / name / age" opening conversation is done.
  final bool introCompleted;

  /// True once the player has been through the avatar creator.
  final bool avatarChosen;

  UserProfile copyWith({
    String? displayName,
    LearningLanguage? language,
    ProficiencyLevel? level,
    AppSettings? settings,
    AvatarConfig? avatar,
    bool? placementTaken,
    bool? introCompleted,
    bool? avatarChosen,
  }) {
    return UserProfile(
      id: id,
      email: email,
      displayName: displayName ?? this.displayName,
      provider: provider,
      language: language ?? this.language,
      level: level ?? this.level,
      createdAt: createdAt,
      cloudUid: cloudUid,
      settings: settings ?? this.settings,
      avatar: avatar ?? this.avatar,
      placementTaken: placementTaken ?? this.placementTaken,
      introCompleted: introCompleted ?? this.introCompleted,
      avatarChosen: avatarChosen ?? this.avatarChosen,
    );
  }

  /// Separate from [copyWith] because this one has to be able to clear it.
  UserProfile withCloudUid(String? uid) =>
      UserProfile.fromJson({...toJson(), 'cloudUid': uid});

  Map<String, dynamic> toJson() => {
    'id': id,
    'email': email,
    'displayName': displayName,
    'provider': provider.name,
    'language': language.code,
    'level': level.id,
    'createdAt': createdAt.toIso8601String(),
    if (cloudUid != null) 'cloudUid': cloudUid,
    'settings': settings.toJson(),
    'avatar': avatar.toJson(),
    'placementTaken': placementTaken,
    'introCompleted': introCompleted,
    'avatarChosen': avatarChosen,
  };

  factory UserProfile.fromJson(Map<String, dynamic> j) => UserProfile(
    id: j['id'] as String,
    email: j['email'] as String,
    displayName: j['displayName'] as String? ?? '',
    provider: AuthProvider.values.firstWhere(
      (p) => p.name == j['provider'],
      orElse: () => AuthProvider.email,
    ),
    language: LearningLanguage.fromCode(j['language'] as String? ?? 'es'),
    level: ProficiencyLevel.fromId(j['level'] as String?),
    createdAt:
        DateTime.tryParse(j['createdAt'] as String? ?? '') ?? DateTime.now(),
    cloudUid: j['cloudUid'] as String?,
    settings: AppSettings.fromJson(
      (j['settings'] as Map?)?.cast<String, dynamic>() ?? const {},
    ),
    avatar: AvatarConfig.fromJson(
      (j['avatar'] as Map?)?.cast<String, dynamic>() ?? const {},
    ),
    placementTaken: j['placementTaken'] as bool? ?? false,
    introCompleted: j['introCompleted'] as bool? ?? false,
    avatarChosen: j['avatarChosen'] as bool? ?? false,
  );
}
